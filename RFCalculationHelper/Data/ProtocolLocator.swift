import Foundation
import PDFKit

enum ProtocolLocationStrategy: String, Sendable {
    case clause
    case table
    case anchor
    case pageHint
}

struct ProtocolLocation: Equatable, Sendable {
    let pageIndex: Int
    let strategy: ProtocolLocationStrategy
}

struct ProtocolLocationTarget: Equatable, Sendable {
    let clause: String?
    let table: String?
    let anchorText: String?
    let pageIndexHint: Int?

    init(
        clause: String? = nil,
        table: String? = nil,
        anchorText: String? = nil,
        pageIndexHint: Int? = nil
    ) {
        self.clause = Self.nonEmpty(clause)
        self.table = Self.nonEmpty(table)
        self.anchorText = Self.nonEmpty(anchorText)
        self.pageIndexHint = pageIndexHint
    }

    init(source: SourceReference?) {
        self.init(
            clause: source?.clause,
            table: source?.table,
            anchorText: source?.anchorText,
            pageIndexHint: source?.pageIndexHint
        )
    }

    var isEmpty: Bool {
        clause == nil && table == nil && anchorText == nil && pageIndexHint == nil
    }

    var searchText: String? {
        anchorText ?? clause ?? table
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

enum ProtocolLocator {
    static func locate(
        in document: PDFDocument,
        target: ProtocolLocationTarget,
        shouldCancel: () -> Bool = { false }
    ) -> ProtocolLocation? {
        guard target.isEmpty == false else { return nil }

        var best: (location: ProtocolLocation, score: Int)?
        for pageIndex in 0..<document.pageCount {
            guard shouldCancel() == false else { return nil }

            let pageText = autoreleasepool {
                document.page(at: pageIndex)?.string
            }
            guard let pageText else { continue }

            guard let scored = score(pageText, pageIndex: pageIndex, target: target) else {
                continue
            }

            if best == nil
                || scored.score > best!.score
                || (scored.score == best!.score && pageIndex < best!.location.pageIndex) {
                best = scored
            }

            // A clause heading already outranks every textual fallback.
            if scored.score >= 300 {
                break
            }
        }

        return best?.location
    }

    static func locate(
        pageTexts: [String],
        target: ProtocolLocationTarget
    ) -> ProtocolLocation? {
        guard target.isEmpty == false else { return nil }

        var best: (location: ProtocolLocation, score: Int)?
        for (pageIndex, text) in pageTexts.enumerated() {
            guard let scored = score(text, pageIndex: pageIndex, target: target) else {
                continue
            }
            if best == nil
                || scored.score > best!.score
                || (scored.score == best!.score && pageIndex < best!.location.pageIndex) {
                best = scored
            }
        }
        return best?.location
    }

    private static func score(
        _ pageText: String,
        pageIndex: Int,
        target: ProtocolLocationTarget
    ) -> (location: ProtocolLocation, score: Int)? {
        let normalizedText = normalizedWhitespace(pageText)
        let scoreForNearbyHint = target.pageIndexHint.map {
            abs(pageIndex - $0) <= 2 ? 10 : 0
        } ?? 0

        if containsHeading(target.clause, in: pageText) {
            let anchorBonus = target.anchorText.flatMap {
                normalizedText.contains(normalizedWhitespace($0)) ? 20 : 0
            } ?? 0
            return (
                ProtocolLocation(pageIndex: pageIndex, strategy: .clause),
                300 + anchorBonus + scoreForNearbyHint
            )
        }

        if containsHeading(tableHeading(from: target.table), in: pageText) {
            let anchorBonus = target.anchorText.flatMap {
                normalizedText.contains(normalizedWhitespace($0)) ? 20 : 0
            } ?? 0
            return (
                ProtocolLocation(pageIndex: pageIndex, strategy: .table),
                260 + anchorBonus + scoreForNearbyHint
            )
        }

        if let anchorText = target.anchorText,
           normalizedText.contains(normalizedWhitespace(anchorText)) {
            return (
                ProtocolLocation(pageIndex: pageIndex, strategy: .anchor),
                100 + scoreForNearbyHint
            )
        }

        if let pageIndexHint = target.pageIndexHint,
           pageIndex == pageIndexHint {
            return (
                ProtocolLocation(pageIndex: pageIndex, strategy: .pageHint),
                1
            )
        }

        return nil
    }

    private static func containsHeading(_ candidates: String?, in pageText: String) -> Bool {
        guard let candidates else { return false }

        return candidates
            .split(separator: "/")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.isEmpty == false }
            .contains { candidate in
                pageText
                    .split(whereSeparator: \.isNewline)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .contains { line in
                        guard line.count <= 220,
                              line.lowercased().hasPrefix(candidate.lowercased())
                        else {
                            return false
                        }

                        let remainder = line.dropFirst(candidate.count)
                        guard let boundary = remainder.first,
                              boundary.isWhitespace || boundary == ":"
                        else {
                            return false
                        }

                        let dotLeaderCount = remainder.reduce(0) {
                            $1 == "." ? $0 + 1 : $0
                        }
                        return dotLeaderCount < 3
                    }
            }
    }

    private static func tableHeading(from table: String?) -> String? {
        guard let table else { return nil }
        let normalized = table.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else { return nil }
        return normalized.lowercased().hasPrefix("table ")
            ? normalized
            : "Table \(normalized)"
    }

    private static func normalizedWhitespace(_ text: String) -> String {
        text
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
