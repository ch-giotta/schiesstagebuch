import XCTest
@testable import Schiesstagebuch

final class ManufacturerSuggestionsTests: XCTestCase {
    func testEmptyQueryGivesNothing() {
        XCTAssertEqual(Manufacturers.suggestions(for: "", used: ["Walther"]), [])
        XCTAssertEqual(Manufacturers.suggestions(for: "  ", used: []), [])
    }

    func testSuggestsBuiltInMakers() {
        XCTAssertEqual(Manufacturers.suggestions(for: "glo", used: []), ["Glock"])
        XCTAssertTrue(Manufacturers.suggestions(for: "si", used: []).starts(with: ["SIG", "SIG Sauer"]))
    }

    func testIgnoresCaseAndAccents() {
        XCTAssertEqual(Manufacturers.suggestions(for: "hamm", used: []), ["Hämmerli"])
        XCTAssertEqual(Manufacturers.suggestions(for: "ANSCHUTZ", used: []), ["Anschütz"])
    }

    func testFindsLaterWords() {
        XCTAssertTrue(Manufacturers.suggestions(for: "wesson", used: []).contains("Smith & Wesson"))
        XCTAssertTrue(Manufacturers.suggestions(for: "koch", used: []).contains("Heckler & Koch"))
    }

    func testUsedMakersComeFirstAndAreNotRepeated() {
        let used = ["Hausmarke", "hämmerli", "", "Hausmarke"]
        let got = Manufacturers.suggestions(for: "ha", used: used)
        XCTAssertEqual(Array(got.prefix(2)), ["Hausmarke", "hämmerli"])
        XCTAssertFalse(got.contains("Hämmerli"), "the user's own spelling replaces the built-in one")
        XCTAssertTrue(got.contains("Haenel"))
    }

    func testFullyTypedMakerIsNotSuggested() {
        XCTAssertFalse(Manufacturers.suggestions(for: "Glock", used: []).contains("Glock"))
    }

    func testLimit() {
        XCTAssertEqual(Manufacturers.suggestions(for: "s", used: []).count, Manufacturers.defaultLimit)
        XCTAssertEqual(Manufacturers.suggestions(for: "s", used: [], limit: 2).count, 2)
    }

    func testBuiltInListHasNoDuplicates() {
        let folded = Manufacturers.known.map { $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
        XCTAssertEqual(Set(folded).count, folded.count)
    }

    func testLabelAboveName() {
        XCTAssertEqual(Manufacturers.label("SIG", name: "Stgw 90"), "SIG")
        XCTAssertEqual(Manufacturers.label("  Walther ", name: "GSP"), "Walther")
        XCTAssertNil(Manufacturers.label("", name: "P210"))
        XCTAssertNil(Manufacturers.label("   ", name: "P210"))
    }

    func testLabelHiddenWhenNameAlreadySaysIt() {
        XCTAssertNil(Manufacturers.label("SIG Sauer", name: "SIG P210"))
        XCTAssertNil(Manufacturers.label("Hämmerli", name: "Hammerli 280"))
        XCTAssertNil(Manufacturers.label("Smith & Wesson", name: "smith & wesson 686"))
        // Only a whole word counts: «Sigma» is no «SIG».
        XCTAssertEqual(Manufacturers.label("SIG", name: "Sigma 9"), "SIG")
    }

    func testModelPlaceholderIsTranslated() throws {
        let expected = ["en": "Model, e.g. P210", "fr": "Modèle, p. ex. P210", "it": "Modello, ad es. P210"]
        for (lang, value) in expected {
            let path = try XCTUnwrap(Bundle.main.path(forResource: lang, ofType: "lproj"))
            let bundle = try XCTUnwrap(Bundle(path: path))
            XCTAssertEqual(bundle.localizedString(forKey: "Modell, z. B. P210", value: "<missing>", table: nil), value, lang)
        }
    }
}
