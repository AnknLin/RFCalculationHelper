import SwiftUI
import UniformTypeIdentifiers

struct WiFiTestListView: View {
    @Bindable var model: AppModel
    let wifiProtocol: WiFiProtocol
    let band: WiFiBand
    let width: WiFiChannelWidth

    @State private var selectedCategory: WiFiTestCategory?
    @State private var searchText = ""

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                contextCard
                categorySelector

                if filteredTests.isEmpty {
                    EmptyStateView(
                        icon: "testtube.2",
                        title: "没有匹配指标",
                        message: "换一个分类或清空搜索词。"
                    )
                    .appCard()
                } else {
                    ForEach(filteredTests) { test in
                        NavigationLink {
                            WiFiTestDetailView(
                                model: model,
                                indicator: test,
                                wifiProtocol: wifiProtocol,
                                band: band,
                                width: width
                            )
                        } label: {
                            testRow(test)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .signalBackground()
        .navigationTitle("Wi‑Fi 测试指标")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "指标、测试条件或关键词")
    }

    private var contextCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(wifiProtocol.title) · \(wifiProtocol.generation)")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("\(band.title) · \(width.title)")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Text("\(filteredTests.count) 项")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(AppTheme.accentSoft)
                    .clipShape(Capsule())
            }

            Text("指标会按协议、频段与频宽筛选；详情页可跳转本地 IEEE 802.11 PDF 的关键文字。")
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .appCard()
    }

    private var categorySelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                categoryButton(title: "全部", category: nil)
                ForEach(WiFiTestCategory.allCases) { category in
                    categoryButton(title: category.title, category: category)
                }
            }
        }
    }

    private var allTests: [WiFiTestIndicator] {
        WiFiTestCatalog.items(for: wifiProtocol, band: band)
    }

    private var filteredTests: [WiFiTestIndicator] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return allTests.filter { test in
            let matchesCategory = selectedCategory == nil || selectedCategory == test.category
            let matchesSearch = query.isEmpty
                || test.title.localizedCaseInsensitiveContains(query)
                || test.summary.localizedCaseInsensitiveContains(query)
                || test.metrics.contains {
                    $0.name.localizedCaseInsensitiveContains(query)
                }
            return matchesCategory && matchesSearch
        }
    }

    private func categoryButton(
        title: String,
        category: WiFiTestCategory?
    ) -> some View {
        let selected = selectedCategory == category
        return Button {
            selectedCategory = category
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(selected ? AppTheme.onAccent : AppTheme.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(selected ? AppTheme.accent : AppTheme.elevatedSurface)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func testRow(_ test: WiFiTestIndicator) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: test.category.icon)
                .font(.headline)
                .foregroundStyle(AppTheme.accent)
                .frame(width: 38, height: 38)
                .background(AppTheme.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(test.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    if test.calculator != nil {
                        Image(systemName: "function")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.violet)
                    }
                }
                Text(test.category.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                Text(test.summary)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(2)
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .appCard()
    }
}

struct WiFiTestDetailView: View {
    @Bindable var model: AppModel
    let indicator: WiFiTestIndicator
    let wifiProtocol: WiFiProtocol
    let band: WiFiBand
    let width: WiFiChannelWidth

    @State private var showingImporter = false
    @State private var isImporting = false
    @State private var editingDocument: ProtocolDocument?
    @State private var openAfterMetadata = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                conditionsCard
                metricsCard
                if indicator.calculator != nil {
                    calculatorCard
                }
                sourceCard
                disclaimerCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .signalBackground()
        .navigationTitle(indicator.title)
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.pdf]
        ) { result in
            handleImport(result)
        }
        .sheet(item: $editingDocument, onDismiss: finishMetadataEdit) { document in
            ProtocolMetadataEditorView(document: document) { updated in
                model.protocolLibrary.update(updated)
            }
        }
        .alert(
            "本地协议操作失败",
            isPresented: errorAlertBinding
        ) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(model.protocolLibrary.errorMessage ?? "未知错误")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(indicator.category.title, systemImage: indicator.category.icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.accent)
                Spacer()
                Text(wifiProtocol.title)
                    .font(.caption.monospaced().weight(.bold))
                    .foregroundStyle(AppTheme.violet)
            }

            Text(indicator.title)
                .font(.title.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
            Text(indicator.summary)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            Divider()
                .overlay(AppTheme.divider)

            HStack(spacing: 8) {
                headerTag(wifiProtocol.generation)
                headerTag(band.title)
                headerTag(width.title)
            }
        }
        .appCard()
    }

    private var conditionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("测试条件", icon: "slider.horizontal.3")
            ForEach(indicator.conditions) { condition in
                HStack(alignment: .top) {
                    Text(condition.name)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Text(condition.value)
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(AppTheme.textPrimary)
                }
                .font(.subheadline)
                if condition.id != indicator.conditions.last?.id {
                    Divider().overlay(AppTheme.divider)
                }
            }
        }
        .appCard()
    }

    private var metricsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("指标与判定口径", icon: "ruler")

            if let evmReference = wifiProtocol.highestOrderEVMReference,
               indicator.id == "tx.evm" {
                Label(
                    "\(wifiProtocol.title) 最高阶调制参考：\(evmReference)",
                    systemImage: "scope"
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.accent)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            ForEach(indicator.metrics) { metric in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(metric.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text(metric.value)
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(AppTheme.accent)
                            .multilineTextAlignment(.trailing)
                    }
                    if let formula = metric.formula {
                        Text(formula)
                            .font(.caption.monospaced())
                            .foregroundStyle(AppTheme.textPrimary)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppTheme.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    if let note = metric.note {
                        Text(note)
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                if metric.id != indicator.metrics.last?.id {
                    Divider().overlay(AppTheme.divider)
                }
            }
        }
        .appCard()
    }

    @ViewBuilder
    private var calculatorCard: some View {
        switch indicator.calculator {
        case .eirp:
            WiFiEIRPCalculator()
        case .psd:
            WiFiPSDCalculator(powerDbm: 20, bandwidthMHz: Double(width.rawValue))
        case .evm:
            WiFiEVMCalculator()
        case .frequencyTolerance:
            WiFiCFOCalculator(
                centerFrequencyMHz: band.spectrumLowerMHz + Double(width.rawValue) / 2
            )
        case .sensitivity:
            WiFiSensitivityCalculator(bandwidthMHz: Double(width.rawValue))
        case nil:
            EmptyView()
        }
    }

    private var sourceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("协议原文定位", icon: "doc.text.magnifyingglass")

            VStack(alignment: .leading, spacing: 4) {
                Text(source.specification)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("\(wifiProtocol.phyName) · \(source.clause)")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                Text("定位关键词：\(source.anchorText ?? indicator.title)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(AppTheme.accent)
            }

            Button {
                accessProtocol()
            } label: {
                if isImporting {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("正在导入并定位…")
                    }
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                } else {
                    Label(
                        localDocument == nil ? "导入 IEEE PDF 并定位" : "定位本地协议原文",
                        systemImage: "arrow.up.forward.app"
                    )
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
            .disabled(isImporting)

            HStack(spacing: 8) {
                NavigationLink {
                    ProtocolLibraryView(model: model)
                } label: {
                    Label("本地协议库", systemImage: "externaldrive")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                }
                .buttonStyle(.bordered)
                .tint(AppTheme.downlink)

                if let url = URL(string: wifiProtocol.sourceURL) {
                    Link(destination: url) {
                        Label("IEEE 页面", systemImage: "arrow.up.forward.square")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.violet)
                }
            }

            Text(localDocument == nil ? "尚未导入该协议版本 PDF" : "本地版本：\(localDocument?.version ?? "")")
                .font(.caption2)
                .foregroundStyle(localDocument == nil ? AppTheme.warning : AppTheme.downlink)
        }
        .appCard()
    }

    private var disclaimerCard: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(AppTheme.warning)
            Text(indicator.note)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(14)
        .background(AppTheme.warningSoft)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var source: SourceReference {
        indicator.source(for: wifiProtocol)
    }

    private var localDocument: ProtocolDocument? {
        model.protocolLibrary.bestDocument(for: source)
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { model.protocolLibrary.errorMessage != nil },
            set: { showing in
                if showing == false {
                    model.protocolLibrary.errorMessage = nil
                }
            }
        )
    }

    private func accessProtocol() {
        guard localDocument == nil else {
            model.openProtocol(source: source)
            return
        }
        showingImporter = true
    }

    private func handleImport(_ result: Result<URL, Error>) {
        switch result {
        case let .success(url):
            Task { @MainActor in
                isImporting = true
                defer { isImporting = false }

                do {
                    let document = try await model.protocolLibrary.importPDF(from: url)
                    if model.protocolLibrary.bestDocument(for: source)?.id == document.id {
                        model.openProtocol(source: source)
                    } else {
                        openAfterMetadata = true
                        editingDocument = document
                    }
                } catch {
                    model.protocolLibrary.errorMessage = error.localizedDescription
                }
            }
        case .failure:
            break
        }
    }

    private func finishMetadataEdit() {
        guard openAfterMetadata else { return }
        openAfterMetadata = false
        model.openProtocol(source: source)
    }

    private func sectionTitle(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.headline)
            .foregroundStyle(AppTheme.textPrimary)
    }

    private func headerTag(_ title: String) -> some View {
        Text(title)
            .font(.caption2.monospacedDigit().weight(.semibold))
            .foregroundStyle(AppTheme.accent)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(AppTheme.accentSoft)
            .clipShape(Capsule())
    }
}

private struct WiFiEIRPCalculator: View {
    @State private var power = "20"
    @State private var gain = "3"
    @State private var loss = "1"

    private let engine = WiFiMeasurementEngine()

    var body: some View {
        WiFiCalculatorCard(
            title: "EIRP 快速计算",
            subtitle: "传导功率 + 天线增益 − 线损"
        ) {
            field("传导功率 dBm", text: $power)
            field("天线增益 dBi", text: $gain)
            field("线损 dB", text: $loss)

            if let result {
                resultRow("EIRP", "\(format(result)) dBm")
                resultRow("等效功率", "\(format(pow(10, result / 10))) mW")
            } else {
                invalidRow
            }
        }
    }

    private var result: Double? {
        guard let p = value(power), let g = value(gain), let l = value(loss) else {
            return nil
        }
        return engine.eirpDbm(conductedPowerDbm: p, antennaGainDbi: g, cableLossDb: l)
    }
}

private struct WiFiPSDCalculator: View {
    @State private var power: String
    let bandwidthMHz: Double

    private let engine = WiFiMeasurementEngine()
    private let calculatorBandwidth: Double

    init(powerDbm: Double, bandwidthMHz: Double) {
        _power = State(initialValue: format(powerDbm))
        self.bandwidthMHz = bandwidthMHz
        calculatorBandwidth = bandwidthMHz
    }

    var body: some View {
        WiFiCalculatorCard(
            title: "PSD 快速计算",
            subtitle: "\(format(bandwidthMHz)) MHz 信道内的平均功率谱密度"
        ) {
            field("总功率 dBm", text: $power)
            resultRow("带宽", "\(format(bandwidthMHz)) MHz")

            if let result = try? engine.powerSpectralDensityDbmPerMHz(
                powerDbm: value(power) ?? .nan,
                bandwidthMHz: calculatorBandwidth
            ), result.isFinite {
                resultRow("PSD", "\(format(result)) dBm/MHz")
            } else {
                invalidRow
            }
        }
    }
}

private struct WiFiEVMCalculator: View {
    @State private var evmPercent = "3.16"

    private let engine = WiFiMeasurementEngine()

    var body: some View {
        WiFiCalculatorCard(
            title: "EVM 快速换算",
            subtitle: "RMS 百分比与 dB 相互换算"
        ) {
            field("RMS EVM %", text: $evmPercent)
            if let percent = value(evmPercent),
               let result = try? engine.evmDb(percentRMS: percent) {
                resultRow("RMS EVM", "\(format(result)) dB")
            } else {
                invalidRow
            }
        }
    }
}

private struct WiFiCFOCalculator: View {
    @State private var centerFrequency: String
    @State private var ppm = "20"
    let initialCenterFrequencyMHz: Double

    private let engine = WiFiMeasurementEngine()

    init(centerFrequencyMHz: Double) {
        initialCenterFrequencyMHz = centerFrequencyMHz
        _centerFrequency = State(initialValue: format(centerFrequencyMHz))
    }

    var body: some View {
        WiFiCalculatorCard(
            title: "频偏快速计算",
            subtitle: "Δf = 中心频率 × ppm × 10⁻⁶"
        ) {
            field("中心频率 MHz", text: $centerFrequency)
            field("允许 ppm", text: $ppm)

            if let frequency = value(centerFrequency),
               frequency > 0,
               let tolerance = value(ppm),
               tolerance >= 0 {
                let result = engine.frequencyTolerance(
                    centerFrequencyMHz: frequency,
                    ppm: tolerance
                )
                resultRow("最大绝对频偏", "\(format(result.hz)) Hz")
                resultRow(
                    "允许范围",
                    "\(format(result.lowerMHz))–\(format(result.upperMHz)) MHz"
                )
            } else {
                invalidRow
            }
        }
    }
}

private struct WiFiSensitivityCalculator: View {
    @State private var noiseFigure = "7"
    @State private var requiredSNR = "25"
    let bandwidthMHz: Double

    private let engine = WiFiMeasurementEngine()

    var body: some View {
        WiFiCalculatorCard(
            title: "灵敏度预算",
            subtitle: "热噪声 + 噪声系数 + 所需 SNR"
        ) {
            resultRow("信道带宽", "\(format(bandwidthMHz)) MHz")
            field("噪声系数 NF dB", text: $noiseFigure)
            field("所需 SNR dB", text: $requiredSNR)

            if let thermal = try? engine.thermalNoiseDbm(bandwidthMHz: bandwidthMHz),
               let nf = value(noiseFigure),
               let snr = value(requiredSNR),
               let sensitivity = try? engine.sensitivityDbm(
                   bandwidthMHz: bandwidthMHz,
                   noiseFigureDb: nf,
                   requiredSNRDb: snr
               ) {
                resultRow("热噪声底", "\(format(thermal)) dBm")
                resultRow("预算灵敏度", "\(format(sensitivity)) dBm")
            } else {
                invalidRow
            }
        }
    }
}

private struct WiFiCalculatorCard<Content: View>: View {
    let title: String
    let subtitle: String
    let content: Content

    init(
        title: String,
        subtitle: String,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: "function")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
            content
        }
        .appCard()
    }
}

private func field(_ label: String, text: Binding<String>) -> some View {
    HStack {
        Text(label)
            .font(.caption)
            .foregroundStyle(AppTheme.textSecondary)
        Spacer()
        TextField(label, text: text)
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
            .font(.subheadline.monospacedDigit().weight(.semibold))
            .frame(maxWidth: 140)
    }
    .padding(9)
    .background(AppTheme.elevatedSurface)
    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
}

private func resultRow(_ label: String, _ value: String) -> some View {
    HStack {
        Text(label)
            .font(.caption2)
            .foregroundStyle(AppTheme.textSecondary)
        Spacer()
        Text(value)
            .font(.caption.monospacedDigit().weight(.bold))
            .foregroundStyle(AppTheme.accent)
    }
}

private var invalidRow: WiFiInvalidInputRow {
    WiFiInvalidInputRow()
}

private struct WiFiInvalidInputRow: View {
    var body: some View {
        Label("输入完整且有效的数值后显示结果", systemImage: "exclamationmark.circle")
            .font(.caption2)
            .foregroundStyle(AppTheme.warning)
    }
}

private func value(_ text: String) -> Double? {
    Double(
        text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
    )
}

private func format(_ value: Double) -> String {
    var text = String(format: "%.4f", value)
    while text.last == "0" { text.removeLast() }
    if text.last == "." { text.removeLast() }
    return text
}
