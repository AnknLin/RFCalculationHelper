import SwiftUI

@main
struct RFCalculationHelperApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootTabView(model: model)
                .preferredColorScheme(model.preferences.appearance.colorScheme)
        }
    }
}

