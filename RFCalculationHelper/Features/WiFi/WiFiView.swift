import SwiftUI
import UIKit

struct WiFiView: View {
    @Bindable var model: AppModel
    @State private var selectedProtocol: WiFiProtocol = .be
    @State private var selectedBand: WiFiBand = .ghz5
    @State private var selectedRegion: WiFiRegulatoryDomain = .global
    @State private var inputMode: WiFiInputMode = .channel
    @State private var input = "36"
    @State private var selectedWidth: WiFiChannelWidth = .mhz20
    @State private var selectedPlanID: String?
    @State private var copiedMessage: String?
    @State private var didConfigure = false
    @State private var pendingAtlasPlan: WiFiWideChannelPlan?
    @FocusState private var inputFocused: Bool

    private let engine = WiFiChannelEngine()

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    bandCard
                    converterCard
                    wideChannelCard
                    protocolTestsCard
                    referenceLinks
                    complianceCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 110)
            }
            .scrollDismissesKeyboard(.interactively)
            .signalBackground()
            .navigationTitle("Wi‑Fi 协议工具")
            .navigationBarTitleDisplayMode(.large)
            .onAppear {
                guard didConfigure == false else { return }
                didConfigure = true
                configureForProtocol(selectedProtocol)
            }
            .onChange(of: selectedProtocol) { _, wifiProtocol in
                configureForProtocol(wifiProtocol)
            }
            .onChange(of: selectedBand) { _, band in
                if let pendingAtlasPlan {
                    applyAtlasPlan(pendingAtlasPlan)
                    self.pendingAtlasPlan = nil
                    return
                }
                configureForBand(band)
            }
            .onChange(of: selectedRegion) { _, _ in
                syncInputToRegion()
            }
        }
    }

    private var accent: Color {
        switch selectedBand {
        case .ghz2_4: AppTheme.warning
        case .ghz5: AppTheme.accent
        case .ghz6: AppTheme.violet
        case .ghz60: AppTheme.downlink
        }
    }

    private var accentSoft: Color {
        switch selectedBand {
        case .ghz2_4: AppTheme.warningSoft
        case .ghz5: AppTheme.accentSoft
        case .ghz6: AppTheme.accentPinkSoft
        case .ghz60: AppTheme.downlinkSoft
        }
    }

    private func testCategoryColor(_ category: WiFiTestCategory) -> Color {
        switch category {
        case .transmitter: AppTheme.uplink
        case .spectrum: accent
        case .receiver: AppTheme.downlink
        case .performance: AppTheme.violet
        case .regulatory: AppTheme.warning
        }
    }

    private var availablePrimaryChannels: [WiFiChannel] {
        engine.availablePrimaryChannels(in: selectedBand, region: selectedRegion)
    }

    private var protocolBands: [WiFiBand] {
        selectedProtocol.supportedBands
    }

    private var supportedWidths: [WiFiChannelWidth] {
        selectedProtocol.supportedWidths(in: selectedBand)
    }

    private var applicableTests: [WiFiTestIndicator] {
        WiFiTestCatalog.items(for: selectedProtocol, band: selectedBand)
    }

    private var conversionResult: Result<WiFiChannelConversion, Error> {
        do {
            return .success(
                try engine.convert(
                    rawInput: input,
                    mode: inputMode,
                    band: selectedBand,
                    region: selectedRegion
                )
            )
        } catch {
            return .failure(error)
        }
    }

    private var availablePlans: [WiFiWideChannelPlan] {
        guard case let .success(conversion) = conversionResult,
              conversion.channel.isPrimary20 else {
            return []
        }
        return (try? engine.wideChannelPlans(
            for: conversion.channel,
            width: selectedWidth,
            region: selectedRegion
        )) ?? []
    }

    private var activePlan: WiFiWideChannelPlan? {
        availablePlans.first { $0.id == selectedPlanID } ?? availablePlans.first
    }

    private var bandCard: some View {
        VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [accent, AppTheme.accentPink],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "wifi")
                        .font(.system(size: 25, weight: .bold))
                        .foregroundStyle(AppTheme.onAccent)
                }
                .frame(width: 52, height: 52)

                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedProtocol.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("\(selectedProtocol.generation) · \(selectedProtocol.phyName)")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()

                Menu {
                    ForEach(WiFiRegulatoryDomain.allCases) { region in
                        Button {
                            selectedRegion = region
                        } label: {
                            HStack {
                                Text(region.title)
                                if region == selectedRegion {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "globe.asia.australia.fill")
                        Text(selectedRegion.shortTitle)
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(accentSoft)
                    .clipShape(Capsule())
                }
            }

            HStack {
                Text("协议")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()
                Text("左右滑动查看更多")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(WiFiProtocol.allCases) { wifiProtocol in
                        let selected = selectedProtocol == wifiProtocol
                        Button {
                            selectedProtocol = wifiProtocol
                        } label: {
                            VStack(spacing: 1) {
                                Text(wifiProtocol.shortTitle)
                                    .font(.caption.monospacedDigit().weight(.black))
                                Text(wifiProtocol.generation)
                                    .font(.system(size: 8, weight: .bold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(selected ? AppTheme.onAccent : AppTheme.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(selected ? accent : AppTheme.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(wifiProtocol.title)，\(wifiProtocol.generation)")
                    }
                }
            }

            Picker(
                "Wi‑Fi 频段",
                selection: Binding(
                    get: { selectedBand },
                    set: { selectedBand = $0 }
                )
            ) {
                ForEach(protocolBands) { band in
                    Text(band.shortTitle).tag(band)
                }
            }
            .pickerStyle(.segmented)
            .tint(accent)

            HStack(spacing: 0) {
                metric(
                    value: "\(availablePrimaryChannels.count)",
                    label: "可用 20 MHz 主信道"
                )
                divider
                metric(
                    value: supportedWidths.last?.title ?? "—",
                    label: "\(selectedProtocol.shortTitle) 最大频宽"
                )
                divider
                metric(
                    value: spectrumRange,
                    label: selectedBand.title
                )
            }

            HStack(spacing: 9) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(accent)
                Text(selectedProtocol.channelizationNote)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(accentSoft)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .appCard()
    }

    private var converterCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionHeader(
                title: "信道 ↔ 中心频率",
                subtitle: selectedBand.formula,
                icon: "arrow.left.arrow.right"
            )

            HStack(spacing: 7) {
                ForEach(WiFiInputMode.allCases) { mode in
                    let selected = inputMode == mode
                    Button {
                        selectInputMode(mode)
                    } label: {
                        Text(mode.title)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(selected ? AppTheme.onAccent : AppTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background {
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(selected ? accent : AppTheme.elevatedSurface)
                            }
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 10) {
                TextField(
                    inputMode == .channel ? "例如 36 / 1 / 5" : "例如 5180 / 5955",
                    text: $input
                )
                .font(.title2.monospacedDigit().weight(.semibold))
                .keyboardType(inputMode == .channel ? .numberPad : .decimalPad)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($inputFocused)
                .submitLabel(.done)
                .onSubmit {
                    inputFocused = false
                }

                Button {
                    inputFocused = false
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(AppTheme.onAccent)
                        .frame(width: 46, height: 46)
                        .background(accent)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .accessibilityLabel("完成输入")
            }

            Label(
                "当前法规域：\(channelRangesText)",
                systemImage: "ruler"
            )
            .font(.caption2)
            .foregroundStyle(AppTheme.textSecondary)

            switch conversionResult {
            case let .success(conversion):
                conversionCard(conversion)
            case let .failure(error):
                Label(error.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(AppTheme.danger)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(11)
                    .background(AppTheme.dangerSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
        }
        .appCard()
    }

    private func conversionCard(_ conversion: WiFiChannelConversion) -> some View {
        let channel = conversion.channel
        let primaryOutput = conversion.inputMode == .channel
        let mainValue = primaryOutput
            ? ChannelFormatting.frequency(channel.centerFrequencyMHz)
            : "CH \(channel.number)"
        let mainLabel = primaryOutput ? "中心频率" : "20 MHz 主信道"
        let secondaryValue = primaryOutput
            ? "CH \(channel.number)"
            : ChannelFormatting.frequency(channel.centerFrequencyMHz)
        let secondaryLabel = primaryOutput ? "输入信道" : "输入中心频率"

        return VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(mainValue)
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.textPrimary)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                    Text(mainLabel)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(secondaryValue)
                        .font(.headline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(accent)
                        .minimumScaleFactor(0.75)
                    Text(secondaryLabel)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            if conversion.snapErrorMHz > 0.000_001 {
                Label(
                    "已吸附到最近合法主信道，误差 \(formattedDecimal(conversion.snapErrorMHz)) MHz",
                    systemImage: "arrow.trianglehead.merge"
                )
                .font(.caption)
                .foregroundStyle(AppTheme.warning)
            }

            FlowTagLayout(spacing: 7) {
                WiFiTag(title: conversion.role.title, tint: accent, background: accentSoft)
                if channel.requiresDFS {
                    WiFiTag(title: "DFS", tint: AppTheme.warning, background: AppTheme.warningSoft)
                }
                if channel.isPreferredScanningChannel {
                    WiFiTag(title: "PSC", tint: AppTheme.downlink, background: AppTheme.downlinkSoft)
                }
                if channel.band == .ghz6 {
                    WiFiTag(title: "AFC 规则", tint: AppTheme.violet, background: AppTheme.accentPinkSoft)
                }
                if channel.isLegacyOnly {
                    WiFiTag(title: "802.11b", tint: AppTheme.danger, background: AppTheme.dangerSoft)
                }
                if channel.isRegionalExtension {
                    WiFiTag(title: "地区专用", tint: AppTheme.warning, background: AppTheme.warningSoft)
                }
            }

            if let note = channel.note {
                Label(note, systemImage: "info.circle.fill")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.elevatedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if conversion.overlappingPrimaryChannels.isEmpty == false {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("2.4 GHz 同频重叠")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text("\(conversion.overlappingPrimaryChannels.count) 个")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(AppTheme.warning)
                    }
                    Text(
                        conversion.overlappingPrimaryChannels
                            .map { "CH\($0.number)" }
                            .joined(separator: " · ")
                    )
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                    Text("这些 20 MHz 信道频谱相互交叠，不能同时视为独立干净信道。")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .padding(10)
                .background(AppTheme.warningSoft)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }

            HStack {
                Button {
                    copyConversion(conversion)
                } label: {
                    Label(
                        copiedMessage == "conversion" ? "已复制" : "复制结果",
                        systemImage: copiedMessage == "conversion" ? "checkmark" : "doc.on.doc"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(accent)

                if channel.isPrimary20 {
                    Button {
                        selectedWidth = selectedBand.defaultWidth
                        selectedPlanID = nil
                    } label: {
                        Label("作为主信道", systemImage: "rectangle.split.3x1")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.violet)
                }
            }
        }
        .padding(15)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(accent)
                .frame(width: 3)
                .padding(.vertical, 16)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppTheme.divider.opacity(0.8), lineWidth: 1)
        }
    }

    private var wideChannelCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionHeader(
                title: "宽信道规划",
                subtitle: "\(selectedProtocol.title) 支持的频宽、中心信道和成员信道",
                icon: "rectangle.split.3x1"
            )

            HStack(spacing: 6) {
                ForEach(supportedWidths) { width in
                    let selected = selectedWidth == width
                    Button {
                        selectedWidth = width
                        selectedPlanID = nil
                    } label: {
                        Text(width.compactTitle)
                            .font(.caption2.monospacedDigit().weight(.bold))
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

            Text("\(selectedProtocol.title) · \(selectedWidth.generationNote)")
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)

            switch conversionResult {
            case let .failure(error):
                Label(error.localizedDescription, systemImage: "rectangle.badge.xmark")
                    .font(.caption)
                    .foregroundStyle(AppTheme.warning)
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.warningSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            case let .success(conversion):
                if conversion.channel.isPrimary20 == false {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(
                            "CH \(conversion.channel.number) 是 \(conversion.role.title)，不是 20 MHz 主信道。",
                            systemImage: "info.circle.fill"
                        )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.warning)
                        Text("宽带规划需要例如 5 GHz CH36 或 6 GHz CH5 这样的主信道号。")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.warningSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                } else if availablePlans.isEmpty {
                    EmptyStateView(
                        icon: "rectangle.split.3x1",
                        title: "没有可容纳的宽信道",
                        message: "当前主信道靠近频段边缘，或所需成员信道未在当前法规域全部开放。"
                    )
                    .padding(.vertical, -12)
                } else {
                    if availablePlans.count > 1 {
                        planSelector
                    }
                    if let plan = activePlan {
                        planResult(plan)
                    }
                }
            }
        }
        .appCard()
    }

    private var planSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(availablePlans) { plan in
                    let selected = plan.id == activePlan?.id
                    Button {
                        selectedPlanID = plan.id
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(planTitle(plan))
                                .font(.caption.weight(.bold))
                            Text(ChannelFormatting.frequency(plan.centerFrequencyMHz))
                                .font(.caption2.monospacedDigit())
                        }
                        .foregroundStyle(selected ? AppTheme.onAccent : AppTheme.textPrimary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(selected ? accent : AppTheme.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func planResult(_ plan: WiFiWideChannelPlan) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(planTitle(plan))
                        .font(.system(size: 29, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("中心信道 · \(ChannelFormatting.frequency(plan.centerFrequencyMHz))")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Text(plan.width.compactTitle)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(accentSoft)
                    .clipShape(Capsule())
            }

            HStack(spacing: 8) {
                rangeMetric(
                    title: "实际占用",
                    value: "\(formattedDecimal(plan.occupiedLowerMHz))–\(formattedDecimal(plan.occupiedUpperMHz)) MHz"
                )
                rangeMetric(
                    title: "成员主信道",
                    value: "\(plan.memberChannels.count) 个"
                )
            }

            VStack(alignment: .leading, spacing: 7) {
                Text("包含的 20 MHz 主信道")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                FlowTagLayout(spacing: 6) {
                    ForEach(plan.memberChannels) { channel in
                        WiFiTag(
                            title: "CH\(channel.number)",
                            tint: channel.requiresDFS ? AppTheme.warning : accent,
                            background: channel.requiresDFS
                                ? AppTheme.warningSoft
                                : AppTheme.elevatedSurface
                        )
                    }
                }
            }

            FlowTagLayout(spacing: 7) {
                if plan.requiresDFS {
                    WiFiTag(title: "含 DFS 信道", tint: AppTheme.warning, background: AppTheme.warningSoft)
                }
                if plan.containsPreferredScanningChannel {
                    WiFiTag(title: "包含 PSC", tint: AppTheme.downlink, background: AppTheme.downlinkSoft)
                }
                if plan.band == .ghz6 {
                    WiFiTag(title: "6 GHz 规则", tint: AppTheme.violet, background: AppTheme.accentPinkSoft)
                }
            }

            Text(planNote(plan))
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            Button {
                copyPlan(plan)
            } label: {
                Label(
                    copiedMessage == plan.id ? "已复制" : "复制规划结果",
                    systemImage: copiedMessage == plan.id ? "checkmark" : "doc.on.doc"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(accent)
        }
        .padding(15)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppTheme.divider.opacity(0.85), lineWidth: 1)
        }
    }

    private var protocolTestsCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                sectionHeader(
                    title: "协议测试指标",
                    subtitle: "\(selectedProtocol.title) · \(selectedBand.title)",
                    icon: "testtube.2"
                )
                Spacer()
                Text("\(applicableTests.count)")
                    .font(.title3.monospacedDigit().weight(.black))
                    .foregroundStyle(accent)
            }

            ForEach(Array(applicableTests.prefix(3))) { test in
                NavigationLink {
                    WiFiTestDetailView(
                        model: model,
                        indicator: test,
                        wifiProtocol: selectedProtocol,
                        band: selectedBand,
                        width: selectedWidth
                    )
                } label: {
                    HStack(spacing: 11) {
                        Image(systemName: test.category.icon)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(testCategoryColor(test.category))
                            .frame(width: 32, height: 32)
                            .background(testCategoryColor(test.category).opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(test.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(test.category.title)
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                        if test.calculator != nil {
                            Image(systemName: "function")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.violet)
                        }
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .padding(.vertical, 3)
                }
                .buttonStyle(.plain)
            }

            NavigationLink {
                WiFiTestListView(
                    model: model,
                    wifiProtocol: selectedProtocol,
                    band: selectedBand,
                    width: selectedWidth
                )
            } label: {
                Label("查看全部 \(applicableTests.count) 项指标", systemImage: "list.bullet.rectangle")
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.bordered)
            .tint(accent)
        }
        .appCard()
    }

    private var referenceLinks: some View {
        VStack(spacing: 10) {
            NavigationLink {
                WiFiChannelAtlasView(
                    initialBand: selectedBand,
                    initialRegion: selectedRegion,
                    initialWidth: selectedWidth,
                    wifiProtocol: selectedProtocol
                ) { plan in
                    if selectedBand == plan.band {
                        applyAtlasPlan(plan)
                    } else {
                        pendingAtlasPlan = plan
                        selectedBand = plan.band
                    }
                }
            } label: {
                referenceRow(
                    title: "完整信道表",
                    subtitle: "20 MHz 主信道、宽信道中心编号、DFS / PSC",
                    icon: "tablecells"
                )
            }
            .buttonStyle(.plain)

            NavigationLink {
                WiFiProtocolCatalogView(
                    model: model,
                    initialProtocol: selectedProtocol
                )
            } label: {
                referenceRow(
                    title: "802.11 协议能力表",
                    subtitle: "按协议查看频段、频宽、PHY、测试指标与本地协议",
                    icon: "books.vertical.fill"
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var complianceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.shield.fill")
                    .foregroundStyle(AppTheme.warning)
                VStack(alignment: .leading, spacing: 4) {
                    Text("法规域是规划辅助，不是发射许可")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(selectedRegion.disclaimer)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            Divider()
                .overlay(AppTheme.divider)

            VStack(alignment: .leading, spacing: 5) {
                Text("计算口径")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("协议能力、信道中心和宽信道成员按对应 IEEE 802.11 PHY 推导；测试门限、DFS、AFC、室内外、EIRP 与客户设备认证必须回到协议原文、当地法规和产品认证资料。")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
                Text("数据核对日期：2026-11-19 · 全程离线计算")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.warningSoft)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func configureForProtocol(_ wifiProtocol: WiFiProtocol) {
        let band = wifiProtocol.supportedBands.contains(selectedBand)
            ? selectedBand
            : (wifiProtocol.supportedBands.first ?? .ghz5)
        selectedBand = band
        selectedWidth = wifiProtocol.defaultWidth(in: band)
        selectedPlanID = nil
        inputMode = .channel
        input = engine.availablePrimaryChannels(
            in: band,
            region: selectedRegion
        ).first.map { String($0.number) } ?? ""
    }

    private func configureForBand(_ band: WiFiBand) {
        guard selectedProtocol.supports(band) else { return }
        if selectedProtocol.supportedWidths(in: band).contains(selectedWidth) == false {
            selectedWidth = selectedProtocol.defaultWidth(in: band)
        }
        selectedPlanID = nil
        inputMode = .channel
        input = engine.availablePrimaryChannels(
            in: band,
            region: selectedRegion
        ).first.map { String($0.number) } ?? ""
    }

    private func applyAtlasPlan(_ plan: WiFiWideChannelPlan) {
        guard let primary = plan.memberChannels.first else { return }
        selectedBand = plan.band
        inputMode = .channel
        input = String(primary.number)
        selectedWidth = plan.width
        selectedPlanID = plan.id
    }

    private func syncInputToRegion() {
        selectedPlanID = nil
        guard case let .success(conversion) = conversionResult,
              availablePrimaryChannels.contains(where: {
                  $0.number == conversion.channel.number
              }) else {
            input = availablePrimaryChannels.first.map { String($0.number) } ?? ""
            return
        }
    }

    private func selectInputMode(_ mode: WiFiInputMode) {
        guard mode != inputMode else { return }
        if case let .success(conversion) = conversionResult {
            switch mode {
            case .channel:
                input = String(conversion.channel.number)
            case .frequency:
                input = formattedDecimal(conversion.channel.centerFrequencyMHz)
            }
        }
        inputMode = mode
        selectedPlanID = nil
    }

    private func copyConversion(_ conversion: WiFiChannelConversion) {
        UIPasteboard.general.string = [
            "\(selectedProtocol.title) · Wi‑Fi \(selectedBand.title) · \(selectedRegion.title)",
            "输入：\(conversion.requestedValue) \(inputMode == .channel ? "信道" : "MHz")",
            "信道：CH \(conversion.channel.number) · \(conversion.role.title)",
            "中心频率：\(formattedDecimal(conversion.channel.centerFrequencyMHz)) MHz",
            conversion.channel.requiresDFS ? "通常需要 DFS" : nil,
            conversion.channel.isPreferredScanningChannel ? "6 GHz PSC" : nil
        ]
        .compactMap { $0 }
        .joined(separator: "\n")
        showCopied("conversion")
    }

    private func copyPlan(_ plan: WiFiWideChannelPlan) {
        UIPasteboard.general.string = [
            "\(selectedProtocol.title) · Wi‑Fi \(plan.band.title) · \(plan.width.title)",
            "中心：\(planTitle(plan)) · \(formattedDecimal(plan.centerFrequencyMHz)) MHz",
            "占用：\(formattedDecimal(plan.occupiedLowerMHz))–\(formattedDecimal(plan.occupiedUpperMHz)) MHz",
            "成员：\(plan.primaryChannelNumbers.map { "CH\($0)" }.joined(separator: " / "))",
            plan.requiresDFS ? "包含 DFS 信道" : nil,
            plan.containsPreferredScanningChannel ? "包含 6 GHz PSC" : nil
        ]
        .compactMap { $0 }
        .joined(separator: "\n")
        showCopied(plan.id)
    }

    private func showCopied(_ value: String) {
        copiedMessage = value
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if copiedMessage == value {
                copiedMessage = nil
            }
        }
    }

    private var channelRangesText: String {
        guard availablePrimaryChannels.isEmpty == false else { return "无可用信道" }
        let numbers = availablePrimaryChannels.map(\.number)
        var ranges: [String] = []
        var start = numbers[0]
        var previous = numbers[0]

        for number in numbers.dropFirst() {
            if number - previous == 4 {
                previous = number
                continue
            }
            ranges.append(rangeTitle(start: start, end: previous))
            start = number
            previous = number
        }
        ranges.append(rangeTitle(start: start, end: previous))
        return ranges.joined(separator: " / ")
    }

    private var spectrumRange: String {
        let lower = selectedBand.spectrumLowerMHz / 1_000
        let upper = selectedBand.spectrumUpperMHz / 1_000
        return "\(formattedDecimal(lower))–\(formattedDecimal(upper))G"
    }

    private func rangeTitle(start: Int, end: Int) -> String {
        start == end ? "CH\(start)" : "CH\(start)–\(end)"
    }

    private func planTitle(_ plan: WiFiWideChannelPlan) -> String {
        guard let channel = plan.centerChannelNumber else {
            return "\(formattedDecimal(plan.centerFrequencyMHz)) MHz"
        }
        return "CH \(channel)"
    }

    private func planNote(_ plan: WiFiWideChannelPlan) -> String {
        switch plan.width {
        case .mhz20:
            return "主信道本身即 20 MHz 信道。"
        case .mhz40:
            if plan.band == .ghz2_4 {
                return "2.4 GHz 的 40 MHz 会同时占用两个相邻 20 MHz 信道，并与附近多个窄信道重叠。"
            }
            return "40 MHz 由两个连续 20 MHz 主信道组成；AP 还必须协商主 20 MHz 与次 20 MHz 位置。"
        case .mhz80:
            return "80 MHz 由四个连续 20 MHz 信道组成；在 6 GHz 中建议先检查是否包含 PSC。"
        case .mhz160:
            return "160 MHz 对连续空闲频谱要求很高，DFS、雷达事件和邻区负载都会影响可用性。"
        case .mhz320:
            return "320 MHz 仅属于 Wi-Fi 7 高频宽能力；不同国家的可用连续频谱和规则差异很大。"
        case .mhz2160:
            return "60 GHz 使用 2.16 GHz 宽信道，传播损耗高，通常用于短距离高吞吐链路。"
        }
    }

    private func sectionHeader(
        title: String,
        subtitle: String,
        icon: String
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(accent)
                .frame(width: 34, height: 34)
                .background(accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func metric(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var divider: some View {
        Divider()
            .overlay(AppTheme.divider)
            .frame(height: 34)
            .padding(.horizontal, 9)
    }

    private func rangeMetric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(AppTheme.elevatedSurface)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func referenceRow(
        title: String,
        subtitle: String,
        icon: String
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(accent)
                .frame(width: 40, height: 40)
                .background(accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(AppTheme.divider.opacity(0.85), lineWidth: 1)
        }
    }

    private func formattedDecimal(_ value: Double) -> String {
        var text = String(format: "%.6f", value)
        while text.last == "0" { text.removeLast() }
        if text.last == "." { text.removeLast() }
        return text
    }
}

private struct WiFiChannelAtlasView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selectedBand: WiFiBand
    @State private var selectedRegion: WiFiRegulatoryDomain
    @State private var selectedWidth: WiFiChannelWidth
    @State private var searchText = ""

    let wifiProtocol: WiFiProtocol
    let onSelect: (WiFiWideChannelPlan) -> Void

    private let engine = WiFiChannelEngine()

    init(
        initialBand: WiFiBand,
        initialRegion: WiFiRegulatoryDomain,
        initialWidth: WiFiChannelWidth,
        wifiProtocol: WiFiProtocol,
        onSelect: @escaping (WiFiWideChannelPlan) -> Void
    ) {
        self.wifiProtocol = wifiProtocol
        _selectedBand = State(initialValue: initialBand)
        _selectedRegion = State(initialValue: initialRegion)
        _selectedWidth = State(
            initialValue: wifiProtocol.supportedWidths(in: initialBand).contains(initialWidth)
                ? initialWidth
                : wifiProtocol.defaultWidth(in: initialBand)
        )
        self.onSelect = onSelect
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                filtersCard

                if visiblePlans.isEmpty {
                    EmptyStateView(
                        icon: "magnifyingglass",
                        title: "没有匹配信道",
                        message: "尝试切换频宽、法规域或清空搜索条件。"
                    )
                } else {
                    ForEach(visiblePlans) { plan in
                        atlasRow(plan)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .signalBackground()
        .navigationTitle("\(wifiProtocol.shortTitle) 信道表")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "信道号或频率")
        .onChange(of: selectedBand) { _, band in
            if wifiProtocol.supportedWidths(in: band).contains(selectedWidth) == false {
                selectedWidth = wifiProtocol.defaultWidth(in: band)
            }
        }
    }

    private var filtersCard: some View {
        VStack(spacing: 12) {
            Picker("频段", selection: $selectedBand) {
                ForEach(wifiProtocol.supportedBands) { band in
                    Text(band.shortTitle).tag(band)
                }
            }
            .pickerStyle(.segmented)

            HStack {
                Menu {
                    ForEach(WiFiRegulatoryDomain.allCases) { region in
                        Button {
                            selectedRegion = region
                        } label: {
                            HStack {
                                Text(region.title)
                                if region == selectedRegion {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Label(selectedRegion.title, systemImage: "globe.asia.australia")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(AppTheme.accentSoft)
                        .clipShape(Capsule())
                }
                Spacer()
                Text("\(visiblePlans.count) 项")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            HStack(spacing: 6) {
                ForEach(wifiProtocol.supportedWidths(in: selectedBand)) { width in
                    let selected = width == selectedWidth
                    Button {
                        selectedWidth = width
                    } label: {
                        Text(width.compactTitle)
                            .font(.caption2.monospacedDigit().weight(.bold))
                            .foregroundStyle(selected ? AppTheme.onAccent : AppTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(selected ? AppTheme.accent : AppTheme.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(regionNote)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .appCard()
    }

    private var allPlans: [WiFiWideChannelPlan] {
        engine.wideChannelPlans(
            for: selectedBand,
            width: selectedWidth,
            region: selectedRegion
        )
    }

    private var visiblePlans: [WiFiWideChannelPlan] {
        let query = searchText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard query.isEmpty == false else { return allPlans }

        return allPlans.filter { plan in
            let values = [
                plan.centerChannelNumber.map(String.init),
                formattedDecimal(plan.centerFrequencyMHz),
                formattedDecimal(plan.centerFrequencyMHz / 1_000),
                plan.primaryChannelNumbers.map(String.init).joined(separator: " ")
            ]
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()
            return values.contains(query.lowercased())
        }
    }

    private var regionNote: String {
        let protocolNote = "\(wifiProtocol.title) 支持 "
            + wifiProtocol.supportedWidths.map(\.compactTitle).joined(separator: " / ")
            + "。"
        if selectedRegion == .global {
            return "\(protocolNote) 标准全集；点击一行会返回计算页。"
        }
        return "\(protocolNote) 按 \(selectedRegion.title) 常见规划过滤。"
    }

    private func atlasRow(_ plan: WiFiWideChannelPlan) -> some View {
        Button {
            onSelect(plan)
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(plan.centerChannelNumber.map { "CH \($0)" } ?? "中心")
                        .font(.title3.monospacedDigit().weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text(ChannelFormatting.frequency(plan.centerFrequencyMHz))
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(rowAccent)
                }

                Text(
                    "\(formattedDecimal(plan.occupiedLowerMHz))–\(formattedDecimal(plan.occupiedUpperMHz)) MHz"
                )
                .font(.caption.monospacedDigit())
                .foregroundStyle(AppTheme.textSecondary)

                HStack(spacing: 6) {
                    ForEach(Array(plan.memberChannels.prefix(8))) { channel in
                        Text("CH\(channel.number)")
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .foregroundStyle(channel.requiresDFS ? AppTheme.warning : rowAccent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(
                                channel.requiresDFS
                                    ? AppTheme.warningSoft
                                    : AppTheme.elevatedSurface
                            )
                            .clipShape(Capsule())
                    }
                    if plan.memberChannels.count > 8 {
                        Text("+\(plan.memberChannels.count - 8)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }

                HStack(spacing: 6) {
                    if plan.requiresDFS {
                        atlasTag("DFS", color: AppTheme.warning)
                    }
                    if plan.containsPreferredScanningChannel {
                        atlasTag("PSC", color: AppTheme.downlink)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.left")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(AppTheme.divider.opacity(0.85), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    private var rowAccent: Color {
        switch selectedBand {
        case .ghz2_4: AppTheme.warning
        case .ghz5: AppTheme.accent
        case .ghz6: AppTheme.violet
        case .ghz60: AppTheme.downlink
        }
    }

    private func atlasTag(_ title: String, color: Color) -> some View {
        Text(title)
            .font(.caption2.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }

    private func formattedDecimal(_ value: Double) -> String {
        var text = String(format: "%.6f", value)
        while text.last == "0" { text.removeLast() }
        if text.last == "." { text.removeLast() }
        return text
    }
}

private struct WiFiTag: View {
    let title: String
    let tint: Color
    let background: Color

    var body: some View {
        Text(title)
            .font(.caption2.weight(.bold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(background)
            .clipShape(Capsule())
    }
}

private struct FlowTagLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var rowWidth: CGFloat = 0
        var totalHeight: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let nextWidth = rowWidth == 0 ? size.width : rowWidth + spacing + size.width
            if nextWidth > maxWidth, rowWidth > 0 {
                totalHeight += rowHeight + spacing
                rowWidth = size.width
                rowHeight = size.height
            } else {
                rowWidth = nextWidth
                rowHeight = max(rowHeight, size.height)
            }
        }
        return CGSize(width: proposal.width ?? rowWidth, height: totalHeight + rowHeight)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(size)
            )
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
