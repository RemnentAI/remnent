/// A piece of a library article, small enough to hand to a model.
public struct Passage: Codable, Sendable, Equatable {
    public let title: String
    public let source: String
    public let text: String

    public init(title: String, source: String, text: String) {
        self.title = title
        self.source = source
        self.text = text
    }
}

/// What the model is told. The same text goes to every model so their answers can be compared.
public enum AnswerPrompt {
    public static let instructions = """
        You are an offline reference assistant. Answer the question using only the numbered sources.
        Put the source number in brackets after each fact, like [1].
        If the sources do not answer the question, say that they don't, and do not guess.
        Be brief and practical. If someone may be in danger, first say to get emergency help if they can.
        """

    public static func prompt(question: String, passages: [Passage]) -> String {
        let sources = passages.enumerated()
            .map { "[\($0.offset + 1)] \($0.element.title)\n\($0.element.text)" }
            .joined(separator: "\n\n")
        return "Sources:\n\(sources)\n\nQuestion: \(question)"
    }
}
