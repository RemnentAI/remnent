import SwiftUI

@main
struct RemnentApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-runEval") {
                    EvalView()
                } else {
                    ContentView()
                }
            #else
                ContentView()
            #endif
        }
    }
}
