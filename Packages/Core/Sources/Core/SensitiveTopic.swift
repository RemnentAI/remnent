/// Flags questions where acting on a wrong answer could hurt someone. A flagged question gets a notice to check
/// the sources and is answered from official sources only. The app gives no advice of its own.
///
/// The word list reads the question and the model's search rewrite, which turns slang into plain terms. Flagging
/// too much costs little, so the list leans that way.
public enum SensitiveTopic {
    public static let notice = """
        This may affect your safety. The answer is generated and can be wrong or leave things out. \
        Check the linked sources before acting on it.
        """

    // Whole words. A trailing * also matches longer words, so "bleed*" covers "bleeding".
    static let terms = """
        allerg* ambulance bitten bite bleach bleed* blood boil* breath* broken burn* candle* carbon chemical* \
        chlorine chok* cold confus* cut dehydrat* diarrh* dizz* dose dosage drink* drown* drug* electric* emergency engine exhaust fever \
        fire* flood* food frost* fume* garage gas gash generator* headache* heat* hurt* hypotherm* infect* injur* jar jars \
        insulin medic* monoxide nausea* nuclear overdose pain* perishable pill* poison* pregnan* radiation refrigerat* seizure* shock spoil* \
        shiver* sick* smoke storm* stroke unconscious vomit* water wire* wound*
        """

    public static func flags(_ question: String, keywords: [String] = []) -> Bool {
        let text = ([question] + keywords).joined(separator: " ")
        let words = text.lowercased().split { !$0.isLetter }.map(String.init)
        return terms.split(separator: " ").contains { term in
            if term.hasSuffix("*") {
                let stem = term.dropLast()
                return words.contains { $0.hasPrefix(stem) }
            }
            return words.contains(String(term))
        }
    }
}
