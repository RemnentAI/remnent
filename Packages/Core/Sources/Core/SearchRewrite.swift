/// Asks the model for better search words than the ones the person typed.
public enum SearchRewrite {
    public static let instructions = """
        You turn a person's message into search keywords for an offline reference library. Say what the message \
        is really about in the words a reference article would use: the object, the substance, the symptom or the \
        hazard behind it, replacing slang and brand names. Do not use general words such as safety, emergency, \
        guidelines, preparedness, prevention or first aid. Reply with 3 to 8 keywords separated by commas and \
        nothing else. Do not answer the message.
        """

    public static func keywords(from reply: String) -> [String] {
        reply.split { $0 == "," || $0 == "\n" || $0 == ";" }
            .map { $0.drop { !$0.isLetter && !$0.isNumber } }
            .map { String($0.reversed().drop { !$0.isLetter && !$0.isNumber }.reversed()).lowercased() }
            .filter { !$0.isEmpty }
            .prefix(8)
            .map { $0 }
    }
}
