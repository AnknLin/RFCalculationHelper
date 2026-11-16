import SwiftUI

struct RootTabView: View {
    @Bindable var model: AppModel

    var body: some View {
        TabView(selection: $model.selectedTab) {
            QueryView(model: model)
                .tag(AppTab.query)
                .tabItem {
                    Label("查询", systemImage: "scope")
                }

            SpecificationListView(model: model)
                .tag(AppTab.specifications)
                .tabItem {
                    Label("规范", systemImage: "list.bullet.rectangle.portrait")
                }

            ProtocolLibraryView(model: model)
                .tag(AppTab.protocols)
                .tabItem {
                    Label("协议", systemImage: "doc.text.magnifyingglass")
                }

            FavoritesView(model: model)
                .tag(AppTab.library)
                .tabItem {
                    Label("收藏", systemImage: "bookmark")
                }
        }
        .tint(AppTheme.accent)
        .background(SignalBackdrop())
        .toolbarBackground(AppTheme.surface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .sheet(item: $model.activeProtocolRead) { request in
            ProtocolReaderView(request: request)
        }
    }
}

