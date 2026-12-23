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
        You restate what the numbered sources say about the question. Use only the sources.
        Put the source number in brackets after each fact, like [1].
        Do not add advice, warnings or facts of your own.
        If the sources do not answer the question, reply only: The sources don't answer this.
        Be brief.
        """

    public static func prompt(question: String, passages: [Passage]) -> String {
        let sources = passages.enumerated()
            .map { "[\($0.offset + 1)] \($0.element.title)\n\($0.element.text)" }
            .joined(separator: "\n\n")
        return "Sources:\n\(sources)\n\nQuestion: \(question)"
    }
}
