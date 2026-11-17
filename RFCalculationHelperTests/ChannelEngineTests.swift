import XCTest
@testable import RFCalculationHelper

final class ChannelEngineTests: XCTestCase {
    private let engine = ChannelEngine()

    func testNRGlobalChannelConversion() throws {
        let band = makeBand(
            id: "NR.n78",
            rat: .nr,
            duplex: .tdd,
            frequencyRanges: [
                FrequencyBandRange(
                    direction: .uplinkDownlink,
                    lowerMHz: 3_300,
                    upperMHz: 3_800
                )
            ],
            channelRanges: [
                ChannelRange(direction: .uplinkDownlink, lower: 620_000, upper: 653_333)
            ],
            plan: ChannelPlan(kind: .nrGlobal, uplinkOffset: nil, downlinkOffset: nil)
        )

        let result = try engine.calculate(
            band: band,
            mode: .channel,
            rawInput: "633984",
            inputDirection: .uplink
        )

        XCTAssertEqual(result.rows.count, 2)
        XCTAssertEqual(result.rows[0].frequencyMHz, 3_509.76, accuracy: 0.000_001)
        XCTAssertEqual(result.rows[1].frequencyMHz, 3_509.76, accuracy: 0.000_001)
    }

    func testLTEFDDPairsUplinkAndDownlinkChannels() throws {
        let band = makeBand(
            id: "LTE.B3",
            rat: .lte,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_710, upperMHz: 1_785),
                FrequencyBandRange(direction: .downlink, lowerMHz: 1_805, upperMHz: 1_880)
            ],
            channelRanges: [
                ChannelRange(direction: .uplink, lower: 19_200, upper: 19_950),
                ChannelRange(direction: .downlink, lower: 1_200, upper: 1_950)
            ],
            plan: ChannelPlan(kind: .lteFormula, uplinkOffset: 19_200, downlinkOffset: 1_200)
        )

        let result = try engine.calculate(
            band: band,
            mode: .channel,
            rawInput: "19575",
            inputDirection: .uplink
        )

        XCTAssertEqual(result.rows[0].frequencyMHz, 1_747.5, accuracy: 0.000_001)
        XCTAssertEqual(result.rows[1].frequencyMHz, 1_842.5, accuracy: 0.000_001)
        XCTAssertEqual(result.rows[1].channel, 1_575)
    }

    func testFrequencyInputSnapsToNearestLTEChannel() throws {
        let band = makeBand(
            id: "LTE.B1",
            rat: .lte,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_920, upperMHz: 1_980),
                FrequencyBandRange(direction: .downlink, lowerMHz: 2_110, upperMHz: 2_170)
            ],
            channelRanges: [
                ChannelRange(direction: .uplink, lower: 18_000, upper: 18_600),
                ChannelRange(direction: .downlink, lower: 0, upper: 600)
            ],
            plan: ChannelPlan(kind: .lteFormula, uplinkOffset: 18_000, downlinkOffset: 0)
        )

        let result = try engine.calculate(
            band: band,
            mode: .frequency,
            rawInput: "2140.04",
            inputDirection: .downlink
        )

        XCTAssertEqual(result.rows[1].channel, 300)
        XCTAssertEqual(result.rows[1].frequencyMHz, 2_140, accuracy: 0.000_001)
        XCTAssertEqual(result.rows[1].frequencyDifferenceMHz, 0.04, accuracy: 0.000_001)
    }

    func testOutOfRangeChannelThrows() {
        let band = makeBand(
            id: "LTE.B3",
            rat: .lte,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_710, upperMHz: 1_785),
                FrequencyBandRange(direction: .downlink, lowerMHz: 1_805, upperMHz: 1_880)
            ],
            channelRanges: [
                ChannelRange(direction: .uplink, lower: 19_200, upper: 19_950),
                ChannelRange(direction: .downlink, lower: 1_200, upper: 1_950)
            ],
            plan: ChannelPlan(kind: .lteFormula, uplinkOffset: 19_200, downlinkOffset: 1_200)
        )

        XCTAssertThrowsError(
            try engine.calculate(
                band: band,
                mode: .channel,
                rawInput: "100",
                inputDirection: .uplink
            )
        )
    }

    func testUTRAFDDUARFCNConversionPairsCarriers() throws {
        let band = makeBand(
            id: "UTRA.FDD.I",
            rat: .utra,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_922.4, upperMHz: 1_977.6),
                FrequencyBandRange(direction: .downlink, lowerMHz: 2_112.4, upperMHz: 2_167.6)
            ],
            channelRanges: [
                ChannelRange(direction: .uplink, lower: 9_612, upper: 9_888),
                ChannelRange(direction: .downlink, lower: 10_562, upper: 10_838)
            ],
            plan: ChannelPlan(
                kind: .linear,
                referenceChannel: 0,
                rasterMHz: 0.2,
                uplinkReferenceMHz: 0,
                downlinkReferenceMHz: 0
            ),
            pairingOffsetMHz: 190
        )

        let result = try engine.calculate(
            band: band,
            mode: .channel,
            rawInput: "9750",
            inputDirection: .uplink
        )

        XCTAssertEqual(result.rows[0].frequencyMHz, 1_950, accuracy: 0.000_001)
        XCTAssertEqual(result.rows[1].channel, 10_700)
        XCTAssertEqual(result.rows[1].frequencyMHz, 2_140, accuracy: 0.000_001)
    }

    func testGERANFixedARFCNConversion() throws {
        let band = makeBand(
            id: "GERAN.DCS_1800",
            rat: .geran,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_710, upperMHz: 1_785),
                FrequencyBandRange(direction: .downlink, lowerMHz: 1_805, upperMHz: 1_880)
            ],
            channelRanges: [
                ChannelRange(direction: .uplink, lower: 512, upper: 885),
                ChannelRange(direction: .downlink, lower: 512, upper: 885)
            ],
            plan: ChannelPlan(
                kind: .linear,
                referenceChannel: 512,
                rasterMHz: 0.2,
                uplinkReferenceMHz: 1_710.2,
                downlinkReferenceMHz: 1_805.2
            ),
            pairingOffsetMHz: 95
        )

        let result = try engine.calculate(
            band: band,
            mode: .channel,
            rawInput: "698",
            inputDirection: .uplink
        )

        XCTAssertEqual(result.rows[0].frequencyMHz, 1_747.4, accuracy: 0.000_001)
        XCTAssertEqual(result.rows[1].frequencyMHz, 1_842.4, accuracy: 0.000_001)
    }

    func testFrequencyOnlyBandReturnsFrequencyWithoutARFCN() throws {
        let band = makeBand(
            id: "GERAN.T_GSM_380",
            rat: .geran,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 380.2, upperMHz: 389.8),
                FrequencyBandRange(direction: .downlink, lowerMHz: 390.2, upperMHz: 399.8)
            ],
            channelRanges: [],
            plan: ChannelPlan(kind: .frequencyOnly),
            pairingOffsetMHz: 10
        )

        let result = try engine.calculate(
            band: band,
            mode: .frequency,
            rawInput: "385.2",
            inputDirection: .uplink
        )

        XCTAssertNil(result.rows[0].channel)
        XCTAssertEqual(result.rows[0].frequencyMHz, 385.2, accuracy: 0.000_001)
        XCTAssertNil(result.rows[1].channel)
        XCTAssertEqual(result.rows[1].frequencyMHz, 395.2, accuracy: 0.000_001)
    }

    func testDirectionalQueryUsesOnlySelectedLinkRange() throws {
        let band = makeBand(
            id: "LTE.B1",
            rat: .lte,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_920, upperMHz: 1_980),
                FrequencyBandRange(direction: .downlink, lowerMHz: 2_110, upperMHz: 2_170)
            ],
            channelRanges: [
                ChannelRange(direction: .uplink, lower: 18_000, upper: 18_600),
                ChannelRange(direction: .downlink, lower: 0, upper: 600)
            ],
            plan: ChannelPlan(kind: .lteFormula, uplinkOffset: 18_000, downlinkOffset: 0)
        )

        let downlink = try engine.calculateDirection(
            band: band,
            mode: .channel,
            rawInput: "150",
            direction: .downlink
        )
        let uplink = try engine.calculateDirection(
            band: band,
            mode: .channel,
            rawInput: "18150",
            direction: .uplink
        )

        XCTAssertEqual(downlink.channel, 150)
        XCTAssertEqual(downlink.frequencyMHz, 2_125, accuracy: 0.000_001)
        XCTAssertEqual(downlink.frequencyLowerMHz, 2_110, accuracy: 0.000_001)
        XCTAssertEqual(uplink.channel, 18_150)
        XCTAssertEqual(uplink.frequencyMHz, 1_935, accuracy: 0.000_001)
    }

    func testTDDDirectionalQueryUsesSharedChannel() throws {
        let band = makeBand(
            id: "NR.n78",
            rat: .nr,
            duplex: .tdd,
            frequencyRanges: [
                FrequencyBandRange(
                    direction: .uplinkDownlink,
                    lowerMHz: 3_300,
                    upperMHz: 3_800
                )
            ],
            channelRanges: [
                ChannelRange(
                    direction: .uplinkDownlink,
                    lower: 620_000,
                    upper: 653_333
                )
            ],
            plan: ChannelPlan(kind: .nrGlobal)
        )

        let result = try engine.calculateDirection(
            band: band,
            mode: .channel,
            rawInput: "633984",
            direction: .uplinkDownlink
        )

        XCTAssertEqual(result.direction, .uplinkDownlink)
        XCTAssertEqual(result.channel, 633_984)
        XCTAssertEqual(result.frequencyMHz, 3_509.76, accuracy: 0.000_001)
    }

    func testFrequencySliderSelectionStaysInFrequencyMode() {
        let selection = ChannelResultSelection.resolve(
            fraction: 0.5,
            inputMode: .frequency,
            lowerChannel: 100,
            upperChannel: 200,
            lowerFrequencyMHz: 1_000,
            upperFrequencyMHz: 1_100
        )

        XCTAssertEqual(selection, .frequency(1_050))
    }

    func testChannelSliderSelectionStaysInChannelMode() {
        let selection = ChannelResultSelection.resolve(
            fraction: 0.5,
            inputMode: .channel,
            lowerChannel: 100,
            upperChannel: 200,
            lowerFrequencyMHz: 1_000,
            upperFrequencyMHz: 1_100
        )

        XCTAssertEqual(selection, .channel(150))
    }

    func testFrequencyPresetSelectionConvertsPresetToFrequency() {
        let selection = ChannelResultSelection.resolve(
            channel: 180,
            inputMode: .frequency,
            lowerChannel: 100,
            upperChannel: 200,
            lowerFrequencyMHz: 1_000,
            upperFrequencyMHz: 1_100
        )

        XCTAssertEqual(selection, .frequency(1_080))
    }

    private func makeBand(
        id: String,
        rat: RadioAccessTechnology,
        duplex: DuplexMode,
        frequencyRanges: [FrequencyBandRange],
        channelRanges: [ChannelRange],
        plan: ChannelPlan,
        pairingOffsetMHz: Double? = nil
    ) -> Band {
        Band(
            id: id,
            rat: rat,
            displayName: id,
            aliases: [],
            duplexMode: duplex,
            frequencyRanges: frequencyRanges,
            channelRanges: channelRanges,
            channelPlan: plan,
            bandwidthsMHz: [10, 20],
            reviewStatus: .draft,
            notes: nil,
            sources: [makeSource()],
            pairingOffsetMHz: pairingOffsetMHz
        )
    }

    private func makeSource() -> SourceReference {
        SourceReference(
            id: UUID().uuidString,
            specification: "Test spec",
            version: "draft",
            release: nil,
            clause: "test",
            table: nil,
            anchorText: nil,
            pageIndexHint: nil,
            checkedAt: nil
        )
    }
}

