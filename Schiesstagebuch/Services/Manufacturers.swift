import Foundation

/// Autocomplete for the firearm manufacturer field: makers the user entered before, then well-known
/// makers from a built-in list. Matching works as for events (`EventSuggestions`): case and accents
/// are ignored ("hamm" finds «Hämmerli»), names starting with the typed text come first.
enum Manufacturers {
    static let defaultLimit = 4

    /// Firearm and air gun makers common in Switzerland and in sport shooting worldwide.
    static let known: [String] = [
        "Accuracy International", "Air Arms", "Anschütz", "Arex", "B&T", "Benelli", "Beretta", "Bergara",
        "Blaser", "Bleiker", "Browning", "Canik", "Chiappa", "Colt", "CZ", "Daniel Defense", "Desert Tech",
        "Diana", "Eidgenössische Waffenfabrik Bern", "Feinwerkbau", "FN Herstal", "Glock", "Grand Power",
        "Grünig + Elmiger", "Haenel", "Hämmerli", "Heckler & Koch", "Henry", "Heym", "Howa", "IWI",
        "Kimber", "Korth", "Krieghoff", "Laugo", "Manurhin", "Marlin", "Mauser", "Merkel", "Morini",
        "Mossberg", "Pardini", "Pedersoli", "Pietta", "Remington", "Rössler", "Ruger", "Sako", "Sauer",
        "Savage", "SIG", "SIG Sauer", "Smith & Wesson", "Sphinx", "Springfield Armory",
        "Staccato", "Steyr", "Strasser", "Swiss Arms", "Tanfoglio", "Tanner", "Taurus", "Tikka", "Uberti",
        "Walther", "Weatherby", "Weihrauch", "Wilson Combat", "Winchester", "Zastava",
    ]

    /// Makers already used come first (most often used first), then built-in ones not used yet.
    static func suggestions(for query: String, used: [String], limit: Int = defaultLimit) -> [String] {
        let farPast = Date.distantPast
        let mine = EventSuggestions.suggestions(for: query, in: used.map { (event: $0, date: farPast) }, limit: limit, exactOnly: true)
        let taken = Set((mine + used).map(fold))
        let others = EventSuggestions.suggestions(for: query, in: known.filter { !taken.contains(fold($0)) }
                                                    .map { (event: $0, date: farPast) }, limit: limit, exactOnly: true)
        return Array((mine + others).prefix(limit))
    }

    /// The manufacturer to show above the firearm's name, or nil when there is none or the name already
    /// names it: "SIG P210" says enough without «SIG Sauer» above it.
    static func label(_ manufacturer: String, name: String) -> String? {
        let maker = manufacturer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = words(maker).first else { return nil }
        return words(name).contains(first) ? nil : maker
    }

    private static func words(_ s: String) -> [String] {
        fold(s).split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    private static func fold(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
