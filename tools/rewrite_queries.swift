// Regenerates evals/rewrites.json with Apple's on-device model. Run from the repository root:
//   xcrun swift tools/rewrite_queries.swift
import Foundation
import FoundationModels

@Generable
struct Search {
    @Guide(description: "4 to 8 single keywords")
    var keywords: [String]
}

struct Question: Decodable {
    let question: String
    let casual: String
}

let instructions = """
    You turn a person's message into search keywords for an offline library of first-aid, \
    emergency-preparedness and how-to articles. Use the formal words such an article would use, \
    replacing slang and brand names. Do not answer the message.
    """

let data = try Data(contentsOf: URL(fileURLWithPath: "evals/questions.json"))
let questions = try JSONDecoder().decode([Question].self, from: data)
var rewrites: [String: [String]] = [:]
for query in questions.flatMap({ [$0.question, $0.casual] }) {
    let session = LanguageModelSession(instructions: instructions)
    let options = GenerationOptions(sampling: .greedy, maximumResponseTokens: 80)
    do {
        rewrites[query] = try await session.respond(to: query, generating: Search.self, options: options)
            .content.keywords
    } catch {
        rewrites[query] = []  // The app must fall back to the original words when this happens.
        print("failed: \(query)")
    }
}
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
try encoder.encode(rewrites).write(to: URL(fileURLWithPath: "evals/rewrites.json"))
