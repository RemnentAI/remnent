#if DEBUG
    // A temporary test screen, never in a release build. It answers the questions in Documents/eval/input.json
    // with Apple's on-device model and writes Documents/eval/results.json. Start it with `make eval-phone`.
    import Core
    import FoundationModels
    import SwiftUI

    struct EvalInput: Codable {
        struct Case: Codable {
            let id: String
            let question: String
            let passages: [Passage]
        }
        let cases: [Case]
    }

    struct EvalResults: Codable {
        struct Answer: Codable {
            let id: String
            let guardrails: String
            var answer: String?
            var error: String?
            var seconds: Double
        }
        var model = ""
        var system = ProcessInfo.processInfo.operatingSystemVersionString
        var contextSize = 0
        var answers: [Answer] = []
    }

    struct EvalView: View {
        @State private var status = "Starting"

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
                let output = folder.appending(path: "results.json")

                let modes: [(String, SystemLanguageModel)] = [
                    ("default", SystemLanguageModel.default),
                    ("permissive", SystemLanguageModel(guardrails: .permissiveContentTransformations)),
                ]
                var results = EvalResults()
                results.model = String(describing: SystemLanguageModel.default.availability)
                results.contextSize = SystemLanguageModel.default.contextSize
                try write(results, to: output)
                guard case .available = SystemLanguageModel.default.availability else {
                    status = "Apple's model is not available: \(results.model)"
                    return
                }

                let total = input.cases.count * modes.count
                for (mode, model) in modes {
                    for item in input.cases {
                        status = "\(results.answers.count + 1) of \(total)\n\(item.question)"
                        results.answers.append(await answer(item, mode: mode, model: model))
                        try write(results, to: output)
                    }
                }
                status = "Done: \(total) answers"
            } catch {
                status = "Failed: \(error)"
            }
        }

        private func answer(_ item: EvalInput.Case, mode: String, model: SystemLanguageModel) async
            -> EvalResults.Answer
        {
            var result = EvalResults.Answer(id: item.id, guardrails: mode, seconds: 0)
            let session = LanguageModelSession(model: model, instructions: AnswerPrompt.instructions)
            let start = Date.now
            do {
                let response = try await session.respond(
                    to: AnswerPrompt.prompt(question: item.question, passages: item.passages),
                    options: GenerationOptions(samplingMode: .greedy, maximumResponseTokens: 600))
                result.answer = response.content
            } catch {
                result.error = String(describing: error)
            }
            result.seconds = Date.now.timeIntervalSince(start)
            return result
        }

        private func write(_ results: EvalResults, to url: URL) throws {
            try JSONEncoder().encode(results).write(to: url, options: .atomic)
        }
    }
#endif
