import XCTest
@testable import RFCalculationHelper

final class WiFiEngineTests: XCTestCase {
    private let engine = WiFiChannelEngine()

    func test2_4GHzChannelFormulaAndLegacyChannel14() throws {
        let channel1 = try engine.convert(
            rawInput: "1",
            mode: .channel,
            band: .ghz2_4,
            region: .global
        )
        XCTAssertEqual(channel1.channel.centerFrequencyMHz, 2_412, accuracy: 0.000_001)

        let channel14 = try engine.convert(
            rawInput: "14",
            mode: .channel,
            band: .ghz2_4,
            region: .japan
        )
        XCTAssertEqual(channel14.channel.centerFrequencyMHz, 2_484, accuracy: 0.000_001)
        XCTAssertTrue(channel14.channel.isLegacyOnly)
    }

    func test5GHzPrimaryAndWideCenterChannelsUseSameFormula() throws {
        let primary = try engine.convert(
            rawInput: "36",
            mode: .channel,
            band: .ghz5,
            region: .global
        )
        XCTAssertEqual(primary.channel.centerFrequencyMHz, 5_180, accuracy: 0.000_001)
        XCTAssertEqual(primary.role, .primary20)

        let center80 = try engine.convert(
            rawInput: "42",
            mode: .channel,
            band: .ghz5,
            region: .global
        )
        XCTAssertEqual(center80.channel.centerFrequencyMHz, 5_210, accuracy: 0.000_001)
        XCTAssertEqual(center80.role, .center80)
    }

    func test6GHzChannelsAndPreferredScanningChannel() throws {
        let lower = try engine.standardChannel(number: 1, in: .ghz6)
        let upper = try engine.standardChannel(number: 233, in: .ghz6)
        let psc = try engine.standardChannel(number: 5, in: .ghz6)

        XCTAssertEqual(lower.centerFrequencyMHz, 5_955, accuracy: 0.000_001)
        XCTAssertEqual(upper.centerFrequencyMHz, 7_115, accuracy: 0.000_001)
        XCTAssertEqual(psc.centerFrequencyMHz, 5_975, accuracy: 0.000_001)
        XCTAssertTrue(psc.isPreferredScanningChannel)
    }

    func test60GHzChannelFormula() throws {
        let channel1 = try engine.standardChannel(number: 1, in: .ghz60)
        let channel6 = try engine.standardChannel(number: 6, in: .ghz60)

        XCTAssertEqual(channel1.centerFrequencyMHz, 58_320, accuracy: 0.000_001)
        XCTAssertEqual(channel6.centerFrequencyMHz, 69_120, accuracy: 0.000_001)
    }

    func testFrequencyInputSnapsToNearestAllowedPrimaryChannel() throws {
        let conversion = try engine.convert(
            rawInput: "5181",
            mode: .frequency,
            band: .ghz5,
            region: .global
        )

        XCTAssertEqual(conversion.channel.number, 36)
        XCTAssertEqual(conversion.snapErrorMHz, 1, accuracy: 0.000_001)
    }

    func testFrequencyInUncoveredGapIsRejected() {
        XCTAssertThrowsError(
            try engine.convert(
                rawInput: "5400",
                mode: .frequency,
                band: .ghz5,
                region: .unitedStates
            )
        ) { error in
            XCTAssertEqual(
                error as? WiFiChannelError,
                .frequencyNotCovered(frequencyMHz: 5_400)
            )
        }
    }

    func testChannelInputHonorsSelectedRegulatoryDomain() throws {
        let china149 = try engine.convert(
            rawInput: "149",
            mode: .channel,
            band: .ghz5,
            region: .china
        )
        XCTAssertEqual(china149.channel.number, 149)

        XCTAssertThrowsError(
            try engine.convert(
                rawInput: "100",
                mode: .channel,
                band: .ghz5,
                region: .china
            )
        ) { error in
            XCTAssertEqual(
                error as? WiFiChannelError,
                .channelNotAvailable(channel: 100, region: "中国")
            )
        }
    }

    func testRegionalPrimaryChannelSets() {
        XCTAssertEqual(
            engine.availablePrimaryChannels(in: .ghz2_4, region: .china).map(\.number),
            Array(1...13)
        )
        XCTAssertEqual(
            engine.availablePrimaryChannels(in: .ghz2_4, region: .unitedStates).map(\.number),
            Array(1...11)
        )
        XCTAssertTrue(
            engine.availablePrimaryChannels(in: .ghz6, region: .europe).contains {
                $0.number == 93
            }
        )
        XCTAssertFalse(
            engine.availablePrimaryChannels(in: .ghz6, region: .europe).contains {
                $0.number == 97
            }
        )
    }

    func test5GHz80MHzPlanForChannel36() throws {
        let primary = try XCTUnwrap(WiFiChannel(band: .ghz5, number: 36))
        let plans = try engine.wideChannelPlans(
            for: primary,
            width: .mhz80,
            region: .unitedStates
        )
        let plan = try XCTUnwrap(plans.first)

        XCTAssertEqual(plans.count, 1)
        XCTAssertEqual(plan.centerChannelNumber, 42)
        XCTAssertEqual(plan.centerFrequencyMHz, 5_210, accuracy: 0.000_001)
        XCTAssertEqual(plan.primaryChannelNumbers, [36, 40, 44, 48])
    }

    func test6GHz160MHzPlanContainsExpectedPrimaryChannels() throws {
        let primary = try XCTUnwrap(WiFiChannel(band: .ghz6, number: 5))
        let plan = try XCTUnwrap(
            engine.wideChannelPlans(
                for: primary,
                width: .mhz160,
                region: .unitedStates
            ).first
        )

        XCTAssertEqual(plan.centerChannelNumber, 15)
        XCTAssertEqual(
            plan.primaryChannelNumbers,
            Array(stride(from: 1, through: 29, by: 4))
        )
        XCTAssertTrue(plan.containsPreferredScanningChannel)
    }

    func test6GHz320MHzPlanExposesOverlappingCandidates() throws {
        let primary = try XCTUnwrap(WiFiChannel(band: .ghz6, number: 33))
        let plans = try engine.wideChannelPlans(
            for: primary,
            width: .mhz320,
            region: .unitedStates
        )

        XCTAssertEqual(plans.map(\.centerChannelNumber), [31, 63])
        XCTAssertEqual(plans.first?.memberChannels.count, 16)
    }

    func test24GHz40MHzPlanListsTwoAdjacentMembersAndCandidates() throws {
        let primary = try XCTUnwrap(WiFiChannel(band: .ghz2_4, number: 6))
        let plans = try engine.wideChannelPlans(
            for: primary,
            width: .mhz40,
            region: .global
        )

        XCTAssertEqual(plans.count, 2)
        XCTAssertEqual(plans.map(\.centerFrequencyMHz), [2_427, 2_447])
        XCTAssertEqual(plans[0].primaryChannelNumbers, [2, 6])
        XCTAssertEqual(plans[1].primaryChannelNumbers, [6, 10])
    }

    func test24GHzOverlapUsesLessThan20MHzCenterSpacing() throws {
        let conversion = try engine.convert(
            rawInput: "6",
            mode: .channel,
            band: .ghz2_4,
            region: .global
        )

        XCTAssertEqual(
            conversion.overlappingPrimaryChannels.map(\.number),
            [3, 4, 5, 7, 8, 9]
        )
    }

    func testUnsupportedWidthAndInvalidChannelReturnSpecificErrors() throws {
        let primary = try XCTUnwrap(WiFiChannel(band: .ghz5, number: 36))
        XCTAssertThrowsError(
            try engine.wideChannelPlans(
                for: primary,
                width: .mhz320,
                region: .global
            )
        ) { error in
            XCTAssertEqual(
                error as? WiFiChannelError,
                .widthNotSupported(band: "5 GHz", width: "320 MHz")
            )
        }

        XCTAssertThrowsError(
            try engine.standardChannel(number: 35, in: .ghz5)
        ) { error in
            XCTAssertEqual(
                error as? WiFiChannelError,
                .channelNotStandard(channel: 35, band: "5 GHz")
            )
        }
    }
}
