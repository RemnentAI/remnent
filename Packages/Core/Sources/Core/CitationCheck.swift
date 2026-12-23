/// Finds numbers in an answer that the passages it cites don't contain, such as a misread dose.
public enum CitationCheck {
    private static let words = [
        "one": "1", "two": "2", "three": "3", "four": "4", "five": "5",
        "six": "6", "seven": "7", "eight": "8", "nine": "9", "ten": "10",
        "fahrenheit": "f", "celsius": "c",
    ]
    private static let notUnits: Set<String> = ["a", "and", "at", "for", "in", "of", "on", "or", "per", "the", "to"]

    /// Each result is the number and the word after it, such as "2 drops".
    public static func unsupportedNumbers(in answer: String, passages: [Passage]) -> [String] {
        let sources = passages.map { tokens($0.text) }
        var unsupported: [String] = []
        for line in answer.split(separator: "\n").map({ withoutListNumber(String($0)) }) {
            let lineCitations = citations(in: line)
            for sentence in sentences(in: line) {
                let own = citations(in: sentence)
                let cited = own.isEmpty ? lineCitations : own
                let checked = cited.compactMap { sources.indices.contains($0 - 1) ? sources[$0 - 1] : nil }
                for claim in claims(in: tokens(withoutCitations(sentence)))
                where !(checked.isEmpty ? sources : checked).contains(where: { contains($0, claim) }) {
                    let found = claim.unit.map { "\(claim.number) \($0)" } ?? claim.number
                    if !unsupported.contains(found) { unsupported.append(found) }
                }
            }
        }
        return unsupported
    }

    private struct Claim {
        let number: String
        let unit: String?
    }

    private static func sentences(in line: String) -> [String] {
        var sentences: [String] = []
        var current = ""
        for character in line {
            if character == " ", let last = current.last, ".!?".contains(last) {
                sentences.append(current)
                current = ""
            }
            current.append(character)
        }
        sentences.append(current)
        // "… per gallon. [2]" cites the sentence before it.
        return sentences.reduce(into: []) { result, sentence in
            if !result.isEmpty, sentence.drop(while: { $0 == " " }).first == "[",
                claims(in: tokens(withoutCitations(sentence))).isEmpty
            {
                result[result.count - 1] += sentence
            } else {
                result.append(sentence)
            }
        }
    }

    private static func citations(in text: String) -> [Int] {
        text.split(separator: "[", omittingEmptySubsequences: false).dropFirst().flatMap { part -> [Int] in
            guard let end = part.firstIndex(of: "]") else { return [] }
            return part[..<end].split(separator: ",").compactMap { Int($0.filter { $0 != " " }) }
        }
    }

    private static func withoutListNumber(_ line: String) -> String {
        let trimmed = line.drop { $0 == " " || $0 == "-" || $0 == "*" }
        let digits = trimmed.prefix { $0.isNumber }
        let rest = trimmed.dropFirst(digits.count)
        if !digits.isEmpty, rest.hasPrefix(". ") || rest.hasPrefix(") ") { return String(rest.dropFirst(2)) }
        return String(trimmed)
    }

    private static func withoutCitations(_ sentence: String) -> String {
        var result = ""
        var depth = 0
        for character in sentence {
            if character == "[" { depth += 1 }
            if depth == 0 { result.append(character) }
            if character == "]" { depth = max(0, depth - 1) }
        }
        return result
    }

    /// Lowercase words and numbers. "1/8", "5.25" and "6,562" stay whole; number words become digits.
    private static func tokens(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        let characters = Array(text.lowercased())
        func end() {
            // "103°F" and "103 degrees Fahrenheit" are the same claim.
            if !current.isEmpty, !["degree", "degrees"].contains(current) { tokens.append(words[current] ?? current) }
            current = ""
        }
        for (index, character) in characters.enumerated() {
            let next = index + 1 < characters.count ? characters[index + 1] : " "
            if character.isNumber {
                if current.last?.isLetter == true { end() }
                current.append(character)
            } else if character.isLetter {
                if current.last?.isNumber == true { end() }
                current.append(character)
            } else if "./,".contains(character), current.last?.isNumber == true, next.isNumber {
                if character != "," { current.append(character) }
            } else {
                end()
            }
        }
        end()
        return tokens
    }

    private static func claims(in tokens: [String]) -> [Claim] {
        tokens.indices.compactMap { index in
            guard tokens[index].first?.isNumber == true else { return nil }
            let next = index + 1 < tokens.count ? tokens[index + 1] : ""
            let unit = next.first?.isLetter == true && !notUnits.contains(next) ? next : nil
            return Claim(number: tokens[index], unit: unit)
        }
    }

    private static func contains(_ source: [String], _ claim: Claim) -> Bool {
        source.indices.contains { index in
            guard source[index] == claim.number else { return false }
            guard let unit = claim.unit else { return true }
            let next = index + 1 < source.count ? source[index + 1] : ""
            return singular(next) == singular(unit)
        }
    }

    private static func singular(_ word: String) -> String {
        word.hasSuffix("s") ? String(word.dropLast()) : word
    }
}
