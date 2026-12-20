import XCTest
@testable import RFCalculationHelper

final class CatalogValidationTests: XCTestCase {
    func testDuplicateBandIDIsRejected() {
        let band = makeBand()
        let catalog = Catalog(
            manifest: manifest,
            bands: [band, band],
            tests: []
        )

        XCTAssertThrowsError(try CatalogRepository().validate(catalog)) { error in
            XCTAssertEqual(
                error as? CatalogValidationError,
                .duplicateBandID("LTE.B3")
            )
        }
    }

    func testUnknownBandReferenceIsRejected() {
        let test = TestItem(
            id: "test",
            rat: .lte,
            category: .transmitter,
            title: "test",
            summary: "test",
            applicableBandIDs: ["LTE.UNKNOWN"],
            conditions: [],
            requirements: [],
            sources: [makeSource()],
            reviewStatus: .draft,
            updatedAt: nil
        )
        let catalog = Catalog(
            manifest: manifest,
            bands: [makeBand()],
            tests: [test]
        )

        XCTAssertThrowsError(try CatalogRepository().validate(catalog))
    }

    func testPublishedBandRequiresReviewedSourceVersion() {
        let source = makeSource(version: "待核对")
        let base = makeBand()
        let band = Band(
            id: base.id,
            rat: base.rat,
            displayName: base.displayName,
            aliases: base.aliases,
            duplexMode: base.duplexMode,
            frequencyRanges: base.frequencyRanges,
            channelRanges: base.channelRanges,
            channelPlan: base.channelPlan,
            bandwidthsMHz: base.bandwidthsMHz,
            reviewStatus: .published,
            notes: base.notes,
            sources: [source]
        )
        let catalog = Catalog(manifest: manifest, bands: [band], tests: [])

        XCTAssertThrowsError(try CatalogRepository().validate(catalog))
    }

    func testBundledCatalogCoversAllRadioGenerations() throws {
        let catalog = try loadBundledCatalog()
        let counts = Dictionary(grouping: catalog.bands, by: \.rat)

        XCTAssertGreaterThanOrEqual(counts[.nr]?.count ?? 0, 75)
        XCTAssertEqual(counts[.nrNTN]?.count ?? 0, 14)
        XCTAssertEqual(counts[.nbIoTNTN]?.count ?? 0, 6)
        XCTAssertGreaterThanOrEqual(counts[.lte]?.count ?? 0, 60)
        XCTAssertGreaterThanOrEqual(counts[.utra]?.count ?? 0, 24)
        XCTAssertGreaterThanOrEqual(counts[.geran]?.count ?? 0, 10)
        XCTAssertGreaterThanOrEqual(catalog.tests.count, 64)
    }

    func testBundledNTNBankSetsMatchCurrentRelease() throws {
        let catalog = try loadBundledCatalog()
        let nrNTN = catalog.bands.filter { $0.rat == .nrNTN }
        let nbIoTNTN = catalog.bands.filter { $0.rat == .nbIoTNTN }
        let expectedNRBands: Set<String> = [
            "n256", "n255", "n254", "n253", "n252", "n251", "n250",
            "n248", "n247", "n512", "n511", "n510", "n509", "n508"
        ]
        let expectedNBBands: Set<String> = [
            "B256", "B255", "B254", "B253", "B252", "B249"
        ]

        XCTAssertEqual(Set(nrNTN.map(\.displayName)), expectedNRBands)
        XCTAssertEqual(Set(nbIoTNTN.map(\.displayName)), expectedNBBands)
        XCTAssertTrue(nrNTN.allSatisfy { $0.channelPlan.kind == .nrGlobal })
        XCTAssertTrue(nbIoTNTN.allSatisfy { $0.channelPlan.kind == .frequencyOnly })
        XCTAssertTrue(nbIoTNTN.allSatisfy { $0.bandwidthsMHz == [0.2] })
        let band249 = try XCTUnwrap(
            catalog.bands.first { $0.id == "NB-IoT.NTN.B249" }
        )
        XCTAssertEqual(band249.duplexMode, .tdd)
        for bandID in [
            "NR.NTN.n247", "NR.NTN.n248", "NR.NTN.n508", "NR.NTN.n509",
            "NR.NTN.n510", "NR.NTN.n511", "NR.NTN.n512"
        ] {
            let band = try XCTUnwrap(catalog.bands.first { $0.id == bandID })
            XCTAssertNil(band.pairingOffsetMHz)
        }
    }

    func testEveryBundledBandHasAnApplicableReviewedTest() throws {
        let catalog = try loadBundledCatalog()

        for band in catalog.bands {
            let applicable = catalog.tests.filter {
                $0.rat == band.rat && $0.applies(to: band.id)
            }
            XCTAssertFalse(applicable.isEmpty, "\(band.id) has no test coverage")
        }
    }

    func testPublishedSourcesUseCheckedVersions() throws {
        let catalog = try loadBundledCatalog()

        for source in catalog.bands.flatMap(\.sources) + catalog.tests.flatMap(\.sources) {
            XCTAssertFalse(source.version.contains("待"), "\(source.id) has an unchecked version")
            XCTAssertNotNil(source.checkedAt, "\(source.id) has no review date")
            XCTAssertNotNil(source.sourceURL, "\(source.id) has no official source URL")
        }
    }

    func testBundledProtocolIndexIsComplete() throws {
        let dataDirectory = try bundledDataDirectory()
        let data = try Data(
            contentsOf: dataDirectory.appendingPathComponent("protocols.json")
        )
        let references = try JSONDecoder().decode([ProtocolReference].self, from: data)

        XCTAssertGreaterThanOrEqual(references.count, 15)
        for reference in references {
            XCTAssertFalse(reference.version.isEmpty)
            XCTAssertFalse(reference.release.isEmpty)
            XCTAssertNotNil(URL(string: reference.downloadURL))
        }
        XCTAssertTrue(
            references.contains {
                $0.specification == "IEEE 802.11be-2024"
                    && $0.family == "Wi-Fi"
            }
        )
        XCTAssertTrue(
            references.contains {
                $0.specification == "IEEE 802.11ax-2021"
                    && $0.family == "Wi-Fi"
            }
        )
        let hasNRNTNReference = references.contains { reference in
            reference.specification == "3GPP TS 38.101-5"
                && reference.generations == [.nrNTN]
        }
        let hasNBIoTReference = references.contains { reference in
            reference.specification == "3GPP TS 36.102"
                && reference.generations == [.nbIoTNTN]
        }
        XCTAssertTrue(hasNRNTNReference)
        XCTAssertTrue(hasNBIoTReference)
    }

    func testReferenceSensitivityContainsBandSpecificProfiles() throws {
        let catalog = try loadBundledCatalog()
        let lte = try XCTUnwrap(catalog.tests.first { $0.id == "LTE.COMMON.RX.REFSENS" })
        let nr = try XCTUnwrap(catalog.tests.first { $0.id == "NR.FR1.RX.REFSENS" })

        XCTAssertGreaterThanOrEqual(lte.profiles.count, 50)
        XCTAssertGreaterThanOrEqual(nr.profiles.count, 50)
        XCTAssertFalse(lte.profiles(for: "LTE.B3").isEmpty)
        XCTAssertFalse(nr.profiles(for: "NR.n1").isEmpty)
        XCTAssertFalse(nr.profiles(for: "NR.n78").isEmpty)
        XCTAssertGreaterThanOrEqual(nr.profiles.count, 100)
        XCTAssertTrue(
            nr.profiles(for: "NR.n1")
                .flatMap(\.requirements)
                .allSatisfy { ($0.value ?? 0) < 0 }
        )

        let nrNTN = try XCTUnwrap(
            catalog.tests.first { $0.id == "NR.NTN.RX.REFSENS" }
        )
        XCTAssertEqual(nrNTN.profiles.count, 19)
        let n256Profile15 = try XCTUnwrap(
            nrNTN.profiles(for: "NR.NTN.n256")
                .first { $0.id.hasSuffix(".15") }
        )
        let n256Requirement = try XCTUnwrap(n256Profile15.requirements.first)
        XCTAssertEqual(n256Requirement.value, -101.7)

        let nbIoTNTN = try XCTUnwrap(
            catalog.tests.first { $0.id == "NB-IOT.NTN.RX.REFSENS" }
        )
        XCTAssertEqual(nbIoTNTN.profiles(for: "NB-IoT.NTN.B249").count, 1)
        let nbProfile = try XCTUnwrap(
            nbIoTNTN.profiles(for: "NB-IoT.NTN.B249").first
        )
        let nbRequirement = try XCTUnwrap(nbProfile.requirements.first)
        XCTAssertEqual(nbRequirement.value, -108.2)
    }

    private var manifest: DataManifest {
        DataManifest(
            schemaVersion: 1,
            dataRelease: "test",
            releasedAt: "2026-11-15",
            reviewStatus: .draft,
            disclaimer: "test"
        )
    }

    private func makeBand() -> Band {
        Band(
            id: "LTE.B3",
            rat: .lte,
            displayName: "B3",
            aliases: [],
            duplexMode: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_710, upperMHz: 1_785),
                FrequencyBandRange(direction: .downlink, lowerMHz: 1_805, upperMHz: 1_880)
            ],
            channelRanges: [
                ChannelRange(direction: .uplink, lower: 19_200, upper: 19_950),
                ChannelRange(direction: .downlink, lower: 1_200, upper: 1_950)
            ],
            channelPlan: ChannelPlan(
                kind: .lteFormula,
                uplinkOffset: 19_200,
                downlinkOffset: 1_200
            ),
            bandwidthsMHz: [10, 20],
            reviewStatus: .draft,
            notes: nil,
            sources: [makeSource()]
        )
    }

    private func makeSource(version: String = "draft") -> SourceReference {
        SourceReference(
            id: UUID().uuidString,
            specification: "3GPP TS 36.101",
            version: version,
            release: "test",
            clause: "test",
            table: nil,
            anchorText: nil,
            pageIndexHint: nil,
            checkedAt: nil
        )
    }

    private func loadBundledCatalog() throws -> Catalog {
        let dataDirectory = try bundledDataDirectory()

        return try CatalogRepository().decodeCatalog(
            manifestData: Data(contentsOf: dataDirectory.appendingPathComponent("manifest.json")),
            bandsData: Data(contentsOf: dataDirectory.appendingPathComponent("bands.json")),
            testsData: Data(contentsOf: dataDirectory.appendingPathComponent("tests.json"))
        )
    }

    private func bundledDataDirectory() throws -> URL {
        let testDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let root = testDirectory.deletingLastPathComponent()
        return root
            .appendingPathComponent("RFCalculationHelper")
            .appendingPathComponent("Resources")
            .appendingPathComponent("Data")
    }
}

