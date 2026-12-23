import Testing

@testable import Core

@Suite struct QueryTermsTests {
    @Test func dropsStopwordsAndPunctuation() {
        let terms = QueryTerms.extract(from: "How long do I need to boil water?")
        #expect(terms == ["long", "need", "boil", "water"])
    }

    @Test func keepsContractionsAndNumbers() {
        let terms = QueryTerms.extract(from: "My phone's at 15% and it won't charge")
        #expect(terms == ["phone's", "15", "won't", "charge"])
    }

    @Test func stopsAtTheLimit() {
        let question = (1...20).map { "word\($0)" }.joined(separator: " ")
        #expect(QueryTerms.extract(from: question).count == QueryTerms.limit)
    }
}

@Suite struct AnswerPromptTests {
    @Test func numbersSourcesAndEndsWithTheQuestion() {
        let passages = [
            Passage(title: "Water", source: "a", text: "Boil it."),
            Passage(title: "Fire", source: "b", text: "Vent it."),
        ]
        let prompt = AnswerPrompt.prompt(question: "Is it safe?", passages: passages)
        #expect(prompt == "Sources:\n[1] Water\nBoil it.\n\n[2] Fire\nVent it.\n\nQuestion: Is it safe?")
    }
}

@Suite struct SensitiveTopicTests {
    @Test(arguments: ["The cut is bleeding a lot", "Can I run a generator in the garage?", "how do i boil creek water"])
    func flagsHazards(question: String) {
        #expect(SensitiveTopic.flags(question))
    }

    @Test(arguments: ["How do I tie a necktie?", "Who invented the telephone?", "recommend a hotel"])
    func leavesEverydayQuestions(question: String) {
        #expect(!SensitiveTopic.flags(question))
    }

    @Test func readsTheRewrittenWordsToo() {
        #expect(!SensitiveTopic.flags("ok to run the genny"))
        #expect(SensitiveTopic.flags("ok to run the genny", keywords: ["generator", "carbon monoxide"]))
    }
}

@Suite struct SearchRewriteTests {
    @Test func splitsAndCleansKeywords() {
        let reply = "Generator, carbon monoxide,\n- carport."
        #expect(SearchRewrite.keywords(from: reply) == ["generator", "carbon monoxide", "carport"])
    }
}

@Suite struct CitationCheckTests {
    private let passages = [
        Passage(title: "A", source: "a", text: "Add 1/8 teaspoon of bleach per gallon and wait 30 minutes."),
        Passage(title: "B", source: "b", text: "1 gallon 8 drops. Boil for one minute above 6,562 feet."),
    ]

    @Test func flagsANumberTheCitedSourceDoesNotHave() {
        let answer = "[1] Use 1/8 teaspoon per gallon.\n[2] Use 2 drops of bleach per gallon."
        #expect(CitationCheck.unsupportedNumbers(in: answer, passages: passages) == ["2 drops"])
    }

    @Test func acceptsSupportedNumbersListMarkersAndNumberWords() {
        let answer = "1. Wait 30 minutes [1].\n2. Boil for 1 minute above 6562 feet. [2]"
        #expect(CitationCheck.unsupportedNumbers(in: answer, passages: passages).isEmpty)
    }

    @Test func readsTemperaturesWrittenEitherWay() {
        let source = [Passage(title: "Heat", source: "a", text: "Above 103 degrees Fahrenheit.")]
        #expect(CitationCheck.unsupportedNumbers(in: "Above 103°F [1].", passages: source).isEmpty)
    }

    @Test func checksOnlyTheSourceThatIsCited() {
        #expect(CitationCheck.unsupportedNumbers(in: "Use 8 drops [1].", passages: passages) == ["8 drops"])
        #expect(CitationCheck.unsupportedNumbers(in: "[1] Use 8 drops.", passages: passages) == ["8 drops"])
    }
}

@Suite struct RankFusionTests {
    @Test func itemsInSeveralListsRankFirst() {
        #expect(RankFusion.merge([[1, 2], [3, 2]]).first == 2)
    }

    @Test func tiesKeepFirstSeenOrder() {
        #expect(RankFusion.merge([[1], [2]]) == [1, 2])
    }

    @Test func emptyInputGivesNothing() {
        #expect(RankFusion.merge([[Int]]()).isEmpty)
    }
}
