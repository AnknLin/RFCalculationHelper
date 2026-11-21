import SwiftUI

struct ProtocolMetadataEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let document: ProtocolDocument
    let onSave: (ProtocolDocument) -> Void

    @State private var displayName: String
    @State private var specification: String
    @State private var version: String
    @State private var release: String

    init(
        document: ProtocolDocument,
        onSave: @escaping (ProtocolDocument) -> Void
    ) {
        self.document = document
        self.onSave = onSave
        _displayName = State(initialValue: document.displayName)
        _specification = State(initialValue: document.specification)
        _version = State(initialValue: document.version)
        _release = State(initialValue: document.release)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("文档信息") {
                    TextField("显示名称", text: $displayName)
                    TextField("例如 3GPP TS 38.101-1 或 IEEE 802.11ax-2021", text: $specification)
                        .textInputAutocapitalization(.characters)
                    TextField("版本", text: $version)
                    TextField("Release", text: $release)
                }

                Section {
                    LabeledContent("页数", value: "\(document.pageCount)")
                    LabeledContent("本地大小", value: "待计算")
                }

                Section {
                    Text("填写准确的规范号和版本后，测试条目才能自动匹配到这份本地 PDF。文件指纹已记录，后续可继续用于版本校验。")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle("完善协议信息")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        var updated = document
                        updated.displayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
                        updated.specification = specification.trimmingCharacters(in: .whitespacesAndNewlines)
                        updated.version = version.trimmingCharacters(in: .whitespacesAndNewlines)
                        updated.release = release.trimmingCharacters(in: .whitespacesAndNewlines)
                        onSave(updated)
                        dismiss()
                    }
                    .disabled(displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

