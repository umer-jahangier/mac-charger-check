import SwiftUI

@main
struct ChargerCheckApp: App {
    @StateObject private var mon = Monitor()
    var body: some Scene {
        MenuBarExtra {
            ContentView(mon: mon)
        } label: {
            MenuLabel(mon: mon)
        }
        .menuBarExtraStyle(.window)
    }
}
