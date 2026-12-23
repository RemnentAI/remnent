import Core
import SwiftUI

/// Placeholder screen for phase 0. It shows the search words for a question, which proves the app
/// is wired to the `Core` package.
struct ContentView: View {
    @State private var question = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Ask a question", text: $question)
                    .accessibilityIdentifier("question")
                let terms = QueryTerms.extract(from: question)
                if !terms.isEmpty {
                    Section("Search words") {
                        Text(terms.joined(separator: ", "))
                            .accessibilityIdentifier("terms")
                    }
                }
            }
            .navigationTitle("Remnent")
        }
    }
}

#Preview {
    ContentView()
}
