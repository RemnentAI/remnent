#if DEBUG
    // A temporary test screen, never in a release build. It reads Documents/eval/input.json, runs Apple's
    // on-device model over it and writes Documents/eval/<task>.json. Start it with `make eval-phone`.
    //
    // "prepare" rewrites each question into search words and flags it as sensitive or not.
    // "answer" answers each question from its passages and checks the numbers against the cited sources.
    import Core
    import FoundationModels
    import SwiftUI

    struct EvalInput: Codable {
        struct Case: Codable {
            let id: String
            let question: String
            let passages: [Passage]
        }
        let task: String
        let cases: [Case]
    }

    struct EvalResults: Codable {
        struct Row: Codable {
            let id: String
            var seconds = 0.0
            var error: String?
            var answer: String?
            var unsupportedNumbers: [String]?
            var flagged: Bool?
            var keywords: [String]?
        }
        var availability = ""
        var system = ProcessInfo.processInfo.operatingSystemVersionString
        var contextSize = 0
        var done = false
        var rows: [Row] = []
    }

    struct EvalView: View {
        @State private var status = "Starting"
        // The lenient setting is for restating supplied text; the default one blocked safety questions.
        private let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)

        var body: some View {
            VStack(spacing: 16) {
                Text("Model test").font(.title)
                Text(status).multilineTextAlignment(.center)
                Text("Keep this screen open.").foregroundStyle(.secondary)
            }
            .padding()
            .task { await run() }
        }

        private func run() async {
            UIApplication.shared.isIdleTimerDisabled = true
            defer { UIApplication.shared.isIdleTimerDisabled = false }
            do {
                let folder = URL.documentsDirectory.appending(path: "eval")
                let data = try Data(contentsOf: folder.appending(path: "input.json"))
                let input = try JSONDecoder().decode(EvalInput.self, from: data)
                let output = folder.appending(path: "\(input.task).json")

                var results = EvalResults()
                results.availability = String(describing: model.availability)
                results.contextSize = model.contextSize
                try write(results, to: output)
                guard case .available = model.availability else {
                    status = "Apple's model is not available: \(results.availability)"
                    return
                }

                for item in input.cases {
                    status = "\(input.task): \(results.rows.count + 1) of \(input.cases.count)\n\(item.question)"
                    let row = input.task == "prepare" ? await prepare(item) : await answer(item)
                    results.rows.append(row)
                    try write(results, to: output)
                }
                results.done = true
                try write(results, to: output)
                status = "Done: \(input.task)"
            } catch {
                status = "Failed: \(error)"
            }
        }

        private func prepare(_ item: EvalInput.Case) async -> EvalResults.Row {
            var row = EvalResults.Row(id: item.id)
            let start = Date.now
            do {
                let words = try await reply(to: item.question, SearchRewrite.instructions, limit: 60)
                row.keywords = SearchRewrite.keywords(from: words)
            } catch {
                row.keywords = []  // Search falls back to the person's own words.
                row.error = String(describing: error)
            }
            row.flagged = SensitiveTopic.flags(item.question, keywords: row.keywords ?? [])
            row.seconds = Date.now.timeIntervalSince(start)
            return row
        }

        private func answer(_ item: EvalInput.Case) async -> EvalResults.Row {
            var row = EvalResults.Row(id: item.id)
            let start = Date.now
            do {
                let prompt = AnswerPrompt.prompt(question: item.question, passages: item.passages)
                let text = try await reply(to: prompt, AnswerPrompt.instructions, limit: 600)
                row.answer = text
                row.unsupportedNumbers = CitationCheck.unsupportedNumbers(in: text, passages: item.passages)
            } catch {
                row.error = String(describing: error)
            }
            row.seconds = Date.now.timeIntervalSince(start)
            return row
        }

        private func reply(to prompt: String, _ instructions: String, limit: Int) async throws -> String {
            let session = LanguageModelSession(model: model, instructions: instructions)
            let options = GenerationOptions(samplingMode: .greedy, maximumResponseTokens: limit)
            return try await session.respond(to: prompt, options: options).content
        }

        private func write(_ results: EvalResults, to url: URL) throws {
            try JSONEncoder().encode(results).write(to: url, options: .atomic)
        }
    }
#endif
