import SwiftUI

@main
struct FootScanner3DApp: App {
    @StateObject private var scanManager = ScanManager()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(scanManager)
        }
    }
}
