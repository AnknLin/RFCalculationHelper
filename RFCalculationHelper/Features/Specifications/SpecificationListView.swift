import SwiftUI

struct SpecificationListView: View {
    @Bindable var model: AppModel
    @State private var searchText = ""
    @State private var selectedCategory: TestCategory?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 14) {
                    protocolLibraryCard
                    filterCard

                    if filteredTests.isEmpty {
                        EmptyStateView(
                            icon: "doc.text.magnifyingglass",
                            title: "没有匹配的测试项",
                            message: "换一个关键词、制式或分类。测试门限仍应结合目标产品配置复核。"
                        )
                        .appCard()
                    } else {
                        ForEach(filteredTests) { test in
                            NavigationLink {
                                TestItemDetailView(
                                    model: model,
                                    test: test,
                                    bandID: model.specificationBandFilterID
                                )
                            } label: {
                                TestItemRow(
                                    test: test,
                                    bandNames: bandNames(for: test),
                                    isFavorite: model.isFavorite(testID: test.id),
                                    onFavorite: {
                                        model.toggleFavoriteTest(test.id)
                                    }
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 110)
            }
            .signalBackground()
            .navigationTitle("测试规范")
            .searchable(text: $searchText, prompt: "测试项、规范号或关键词")
        }
    }

    private var protocolLibraryCard: some View {
        NavigationLink {
            ProtocolLibraryView(model: model)
        } label: {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AppTheme.accentSoft)
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 4) {
                    Text("协议与出处")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(protocolLibrarySummary)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .appCard(padding: 14)
        }
        .buttonStyle(.plain)
    }

    private var protocolLibrarySummary: String {
        let documentCount = model.protocolLibrary.documents.count
        let referenceCount = model.protocolLibrary.references.count
        if let latest = model.protocolLibrary.documents.first {
            return "\(documentCount) 份本地 PDF · 最近：\(latest.displayName)"
        }
        return "\(referenceCount) 份内置索引 · 导入 PDF 后可直接定位规范条款"
    }

    private var filterCard: some View {
        VStack(spacing: 13) {
            HStack(spacing: 6) {
                ForEach(RadioAccessTechnology.allCases, id: \.id) { rat in
                    let selected = model.selectedRAT == rat
                    Button {
                        model.selectRAT(rat)
                    } label: {
                        HStack(spacing: 4) {
                            Text(rat.shortTitle)
                                .font(.caption.weight(.black))
                            Text(rat.familyTitle)
                                .font(.system(size: 8, weight: .bold))
                        }
                        .foregroundStyle(selected ? AppTheme.onAccent : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(AppTheme.accentGradient)
                            } else {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(AppTheme.elevatedSurface)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    categoryChip(title: "全部", category: nil)
                    ForEach(TestCategory.allCases) { category in
                        categoryChip(title: category.title, category: category)
                    }
                }
            }

            if let bandID = model.specificationBandFilterID,
               let band = model.catalog.bands.first(where: { $0.id == bandID }) {
                HStack {
                    Label("仅看 \(band.displayName)", systemImage: "line.3.horizontal.decrease.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                    Spacer()
                    Button("清除") {
                        model.clearSpecificationFilter()
                    }
                    .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(AppTheme.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
        }
        .appCard()
    }

    private var filteredTests: [TestItem] {
        model.testsForSelectedRAT.filter { test in
            let matchesCategory = selectedCategory == nil || test.category == selectedCategory
            let matchesBand = model.specificationBandFilterID.map(test.applies(to:)) ?? true
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty
                || test.title.localizedCaseInsensitiveContains(query)
                || test.summary.localizedCaseInsensitiveContains(query)
                || test.sources.contains {
                    $0.specification.localizedCaseInsensitiveContains(query)
                        || $0.clause.localizedCaseInsensitiveContains(query)
                }
            return matchesCategory && matchesBand && matchesSearch
        }
    }

    private func categoryChip(title: String, category: TestCategory?) -> some View {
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

    private func bandNames(for test: TestItem) -> String {
        let names = model.catalog.bands
            .filter { $0.rat == test.rat && test.applies(to: $0.id) }
            .map(\.displayName)
        return names.isEmpty ? "适用频段待确认" : names.joined(separator: " · ")
    }
}

private struct TestItemRow: View {
    let test: TestItem
    let bandNames: String
    let isFavorite: Bool
    let onFavorite: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(test.title)
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(test.category.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                }
                Spacer()
                Button(action: onFavorite) {
                    Image(systemName: isFavorite ? "bookmark.fill" : "bookmark")
                        .foregroundStyle(isFavorite ? AppTheme.warning : AppTheme.textSecondary)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFavorite ? "取消收藏测试项" : "收藏测试项")
            }

            Text(test.summary)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(3)

            HStack(spacing: 8) {
                Label(bandNames, systemImage: "antenna.radiowaves.left.and.right")
                    .lineLimit(1)
                Spacer()
                ReviewStatusBadge(status: test.reviewStatus)
            }
            .font(.caption)
            .foregroundStyle(AppTheme.textSecondary)

            HStack {
                Label(
                    test.sources.first?.specification ?? "来源待录入",
                    systemImage: "doc.text"
                )
                .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .font(.caption)
            .foregroundStyle(AppTheme.textSecondary)
        }
        .appCard()
    }
}

