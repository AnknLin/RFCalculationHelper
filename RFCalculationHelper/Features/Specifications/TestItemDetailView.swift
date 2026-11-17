import SwiftUI
import UniformTypeIdentifiers

struct TestItemDetailView: View {
    @Bindable var model: AppModel
    let test: TestItem
    var bandID: String? = nil
    @State private var showingImporter = false
    @State private var isImporting = false
    @State private var pendingSource: SourceReference?
    @State private var editingDocument: ProtocolDocument?

    private var activeProfiles: [TestProfile] {
        guard let bandID else { return [] }
        return test.profiles(for: bandID)
    }

    private var activeConditions: [TestCondition] {
        let values = activeProfiles.isEmpty
            ? test.conditions
            : activeProfiles.flatMap(\.conditions)
        var seen = Set<String>()
        return values.filter {
            seen.insert("\($0.name)|\($0.value)").inserted
        }
    }

    private var activeRequirements: [TestRequirement] {
        activeProfiles.isEmpty
            ? test.requirements
            : activeProfiles.flatMap(\.requirements)
    }

    private var activeBand: Band? {
        guard let bandID else { return nil }
        return model.catalog.bands.first { $0.id == bandID }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                conditionsCard
                requirementsCard
                sourcesCard
                disclaimerCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .signalBackground()
        .navigationTitle(test.title)
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.pdf]
        ) { result in
            handleImport(result)
        }
        .sheet(item: $editingDocument, onDismiss: finishPendingLocation) { document in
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
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    model.toggleFavoriteTest(test.id)
                } label: {
                    Image(systemName: model.isFavorite(testID: test.id) ? "bookmark.fill" : "bookmark")
                        .foregroundStyle(model.isFavorite(testID: test.id) ? AppTheme.warning : AppTheme.accent)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(test.category.title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.accent)
                Spacer()
                ReviewStatusBadge(status: test.reviewStatus)
            }

            Text(test.title)
                .font(.title.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)

            Text(test.summary)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            Divider()
                .overlay(AppTheme.divider)

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("适用频段")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                    Text(applicableBandNames)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(3)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text("更新时间")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                    Text(test.updatedAt ?? "待录入")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                }
            }
        }
        .appCard()
    }

    private var conditionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("测试条件", icon: "slider.horizontal.3")

            if activeConditions.isEmpty {
                Text("测试条件待录入")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
            } else {
                ForEach(activeConditions) { condition in
                    HStack(alignment: .top) {
                        Text(condition.name)
                            .foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        Text(condition.value)
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    .font(.subheadline)
                    if condition.id != activeConditions.last?.id {
                        Divider().overlay(AppTheme.divider)
                    }
                }
            }
        }
        .appCard()
    }

    private var requirementsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("指标与门限", icon: "ruler")

            if activeRequirements.isEmpty {
                Text("门限待录入")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
            } else {
                ForEach(activeRequirements) { requirement in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(requirement.metric)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Text(requirement.displayText)
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(
                                    requirement.value == nil ? AppTheme.warning : AppTheme.textPrimary
                                )
                        }
                        if let note = requirement.note {
                            Text(note)
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                }
            }

            let notes = Array(
                Set(activeProfiles.compactMap(\.note))
            )
            if notes.isEmpty == false {
                ForEach(notes, id: \.self) { note in
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppTheme.accentSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .appCard()
    }

    private var sourcesCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            sectionTitle("协议来源", icon: "text.book.closed")

            ForEach(test.sources) { source in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(source.specification)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(sourceDetail(source))
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "doc.text.magnifyingglass")
                            .foregroundStyle(AppTheme.accent)
                    }

                    Button {
                        accessProtocol(for: source)
                    } label: {
                        if isImporting, pendingSource?.id == source.id {
                            HStack(spacing: 7) {
                                ProgressView()
                                Text("正在导入并定位…")
                            }
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        } else {
                            Label(
                                model.protocolLibrary.bestDocument(for: source) == nil
                                    ? "导入 PDF 并定位"
                                    : "定位本地协议原文",
                                systemImage: "arrow.up.forward.app"
                            )
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.accent)
                    .disabled(isImporting)

                    if let urlString = source.sourceURL,
                       let url = URL(string: urlString) {
                        Link(destination: url) {
                            Label("3GPP 官方存档", systemImage: "arrow.up.forward.square")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.bordered)
                        .tint(AppTheme.violet)
                    }
                }
                .padding(12)
                .background(AppTheme.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
        }
        .appCard()
    }

    private var disclaimerCard: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(AppTheme.warning)
            Text("条目与规范位置已按公开版本整理。频段功率等级、带宽、网络信令、测量不确定度及区域例外仍需按目标产品配置逐项复核。")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(14)
        .background(AppTheme.warningSoft)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var applicableBandNames: String {
        if let activeBand {
            return "\(activeBand.rat.title) · \(activeBand.displayName)"
        }
        if test.applicableBandIDs.isEmpty {
            return "全部 \(test.rat.title) 频段（按对应规范条件）"
        }
        let names = model.catalog.bands
            .filter { test.applies(to: $0.id) }
            .map(\.displayName)
        return names.isEmpty ? "待确认" : names.joined(separator: " · ")
    }

    private func sectionTitle(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.headline)
            .foregroundStyle(AppTheme.textPrimary)
    }

    private func sourceDetail(_ source: SourceReference) -> String {
        [
            source.release.map { "Release \($0)" },
            "Clause \(source.clause)",
            source.table.map { "Table \($0)" }
        ]
        .compactMap { $0 }
        .joined(separator: " · ")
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

    private func accessProtocol(for source: SourceReference) {
        guard model.protocolLibrary.bestDocument(for: source) == nil else {
            model.openProtocol(source: source)
            return
        }

        pendingSource = source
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
                    if let source = pendingSource,
                       model.protocolLibrary.bestDocument(for: source)?.id == document.id {
                        model.openProtocol(source: source)
                        pendingSource = nil
                    } else {
                        editingDocument = document
                    }
                } catch {
                    pendingSource = nil
                    model.protocolLibrary.errorMessage = error.localizedDescription
                }
            }
        case .failure:
            pendingSource = nil
        }
    }

    private func finishPendingLocation() {
        guard let source = pendingSource else { return }
        pendingSource = nil
        model.openProtocol(source: source)
    }
}

