import SwiftUI

@main
struct XCalculatorApp: App {
    @StateObject private var calculator = CalculatorModel()

    var body: some Scene {
        WindowGroup {
            CalculatorView()
                .environmentObject(calculator)
        }
    }
}
