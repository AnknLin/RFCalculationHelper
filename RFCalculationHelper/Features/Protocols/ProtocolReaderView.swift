import PDFKit
import SwiftUI

struct ProtocolReaderView: View {
    @Environment(\.dismiss) private var dismiss
    let request: ProtocolReadRequest
    @State private var searchStatus = "正在打开本地 PDF…"

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                citationBar
                if let warningText = request.warningText {
                    warningBar(warningText)
                }

                PDFKitView(
                    fileURL: request.fileURL,
                    searchText: request.searchText
                ) { status in
                    searchStatus = status
                }
                .background(Color(uiColor: .secondarySystemBackground))

                statusBar
            }
            .navigationTitle(request.document.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: request.fileURL) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("分享当前 PDF")
                }
            }
        }
    }

    private var citationBar: some View {
        HStack(spacing: 9) {
            Image(systemName: "text.book.closed.fill")
                .foregroundStyle(AppTheme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(request.citation.isEmpty ? request.document.displayName : request.citation)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                if let searchText = request.searchText {
                    Text("定位关键词：\(searchText)")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            if let searchText = request.searchText {
                Text(searchText)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.accent)
                    .lineLimit(1)
                    .frame(maxWidth: 90, alignment: .trailing)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(AppTheme.surface)
    }

    private var statusBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "scope")
                .foregroundStyle(AppTheme.accent)
            Text(searchStatus)
                .lineLimit(1)
            Spacer()
            Text("本地文件")
                .foregroundStyle(AppTheme.textSecondary)
        }
        .font(.caption)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(AppTheme.surface)
    }

    private func warningBar(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(AppTheme.warning)
            Text(text)
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.caption)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(AppTheme.warningSoft)
    }
}

private struct PDFKitView: UIViewRepresentable {
    let fileURL: URL
    let searchText: String?
    let onStatus: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.displaysPageBreaks = true
        view.pageShadowsEnabled = true
        view.backgroundColor = .secondarySystemBackground
        configure(view, coordinator: context.coordinator)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        context.coordinator.onStatus = onStatus
        configure(view, coordinator: context.coordinator)
    }

    private func configure(_ view: PDFView, coordinator: Coordinator) {
        if coordinator.loadedURL != fileURL {
            coordinator.loadedURL = fileURL
            coordinator.searchedText = nil
            view.document = PDFDocument(url: fileURL)

            guard view.document != nil else {
                report("无法打开这个 PDF 文件", coordinator: coordinator)
                return
            }
            report("已打开本地 PDF · 可双指缩放和翻页", coordinator: coordinator)
        }

        guard let searchText,
              searchText.isEmpty == false,
              coordinator.searchedText != searchText,
              let document = view.document
        else {
            return
        }

        coordinator.searchedText = searchText
        let selections = document.findString(
            searchText,
            withOptions: [.caseInsensitive, .diacriticInsensitive]
        )
        if let selection = selections.first {
            selection.color = UIColor.systemYellow.withAlphaComponent(0.45)
            view.setCurrentSelection(selection, animate: true)
            if let page = selection.pages.first {
                view.go(to: page)
            }
            report("已定位关键文字 · 黄色高亮", coordinator: coordinator)
        } else {
            report("未找到关键文字，已停留在文档首页", coordinator: coordinator)
        }
    }

    private func report(_ status: String, coordinator: Coordinator) {
        DispatchQueue.main.async {
            coordinator.onStatus(status)
        }
    }

    final class Coordinator {
        var loadedURL: URL?
        var searchedText: String?
        var onStatus: (String) -> Void = { _ in }
    }
}

