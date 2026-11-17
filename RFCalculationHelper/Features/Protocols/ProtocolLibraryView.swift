import SwiftUI
import UniformTypeIdentifiers

struct ProtocolLibraryView: View {
    @Bindable var model: AppModel
    @State private var showingImporter = false
    @State private var isImporting = false
    @State private var editingDocument: ProtocolDocument?
    @State private var documentToDelete: ProtocolDocument?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    importCard
                    referenceLibraryCard

                    if model.protocolLibrary.documents.isEmpty {
                        EmptyStateView(
                            icon: "doc.badge.plus",
                            title: "还没有本地协议",
                            message: "从“文件”App 导入你有权使用的 3GPP PDF。文件只复制到本机，不会上传。"
                        )
                        .appCard()
                    } else {
                        ForEach(model.protocolLibrary.documents) { document in
                            documentRow(document)
                        }
                    }

                    privacyCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 110)
            }
            .signalBackground()
            .navigationTitle("协议与出处")
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [.pdf]
            ) { result in
                handleImport(result)
            }
            .sheet(item: $editingDocument) { document in
                ProtocolMetadataEditorView(document: document) { updated in
                    model.protocolLibrary.update(updated)
                }
            }
            .confirmationDialog(
                "删除 App 内的 PDF 副本？",
                isPresented: Binding(
                    get: { documentToDelete != nil },
                    set: { if $0 == false { documentToDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("删除本地副本", role: .destructive) {
                    if let documentToDelete {
                        model.protocolLibrary.delete(documentToDelete)
                    }
                    documentToDelete = nil
                }
                Button("取消", role: .cancel) {
                    documentToDelete = nil
                }
            } message: {
                Text("原文件不会被修改。删除后，关联测试项会显示“文档未导入”。")
            }
            .alert(
                "请先导入协议",
                isPresented: $model.protocolImportPrompt
            ) {
                Button("选择 PDF") {
                    showingImporter = true
                }
                Button("稍后", role: .cancel) {}
            } message: {
                Text("没有找到对应规范号的本地文件。导入后，可回到测试项再次定位。")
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
    }

    private var importCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("本地协议库")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("导入 PDF 后会自动识别 TS 编号、版本与 Release，并映射到内置规范索引。")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "doc.richtext")
                    .font(.title2)
                    .foregroundStyle(AppTheme.accent)
            }

            Button {
                showingImporter = true
            } label: {
                if isImporting {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("正在复制并分析 PDF…")
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                } else {
                    Label("导入我已获取的 PDF", systemImage: "square.and.arrow.down")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
            .disabled(isImporting)

            Label("不上传 · 不同步 · 不修改原文件", systemImage: "lock.shield")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)

            Text("3GPP 官网的规范存档可能是 Word 压缩包；本阅读器定位使用 PDF。官方正文因版权限制不随 App 再分发。")
                .font(.caption2)
                .foregroundStyle(AppTheme.warning)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.warningSoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .appCard()
    }

    private var referenceLibraryCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("内置协议索引")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("版本、测试条款和官方归档入口已经内置；正文按版权要求由你导入。")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Text("\(model.protocolLibrary.references.count)")
                    .font(.title2.monospacedDigit().weight(.black))
                    .foregroundStyle(AppTheme.accentPink)
            }

            ForEach(model.protocolLibrary.references) { reference in
                referenceRow(reference)
            }
        }
        .appCard()
    }

    private func referenceRow(_ reference: ProtocolReference) -> some View {
        let localDocument = model.protocolLibrary.document(for: reference)
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(localDocument == nil ? AppTheme.accentSoft : AppTheme.downlinkSoft)
                    Image(systemName: localDocument == nil ? "doc.badge.clock" : "checkmark.seal.fill")
                        .foregroundStyle(localDocument == nil ? AppTheme.accent : AppTheme.downlink)
                }
                .frame(width: 42, height: 48)

                VStack(alignment: .leading, spacing: 3) {
                    Text(reference.specification)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(reference.title)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                    Text("V\(reference.version) · Release \(reference.release) · \(reference.publishedAt)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(AppTheme.accent)
                }
                Spacer(minLength: 4)
                Text(localDocument == nil ? "待导入" : "本地可用")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(localDocument == nil ? AppTheme.warning : AppTheme.downlink)
            }

            Text(reference.scope)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)

            HStack(spacing: 8) {
                if let url = URL(string: reference.downloadURL) {
                    Link(destination: url) {
                        Label("官方归档", systemImage: "arrow.up.forward.square")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.violet)
                }

                Button {
                    showingImporter = true
                } label: {
                    Label(localDocument == nil ? "导入 PDF" : "补充版本", systemImage: "square.and.arrow.down")
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .disabled(isImporting)
            }
        }
        .padding(12)
        .background(AppTheme.elevatedSurface.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func documentRow(_ document: ProtocolDocument) -> some View {
        Button {
            model.openProtocolDocument(document)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(AppTheme.accentSoft)
                    Image(systemName: "doc.text.fill")
                        .font(.title3)
                        .foregroundStyle(AppTheme.accent)
                }
                .frame(width: 48, height: 56)

                VStack(alignment: .leading, spacing: 4) {
                    Text(document.displayName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                    Text(documentSubtitle(document))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                    Text("\(document.pageCount) 页 · \(document.importedAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer(minLength: 4)

                Menu {
                    Button {
                        editingDocument = document
                    } label: {
                        Label("编辑规范信息", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        documentToDelete = document
                    } label: {
                        Label("删除本地副本", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(width: 34, height: 44)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .appCard(padding: 14)
        }
        .buttonStyle(.plain)
    }

    private var privacyCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lock.doc")
                .foregroundStyle(AppTheme.accent)
            Text("PDF 会复制到 App 的私有 Application Support 目录。用户可以主动分享文件；除此之外，App 不发送、不联网，也不读取其他 App 的数据。")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(14)
        .background(AppTheme.accentSoft)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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

    private func handleImport(_ result: Result<URL, Error>) {
        switch result {
        case let .success(url):
            Task { @MainActor in
                isImporting = true
                defer { isImporting = false }

                do {
                    let document = try await model.protocolLibrary.importPDF(from: url)
                    editingDocument = document
                } catch {
                    model.protocolLibrary.errorMessage = error.localizedDescription
                }
            }
        case let .failure(error):
            model.protocolLibrary.errorMessage = error.localizedDescription
        }
    }

    private func documentSubtitle(_ document: ProtocolDocument) -> String {
        let specification = document.specification.isEmpty
            ? "规范号待补充"
            : document.specification
        return [specification, document.version, document.release]
            .filter { $0.isEmpty == false }
            .joined(separator: " · ")
    }
}

