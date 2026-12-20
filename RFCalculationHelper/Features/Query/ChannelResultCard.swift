import SwiftUI

enum ChannelResultSelection: Equatable {
    case channel(Int64)
    case frequency(Double)

    static func resolve(
        fraction: Double,
        inputMode: ChannelInputMode,
        lowerChannel: Int64?,
        upperChannel: Int64?,
        lowerFrequencyMHz: Double,
        upperFrequencyMHz: Double
    ) -> ChannelResultSelection {
        let fraction = min(max(fraction, 0), 1)

        if inputMode == .channel,
           let lowerChannel,
           let upperChannel {
            let channel = lowerChannel
                + Int64((Double(upperChannel - lowerChannel) * fraction).rounded())
            return .channel(min(max(channel, lowerChannel), upperChannel))
        }

        return .frequency(
            lowerFrequencyMHz
                + (upperFrequencyMHz - lowerFrequencyMHz) * fraction
        )
    }

    static func resolve(
        channel: Int64,
        inputMode: ChannelInputMode,
        lowerChannel: Int64,
        upperChannel: Int64,
        lowerFrequencyMHz: Double,
        upperFrequencyMHz: Double
    ) -> ChannelResultSelection {
        let clampedChannel = min(max(channel, lowerChannel), upperChannel)
        let fraction = upperChannel == lowerChannel
            ? 0
            : Double(clampedChannel - lowerChannel) / Double(upperChannel - lowerChannel)
        return resolve(
            fraction: fraction,
            inputMode: inputMode,
            lowerChannel: lowerChannel,
            upperChannel: upperChannel,
            lowerFrequencyMHz: lowerFrequencyMHz,
            upperFrequencyMHz: upperFrequencyMHz
        )
    }
}

struct ChannelResultCard: View {
    let result: DirectionalChannelResult
    let inputMode: ChannelInputMode
    let windowContextTitle: String?
    let onSelectChannel: (Int64) -> Void
    let onSelectFrequency: (Double) -> Void

    private var accent: Color {
        switch result.direction {
        case .uplink: AppTheme.uplink
        case .downlink: AppTheme.downlink
        case .uplinkDownlink: AppTheme.violet
        }
    }

    private var directionTitle: String {
        switch result.direction {
        case .uplink: "上行 · UE TX"
        case .downlink: "下行 · 基站 TX"
        case .uplinkDownlink: "上下行"
        }
    }

    private var inputTitle: String {
        inputMode == .channel ? "输入信道号" : "输入频率"
    }

    private var outputTitle: String {
        inputMode == .channel ? "换算频率" : "换算信道"
    }

    private var inputValue: String {
        if inputMode == .channel {
            return result.channel.map(String.init) ?? "动态"
        }
        return ChannelFormatting.frequency(result.frequencyMHz)
    }

    private var outputValue: String {
        if inputMode == .channel {
            return ChannelFormatting.frequency(result.frequencyMHz)
        }
        return result.channel.map(String.init) ?? "动态 ARFCN"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(directionTitle)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(accent)
                Spacer()
                Text(inputTitle)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                Image(systemName: directionIcon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(accent)
            }

            HStack(alignment: .lastTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(outputValue)
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.textPrimary)
                        .minimumScaleFactor(0.65)
                        .lineLimit(1)
                    Text(outputTitle)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(inputValue)
                        .font(.headline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(inputTitle)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            if inputMode == .frequency,
               result.frequencyDifferenceMHz > 0.000_001,
               result.channel != nil {
                Label(
                    "已吸附到最近合法信道，误差 \(formatError(result.frequencyDifferenceMHz))",
                    systemImage: "arrow.trianglehead.merge"
                )
                .font(.caption)
                .foregroundStyle(AppTheme.warning)
            }

            if result.lowerChannel != nil, let windowContextTitle {
                Text("低 / 中 / 高：\(windowContextTitle)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 8) {
                if let lowerChannel = result.lowerChannel,
                   let middleChannel = result.middleChannel,
                   let upperChannel = result.upperChannel {
                    channelButton(label: "低", channel: lowerChannel, fraction: 0)
                    channelButton(label: "中", channel: middleChannel, fraction: 0.5)
                    channelButton(label: "高", channel: upperChannel, fraction: 1)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "slider.horizontal.below.square.filled.and.square")
                            .foregroundStyle(accent)
                        Text("频率模式：拖动下方频率游标查看")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(AppTheme.elevatedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }

            interactiveChart

            Text(interactionHint)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(18)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous))
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(accent)
                .frame(width: 3)
                .padding(.vertical, 18)
        }
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous)
                .stroke(AppTheme.divider.opacity(0.8), lineWidth: 1)
        }
    }

    private var interactionHint: String {
        if result.lowerChannel != nil {
            if windowContextTitle != nil {
                return "低、中、高只对应当前带宽可用中心，完整频段范围见上方。"
            }
            if inputMode == .frequency {
                return "拖动游标或选择低 / 中 / 高时，会继续按频率显示和输入。"
            }
            return "拖动游标按信道步进；低、中、高按钮可直接跳到边界和中心。"
        }
        return "频率模式会按频率拖动，实际信道号由网络配置决定。"
    }

    private var directionIcon: String {
        switch result.direction {
        case .uplink: "arrow.up.right"
        case .downlink: "arrow.down.left"
        case .uplinkDownlink: "arrow.up.arrow.down"
        }
    }

    private var interactiveChart: some View {
        VStack(spacing: 8) {
            GeometryReader { geometry in
                let horizontalInset: CGFloat = 13
                let trackWidth = max(1, geometry.size.width - horizontalInset * 2)
                let knobX = horizontalInset + trackWidth * result.rangeFraction

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(AppTheme.divider)
                        .frame(height: 6)
                        .padding(.horizontal, horizontalInset)

                    Capsule()
                        .fill(accent.opacity(0.82))
                        .frame(width: max(6, trackWidth * result.rangeFraction), height: 6)
                        .offset(x: horizontalInset)

                    ForEach(0..<5, id: \.self) { index in
                        Rectangle()
                            .fill(AppTheme.textSecondary.opacity(index == 2 ? 0.42 : 0.2))
                            .frame(width: 1, height: index == 0 || index == 4 ? 16 : 10)
                            .position(
                                x: horizontalInset + trackWidth * CGFloat(index) / 4,
                                y: 18
                            )
                    }

                    Circle()
                        .fill(AppTheme.surface)
                        .overlay {
                            Circle().stroke(accent, lineWidth: 3)
                        }
                        .shadow(color: accent.opacity(0.18), radius: 5)
                        .frame(width: 22, height: 22)
                        .position(x: knobX, y: 18)
                }
                .frame(height: 38)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let fraction = min(
                                max((value.location.x - horizontalInset) / trackWidth, 0),
                                1
                            )
                            selectAtFraction(Double(fraction))
                        }
                )
            }
            .frame(height: 40)

            HStack {
                chartBoundaryLabel(result.frequencyLowerMHz)
                Spacer()
                chartBoundaryLabel(
                    (result.frequencyLowerMHz + result.frequencyUpperMHz) / 2
                )
                Spacer()
                chartBoundaryLabel(result.frequencyUpperMHz)
            }
            .padding(.horizontal, 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(directionTitle)频段位置")
        .accessibilityValue("\(Int(result.rangeFraction * 100))%")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                selectAtFraction(min(1, result.rangeFraction + 0.01))
            case .decrement:
                selectAtFraction(max(0, result.rangeFraction - 0.01))
            @unknown default:
                break
            }
        }
    }

    private func chartBoundaryLabel(_ frequencyMHz: Double) -> some View {
        Text(ChannelFormatting.frequency(frequencyMHz))
            .font(.caption2.monospacedDigit())
            .foregroundStyle(AppTheme.textSecondary)
    }

    private func selectAtFraction(_ fraction: Double) {
        apply(
            ChannelResultSelection.resolve(
                fraction: fraction,
                inputMode: inputMode,
                lowerChannel: result.lowerChannel,
                upperChannel: result.upperChannel,
                lowerFrequencyMHz: result.frequencyLowerMHz,
                upperFrequencyMHz: result.frequencyUpperMHz
            )
        )
    }

    private func channelButton(
        label: String,
        channel: Int64,
        fraction: Double
    ) -> some View {
        Button {
            apply(
                ChannelResultSelection.resolve(
                    channel: channel,
                    inputMode: inputMode,
                    lowerChannel: result.lowerChannel ?? channel,
                    upperChannel: result.upperChannel ?? channel,
                    lowerFrequencyMHz: result.frequencyLowerMHz,
                    upperFrequencyMHz: result.frequencyUpperMHz
                )
            )
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(label.uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(AppTheme.textSecondary)
                Text(presetValue(channel: channel, fraction: fraction))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(AppTheme.elevatedSurface)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            "\(label)\(inputMode == .channel ? "信道" : "频率") "
                + "\(presetValue(channel: channel, fraction: fraction))，点按使用"
        )
    }

    private func apply(_ selection: ChannelResultSelection) {
        switch selection {
        case let .channel(channel):
            onSelectChannel(channel)
        case let .frequency(frequency):
            onSelectFrequency(frequency)
        }
    }

    private func presetValue(channel: Int64, fraction: Double) -> String {
        guard inputMode == .frequency else {
            return String(channel)
        }
        let frequency = result.frequencyLowerMHz
            + (result.frequencyUpperMHz - result.frequencyLowerMHz) * fraction
        return ChannelFormatting.frequency(frequency)
    }

    private func formatError(_ value: Double) -> String {
        String(format: "%.4f MHz", value)
    }
}

