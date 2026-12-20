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

    func testNRNTNChannelConversionPairsSatelliteCarriers() throws {
        let band = makeBand(
            id: "NR.NTN.n256",
            rat: .nrNTN,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_980, upperMHz: 2_010),
                FrequencyBandRange(direction: .downlink, lowerMHz: 2_170, upperMHz: 2_200),
            ],
            channelRanges: [
                ChannelRange(direction: .uplink, lower: 396_000, upper: 402_000),
                ChannelRange(direction: .downlink, lower: 434_000, upper: 440_000),
            ],
            plan: ChannelPlan(kind: .nrGlobal),
            pairingOffsetMHz: 190
        )

        let result = try engine.calculate(
            band: band,
            mode: .channel,
            rawInput: "396000",
            inputDirection: .uplink
        )

        XCTAssertEqual(result.rows[0].frequencyMHz, 1_980, accuracy: 0.000_001)
        XCTAssertEqual(result.rows[1].channel, 434_000)
        XCTAssertEqual(result.rows[1].frequencyMHz, 2_170, accuracy: 0.000_001)
    }

    func testNBIoTNTNUsesFrequencyOnlyToAvoidUnspecifiedOffset() throws {
        let band = makeBand(
            id: "NB-IoT.NTN.B256",
            rat: .nbIoTNTN,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_980, upperMHz: 2_010),
                FrequencyBandRange(direction: .downlink, lowerMHz: 2_170, upperMHz: 2_200),
            ],
            channelRanges: [
                ChannelRange(direction: .uplink, lower: 261_844, upper: 262_143),
                ChannelRange(direction: .downlink, lower: 229_076, upper: 229_375),
            ],
            plan: ChannelPlan(kind: .frequencyOnly),
            pairingOffsetMHz: 190,
            bandwidthsMHz: [0.2]
        )

        let result = try engine.calculate(
            band: band,
            mode: .frequency,
            rawInput: "1980.025",
            inputDirection: .uplink
        )

        XCTAssertNil(result.rows[0].channel)
        XCTAssertNil(result.rows[0].lowerChannel)
        XCTAssertNil(result.rows[1].lowerChannel)
        XCTAssertEqual(result.rows[0].frequencyMHz, 1_980.025, accuracy: 0.000_001)
        XCTAssertNil(result.rows[1].channel)
        XCTAssertEqual(result.rows[1].frequencyMHz, 2_170.025, accuracy: 0.000_001)
        XCTAssertThrowsError(
            try engine.calculate(
                band: band,
                mode: .channel,
                rawInput: "261844",
                inputDirection: .uplink
            )
        )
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

    func testNRCarrierWindowShrinksWithBandwidth() throws {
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
            plan: ChannelPlan(kind: .nrGlobal),
            bandwidthsMHz: [10, 100]
        )

        let narrow = try engine.carrierWindow(
            for: 10,
            in: band,
            direction: .uplinkDownlink
        )
        let wide = try engine.carrierWindow(
            for: 100,
            in: band,
            direction: .uplinkDownlink
        )
        let fullChannelRange = try XCTUnwrap(
            band.channelRange(for: .uplinkDownlink)
        )
        let fullFrequencyRange = try XCTUnwrap(
            band.frequencyRange(for: .uplinkDownlink)
        )

        XCTAssertEqual(narrow.frequencyLowerMHz, 3_305.01, accuracy: 0.000_001)
        XCTAssertEqual(narrow.frequencyUpperMHz, 3_795, accuracy: 0.000_001)
        XCTAssertEqual(narrow.lowerChannel, 620_334)
        XCTAssertEqual(narrow.upperChannel, 653_000)
        XCTAssertEqual(wide.frequencyLowerMHz, 3_350.01, accuracy: 0.000_001)
        XCTAssertEqual(wide.frequencyUpperMHz, 3_750, accuracy: 0.000_001)
        XCTAssertEqual(wide.lowerChannel, 623_334)
        XCTAssertEqual(wide.upperChannel, 650_000)
        XCTAssertGreaterThan(wide.lowerChannel ?? 0, narrow.lowerChannel ?? 0)
        XCTAssertLessThan(wide.upperChannel ?? 0, narrow.upperChannel ?? 0)
        XCTAssertEqual(ChannelFormatting.channelRange(fullChannelRange), "620000–653333")
        XCTAssertEqual(narrow.channelRangeText, "620334–653000")
        XCTAssertNotEqual(narrow.upperChannel, fullChannelRange.upper)
        XCTAssertEqual(ChannelFormatting.frequencyRange(fullFrequencyRange), "3.3–3.8 GHz")
    }

    func testNR100MHzQueryRejectsChannelOutsideFullCarrierWindow() {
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
            plan: ChannelPlan(kind: .nrGlobal),
            bandwidthsMHz: [10, 100]
        )

        XCTAssertThrowsError(
            try engine.calculateDirection(
                band: band,
                mode: .channel,
                rawInput: "621000",
                direction: .uplinkDownlink,
                bandwidthMHz: 100
            )
        ) { error in
            guard case let ChannelQueryError.channelOutOfRange(_, lower, upper) = error else {
                return XCTFail("Expected channelOutOfRange, got \(error)")
            }
            XCTAssertEqual(lower, 623_334)
            XCTAssertEqual(upper, 650_000)
        }
    }

    func testNRBandwidthSCSAndRBConfigurations() {
        let engine = TransmissionConfigurationEngine()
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
            plan: ChannelPlan(kind: .nrGlobal),
            bandwidthsMHz: [10, 100]
        )

        XCTAssertEqual(
            engine.subcarrierSpacings(for: band, bandwidthMHz: 100),
            [30, 60]
        )
        XCTAssertEqual(
            engine.maxResourceBlocks(
                for: band,
                bandwidthMHz: 100,
                subcarrierSpacingKHz: 30
            ),
            273
        )
        XCTAssertEqual(
            engine.maxResourceBlocks(
                for: band,
                bandwidthMHz: 100,
                subcarrierSpacingKHz: 60
            ),
            135
        )

        let bandWithout60KHz = makeBand(
            id: "NR.n5",
            rat: .nr,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 824, upperMHz: 849),
                FrequencyBandRange(direction: .downlink, lowerMHz: 869, upperMHz: 894)
            ],
            channelRanges: [
                ChannelRange(direction: .uplink, lower: 164_800, upper: 169_800),
                ChannelRange(direction: .downlink, lower: 173_800, upper: 178_800)
            ],
            plan: ChannelPlan(kind: .nrGlobal),
            bandwidthsMHz: [5, 10]
        )
        XCTAssertEqual(
            engine.subcarrierSpacings(
                for: bandWithout60KHz,
                bandwidthMHz: 5
            ),
            [15]
        )
        XCTAssertEqual(
            engine.subcarrierSpacings(
                for: bandWithout60KHz,
                bandwidthMHz: 10
            ),
            [15, 30]
        )
    }

    func testLTE20MHzUses100ResourceBlocks() {
        let engine = TransmissionConfigurationEngine()
        let band = makeBand(
            id: "LTE.B3",
            rat: .lte,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_710, upperMHz: 1_785),
                FrequencyBandRange(direction: .downlink, lowerMHz: 1_805, upperMHz: 1_880)
            ],
            channelRanges: [
                ChannelRange(direction: .uplink, lower: 19_200, upper: 19_949),
                ChannelRange(direction: .downlink, lower: 1_200, upper: 1_949)
            ],
            plan: ChannelPlan(kind: .lteFormula, uplinkOffset: 19_200, downlinkOffset: 1_200),
            bandwidthsMHz: [1.4, 3, 5, 10, 15, 20]
        )

        XCTAssertEqual(
            engine.maxResourceBlocks(
                for: band,
                bandwidthMHz: 20,
                subcarrierSpacingKHz: nil
            ),
            100
        )
    }

    func testMCSTablesMapToExpectedModulation() {
        XCTAssertEqual(MCSTableKind.nr64.modulation(for: 0), .qpsk)
        XCTAssertEqual(MCSTableKind.nr64.modulation(for: 10), .qam16)
        XCTAssertEqual(MCSTableKind.nr64.modulation(for: 28), .qam64)
        XCTAssertEqual(MCSTableKind.nr256.modulation(for: 5), .qam16)
        XCTAssertEqual(MCSTableKind.nr256.modulation(for: 27), .qam256)
        XCTAssertEqual(MCSTableKind.lte64.modulation(for: 9), .qpsk)
        XCTAssertEqual(MCSTableKind.lte256.modulation(for: 20), .qam256)
        XCTAssertEqual(MCSTableKind.nr64.firstIndex(for: .qam16), 10)
        XCTAssertEqual(MCSTableKind.nr256.firstIndex(for: .qam256), 20)
        XCTAssertNil(MCSTableKind.nr64.firstIndex(for: .qam256))
    }

    func testBand41SpectrumModesIncludeSingleAndContiguousCA() {
        let engine = TransmissionConfigurationEngine()
        let band = makeBand(
            id: "LTE.B41",
            rat: .lte,
            duplex: .tdd,
            frequencyRanges: [
                FrequencyBandRange(
                    direction: .uplinkDownlink,
                    lowerMHz: 2_496,
                    upperMHz: 2_690
                )
            ],
            channelRanges: [
                ChannelRange(
                    direction: .uplinkDownlink,
                    lower: 39_650,
                    upper: 41_589
                )
            ],
            plan: ChannelPlan(
                kind: .lteFormula,
                uplinkOffset: 39_650,
                downlinkOffset: 39_650
            ),
            bandwidthsMHz: [5, 10, 15, 20]
        )

        let modes = engine.spectrumModes(for: band)

        XCTAssertEqual(modes.map(\.classLetter), ["A", "C", "D", "E", "F"])
        XCTAssertEqual(modes.map(\.componentCarrierCount), [1, 2, 3, 4, 5])
        XCTAssertEqual(modes.last?.configurationName, "CA_41F")
        XCTAssertEqual(modes.last?.aggregatedBandwidthMHz, 100)
        XCTAssertFalse(modes[0].isSegmented)
        XCTAssertTrue(modes[1].isSegmented)
    }

    func testBand41AggregatedCarrierWindowDiffersFromSingleCarrier() throws {
        let band = makeBand(
            id: "LTE.B41",
            rat: .lte,
            duplex: .tdd,
            frequencyRanges: [
                FrequencyBandRange(
                    direction: .uplinkDownlink,
                    lowerMHz: 2_496,
                    upperMHz: 2_690
                )
            ],
            channelRanges: [
                ChannelRange(
                    direction: .uplinkDownlink,
                    lower: 39_650,
                    upper: 41_589
                )
            ],
            plan: ChannelPlan(
                kind: .lteFormula,
                uplinkOffset: 39_650,
                downlinkOffset: 39_650
            ),
            bandwidthsMHz: [20]
        )

        let single = try engine.carrierWindow(
            for: 20,
            in: band,
            direction: .uplinkDownlink
        )
        let aggregated = try engine.carrierWindow(
            for: 100,
            in: band,
            direction: .uplinkDownlink,
            allowsAggregatedBandwidth: true
        )

        XCTAssertEqual(single.lowerChannel, 39_750)
        XCTAssertEqual(single.upperChannel, 41_490)
        XCTAssertEqual(aggregated.lowerChannel, 40_150)
        XCTAssertEqual(aggregated.upperChannel, 41_090)
        XCTAssertEqual(aggregated.frequencyLowerMHz, 2_546, accuracy: 0.000_001)
        XCTAssertEqual(aggregated.frequencyUpperMHz, 2_640, accuracy: 0.000_001)
    }

    func testNRn78SpectrumModesInclude200And300MHzCA() {
        let engine = TransmissionConfigurationEngine()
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
            plan: ChannelPlan(kind: .nrGlobal),
            bandwidthsMHz: [100]
        )

        let modes = engine.spectrumModes(for: band)

        XCTAssertEqual(modes.map(\.classLetter), ["A", "B", "C", "D"])
        XCTAssertEqual(modes.map(\.configurationName), [
            "n78A", "CA_n78B", "CA_n78C", "CA_n78D"
        ])
        XCTAssertEqual(modes.last?.aggregatedBandwidthMHz, 300)
        XCTAssertEqual(modes.last?.componentCarrierCount, 3)
    }

    func testNTNTransmissionRulesUsePerBandSCSAndBandwidthTables() {
        let engine = TransmissionConfigurationEngine()
        let nrNTN = makeBand(
            id: "NR.NTN.n256",
            rat: .nrNTN,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_980, upperMHz: 2_010),
                FrequencyBandRange(direction: .downlink, lowerMHz: 2_170, upperMHz: 2_200),
            ],
            channelRanges: [],
            plan: ChannelPlan(kind: .nrGlobal),
            bandwidthsMHz: [3, 5, 10, 15, 20]
        )
        let n247 = makeBand(
            id: "NR.NTN.n247",
            rat: .nrNTN,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 13_750, upperMHz: 14_000),
                FrequencyBandRange(direction: .downlink, lowerMHz: 10_700, upperMHz: 12_750),
            ],
            channelRanges: [],
            plan: ChannelPlan(kind: .nrGlobal),
            bandwidthsMHz: [10, 15, 20, 25, 35, 50, 70, 100]
        )
        let n508 = makeBand(
            id: "NR.NTN.n508",
            rat: .nrNTN,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 13_750, upperMHz: 14_000),
                FrequencyBandRange(direction: .downlink, lowerMHz: 10_700, upperMHz: 12_750),
            ],
            channelRanges: [],
            plan: ChannelPlan(kind: .nrGlobal),
            bandwidthsMHz: [50, 100, 200, 400]
        )

        XCTAssertEqual(engine.subcarrierSpacings(for: nrNTN, bandwidthMHz: 5), [15])
        XCTAssertEqual(engine.subcarrierSpacings(for: nrNTN, bandwidthMHz: 20), [15, 30, 60])
        XCTAssertEqual(engine.subcarrierSpacings(for: n247, bandwidthMHz: 15), [15])
        XCTAssertEqual(engine.subcarrierSpacings(for: n247, bandwidthMHz: 20), [30])
        XCTAssertEqual(engine.subcarrierSpacings(for: n508, bandwidthMHz: 100), [120])
        XCTAssertEqual(engine.spectrumModes(for: nrNTN).map(\.id), ["NR.NTN.n256.single"])
        XCTAssertEqual(
            engine.maxResourceBlocks(
                for: nrNTN,
                bandwidthMHz: 20,
                subcarrierSpacingKHz: 30
            ),
            51
        )
    }

    func testNBIoTNTNTransmissionRulesDoNotBorrowLTETables() {
        let engine = TransmissionConfigurationEngine()
        let band = makeBand(
            id: "NB-IoT.NTN.B256",
            rat: .nbIoTNTN,
            duplex: .fdd,
            frequencyRanges: [
                FrequencyBandRange(direction: .uplink, lowerMHz: 1_980, upperMHz: 2_010),
                FrequencyBandRange(direction: .downlink, lowerMHz: 2_170, upperMHz: 2_200),
            ],
            channelRanges: [],
            plan: ChannelPlan(kind: .frequencyOnly),
            bandwidthsMHz: [0.2]
        )

        XCTAssertEqual(engine.subcarrierSpacings(for: band, bandwidthMHz: 0.2), [])
        XCTAssertEqual(
            engine.maxResourceBlocks(
                for: band,
                bandwidthMHz: 0.2,
                subcarrierSpacingKHz: nil
            ),
            1
        )
        XCTAssertEqual(engine.spectrumModes(for: band).count, 1)
        XCTAssertEqual(engine.spectrumModes(for: band).first?.configurationName, "NB-IoT 200 kHz")
        XCTAssertTrue(MCSTableKind.tables(for: .nbIoTNTN).isEmpty)
    }

    @MainActor
    func testAppModelExposesNRTNNAndNBIoTNTNBandGroups() {
        let suiteName = "ChannelEngineTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer {
            defaults.removePersistentDomain(forName: suiteName)
        }

        let model = AppModel(defaults: defaults)
        model.selectRAT(.nrNTN)
        XCTAssertEqual(model.bandsForSelectedRAT.count, 14)
        XCTAssertEqual(model.testsForSelectedRAT.count, 8)
        model.selectNRBandGroup(.sub6)
        XCTAssertEqual(model.bandsForSelectedRAT.count, 9)
        model.selectNRBandGroup(.mmWave)
        XCTAssertEqual(
            Set(model.bandsForSelectedRAT.map(\.displayName)),
            Set(["n508", "n509", "n510", "n511", "n512"])
        )

        model.selectRAT(.nbIoTNTN)
        XCTAssertEqual(model.bandsForSelectedRAT.count, 6)
        XCTAssertEqual(model.testsForSelectedRAT.count, 9)
        model.selectBand("NB-IoT.NTN.B249")
        XCTAssertEqual(model.queryState(for: .uplinkDownlink).mode, .frequency)
        XCTAssertEqual(model.selectedBand?.duplexMode, .tdd)
        XCTAssertFalse(model.transmissionSummary.contains("MCS"))
    }

    @MainActor
    func testAppModelKeepsTXAndRXResourceBlocksIndependent() {
        let suiteName = "ChannelEngineTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer {
            defaults.removePersistentDomain(forName: suiteName)
        }

        let model = AppModel(defaults: defaults)
        model.selectBand("LTE.B41")
        model.selectBandwidth(20)
        model.setResourceBlocks(37, for: .uplink)
        model.setResourceBlocks(83, for: .downlink)

        XCTAssertEqual(model.resourceBlocks(for: .uplink), 37)
        XCTAssertEqual(model.resourceBlocks(for: .downlink), 83)

        guard let ca41F = model.availableSpectrumModes.last else {
            return XCTFail("Expected CA_41F mode")
        }
        model.selectSpectrumMode(ca41F.id)

        XCTAssertEqual(model.selectedBandwidthMHz, 20)
        XCTAssertEqual(model.activeChannelBandwidthMHz, 100)
        XCTAssertEqual(model.txResourceBlocks, 100)
        XCTAssertEqual(model.rxResourceBlocks, 100)
    }

    private func makeBand(
        id: String,
        rat: RadioAccessTechnology,
        duplex: DuplexMode,
        frequencyRanges: [FrequencyBandRange],
        channelRanges: [ChannelRange],
        plan: ChannelPlan,
        pairingOffsetMHz: Double? = nil,
        bandwidthsMHz: [Double] = [10, 20]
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
            bandwidthsMHz: bandwidthsMHz,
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

