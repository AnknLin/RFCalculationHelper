import SwiftUI

struct TransmissionConfigurationCard: View {
    @Bindable var model: AppModel

    private var band: Band? {
        model.selectedBand
    }

    var body: some View {
        if let band {
            VStack(alignment: .leading, spacing: 16) {
                header(band)

                if band.bandwidthsMHz.isEmpty {
                    Label(
                        "该制式不使用 LTE/NR 信道带宽，RB 与 MCS 参考表暂不适用。",
                        systemImage: "info.circle"
                    )
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.elevatedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    spectrumModeSection(band)
                    bandwidthSection(band)

                    if band.rat.usesNRSubcarrierSpacing {
                        subcarrierSpacingSection
                    }

                    resourceBlockSection
                    mcsSection
                    carrierWindowSection(band)
                    disclosure(band)
                }
            }
            .appCard()
        }
    }

    private func header(_ band: Band) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(AppTheme.accentSoft)
                Image(systemName: "slider.horizontal.3")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.accent)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text("带宽与传输条件")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("选择带宽后，中心信道范围和合法 RB 会同步收窄")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer()

            if let bandwidth = model.selectedBandwidthMHz {
                Text(bandwidthBadge(bandwidth))
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(AppTheme.accentSoft)
                    .clipShape(Capsule())
            }
        }
    }

    @ViewBuilder
    private func spectrumModeSection(_ band: Band) -> some View {
        if model.availableSpectrumModes.count > 1 {
            VStack(alignment: .leading, spacing: 8) {
                sectionLabel(
                    "载波模式",
                    detail: "A 为单载波；B-F 为带内连续 CA bandwidth class"
                )

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(model.availableSpectrumModes) { mode in
                            let selected = model.selectedSpectrumMode?.id == mode.id
                            Button {
                                model.selectSpectrumMode(mode.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(mode.title)
                                        .font(.caption.weight(.bold))
                                    Text(mode.detail)
                                        .font(.system(size: 9, weight: .semibold))
                                        .opacity(0.78)
                                }
                                .foregroundStyle(
                                    selected ? AppTheme.onAccent : AppTheme.textPrimary
                                )
                                .frame(width: 136, alignment: .leading)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 9)
                                .background(
                                    selected ? AppTheme.accent : AppTheme.elevatedSurface
                                )
                                .clipShape(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                }
            }
        }
    }

    private func bandwidthSection(_ band: Band) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel(
                model.selectedSpectrumMode?.isSegmented == true
                    ? "分量载波带宽"
                    : "信道带宽",
                detail: model.selectedSpectrumMode?.isSegmented == true
                    ? "每个 CC 的带宽；聚合模式见上方"
                    : "按频段支持列表选择"
            )

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(band.bandwidthsMHz, id: \.self) { bandwidth in
                        let selected = model.selectedBandwidthMHz == bandwidth
                        Button {
                            model.selectBandwidth(bandwidth)
                        } label: {
                            Text("\(bandwidth.formatted()) MHz")
                                .font(.caption.monospacedDigit().weight(.bold))
                                .foregroundStyle(
                                    selected ? AppTheme.onAccent : AppTheme.textPrimary
                                )
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(
                                    selected ? AppTheme.accent : AppTheme.elevatedSurface
                                )
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("选择 \(bandwidth.formatted()) MHz 带宽")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
        }
    }

    private var subcarrierSpacingSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("子载波间隔", detail: "决定同带宽下的最大 RB")

            HStack(spacing: 7) {
                ForEach(model.availableSubcarrierSpacings, id: \.self) { spacing in
                    let selected = model.selectedSubcarrierSpacingKHz == spacing
                    Button {
                        model.selectSubcarrierSpacing(spacing)
                    } label: {
                        Text("\(spacing) kHz")
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(
                                selected ? AppTheme.onAccent : AppTheme.textSecondary
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                selected
                                    ? AppTheme.violet
                                    : AppTheme.elevatedSurface
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("选择 \(spacing) kHz 子载波间隔")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    @ViewBuilder
    private var resourceBlockSection: some View {
        if let maxRBs = model.maxResourceBlocks, maxRBs > 0 {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    sectionLabel(
                        "TX / RX RB 分配",
                        detail: model.selectedSpectrumMode?.isSegmented == true
                            ? "按单个分量载波设置"
                            : "发送与接收可独立设置"
                    )
                    Spacer()
                    Text("\(maxRBs) RB 上限")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(AppTheme.downlink)
                }

                ForEach(resourceBlockDirections, id: \.id) { link in
                    resourceBlockRow(link: link, maximum: maxRBs)
                }
            }
        }
    }

    private var resourceBlockDirections: [LinkDirection] {
        guard let band = model.selectedBand else { return [] }
        var directions: [LinkDirection] = []
        if band.directions.contains(.uplink) {
            directions.append(.uplink)
        }
        if band.directions.contains(.downlink) {
            directions.append(.downlink)
        }
        return directions
    }

    private func resourceBlockRow(
        link: LinkDirection,
        maximum: Int
    ) -> some View {
        let value = model.resourceBlocks(for: link)
        let accent = link == .uplink ? AppTheme.uplink : AppTheme.downlink

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(
                    link == .uplink ? "TX · 上行" : "RX · 下行",
                    systemImage: link == .uplink ? "arrow.up.right" : "arrow.down.left"
                )
                .font(.caption.weight(.bold))
                .foregroundStyle(accent)

                Spacer()

                Text("\(value) / \(maximum) RB")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
            }

            if maximum > 1 {
                Slider(
                    value: Binding(
                        get: { Double(model.resourceBlocks(for: link)) },
                        set: {
                            model.setResourceBlocks(
                                Int($0.rounded()),
                                for: link
                            )
                        }
                    ),
                    in: 1...Double(maximum),
                    step: 1
                )
                .tint(accent)
            }

            HStack(spacing: 8) {
                Text("1 RB")
                Spacer()
                Button("最小") {
                    model.setResourceBlocks(1, for: link)
                }
                Button("全部 \(maximum)") {
                    model.setResourceBlocks(maximum, for: link)
                }
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(AppTheme.textSecondary)
            .buttonStyle(.borderless)
        }
        .padding(10)
        .background(AppTheme.elevatedSurface)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    @ViewBuilder
    private var mcsSection: some View {
        if model.availableMCSTables.isEmpty == false {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    sectionLabel("MCS 与调制", detail: "QPSK 等条件随档位变化")
                    Spacer()
                    Menu {
                        ForEach(model.availableMCSTables) { table in
                            Button {
                                model.selectMCSTable(table)
                            } label: {
                                Text("\(table.title) · \(table.detail)")
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(model.selectedMCSTableKind.title)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 8, weight: .bold))
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(AppTheme.accentSoft)
                        .clipShape(Capsule())
                    }
                }

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("MCS \(model.selectedMCSIndex)")
                            .font(.title3.monospacedDigit().weight(.black))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("0–\(model.selectedMCSTableKind.maxIndex) 档")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textSecondary)
                    }

                    Spacer()

                    if let modulation = model.selectedModulation {
                        Text(modulation.rawValue)
                            .font(.headline.monospaced().weight(.black))
                            .foregroundStyle(AppTheme.onAccent)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(AppTheme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                }

                HStack(spacing: 12) {
                    Button {
                        model.setMCSIndex(model.selectedMCSIndex - 1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.subheadline.weight(.black))
                            .frame(width: 38, height: 34)
                            .background(AppTheme.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(model.selectedMCSIndex == 0)

                    Text("MCS \(model.selectedMCSIndex)")
                        .font(.subheadline.monospacedDigit().weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)

                    Spacer()

                    Button {
                        model.setMCSIndex(model.selectedMCSIndex + 1)
                    } label: {
                        Image(systemName: "plus")
                            .font(.subheadline.weight(.black))
                            .frame(width: 38, height: 34)
                            .background(AppTheme.accentSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(model.selectedMCSIndex == model.selectedMCSTableKind.maxIndex)
                }
                .foregroundStyle(AppTheme.accent)

                HStack(spacing: 7) {
                    ForEach(model.selectedMCSTableKind.modulations) { modulation in
                        let selected = model.selectedModulation == modulation
                        Button {
                            if let firstIndex = model.selectedMCSTableKind.firstIndex(
                                for: modulation
                            ) {
                                model.setMCSIndex(firstIndex)
                            }
                        } label: {
                            Text(modulation.rawValue)
                                .font(.caption2.monospacedDigit().weight(.bold))
                                .foregroundStyle(
                                    selected ? AppTheme.accent : AppTheme.textSecondary
                                )
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    selected
                                        ? AppTheme.accentSoft
                                        : AppTheme.elevatedSurface
                                )
                                .clipShape(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("选择 \(modulation.rawValue) 调制")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }

                Text(
                    "\(model.selectedMCSTableKind.source) · "
                        + "\(model.selectedMCSTableKind.detail)"
                )
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
            }
        }
    }

    private func carrierWindowSection(_ band: Band) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel(
                carrierWindowTitle,
                detail: carrierWindowDetail
            )

            ForEach(carrierDirections(for: band), id: \.id) { direction in
                if let window = model.carrierWindow(for: direction) {
                    let fullChannelRange = band.channelRange(for: direction)
                    let fullFrequencyRange = band.frequencyRange(for: direction)

                    HStack(alignment: .top, spacing: 11) {
                        Text(directionTitle(direction))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(directionColor(direction))
                            .frame(width: 44, alignment: .leading)

                        VStack(alignment: .leading, spacing: 4) {
                            if let fullChannelRange {
                                Text("完整信道 \(ChannelFormatting.channelRange(fullChannelRange))")
                                    .font(.subheadline.monospacedDigit().weight(.bold))
                                    .foregroundStyle(AppTheme.textPrimary)
                            }

                            if let fullFrequencyRange {
                                Text("完整频率 \(ChannelFormatting.frequencyRange(fullFrequencyRange))")
                                    .font(
                                        fullChannelRange == nil
                                            ? .subheadline.monospacedDigit().weight(.bold)
                                            : .caption2.monospacedDigit()
                                    )
                                    .foregroundStyle(AppTheme.textSecondary)
                            }

                            if band.hasChannelPlan {
                                Text("\(activeBandwidthLabel) 可用中心 \(window.channelRangeText)")
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(AppTheme.accent)
                            }

                            Text("\(activeBandwidthLabel) 中心频率 \(window.frequencyRangeText)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        Spacer()

                        Image(systemName: "scope")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(directionColor(direction))
                    }
                    .padding(11)
                    .background(AppTheme.elevatedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    private func disclosure(_ band: Band) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(
                disclosureTitle(band),
                systemImage: "checkmark.seal"
            )
            Text(disclosureDetail(band))
        }
        .font(.caption2)
        .foregroundStyle(AppTheme.textSecondary)
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.warningSoft)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func bandwidthBadge(_ bandwidth: Double) -> String {
        guard model.selectedSpectrumMode?.isSegmented == true else {
            return "\(bandwidth.formatted()) MHz"
        }
        let aggregate = model.activeChannelBandwidthMHz?.formatted() ?? "—"
        return "\(aggregate) MHz CA"
    }

    private var carrierWindowTitle: String {
        let bandwidth = model.activeChannelBandwidthMHz?.formatted() ?? "所选"
        if model.selectedSpectrumMode?.isSegmented == true {
            return "完整频段与 \(bandwidth) MHz 聚合中心窗口"
        }
        return "完整频段与 \(bandwidth) MHz 中心窗口"
    }

    private var carrierWindowDetail: String {
        guard let mode = model.selectedSpectrumMode else {
            return "完整频段范围单独保留；中心窗口按带宽收缩"
        }
        if mode.isSegmented {
            return "\(mode.configurationName) · \(mode.componentCarrierCount) CC；低 / 中 / 高取聚合可用中心"
        }
        return "低 / 中 / 高取当前带宽可用中心，不是完整频段边界"
    }

    private var activeBandwidthLabel: String {
        let bandwidth = model.activeChannelBandwidthMHz?.formatted() ?? "所选"
        if model.selectedSpectrumMode?.isSegmented == true {
            return "\(bandwidth) MHz 聚合带宽"
        }
        return "\(bandwidth) MHz"
    }

    private func disclosureTitle(_ band: Band) -> String {
        if let mode = model.selectedSpectrumMode, mode.isSegmented {
            return "\(mode.source)；中心窗口按最大聚合带宽计算。"
        }
        switch band.rat {
        case .nr:
            return "RB 取 TS 38.101-1 表 5.3.2-1；带宽/SCS 的逐频段支持见 5.3.5-1。"
        case .nrNTN:
            return "RB 取 TS 38.101-5 表 5.3.2-1；NTN 带宽/SCS 组合见 5.3.5-1 与 5.3.5-2。"
        case .nbIoTNTN:
            return "200 kHz 信道见 TS 36.102 5.3B；NB-IoT 不套用 LTE RB 与 MCS 表。"
        case .lte:
            return "RB 取 TS 36.101 表 5.6-1；中心信道仍需结合网络配置复核。"
        case .utra, .geran:
            return "该制式不套用 LTE/NR 的 RB 表；中心频率按带宽窗口估算。"
        }
    }

    private func disclosureDetail(_ band: Band) -> String {
        if model.selectedSpectrumMode?.isSegmented == true {
            return band.rat.usesNRSubcarrierSpacing
                ? "具体 CC 带宽组合、连续间隔、SSB、DC/CA 例外按 BCS 与 UE 能力复核。"
                : "具体分量载波组合与聚合信道边缘按 Bandwidth Combination Set 复核。"
        }
        switch band.rat {
        case .nbIoTNTN:
            return "NB-IoT EARFCN 还含网络配置偏移 M（5 kHz 步进）；本页按 200 kHz 中心窗口与频率范围查询。"
        case .nrNTN:
            return "低 / 中 / 高按所选带宽扣除两侧半带宽；NR-ARFCN 步进、FR2 不对称带宽与区域注记需结合 TS 38.101-5 复核。"
        case .nr, .lte, .utra, .geran:
            return "低 / 中 / 高与中心范围按所选带宽扣除两侧半带宽；NR-ARFCN 频段栅格、SSB、DC/CA 例外尚未叠加。"
        }
    }

    private func sectionLabel(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text(detail)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
        }
    }

    private func carrierDirections(for band: Band) -> [LinkDirection] {
        band.duplexMode == .tdd ? [.uplinkDownlink] : band.directions
    }

    private func directionTitle(_ direction: LinkDirection) -> String {
        switch direction {
        case .uplink: "上行"
        case .downlink: "下行"
        case .uplinkDownlink: "上下行"
        }
    }

    private func directionColor(_ direction: LinkDirection) -> Color {
        switch direction {
        case .uplink: AppTheme.uplink
        case .downlink: AppTheme.downlink
        case .uplinkDownlink: AppTheme.violet
        }
    }
}
