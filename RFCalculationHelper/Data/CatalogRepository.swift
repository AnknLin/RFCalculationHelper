import Foundation

enum CatalogValidationError: LocalizedError, Equatable {
    case missingResource(String)
    case invalidJSON(String)
    case duplicateBandID(String)
    case duplicateTestID(String)
    case duplicateSourceID(String)
    case invalidFrequencyRange(String)
    case invalidChannelRange(String)
    case unknownBandReference(testID: String, bandID: String)
    case incompletePublishedSource(String)

    var errorDescription: String? {
        switch self {
        case let .missingResource(name):
            "缺少数据文件：\(name)"
        case let .invalidJSON(name):
            "无法解析数据文件：\(name)"
        case let .duplicateBandID(id):
            "频段 ID 重复：\(id)"
        case let .duplicateTestID(id):
            "测试 ID 重复：\(id)"
        case let .duplicateSourceID(id):
            "来源 ID 重复：\(id)"
        case let .invalidFrequencyRange(id):
            "频段频率范围无效：\(id)"
        case let .invalidChannelRange(id):
            "频段信道范围无效：\(id)"
        case let .unknownBandReference(testID, bandID):
            "测试 \(testID) 引用了不存在的频段 \(bandID)"
        case let .incompletePublishedSource(id):
            "已发布数据缺少完整来源：\(id)"
        }
    }
}

struct CatalogRepository {
    func load(bundle: Bundle = .main) throws -> Catalog {
        let manifest: DataManifest = try decodeResource(
            named: "manifest",
            extension: "json",
            bundle: bundle
        )
        let bands: [Band] = try decodeResource(
            named: "bands",
            extension: "json",
            bundle: bundle
        )
        let tests: [TestItem] = try decodeResource(
            named: "tests",
            extension: "json",
            bundle: bundle
        )

        let catalog = Catalog(manifest: manifest, bands: bands, tests: tests)
        try validate(catalog)
        return catalog
    }

    func decodeCatalog(
        manifestData: Data,
        bandsData: Data,
        testsData: Data
    ) throws -> Catalog {
        do {
            let decoder = JSONDecoder()
            let manifest = try decoder.decode(DataManifest.self, from: manifestData)
            let bands = try decoder.decode([Band].self, from: bandsData)
            let tests = try decoder.decode([TestItem].self, from: testsData)
            let catalog = Catalog(manifest: manifest, bands: bands, tests: tests)
            try validate(catalog)
            return catalog
        } catch let error as CatalogValidationError {
            throw error
        } catch {
            throw CatalogValidationError.invalidJSON(error.localizedDescription)
        }
    }

    func validate(_ catalog: Catalog) throws {
        let bandIDs = catalog.bands.map(\.id)
        if let duplicate = firstDuplicate(in: bandIDs) {
            throw CatalogValidationError.duplicateBandID(duplicate)
        }

        let testIDs = catalog.tests.map(\.id)
        if let duplicate = firstDuplicate(in: testIDs) {
            throw CatalogValidationError.duplicateTestID(duplicate)
        }

        let allSources = catalog.bands.flatMap(\.sources) + catalog.tests.flatMap(\.sources)
        let sourceIDs = allSources.map(\.id)
        if let duplicate = firstDuplicate(in: sourceIDs) {
            throw CatalogValidationError.duplicateSourceID(duplicate)
        }

        for band in catalog.bands {
            guard band.frequencyRanges.allSatisfy({
                $0.lowerMHz.isFinite
                    && $0.upperMHz.isFinite
                    && $0.lowerMHz < $0.upperMHz
            }) else {
                throw CatalogValidationError.invalidFrequencyRange(band.id)
            }

            guard band.channelRanges.allSatisfy({ $0.lower < $0.upper }) else {
                throw CatalogValidationError.invalidChannelRange(band.id)
            }
        }

        let knownBandIDs = Set(bandIDs)
        for test in catalog.tests {
            for bandID in test.applicableBandIDs where knownBandIDs.contains(bandID) == false {
                throw CatalogValidationError.unknownBandReference(testID: test.id, bandID: bandID)
            }
        }

        for band in catalog.bands where band.reviewStatus == .published {
            for source in band.sources where source.version.contains("待") {
                throw CatalogValidationError.incompletePublishedSource(source.id)
            }
        }

        for test in catalog.tests where test.reviewStatus == .published {
            for source in test.sources where source.version.contains("待") {
                throw CatalogValidationError.incompletePublishedSource(source.id)
            }
        }
    }

    private func decodeResource<T: Decodable>(
        named name: String,
        extension fileExtension: String,
        bundle: Bundle
    ) throws -> T {
        guard let url = bundle.url(forResource: name, withExtension: fileExtension) else {
            throw CatalogValidationError.missingResource("\(name).\(fileExtension)")
        }

        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw CatalogValidationError.invalidJSON("\(name).\(fileExtension)")
        }
    }

    private func firstDuplicate(in values: [String]) -> String? {
        var seen = Set<String>()
        for value in values where seen.insert(value).inserted == false {
            return value
        }
        return nil
    }
}

