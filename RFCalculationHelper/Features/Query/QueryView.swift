import SwiftUI
import UIKit

struct QueryView: View {
    @Bindable var model: AppModel
    @FocusState private var focusedDirection: LinkDirection?
    @State private var copiedDirection: LinkDirection?
    @State private var confirmedDirection: LinkDirection?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    selectorCard
                    TransmissionConfigurationCard(model: model)
                    querySection
                    complianceNote
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 110)
            }
            .scrollDismissesKeyboard(.interactively)
            .signalBackground()
            .navigationTitle("蜂窝频率")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if let band = model.selectedBand {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            model.toggleFavoriteBand(band.id)
                        } label: {
                            Image(systemName: model.isFavorite(band.id) ? "star.fill" : "star")
                                .foregroundStyle(model.isFavorite(band.id) ? AppTheme.warning : AppTheme.accent)
                        }
                        .accessibilityLabel(model.isFavorite(band.id) ? "取消收藏频段" : "收藏频段")
                    }
                }
            }
        }
    }

    private var selectorCard: some View {
        VStack(spacing: 16) {
            HStack {
                Text("制式与频段")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                if let band = model.selectedBand {
                    ReviewStatusBadge(status: band.reviewStatus)
                }
            }

            RATSelectionGrid(
                selected: model.selectedRAT,
                onSelect: { model.selectRAT($0) }
            )

            if model.selectedRAT.supportsNRBandFilter {
                Picker(
                    "NR 频率范围",
                    selection: Binding(
                        get: { model.selectedNRBandGroup },
                        set: { model.selectNRBandGroup($0) }
                    )
                ) {
                    ForEach(NRBandGroup.allCases) { group in
                        Text(group.title(for: model.selectedRAT)).tag(group)
                    }
                }
                .pickerStyle(.segmented)
                .tint(AppTheme.accentPink)
            }

            bandMenu

            if let band = model.selectedBand {
                HStack(spacing: 12) {
                    metric(
                        title: band.duplexMode.title,
                        subtitle: band.duplexMode.subtitle
                    )
                    Divider()
                        .overlay(AppTheme.divider)
                        .frame(height: 38)
                    metric(
                        title: ChannelFormatting.compactRange(band),
                        subtitle: "频率覆盖"
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                NavigationLink {
                    BandDetailView(model: model, band: band)
                } label: {
                    HStack {
                        Label("频段档案与专属测试", systemImage: "sparkle.magnifyingglass")
                        Spacer()
                        Image(systemName: "arrow.up.right")
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(AppTheme.accentSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .appCard()
    }

    private var bandMenu: some View {
        Menu {
            ForEach(model.bandsForSelectedRAT) { band in
                Button {
                    model.selectBand(band.id)
                } label: {
                    HStack {
                        Text("\(band.displayName) · \(ChannelFormatting.compactRange(band))")
                        if band.id == model.selectedBandID {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.selectedBand?.displayName ?? "选择频段")
                        .font(.system(.title2, design: .rounded, weight: .black))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(model.selectedBand?.aliases.joined(separator: " · ") ?? "本地频段数据")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.accent)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(AppTheme.elevatedSurface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    @ViewBuilder
    private var querySection: some View {
        if let band = model.selectedBand {
            if band.duplexMode == .tdd {
                directionalQueryCard(direction: .uplinkDownlink)
            } else {
                ForEach(band.availableInputDirections) { direction in
                    directionalQueryCard(direction: direction)
                }
            }
        }
    }

    private func directionalQueryCard(direction: LinkDirection) -> some View {
        let state = model.queryState(for: direction)
        let band = model.selectedBand
        let accent = directionAccent(direction)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(directionSoftColor(direction))
                    Image(systemName: directionIcon(direction))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(accent)
                }
                .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text(directionTitle(direction))
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(directionSubtitle(direction))
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()

                Text(queryModeBadge(state.mode))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(direction == .uplink ? AppTheme.uplinkSoft : AppTheme.accentSoft)
                    .clipShape(Capsule())
            }

            if model.transmissionSummary.isEmpty == false {
                Label(model.transmissionSummary, systemImage: "slider.horizontal.3")
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(AppTheme.elevatedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack(spacing: 6) {
                ForEach(availableInputModes(for: band)) { mode in
                    let selected = state.mode == mode
                    Button {
                        confirmedDirection = nil
                        model.selectQueryMode(mode, for: direction)
                    } label: {
                        Text(mode == .channel ? "信道号" : "频率 MHz")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(selected ? AppTheme.onAccent : AppTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(selected ? accent : AppTheme.elevatedSurface)
                            }
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 10) {
                TextField(
                    state.mode == .channel ? channelPlaceholder(for: direction) : "例如 3500.5",
                    text: Binding(
                        get: { model.queryState(for: direction).input },
                        set: { input in
                            confirmedDirection = nil
                            model.updateQueryInput(input, for: direction)
                        }
                    )
                )
                .font(.title2.monospacedDigit().weight(.semibold))
                .keyboardType(state.mode == .channel ? .numberPad : .decimalPad)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focusedDirection, equals: direction)
                .submitLabel(.done)
                .onSubmit {
                    model.runQuery(for: direction)
                    focusedDirection = nil
                }

                Button {
                    confirmedDirection = direction
                    model.runQuery(for: direction)
                    focusedDirection = nil
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    Task {
                        try? await Task.sleep(for: .seconds(1.1))
                        if confirmedDirection == direction {
                            confirmedDirection = nil
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(
                            systemName: confirmedDirection == direction
                                ? "checkmark"
                                : "checkmark.circle"
                        )
                        .contentTransition(.symbolEffect(.replace))
                        Text(confirmedDirection == direction ? "已更新" : "确认")
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.onAccent)
                    .frame(width: 74, height: 46)
                    .background(accent)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .accessibilityLabel("确认\(directionTitle(direction))输入并收起键盘")
                .accessibilityHint("输入会实时计算，点按可确认当前结果")
            }

            inputRangeInfo(for: direction, mode: state.mode, band: band)

            if let error = state.error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(AppTheme.danger)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(11)
                    .background(AppTheme.dangerSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            } else if let result = state.result {
                ChannelResultCard(
                    result: result,
                    inputMode: state.mode,
                    windowContextTitle: carrierWindowContextTitle(for: direction),
                    onSelectChannel: { channel in
                        confirmedDirection = nil
                        model.updateQueryInput(String(channel), for: direction)
                    },
                    onSelectFrequency: { frequency in
                        confirmedDirection = nil
                        model.updateQueryInput(
                            String(format: "%.6f", frequency),
                            for: direction
                        )
                    }
                )

                HStack(spacing: 10) {
                    Button {
                        copy(result: result, direction: direction)
                    } label: {
                        Label(
                            copiedDirection == direction ? "已复制" : "复制结果",
                            systemImage: copiedDirection == direction ? "checkmark" : "doc.on.doc"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(accent)

                    if let band {
                        Button {
                            model.showSpecifications(for: band.id)
                        } label: {
                            Label("查看指标", systemImage: "list.bullet.rectangle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(AppTheme.violet)
                    }
                }
            }
        }
        .appCard()
    }

    private func availableInputModes(for band: Band?) -> [ChannelInputMode] {
        band?.hasChannelPlan == true ? ChannelInputMode.allCases : [.frequency]
    }

    private func directionTitle(_ direction: LinkDirection) -> String {
        switch direction {
        case .uplink: "上行链路"
        case .downlink: "下行链路"
        case .uplinkDownlink: "TDD 共用信道"
        }
    }

    private func directionSubtitle(_ direction: LinkDirection) -> String {
        switch direction {
        case .uplink: "UE transmit · 上行独立查询"
        case .downlink: "UE receive · 下行独立查询"
        case .uplinkDownlink: "上下行共用同一信道与频率"
        }
    }

    private func directionIcon(_ direction: LinkDirection) -> String {
        switch direction {
        case .uplink: "arrow.up.right"
        case .downlink: "arrow.down.left"
        case .uplinkDownlink: "arrow.up.arrow.down"
        }
    }

    private func directionAccent(_ direction: LinkDirection) -> Color {
        switch direction {
        case .uplink: AppTheme.uplink
        case .downlink: AppTheme.downlink
        case .uplinkDownlink: AppTheme.violet
        }
    }

    private func directionSoftColor(_ direction: LinkDirection) -> Color {
        switch direction {
        case .uplink: AppTheme.uplinkSoft
        case .downlink: AppTheme.downlinkSoft
        case .uplinkDownlink: AppTheme.accentSoft
        }
    }

    private func channelPlaceholder(for direction: LinkDirection) -> String {
        if let range = model.carrierWindow(for: direction)?.channelRangeText {
            return range
        }
        guard let range = model.selectedBand?.channelRange(for: direction) else {
            return "输入信道号"
        }
        return "\(range.lower)–\(range.upper)"
    }

    private func inputRangeInfo(
        for direction: LinkDirection,
        mode: ChannelInputMode,
        band: Band?
    ) -> some View {
        let text = inputRangeTexts(for: direction, mode: mode, band: band)
        return VStack(alignment: .leading, spacing: 3) {
            Label(text.full, systemImage: "ruler")
            if let adjusted = text.adjusted {
                Text(adjusted)
                    .padding(.leading, 18)
            }
        }
        .font(.caption2)
        .foregroundStyle(AppTheme.textSecondary)
    }

    private func inputRangeTexts(
        for direction: LinkDirection,
        mode: ChannelInputMode,
        band: Band?
    ) -> (full: String, adjusted: String?) {
        guard let band else { return ("", nil) }
        let effectiveDirection: LinkDirection = band.duplexMode == .tdd
            ? .uplinkDownlink
            : direction

        switch mode {
        case .channel:
            let fullRange = band.channelRange(for: effectiveDirection)
            let full = fullRange.map {
                "频段完整信道 \($0.lower)–\($0.upper)"
            } ?? "该频段没有固定信道号"
            guard let window = model.carrierWindow(for: direction),
                  window.lowerChannel != nil,
                  window.upperChannel != nil
            else {
                return (full, nil)
            }
            return (
                full,
                "当前 \(carrierWindowBandwidthTitle(window))可用中心 \(window.channelRangeText)"
            )

        case .frequency:
            let fullRange = band.frequencyRange(for: effectiveDirection)
            let full = fullRange.map {
                "频段完整频率 \(ChannelFormatting.frequencyRange($0))"
            } ?? "频段范围待确认"
            guard let window = model.carrierWindow(for: direction) else {
                return (full, nil)
            }
            return (
                full,
                "当前 \(carrierWindowBandwidthTitle(window))中心频率 \(window.frequencyRangeText)"
            )
        }
    }

    private func carrierWindowBandwidthTitle(
        _ window: CarrierBandwidthWindow
    ) -> String {
        if model.selectedSpectrumMode?.isSegmented == true {
            return "\(window.bandwidthMHz.formatted()) MHz 聚合带宽"
        }
        return "\(window.bandwidthMHz.formatted()) MHz 带宽"
    }

    private func carrierWindowContextTitle(
        for direction: LinkDirection
    ) -> String? {
        guard let window = model.carrierWindow(for: direction) else { return nil }
        return "当前 \(carrierWindowBandwidthTitle(window))可用中心信道"
    }

    private var complianceNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.shield")
                .foregroundStyle(AppTheme.warning)
            VStack(alignment: .leading, spacing: 3) {
                Text("官方规范整理版 · \(model.catalog.manifest.dataRelease)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(model.catalog.manifest.disclaimer)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.warningSoft)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func metric(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func copy(result: DirectionalChannelResult, direction: LinkDirection) {
        let bandName = model.selectedBand?.displayName ?? "RF"
        let channel = result.channel.map(String.init) ?? "动态"
        UIPasteboard.general.string = [
            "\(bandName) · \(directionTitle(direction))",
            "条件：\(model.transmissionSummary)",
            "信道：\(channel)",
            "频率：\(ChannelFormatting.frequency(result.frequencyMHz))"
        ].joined(separator: "\n")
        copiedDirection = direction
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            if copiedDirection == direction {
                copiedDirection = nil
            }
        }
    }

    private func queryModeBadge(_ mode: ChannelInputMode) -> String {
        let input = mode == .channel ? "信道输入" : "频率输入"
        guard let bandwidth = model.activeChannelBandwidthMHz else { return input }
        let bandwidthTitle = model.selectedSpectrumMode?.isSegmented == true
            ? "\(bandwidth.formatted()) MHz 聚合"
            : "\(bandwidth.formatted()) MHz"
        return "\(bandwidthTitle) · \(input)"
    }
}

private struct BandDetailView: View {
    @Bindable var model: AppModel
    let band: Band

    private var tests: [TestItem] {
        model.tests(for: band.id)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                hero
                frequencyCard
                channelCard
                bandwidthCard
                testsCard
                sourceCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .signalBackground()
        .navigationTitle("\(band.rat.shortTitle) · \(band.displayName)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(band.rat.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                Spacer()
                ReviewStatusBadge(status: band.reviewStatus)
            }

            Text(band.displayName)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.textPrimary)

            HStack(spacing: 8) {
                infoPill(band.duplexMode.title)
                infoPill("\(tests.count) 项测试")
                infoPill("\(band.bandwidthsMHz.count) 种带宽")
            }
        }
        .appCard(padding: 20)
    }

    private func infoPill(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(AppTheme.accent)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(AppTheme.accentSoft)
            .clipShape(Capsule())
    }

    private var frequencyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("频率范围", icon: "antenna.radiowaves.left.and.right")
            ForEach(Array(band.frequencyRanges.enumerated()), id: \.offset) { _, range in
                HStack {
                    Text(range.direction.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(
                            range.direction == .uplink ? AppTheme.uplink : AppTheme.downlink
                        )
                    Spacer()
                    Text(
                        "\(ChannelFormatting.frequency(range.lowerMHz)) – \(ChannelFormatting.frequency(range.upperMHz))"
                    )
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                }
            }
        }
        .appCard()
    }

    private var channelCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("信道范围", icon: "number")

            if band.channelRanges.isEmpty {
                Label(
                    "动态 ARFCN 或特殊信道配置，请在规范对应表中按网络参数确认",
                    systemImage: "waveform.badge.exclamationmark"
                )
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
            } else {
                ForEach(Array(band.channelRanges.enumerated()), id: \.offset) { _, range in
                    HStack {
                        Text(range.direction.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        Text("\(String(range.lower)) – \(String(range.upper))")
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
            }

            if let note = band.notes {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.elevatedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .appCard()
    }

    private var bandwidthCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("支持带宽", icon: "rectangle.split.3x1")
            if band.bandwidthsMHz.isEmpty {
                Text("该频段不适用常规 LTE/NR 信道带宽，详见协议。")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
            } else {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 72), spacing: 7)],
                    alignment: .leading,
                    spacing: 7
                ) {
                    ForEach(band.bandwidthsMHz, id: \.self) { bandwidth in
                        Text("\(bandwidth.formatted()) MHz")
                            .font(.caption2.monospacedDigit().weight(.bold))
                            .foregroundStyle(AppTheme.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(AppTheme.accentSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                }
            }
        }
        .appCard()
    }

    private var testsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionTitle("频段专属测试地图", icon: "testtube.2")
                Spacer()
                Text("\(tests.count)")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            ForEach(tests) { item in
                let profileRequirements = item.profiles(for: band.id).flatMap(\.requirements)
                let requirementCount = profileRequirements.isEmpty
                    ? item.requirements.count
                    : profileRequirements.count
                NavigationLink {
                    TestItemDetailView(model: model, test: item, bandID: band.id)
                } label: {
                    HStack(spacing: 11) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(categoryColor(item.category))
                            .frame(width: 4, height: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("\(item.category.title) · \(requirementCount) 项门限")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .padding(.vertical, 3)
                }
                .buttonStyle(.plain)
            }
        }
        .appCard()
    }

    private var sourceCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            sectionTitle("数据出处", icon: "externaldrive.badge.checkmark")
            ForEach(band.sources) { source in
                VStack(alignment: .leading, spacing: 5) {
                    Text("\(source.specification) · V\(source.version)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(
                        [
                            source.release.map { "Release \($0)" },
                            "Clause \(source.clause)",
                            source.table.map { "Table \($0)" }
                        ]
                        .compactMap { $0 }
                        .joined(separator: " · ")
                    )
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)

                    if let urlString = source.sourceURL,
                       let url = URL(string: urlString) {
                        Link(destination: url) {
                            Label("打开 3GPP 官方存档", systemImage: "arrow.up.forward.square")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .appCard()
    }

    private func sectionTitle(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.headline)
            .foregroundStyle(AppTheme.textPrimary)
    }

    private func categoryColor(_ category: TestCategory) -> Color {
        switch category {
        case .transmitter: AppTheme.accentPink
        case .receiver: AppTheme.accent
        case .performance: AppTheme.violet
        case .other: AppTheme.textSecondary
        }
    }
}

