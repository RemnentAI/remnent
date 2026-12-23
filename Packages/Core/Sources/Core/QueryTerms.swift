/// The words of a question worth searching for.
///
/// Ported from `query_words` in survival-llm (MIT, see `evals/LICENSE.survival-llm`), so queries match
/// the way its packs were built to be searched.
public enum QueryTerms {
    public static let limit = 12

    static let stopwords: Set<String> = Set(
        """
        a about above after again against all am an and any are as at be because been before being below
        between both but by can could did do does doing down during each few for from further had has have
        having he her here hers herself him himself his how i if in into is it its itself just me more most
        my myself no nor not now of off on once only or other our ours ourselves out over own same she should
        so some such than that the their theirs them themselves then there these they this those through to
        too under until up very was we were what when where which while who whom why will with would you your
        yours yourself yourselves
        """
        .split(whereSeparator: \.isWhitespace)
        .map(String.init)
    )

    public static func extract(from question: String) -> [String] {
        let words = question.lowercased()
            .split { !($0.isLetter || $0.isNumber || $0 == "'" || $0 == "_") }
            .map(String.init)
            .filter { $0.count > 1 && !stopwords.contains($0) }
        return Array(words.prefix(limit))
    }
}
