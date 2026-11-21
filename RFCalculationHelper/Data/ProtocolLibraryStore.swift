import CryptoKit
import Foundation
import Observation
import PDFKit

struct ProtocolReference: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let specification: String
    let title: String
    let version: String
    let release: String
    let publishedAt: String
    let downloadURL: String
    let fileNameHint: String
    let generations: [RadioAccessTechnology]
    let scope: String
    let family: String?
}

struct ProtocolDocument: Codable, Hashable, Identifiable, Sendable {
    let id: String
    var displayName: String
    var specification: String
    var version: String
    var release: String
    let fileName: String
    let importedAt: Date
    let pageCount: Int
    let sha256: String
}

struct ProtocolReadRequest: Identifiable {
    let id = UUID()
    let document: ProtocolDocument
    let fileURL: URL
    let searchText: String?
    let locationTarget: ProtocolLocationTarget
    let citation: String
    let warningText: String?
}

enum ProtocolLibraryError: LocalizedError {
    case unsupportedFile
    case invalidPDF
    case copyFailed
    case missingDocument

    var errorDescription: String? {
        switch self {
        case .unsupportedFile:
            "请选择 PDF 文件"
        case .invalidPDF:
            "无法读取这个 PDF 文件"
        case .copyFailed:
            "无法把文件复制到 App 的本地目录"
        case .missingDocument:
            "本地协议文件已经不存在"
        }
    }
}

@MainActor
@Observable
final class ProtocolLibraryStore {
    private(set) var documents: [ProtocolDocument] = []
    let references: [ProtocolReference]
    var errorMessage: String?

    @ObservationIgnored
    private let defaults: UserDefaults

    @ObservationIgnored
    private let fileManager: FileManager

    @ObservationIgnored
    private let applicationSupportDirectory: URL

    init(defaults: UserDefaults = .standard, fileManager: FileManager = .default) {
        self.defaults = defaults
        self.fileManager = fileManager
        applicationSupportDirectory = fileManager
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("RFCalculationHelper", isDirectory: true)
        references = Self.loadReferences()
        loadDocuments()
    }

    func fileURL(for document: ProtocolDocument) -> URL {
        protocolsDirectory.appendingPathComponent(document.fileName, isDirectory: false)
    }

    func importPDF(from sourceURL: URL) async throws -> ProtocolDocument {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        guard sourceURL.pathExtension.lowercased() == "pdf" else {
            throw ProtocolLibraryError.unsupportedFile
        }

        let id = UUID().uuidString
        let destination = protocolsDirectory.appendingPathComponent("\(id).pdf")
        let displayName = sourceURL.deletingPathExtension().lastPathComponent
        let fileManager = fileManager
        let directory = protocolsDirectory

        let analysis = try await Task.detached(priority: .userInitiated) {
            try fileManager.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )

            do {
                try fileManager.copyItem(at: sourceURL, to: destination)
            } catch {
                throw ProtocolLibraryError.copyFailed
            }

            do {
                guard let pdf = PDFDocument(url: destination) else {
                    throw ProtocolLibraryError.invalidPDF
                }
                let detected = Self.detectMetadata(in: pdf)
                return (
                    specification: detected.specification,
                    version: detected.version,
                    release: detected.release,
                    pageCount: pdf.pageCount,
                    sha256: try Self.sha256(for: destination)
                )
            } catch {
                try? fileManager.removeItem(at: destination)
                throw error
            }
        }.value

        let matchedReference = reference(forSpecification: analysis.specification)
        let document = ProtocolDocument(
            id: id,
            displayName: displayName,
            specification: analysis.specification ?? matchedReference?.specification ?? "",
            version: analysis.version ?? matchedReference?.version ?? "待补充",
            release: analysis.release ?? matchedReference?.release ?? "",
            fileName: destination.lastPathComponent,
            importedAt: Date(),
            pageCount: analysis.pageCount,
            sha256: analysis.sha256
        )
        documents.insert(document, at: 0)
        saveDocuments()
        return document
    }

    func update(_ document: ProtocolDocument) {
        guard let index = documents.firstIndex(where: { $0.id == document.id }) else {
            return
        }
        documents[index] = document
        documents.sort { $0.importedAt > $1.importedAt }
        saveDocuments()
    }

    func delete(_ document: ProtocolDocument) {
        let url = fileURL(for: document)
        try? fileManager.removeItem(at: url)
        documents.removeAll { $0.id == document.id }
        saveDocuments()
    }

    func bestDocument(for source: SourceReference) -> ProtocolDocument? {
        let sourceSpec = normalized(source.specification)
        let sourceTitle = normalized(source.specification + " " + source.clause)

        if let exact = documents.first(where: {
            let documentSpec = normalized($0.specification)
            guard documentSpec.isEmpty == false else { return false }
            let metadata = documentSpec + normalized($0.displayName)
            return metadata.contains(sourceSpec) || sourceTitle.contains(documentSpec)
        }) {
            return exact
        }

        return documents.first(where: {
            let name = normalized($0.displayName)
            guard name.isEmpty == false else { return false }
            return name.contains(sourceSpec) || sourceSpec.contains(name)
        })
    }

    func document(for reference: ProtocolReference) -> ProtocolDocument? {
        let specification = normalized(reference.specification)
        let exactVersion = normalized(reference.version)
        return documents.first {
            let documentSpecification = normalized($0.specification)
            let documentVersion = normalized($0.version)
            return documentSpecification == specification
                && (exactVersion.isEmpty || documentVersion == exactVersion)
        }
    }

    func reference(forSpecification specification: String?) -> ProtocolReference? {
        guard let specification, specification.isEmpty == false else {
            return nil
        }
        let normalizedSpecification = normalized(specification)
        return references.first {
            normalized($0.specification) == normalizedSpecification
        }
    }

    func makeReadRequest(
        document: ProtocolDocument,
        source: SourceReference?
    ) throws -> ProtocolReadRequest {
        let url = fileURL(for: document)
        guard fileManager.fileExists(atPath: url.path) else {
            throw ProtocolLibraryError.missingDocument
        }

        let citation = [
            source?.specification ?? document.specification,
            source?.version ?? document.version
        ]
        .filter { $0.isEmpty == false }
        .joined(separator: " · ")

        let warningText: String?
        if let source {
            if document.version.contains("待") {
                warningText = "本地文档版本尚未填写，请确认它与门限来源一致。"
            } else if source.version.contains("待") {
                warningText = "测试条目的规范版本尚未复核。"
            } else if normalized(source.version) != normalized(document.version) {
                warningText = "测试来源与本地 PDF 版本不同，请勿把定位结果视为完全等价。"
            } else {
                warningText = nil
            }
        } else {
            warningText = nil
        }

        return ProtocolReadRequest(
            document: document,
            fileURL: url,
            searchText: source?.anchorText,
            locationTarget: ProtocolLocationTarget(source: source),
            citation: citation,
            warningText: warningText
        )
    }

    private var protocolsDirectory: URL {
        applicationSupportDirectory.appendingPathComponent("Protocols", isDirectory: true)
    }

    private func loadDocuments() {
        guard let data = defaults.data(forKey: Keys.documents),
              let decoded = try? JSONDecoder().decode([ProtocolDocument].self, from: data)
        else {
            documents = []
            return
        }

        documents = decoded
            .filter { fileManager.fileExists(atPath: fileURL(for: $0).path) }
            .sorted { $0.importedAt > $1.importedAt }
    }

    private func saveDocuments() {
        guard let data = try? JSONEncoder().encode(documents) else { return }
        defaults.set(data, forKey: Keys.documents)
    }

    private nonisolated static func sha256(for url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()
        while let data = try handle.read(upToCount: 1_048_576), data.isEmpty == false {
            hasher.update(data: data)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func normalized(_ string: String) -> String {
        string
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: ".", with: "")
    }

    private nonisolated static func detectMetadata(in pdf: PDFDocument) -> (
        specification: String?,
        version: String?,
        release: String?
    ) {
        let pageCount = min(pdf.pageCount, 4)
        let text = (0..<pageCount)
            .compactMap { pdf.page(at: $0)?.string }
            .joined(separator: "\n")

        if let ieee = detectIEEEStandard(in: text) {
            return (
                specification: ieee.specification,
                version: ieee.year,
                release: "IEEE"
            )
        }

        let specification = firstMatch(
            in: text,
            pattern: #"(?i)\bTS\s*(\d{2}\.\d{3}(?:-\d+)?)\b"#
        ).map { "3GPP TS \($0)" }
        let version = firstMatch(
            in: text,
            pattern: #"(?i)\bV\s*(\d{1,2}\.\d{1,3}\.\d{1,3})\b"#
        )
        let release = version?
            .split(separator: ".")
            .first
            .map(String.init)

        return (specification, version, release)
    }

    nonisolated static func detectIEEEStandard(
        in text: String
    ) -> (specification: String, year: String)? {
        let pattern = #"(?i)\bIEEE\s+(?:Std\s+)?802\.11(be|ax|ac|ay|ad|n|g|b|a)?\s*[-–—]\s*(\d{4})\b"#
        guard let expression = try? NSRegularExpression(pattern: pattern) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = expression.firstMatch(in: text, range: range),
              match.numberOfRanges > 2,
              let yearRange = Range(match.range(at: 2), in: text)
        else {
            return nil
        }

        let suffix: String
        if match.range(at: 1).location != NSNotFound,
           let suffixRange = Range(match.range(at: 1), in: text) {
            suffix = String(text[suffixRange]).lowercased()
        } else {
            suffix = ""
        }
        let year = String(text[yearRange])
        return ("IEEE 802.11\(suffix)-\(year)", year)
    }

    private nonisolated static func firstMatch(in text: String, pattern: String) -> String? {
        guard let expression = try? NSRegularExpression(pattern: pattern) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = expression.firstMatch(in: text, range: range),
              match.numberOfRanges > 1,
              let valueRange = Range(match.range(at: 1), in: text)
        else {
            return nil
        }
        return String(text[valueRange])
    }

    private static func loadReferences(bundle: Bundle = .main) -> [ProtocolReference] {
        guard let url = bundle.url(forResource: "protocols", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([ProtocolReference].self, from: data)
        else {
            return []
        }
        return decoded
    }

    private enum Keys {
        static let documents = "localProtocolDocuments"
    }
}
