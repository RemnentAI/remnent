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
