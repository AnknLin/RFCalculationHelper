import SwiftUI

struct WiFiProtocolCatalogView: View {
    @Bindable var model: AppModel
    @State private var selectedProtocol: WiFiProtocol

    init(model: AppModel, initialProtocol: WiFiProtocol) {
        self.model = model
        _selectedProtocol = State(initialValue: initialProtocol)
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                selectorCard
                capabilityCard
                testsCard
                protocolSourceCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .signalBackground()
        .navigationTitle("802.11 协议能力")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var selectorCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("选择协议")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            HStack {
                Text("按 IEEE 802.11 PHY 代际选择")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()
                Text("左右滑动")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(WiFiProtocol.allCases) { wifiProtocol in
                        let selected = wifiProtocol == selectedProtocol
                        Button {
                            selectedProtocol = wifiProtocol
                        } label: {
                            VStack(spacing: 2) {
                                Text(wifiProtocol.shortTitle)
                                    .font(.caption.monospacedDigit().weight(.black))
                                Text(wifiProtocol.generation)
                                    .font(.system(size: 8, weight: .bold))
                            }
                            .foregroundStyle(selected ? AppTheme.onAccent : AppTheme.textSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(selected ? AppTheme.accent : AppTheme.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .appCard()
    }

    private var capabilityCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(selectedProtocol.title)
                        .font(.title2.monospaced().weight(.black))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("\(selectedProtocol.generation) · \(selectedProtocol.phyName)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                }
                Spacer()
                Text(selectedProtocol.peakRate)
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(AppTheme.downlink)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(AppTheme.downlinkSoft)
                    .clipShape(Capsule())
            }

            capabilityRow(
                title: "支持频段",
                values: selectedProtocol.supportedBands.map(\.title)
            )
            capabilityRow(
                title: "信道频宽",
                values: [selectedProtocol.bandwidthDescription]
            )

            VStack(alignment: .leading, spacing: 5) {
                Text("调制与接入")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
                Text(selectedProtocol.modulation)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(selectedProtocol.features)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppTheme.elevatedSurface)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            Text(selectedProtocol.channelizationNote)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .appCard()
    }

    private var testsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("协议测试指标", systemImage: "testtube.2")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text("\(tests.count)")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(AppTheme.accent)
            }

            ForEach(tests) { test in
                NavigationLink {
                    WiFiTestDetailView(
                        model: model,
                        indicator: test,
                        wifiProtocol: selectedProtocol,
                        band: defaultBand,
                        width: selectedProtocol.defaultWidth(in: defaultBand)
                    )
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: test.category.icon)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.accent)
                            .frame(width: 30, height: 30)
                            .background(AppTheme.accentSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(test.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(test.summary)
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(1)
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

    private var protocolSourceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("协议与本地 PDF", systemImage: "doc.text.magnifyingglass")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            VStack(alignment: .leading, spacing: 3) {
                Text(selectedProtocol.sourceSpecification)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("测试指标会按该版本生成条文定位目标；导入本地 PDF 后可直接跳到关键文字。")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            HStack(spacing: 8) {
                NavigationLink {
                    ProtocolLibraryView(model: model)
                } label: {
                    Label(
                        localDocument == nil ? "导入协议 PDF" : "管理本地协议",
                        systemImage: "square.and.arrow.down"
                    )
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)

                if let url = URL(string: selectedProtocol.sourceURL) {
                    Link(destination: url) {
                        Label("IEEE 页面", systemImage: "arrow.up.forward.square")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.violet)
                }
            }

            Text(localDocument == nil ? "当前状态：尚未导入该版本 PDF" : "当前状态：\(localDocument?.displayName ?? "本地可用")")
                .font(.caption2)
                .foregroundStyle(localDocument == nil ? AppTheme.warning : AppTheme.downlink)
        }
        .appCard()
    }

    private var defaultBand: WiFiBand {
        selectedProtocol.supportedBands.first ?? .ghz5
    }

    private var tests: [WiFiTestIndicator] {
        WiFiTestCatalog.items.filter { test in
            selectedProtocol.supportedBands.contains {
                test.applies(to: selectedProtocol, band: $0)
            }
        }
    }

    private var localDocument: ProtocolDocument? {
        let source = selectedProtocol.sourceReference(
            id: "protocol-overview",
            clause: "PHY overview",
            anchorText: "PHY"
        )
        return model.protocolLibrary.bestDocument(for: source)
    }

    private func capabilityRow(title: String, values: [String]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(values, id: \.self) { value in
                        Text(value)
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .foregroundStyle(AppTheme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(AppTheme.accentSoft)
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.elevatedSurface)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}
