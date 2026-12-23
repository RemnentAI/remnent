/// Merges ranked result lists whose scores can't be compared, such as results from separate indexes.
public enum RankFusion {
    /// Reciprocal rank fusion: each list adds `1 / (k + position)` to an item's score.
    /// Ties keep the order in which items were first seen.
    public static func merge<ID: Hashable>(_ lists: [[ID]], k: Double = 60) -> [ID] {
        var scores: [ID: Double] = [:]
        var firstSeen: [ID] = []
        for list in lists {
            for (position, id) in list.enumerated() {
                if scores[id] == nil { firstSeen.append(id) }
                scores[id, default: 0] += 1 / (k + Double(position))
            }
        }
        return firstSeen.enumerated()
            .sorted { a, b in
                let (left, right) = (scores[a.element] ?? 0, scores[b.element] ?? 0)
                return left == right ? a.offset < b.offset : left > right
            }
            .map(\.element)
    }
}
