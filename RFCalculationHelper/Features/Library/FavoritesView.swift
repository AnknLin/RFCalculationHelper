import SwiftUI

struct FavoritesView: View {
    @Bindable var model: AppModel

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    themeCard
                    favoriteBandsCard
                    favoriteTestsCard
                    dataCard
                    aboutCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 110)
            }
            .signalBackground()
            .navigationTitle("收藏与设置")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var themeCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label("外观", systemImage: "circle.lefthalf.filled")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            HStack(spacing: 8) {
                ForEach(AppearancePreference.allCases) { appearance in
                    let selected = model.preferences.appearance == appearance
                    Button {
                        model.preferences.appearance = appearance
                    } label: {
                        VStack(spacing: 7) {
                            Image(systemName: appearance.icon)
                                .font(.title3)
                            Text(appearance.title)
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(selected ? AppTheme.onAccent : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(selected ? AppTheme.accent : AppTheme.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .appCard()
    }

    private var favoriteBandsCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Label("收藏频段", systemImage: "star.fill")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text("\(model.favoriteBands.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)
            }

            if model.favoriteBands.isEmpty {
                compactEmpty("在查询页点右上角星标收藏频段")
            } else {
                ForEach(model.favoriteBands) { band in
                    Button {
                        model.selectBand(band.id)
                        model.selectedTab = .query
                    } label: {
                        HStack(spacing: 12) {
                            Text(band.displayName)
                                .font(.headline.monospaced())
                                .foregroundStyle(AppTheme.accent)
                                .frame(width: 52, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(band.rat.title) · \(band.duplexMode.rawValue)")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text(ChannelFormatting.compactRange(band))
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .appCard()
    }

    private var favoriteTestsCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Label("收藏测试项", systemImage: "bookmark.fill")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text("\(model.favoriteTests.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)
            }

            if model.favoriteTests.isEmpty {
                compactEmpty("在规范详情页点右上角书签收藏测试项")
            } else {
                ForEach(model.favoriteTests) { test in
                    NavigationLink {
                        TestItemDetailView(model: model, test: test)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(test.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("\(test.rat.title) · \(test.category.title)")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .appCard()
    }

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Label("本地数据", systemImage: "internaldrive")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                ReviewStatusBadge(status: model.catalog.manifest.reviewStatus)
            }

            dataRow("数据版本", model.catalog.manifest.dataRelease)
            dataRow("发布日期", model.catalog.manifest.releasedAt)
            dataRow("频段", "\(model.catalog.bands.count) 个")
            dataRow("测试项", "\(model.catalog.tests.count) 个")
            dataRow("本地协议", "\(model.protocolLibrary.documents.count) 份")
            dataRow("内置规范索引", "\(model.protocolLibrary.references.count) 份")

            Text(model.catalog.manifest.disclaimer)
                .font(.caption)
                .foregroundStyle(AppTheme.warning)
                .padding(11)
                .background(AppTheme.warningSoft)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .appCard()
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("关于 RF计算小助手", systemImage: "info.circle")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            Text("版本 0.2.0 · 仅 iOS · 核心数据纯本地运行")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)

            Text("本工具用于工程查询与计算辅助，不替代授权 3GPP 原文、实验室 SOP、校准要求或正式测试判定。")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .appCard()
    }

    private func compactEmpty(_ text: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: "tray")
                .foregroundStyle(AppTheme.accent)
            Text(text)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(.vertical, 6)
    }

    private func dataRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(AppTheme.textSecondary)
            Spacer()
            Text(value.isEmpty ? "待录入" : value)
                .foregroundStyle(AppTheme.textPrimary)
        }
        .font(.subheadline)
    }
}

