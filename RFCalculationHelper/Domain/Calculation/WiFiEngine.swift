import Foundation

struct WiFiChannelEngine: Sendable {
    private struct WideChannelSpec: Sendable {
        let centerChannelNumber: Int
        let memberChannelNumbers: [Int]
    }

    private let toleranceMHz = 0.000_001

    func availablePrimaryChannels(
        in band: WiFiBand,
        region: WiFiRegulatoryDomain
    ) -> [WiFiChannel] {
        band.primaryChannelNumbers.compactMap { channelNumber in
            guard region.allows(primaryChannel: channelNumber, in: band) else {
                return nil
            }
            return WiFiChannel(band: band, number: channelNumber)
        }
    }

    func standardChannel(
        number: Int,
        in band: WiFiBand
    ) throws -> WiFiChannel {
        guard isStandardCenterChannel(number, in: band),
              let channel = WiFiChannel(band: band, number: number) else {
            throw WiFiChannelError.channelNotStandard(
                channel: number,
                band: band.title
            )
        }
        return channel
    }

    func convert(
        rawInput: String,
        mode: WiFiInputMode,
        band: WiFiBand,
        region: WiFiRegulatoryDomain
    ) throws -> WiFiChannelConversion {
        let normalized = rawInput
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")

        guard normalized.isEmpty == false else {
            throw WiFiChannelError.emptyInput
        }

        switch mode {
        case .channel:
            guard let channelNumber = Int(normalized) else {
                throw WiFiChannelError.invalidChannel
            }
            let channel = try standardChannel(number: channelNumber, in: band)
            guard isAllowed(channel, in: region) else {
                throw WiFiChannelError.channelNotAvailable(
                    channel: channelNumber,
                    region: region.title
                )
            }
            return WiFiChannelConversion(
                inputMode: .channel,
                requestedValue: normalized,
                channel: channel,
                requestedFrequencyMHz: nil,
                snapErrorMHz: 0,
                role: role(of: channel),
                overlappingPrimaryChannels: overlappingChannels(for: channel)
            )

        case .frequency:
            guard let frequency = Double(normalized), frequency.isFinite else {
                throw WiFiChannelError.invalidFrequency
            }
            let channels = availablePrimaryChannels(in: band, region: region)
            guard channels.contains(where: {
                ($0.lowerFrequencyMHz - toleranceMHz)
                    ... ($0.upperFrequencyMHz + toleranceMHz) ~= frequency
            }) else {
                throw WiFiChannelError.frequencyNotCovered(frequencyMHz: frequency)
            }
            guard let nearest = channels.min(by: {
                abs($0.centerFrequencyMHz - frequency)
                    < abs($1.centerFrequencyMHz - frequency)
            }) else {
                throw WiFiChannelError.frequencyNotCovered(frequencyMHz: frequency)
            }
            return WiFiChannelConversion(
                inputMode: .frequency,
                requestedValue: normalized,
                channel: nearest,
                requestedFrequencyMHz: frequency,
                snapErrorMHz: abs(nearest.centerFrequencyMHz - frequency),
                role: role(of: nearest),
                overlappingPrimaryChannels: overlappingChannels(for: nearest)
            )
        }
    }

    func wideChannelPlans(
        for band: WiFiBand,
        width: WiFiChannelWidth,
        region: WiFiRegulatoryDomain
    ) -> [WiFiWideChannelPlan] {
        guard band.supportedWidths.contains(width) else { return [] }

        if width == .mhz20 {
            return availablePrimaryChannels(in: band, region: region).map {
                WiFiWideChannelPlan(
                    band: band,
                    width: .mhz20,
                    centerChannelNumber: $0.number,
                    centerFrequencyMHz: $0.centerFrequencyMHz,
                    memberChannels: [$0]
                )
            }
        }

        if band == .ghz60 {
            return availablePrimaryChannels(in: band, region: region).map {
                WiFiWideChannelPlan(
                    band: band,
                    width: .mhz2160,
                    centerChannelNumber: $0.number,
                    centerFrequencyMHz: $0.centerFrequencyMHz,
                    memberChannels: [$0]
                )
            }
        }

        if band == .ghz2_4 && width == .mhz40 {
            let primaryChannels = availablePrimaryChannels(in: band, region: region)
            var pairs: [(lower: WiFiChannel, upper: WiFiChannel)] = []
            for lower in primaryChannels {
                guard let upper = primaryChannels.first(where: {
                    abs($0.centerFrequencyMHz - lower.centerFrequencyMHz - 20)
                        < toleranceMHz
                }) else {
                    continue
                }
                pairs.append((lower, upper))
            }

            return pairs.map { pair in
                let centerFrequency = (
                    pair.lower.centerFrequencyMHz + pair.upper.centerFrequencyMHz
                ) / 2
                let lower = centerFrequency - Double(width.rawValue) / 2
                let upper = centerFrequency + Double(width.rawValue) / 2
                guard lower >= band.spectrumLowerMHz - toleranceMHz,
                      upper <= band.spectrumUpperMHz + toleranceMHz else {
                    return nil
                }
                return WiFiWideChannelPlan(
                    band: band,
                    width: width,
                    centerChannelNumber: nil,
                    centerFrequencyMHz: centerFrequency,
                    memberChannels: [pair.lower, pair.upper]
                )
            }.compactMap { $0 }
        }

        return wideSpecs(for: band, width: width).compactMap { spec in
            let memberChannels = spec.memberChannelNumbers.compactMap {
                WiFiChannel(band: band, number: $0)
            }
            guard memberChannels.count == spec.memberChannelNumbers.count,
                  memberChannels.allSatisfy({
                      region.allows(primaryChannel: $0.number, in: band)
                  }),
                  let centerFrequency = band.centerFrequencyMHz(
                    forChannel: spec.centerChannelNumber
                  ) else {
                return nil
            }

            let lower = centerFrequency - Double(width.rawValue) / 2
            let upper = centerFrequency + Double(width.rawValue) / 2
            guard lower >= band.spectrumLowerMHz - toleranceMHz,
                  upper <= band.spectrumUpperMHz + toleranceMHz else {
                return nil
            }

            return WiFiWideChannelPlan(
                band: band,
                width: width,
                centerChannelNumber: spec.centerChannelNumber,
                centerFrequencyMHz: centerFrequency,
                memberChannels: memberChannels
            )
        }
    }

    func wideChannelPlans(
        for primaryChannel: WiFiChannel,
        width: WiFiChannelWidth,
        region: WiFiRegulatoryDomain
    ) throws -> [WiFiWideChannelPlan] {
        guard primaryChannel.band.supportedWidths.contains(width) else {
            throw WiFiChannelError.widthNotSupported(
                band: primaryChannel.band.title,
                width: width.title
            )
        }
        guard primaryChannel.isPrimary20 else {
            throw WiFiChannelError.primaryChannelRequired
        }

        let plans = wideChannelPlans(
            for: primaryChannel.band,
            width: width,
            region: region
        ).filter {
            $0.primaryChannelNumbers.contains(primaryChannel.number)
        }
        guard plans.isEmpty == false else {
            throw WiFiChannelError.primaryChannelRequired
        }
        return plans
    }

    func role(of channel: WiFiChannel) -> WiFiChannelRole {
        if channel.band == .ghz60 {
            return .center2160
        }
        if channel.isPrimary20 {
            return .primary20
        }

        for width in WiFiChannelWidth.allCases where channel.band.supportedWidths.contains(width) {
            if wideSpecs(for: channel.band, width: width).contains(where: {
                $0.centerChannelNumber == channel.number
            }) {
                switch width {
                case .mhz40: return .center40
                case .mhz80: return .center80
                case .mhz160: return .center160
                case .mhz320: return .center320
                case .mhz20, .mhz2160: break
                }
            }
        }
        return .primary20
    }

    func isAllowed(
        _ channel: WiFiChannel,
        in region: WiFiRegulatoryDomain
    ) -> Bool {
        if channel.isPrimary20 {
            return region.allows(primaryChannel: channel.number, in: channel.band)
        }

        return WiFiChannelWidth.allCases
            .filter { channel.band.supportedWidths.contains($0) }
            .flatMap {
                wideChannelPlans(
                    for: channel.band,
                    width: $0,
                    region: region
                )
            }
            .contains { $0.centerChannelNumber == channel.number }
    }

    private func isStandardCenterChannel(_ number: Int, in band: WiFiBand) -> Bool {
        if band.primaryChannelNumbers.contains(number) {
            return true
        }
        return WiFiChannelWidth.allCases
            .filter { band.supportedWidths.contains($0) }
            .flatMap { wideSpecs(for: band, width: $0) }
            .contains { $0.centerChannelNumber == number }
    }

    private func overlappingChannels(for channel: WiFiChannel) -> [WiFiChannel] {
        guard channel.band == .ghz2_4, channel.isPrimary20 else { return [] }
        return channel.band.primaryChannelNumbers.compactMap { otherNumber in
            guard otherNumber != channel.number,
                  let other = WiFiChannel(band: .ghz2_4, number: otherNumber),
                  abs(other.centerFrequencyMHz - channel.centerFrequencyMHz) < 20 else {
                return nil
            }
            return other
        }
    }

    private func wideSpecs(
        for band: WiFiBand,
        width: WiFiChannelWidth
    ) -> [WideChannelSpec] {
        switch (band, width) {
        case (.ghz2_4, .mhz20), (.ghz2_4, .mhz40),
             (.ghz60, .mhz2160):
            return []
        case (.ghz5, .mhz40):
            return makeSpecs(
                starts: [36, 44, 52, 60, 100, 108, 116, 124, 132, 140, 149, 157, 165, 173],
                centerOffset: 2,
                memberCount: 2
            )
        case (.ghz5, .mhz80):
            return makeSpecs(
                starts: [36, 52, 100, 116, 132, 149, 165],
                centerOffset: 6,
                memberCount: 4
            )
        case (.ghz5, .mhz160):
            return makeSpecs(
                starts: [36, 100, 149],
                centerOffset: 14,
                memberCount: 8
            )
        case (.ghz6, .mhz40):
            return makeSixGHzSpecs(
                centerNumbers: Array(stride(from: 3, through: 227, by: 8)),
                width: width
            )
        case (.ghz6, .mhz80):
            return makeSixGHzSpecs(
                centerNumbers: Array(stride(from: 7, through: 215, by: 16)),
                width: width
            )
        case (.ghz6, .mhz160):
            return makeSixGHzSpecs(
                centerNumbers: Array(stride(from: 15, through: 207, by: 32)),
                width: width
            )
        case (.ghz6, .mhz320):
            return makeSixGHzSpecs(
                centerNumbers: Array(stride(from: 31, through: 191, by: 32)),
                width: width
            )
        default:
            return []
        }
    }

    private func makeSpecs(
        starts: [Int],
        centerOffset: Int,
        memberCount: Int
    ) -> [WideChannelSpec] {
        starts.map { start in
            WideChannelSpec(
                centerChannelNumber: start + centerOffset,
                memberChannelNumbers: (0..<memberCount).map {
                    start + $0 * 4
                }
            )
        }
    }

    private func makeSixGHzSpecs(
        centerNumbers: [Int],
        width: WiFiChannelWidth
    ) -> [WideChannelSpec] {
        centerNumbers.compactMap { centerChannel in
            guard let centerFrequency = WiFiBand.ghz6.centerFrequencyMHz(
                forChannel: centerChannel
            ) else {
                return nil
            }
            let halfWidth = Double(width.rawValue) / 2
            let memberMinimum = centerFrequency - halfWidth + 10
            let memberMaximum = centerFrequency + halfWidth - 10
            let members = WiFiBand.ghz6.primaryChannelNumbers.filter { channelNumber in
                guard let frequency = WiFiBand.ghz6.centerFrequencyMHz(
                    forChannel: channelNumber
                ) else {
                    return false
                }
                return frequency >= memberMinimum - toleranceMHz
                    && frequency <= memberMaximum + toleranceMHz
            }
            guard members.isEmpty == false else { return nil }
            return WideChannelSpec(
                centerChannelNumber: centerChannel,
                memberChannelNumbers: members
            )
        }
    }
}
