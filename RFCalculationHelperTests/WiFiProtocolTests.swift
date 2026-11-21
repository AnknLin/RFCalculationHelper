import XCTest
@testable import RFCalculationHelper

final class WiFiProtocolTests: XCTestCase {
    func testProtocolCapabilitiesFollowPHYGeneration() {
        XCTAssertEqual(
            WiFiProtocol.be.supportedBands,
            [.ghz2_4, .ghz5, .ghz6]
        )
        XCTAssertTrue(WiFiProtocol.be.supports(.mhz320))
        XCTAssertFalse(WiFiProtocol.ax.supports(.mhz320))
        XCTAssertEqual(WiFiProtocol.ac.supportedBands, [.ghz5])
        XCTAssertEqual(WiFiProtocol.n.supportedWidths, [.mhz20, .mhz40])
        XCTAssertEqual(WiFiProtocol.ad.supportedBands, [.ghz60])
    }

    func testProtocolTestCatalogFiltersByProtocolAndBand() {
        let wifi7SixGHz = WiFiTestCatalog.items(for: .be, band: .ghz6)
        let wifi5FiveGHz = WiFiTestCatalog.items(for: .ac, band: .ghz5)

        XCTAssertTrue(wifi7SixGHz.contains { $0.id == "regulatory.afc" })
        XCTAssertFalse(wifi7SixGHz.contains { $0.id == "regulatory.dfs" })
        XCTAssertTrue(wifi5FiveGHz.contains { $0.id == "regulatory.dfs" })
        XCTAssertFalse(wifi5FiveGHz.contains { $0.id == "regulatory.afc" })
        XCTAssertTrue(wifi7SixGHz.contains { $0.id == "rx.sensitivity" })
    }

    func testWiFiProtocolSourcesProduceVersionedLocatorTargets() {
        for wifiProtocol in WiFiProtocol.allCases {
            let test = WiFiTestCatalog.items(
                for: wifiProtocol,
                band: wifiProtocol.supportedBands[0]
            )[0]
            let source = test.source(for: wifiProtocol)
            XCTAssertEqual(source.specification, wifiProtocol.sourceSpecification)
            XCTAssertEqual(source.version, wifiProtocol.sourceVersion)
            XCTAssertEqual(source.release, "IEEE")
            XCTAssertNotNil(source.anchorText)
            XCTAssertNotNil(source.sourceURL)
        }
    }

    func testIEEEImportMetadataDetection() throws {
        let detected = try XCTUnwrap(
            ProtocolLibraryStore.detectIEEEStandard(
                in: "IEEE Std 802.11ax-2021"
            )
        )
        XCTAssertEqual(detected.specification, "IEEE 802.11ax-2021")
        XCTAssertEqual(detected.year, "2021")
    }

    func testWiFiMeasurementCalculations() throws {
        let engine = WiFiMeasurementEngine()

        XCTAssertEqual(
            engine.eirpDbm(
                conductedPowerDbm: 20,
                antennaGainDbi: 3,
                cableLossDb: 1
            ),
            22,
            accuracy: 0.000_001
        )
        XCTAssertEqual(
            try engine.powerSpectralDensityDbmPerMHz(
                powerDbm: 20,
                bandwidthMHz: 20
            ),
            6.989_7,
            accuracy: 0.000_1
        )
        XCTAssertEqual(
            try engine.thermalNoiseDbm(bandwidthMHz: 20),
            -100.989_7,
            accuracy: 0.000_1
        )
        XCTAssertEqual(
            try engine.sensitivityDbm(
                bandwidthMHz: 20,
                noiseFigureDb: 7,
                requiredSNRDb: 25
            ),
            -68.989_7,
            accuracy: 0.000_1
        )
        XCTAssertEqual(
            try engine.evmDb(percentRMS: 3.162_277_66),
            -30,
            accuracy: 0.000_1
        )

        let tolerance = engine.frequencyTolerance(
            centerFrequencyMHz: 5_180,
            ppm: 20
        )
        XCTAssertEqual(tolerance.hz, 103_600, accuracy: 0.01)
        XCTAssertEqual(tolerance.lowerMHz, 5_179.8964, accuracy: 0.000_1)
        XCTAssertEqual(tolerance.upperMHz, 5_180.1036, accuracy: 0.000_1)
    }

    func testMeasurementEngineRejectsInvalidInputs() {
        let engine = WiFiMeasurementEngine()

        XCTAssertThrowsError(
            try engine.thermalNoiseDbm(bandwidthMHz: 0)
        ) { error in
            XCTAssertEqual(error as? WiFiMeasurementError, .invalidBandwidth)
        }
        XCTAssertThrowsError(
            try engine.evmDb(percentRMS: 0)
        ) { error in
            XCTAssertEqual(error as? WiFiMeasurementError, .invalidEVM)
        }
    }
}
