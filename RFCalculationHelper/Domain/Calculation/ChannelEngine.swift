import Foundation

enum ChannelInputMode: String, CaseIterable, Identifiable, Sendable {
    case channel
    case frequency

    var id: String { rawValue }

    var title: String {
        switch self {
        case .channel: "信道"
        case .frequency: "频率"
        }
    }
}

struct DirectionalChannelResult: Identifiable, Hashable, Sendable {
    let direction: LinkDirection
    let channel: Int64?
    let frequencyMHz: Double
    let frequencyLowerMHz: Double
    let frequencyUpperMHz: Double
    let lowerChannel: Int64?
    let middleChannel: Int64?
    let upperChannel: Int64?
    let rangeFraction: Double
    let frequencyDifferenceMHz: Double

    var id: LinkDirection { direction }
}

struct ChannelQueryResult: Hashable, Sendable {
    let bandID: String
    let inputMode: ChannelInputMode
    let rows: [DirectionalChannelResult]
    let note: String
}

struct ChannelEngine: Sendable {
    private let toleranceMHz = 0.000_001

    func calculateDirection(
        band: Band,
        mode: ChannelInputMode,
        rawInput: String,
        direction: LinkDirection
    ) throws -> DirectionalChannelResult {
        let normalized = rawInput
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")

        guard normalized.isEmpty == false else {
            throw ChannelQueryError.emptyInput
        }

        let effectiveDirection: LinkDirection = band.duplexMode == .tdd
            ? .uplinkDownlink
            : direction

        switch mode {
        case .channel:
            guard band.channelPlan.kind != .frequencyOnly else {
                throw ChannelQueryError.channelNotDefined
            }
            guard let channel = Int64(normalized) else {
                throw ChannelQueryError.invalidChannel
            }
            guard let range = band.channelRange(for: effectiveDirection) else {
                throw ChannelQueryError.unsupportedBand
            }
            guard range.lower...range.upper ~= channel else {
                throw ChannelQueryError.channelOutOfRange(
                    channel: channel,
                    lower: range.lower,
                    upper: range.upper
                )
            }
            let frequency = try frequencyMHz(
                for: channel,
                in: band,
                direction: effectiveDirection
            )
            return try makeRow(
                band: band,
                direction: effectiveDirection,
                channel: channel,
                frequencyMHz: frequency,
                comparedTo: frequency
            )

        case .frequency:
            guard let frequency = Double(normalized), frequency.isFinite else {
                throw ChannelQueryError.invalidFrequency
            }
            guard frequency > 0 else {
                throw ChannelQueryError.invalidFrequency
            }
            guard let range = band.frequencyRange(for: effectiveDirection) else {
                throw ChannelQueryError.unsupportedBand
            }
            guard (range.lowerMHz - toleranceMHz)...(range.upperMHz + toleranceMHz) ~= frequency else {
                throw ChannelQueryError.frequencyOutOfRange(
                    frequency: frequency,
                    lower: range.lowerMHz,
                    upper: range.upperMHz
                )
            }

            if band.channelPlan.kind == .frequencyOnly {
                return try makeRow(
                    band: band,
                    direction: effectiveDirection,
                    channel: nil,
                    frequencyMHz: frequency,
                    comparedTo: frequency
                )
            }

            let channel = try nearestChannel(
                for: frequency,
                in: band,
                direction: effectiveDirection
            )
            let resolvedFrequency = try frequencyMHz(
                for: channel,
                in: band,
                direction: effectiveDirection
            )
            return try makeRow(
                band: band,
                direction: effectiveDirection,
                channel: channel,
                frequencyMHz: resolvedFrequency,
                comparedTo: frequency
            )
        }
    }

    func calculate(
        band: Band,
        mode: ChannelInputMode,
        rawInput: String,
        inputDirection: LinkDirection
    ) throws -> ChannelQueryResult {
        guard band.frequencyRanges.isEmpty == false else {
            throw ChannelQueryError.unsupportedBand
        }

        let normalized = rawInput
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")

        guard normalized.isEmpty == false else {
            throw ChannelQueryError.emptyInput
        }

        switch mode {
        case .channel:
            guard band.channelRanges.isEmpty == false else {
                throw ChannelQueryError.channelNotDefined
            }
            guard let channel = Int64(normalized) else {
                throw ChannelQueryError.invalidChannel
            }
            return try calculateFromChannel(
                band: band,
                channel: channel,
                inputDirection: inputDirection
            )
        case .frequency:
            guard let frequencyMHz = Double(normalized), frequencyMHz.isFinite else {
                throw ChannelQueryError.invalidFrequency
            }
            return try calculateFromFrequency(
                band: band,
                frequencyMHz: frequencyMHz,
                inputDirection: inputDirection
            )
        }
    }

    func frequencyMHz(for channel: Int64, in band: Band, direction: LinkDirection) throws -> Double {
        guard let frequencyRange = band.frequencyRange(for: direction) else {
            throw ChannelQueryError.unsupportedBand
        }

        switch band.channelPlan.kind {
        case .nrGlobal:
            return nrFrequencyMHz(channel: channel)
        case .lteFormula:
            guard let offset = band.channelPlan.offset(for: direction) else {
                throw ChannelQueryError.missingChannelPlan
            }
            return frequencyRange.lowerMHz + 0.1 * Double(channel - offset)
        case .linear:
            guard let referenceChannel = band.channelPlan.referenceChannel,
                  let rasterMHz = band.channelPlan.rasterMHz,
                  let referenceFrequency = band.channelPlan.referenceFrequencyMHz(for: direction)
            else {
                throw ChannelQueryError.missingChannelPlan
            }
            return referenceFrequency + rasterMHz * Double(channel - referenceChannel)
        case .frequencyOnly:
            throw ChannelQueryError.channelNotDefined
        }
    }

    func nearestChannel(for frequencyMHz: Double, in band: Band, direction: LinkDirection) throws -> Int64 {
        guard let frequencyRange = band.frequencyRange(for: direction),
              let channelRange = band.channelRange(for: direction)
        else {
            throw ChannelQueryError.unsupportedBand
        }

        let channel: Int64
        switch band.channelPlan.kind {
        case .nrGlobal:
            channel = nearestNRChannel(for: frequencyMHz)
        case .lteFormula:
            guard let offset = band.channelPlan.offset(for: direction) else {
                throw ChannelQueryError.missingChannelPlan
            }
            channel = Int64(
                (Double(offset) + (frequencyMHz - frequencyRange.lowerMHz) * 10).rounded()
            )
        case .linear:
            guard let referenceChannel = band.channelPlan.referenceChannel,
                  let rasterMHz = band.channelPlan.rasterMHz,
                  rasterMHz > 0,
                  let referenceFrequency = band.channelPlan.referenceFrequencyMHz(for: direction)
            else {
                throw ChannelQueryError.missingChannelPlan
            }
            channel = referenceChannel + Int64(
                ((frequencyMHz - referenceFrequency) / rasterMHz).rounded()
            )
        case .frequencyOnly:
            throw ChannelQueryError.channelNotDefined
        }

        return min(max(channel, channelRange.lower), channelRange.upper)
    }

    private func calculateFromChannel(
        band: Band,
        channel: Int64,
        inputDirection: LinkDirection
    ) throws -> ChannelQueryResult {
        guard band.channelPlan.kind != .frequencyOnly else {
            throw ChannelQueryError.channelNotDefined
        }
        guard let anchorRange = band.channelRange(for: inputDirection) else {
            throw ChannelQueryError.unsupportedBand
        }

        guard anchorRange.lower...anchorRange.upper ~= channel else {
            throw ChannelQueryError.channelOutOfRange(
                channel: channel,
                lower: anchorRange.lower,
                upper: anchorRange.upper
            )
        }

        let anchorFrequency = try frequencyMHz(
            for: channel,
            in: band,
            direction: inputDirection
        )

        let rows = try band.directions.compactMap { direction -> DirectionalChannelResult? in
            guard band.frequencyRange(for: direction) != nil else {
                return nil
            }

            let resolvedChannel: Int64
            let resolvedFrequency: Double

            if direction == inputDirection || band.duplexMode == .tdd {
                resolvedChannel = channel
                resolvedFrequency = anchorFrequency
            } else if band.duplexMode == .variable {
                return nil
            } else {
                let pairedFrequency = try pairedFrequencyMHz(
                    anchorFrequencyMHz: anchorFrequency,
                    band: band,
                    from: inputDirection,
                    to: direction
                )
                resolvedChannel = try nearestChannel(
                    for: pairedFrequency,
                    in: band,
                    direction: direction
                )
                resolvedFrequency = try frequencyMHz(
                    for: resolvedChannel,
                    in: band,
                    direction: direction
                )
            }

            return try makeRow(
                band: band,
                direction: direction,
                channel: resolvedChannel,
                frequencyMHz: resolvedFrequency,
                comparedTo: anchorFrequency
            )
        }

        return ChannelQueryResult(
            bandID: band.id,
            inputMode: .channel,
            rows: rows,
            note: "由\(inputDirection.title)信道 \(channel) 解析；另一方向按频段边缘同一偏移配对。"
        )
    }

    private func calculateFromFrequency(
        band: Band,
        frequencyMHz: Double,
        inputDirection: LinkDirection
    ) throws -> ChannelQueryResult {
        guard frequencyMHz > 0 else {
            throw ChannelQueryError.invalidFrequency
        }
        guard let selectedRange = band.frequencyRange(for: inputDirection) else {
            throw ChannelQueryError.unsupportedBand
        }
        guard (selectedRange.lowerMHz - toleranceMHz)...(selectedRange.upperMHz + toleranceMHz) ~= frequencyMHz else {
            throw ChannelQueryError.frequencyOutOfRange(
                frequency: frequencyMHz,
                lower: selectedRange.lowerMHz,
                upper: selectedRange.upperMHz
            )
        }

        let rows = try band.directions.compactMap { direction -> DirectionalChannelResult? in
            guard band.frequencyRange(for: direction) != nil else {
                return nil
            }

            let targetFrequency: Double
            if direction == inputDirection || band.duplexMode == .tdd {
                targetFrequency = frequencyMHz
            } else if band.duplexMode == .variable {
                return nil
            } else {
                targetFrequency = try pairedFrequencyMHz(
                    anchorFrequencyMHz: frequencyMHz,
                    band: band,
                    from: inputDirection,
                    to: direction
                )
            }

            let channel: Int64?
            let resolvedFrequency: Double
            if band.channelPlan.kind == .frequencyOnly {
                channel = nil
                resolvedFrequency = targetFrequency
            } else {
                let resolvedChannel = try nearestChannel(
                    for: targetFrequency,
                    in: band,
                    direction: direction
                )
                channel = resolvedChannel
                resolvedFrequency = try self.frequencyMHz(
                    for: resolvedChannel,
                    in: band,
                    direction: direction
                )
            }
            return try makeRow(
                band: band,
                direction: direction,
                channel: channel,
                frequencyMHz: resolvedFrequency,
                comparedTo: targetFrequency
            )
        }

        return ChannelQueryResult(
            bandID: band.id,
            inputMode: .frequency,
            rows: rows,
            note: "输入频率会吸附到最近合法信道；卡片同时显示实际名义频率与误差。"
        )
    }

    private func pairedFrequencyMHz(
        anchorFrequencyMHz: Double,
        band: Band,
        from source: LinkDirection,
        to destination: LinkDirection
    ) throws -> Double {
        guard let sourceRange = band.frequencyRange(for: source),
              let destinationRange = band.frequencyRange(for: destination),
              band.duplexMode != .variable
        else {
            throw ChannelQueryError.unsupportedBand
        }

        let derivedPairingOffset: Double
        if source == .uplink, destination == .downlink {
            derivedPairingOffset = destinationRange.lowerMHz - sourceRange.lowerMHz
        } else if source == .downlink, destination == .uplink {
            derivedPairingOffset = sourceRange.lowerMHz - destinationRange.lowerMHz
        } else {
            derivedPairingOffset = 0
        }
        let pairingOffset = band.pairingOffsetMHz ?? derivedPairingOffset
        let paired: Double
        if source == .uplink, destination == .downlink {
            paired = anchorFrequencyMHz + pairingOffset
        } else if source == .downlink, destination == .uplink {
            paired = anchorFrequencyMHz - pairingOffset
        } else {
            paired = anchorFrequencyMHz
        }
        guard (destinationRange.lowerMHz - toleranceMHz)...(destinationRange.upperMHz + toleranceMHz) ~= paired else {
            throw ChannelQueryError.frequencyOutOfRange(
                frequency: paired,
                lower: destinationRange.lowerMHz,
                upper: destinationRange.upperMHz
            )
        }
        return paired
    }

    private func makeRow(
        band: Band,
        direction: LinkDirection,
        channel: Int64?,
        frequencyMHz: Double,
        comparedTo targetFrequency: Double
    ) throws -> DirectionalChannelResult {
        guard let frequencyRange = band.frequencyRange(for: direction),
              frequencyRange.upperMHz > frequencyRange.lowerMHz
        else {
            throw ChannelQueryError.unsupportedBand
        }

        let channelRange = band.channelRange(for: direction)
        let middle = channelRange.map { $0.lower + ($0.upper - $0.lower) / 2 }
        let fraction = (frequencyMHz - frequencyRange.lowerMHz)
            / (frequencyRange.upperMHz - frequencyRange.lowerMHz)

        return DirectionalChannelResult(
            direction: direction,
            channel: channel,
            frequencyMHz: frequencyMHz,
            frequencyLowerMHz: frequencyRange.lowerMHz,
            frequencyUpperMHz: frequencyRange.upperMHz,
            lowerChannel: channelRange?.lower,
            middleChannel: middle,
            upperChannel: channelRange?.upper,
            rangeFraction: min(max(fraction, 0), 1),
            frequencyDifferenceMHz: abs(frequencyMHz - targetFrequency)
        )
    }

    private func nrFrequencyMHz(channel: Int64) -> Double {
        if channel < 600_000 {
            return Double(channel) * 0.005
        } else if channel < 2_016_667 {
            return 3_000 + Double(channel - 600_000) * 0.015
        } else {
            return 24_250 + Double(channel - 2_016_667) * 0.060
        }
    }

    private func nearestNRChannel(for frequencyMHz: Double) -> Int64 {
        if frequencyMHz < 3_000 {
            return Int64((frequencyMHz / 0.005).rounded())
        } else if frequencyMHz < 24_250 {
            return 600_000 + Int64(((frequencyMHz - 3_000) / 0.015).rounded())
        } else {
            return 2_016_667 + Int64(((frequencyMHz - 24_250) / 0.060).rounded())
        }
    }
}

enum ChannelFormatting {
    static func frequency(_ frequencyMHz: Double) -> String {
        if frequencyMHz >= 1_000 {
            return "\(trimDecimal(frequencyMHz / 1_000, digits: 6)) GHz"
        }
        return "\(trimDecimal(frequencyMHz, digits: 3)) MHz"
    }

    static func compactRange(_ band: Band) -> String {
        guard let range = band.combinedFrequencyRange else { return "范围待录入" }
        if range.lowerBound >= 1_000 {
            return "\(trimDecimal(range.lowerBound / 1_000, digits: 3))–\(trimDecimal(range.upperBound / 1_000, digits: 3)) GHz"
        }
        return "\(trimDecimal(range.lowerBound, digits: 1))–\(trimDecimal(range.upperBound, digits: 1)) MHz"
    }

    private static func trimDecimal(_ value: Double, digits: Int) -> String {
        var text = String(format: "%.\(digits)f", value)
        while text.last == "0" { text.removeLast() }
        if text.last == "." { text.removeLast() }
        return text
    }
}
