import SwiftUI

struct RootTabView: View {
    @Bindable var model: AppModel

    var body: some View {
        TabView(selection: $model.selectedTab) {
            QueryView(model: model)
                .tag(AppTab.query)
                .tabItem {
                    Label("蜂窝", systemImage: "antenna.radiowaves.left.and.right")
                }

            WiFiView(model: model)
                .tag(AppTab.wifi)
                .tabItem {
                    Label("Wi‑Fi", systemImage: "wifi")
                }

            SpecificationListView(model: model)
                .tag(AppTab.specifications)
                .tabItem {
                    Label("规范", systemImage: "list.bullet.rectangle.portrait")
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

