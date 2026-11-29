import XCTest
@testable import Schiesstagebuch

/// «1 Eintrag», not «1 Einträge»: the counted texts carry a singular form (tools/translations_plural.py).
final class PluralTests: XCTestCase {
    func testOneReadsDifferentlyFromSeveral() {
        // Without the number in front, so the test holds in whatever language the simulator runs.
        func noun(_ text: String) -> Substring { text.drop { $0.isNumber || $0 == " " } }
        XCTAssertNotEqual(noun(String(localized: "\(1) Einträge")), noun(String(localized: "\(2) Einträge")))
        XCTAssertNotEqual(noun(String(localized: "\(1) Stiche")), noun(String(localized: "\(2) Stiche")))
    }

    /// An Int in the text is grouped like the formatted number it stands for («1’234 Schuss»), so the shot
    /// counts can carry their singular without losing the thousands separator.
    func testAnIntInTheTextKeepsTheThousandsSeparator() throws {
        let swiss = Locale(identifier: "de_CH"), grouped = (1234).formatted(.number.locale(swiss))
        XCTAssertEqual(grouped.count, 5, "de_CH groups 1234")
        XCTAssertTrue(String(localized: "\(1234) Schuss").hasPrefix((1234).formatted()), String(localized: "\(1234) Schuss"))
        XCTAssertTrue(String(localized: "\(1234) Schuss", locale: swiss).hasPrefix(grouped), String(localized: "\(1234) Schuss", locale: swiss))
        // What a SwiftUI Text does with «\(n) Schuss»: the catalogue's format, filled in the view's locale.
        let path = try XCTUnwrap(Bundle.main.path(forResource: "de", ofType: "lproj"))
        let format = try XCTUnwrap(Bundle(path: path)).localizedString(forKey: "%lld Schuss", value: "<missing>", table: nil)
        XCTAssertEqual(String(format: format, locale: swiss, 1234), "\(grouped) Schuss")
    }

    /// The shot counts of a firearm, a barrel, a month and the reminder lines: "1 shot", not "1 shots".
    func testOneShotInEnglish() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "en", ofType: "lproj"))
        let english = try XCTUnwrap(Bundle(path: path)), locale = Locale(identifier: "en_GB")
        func text(_ key: String, _ count: Int) -> String {
            String(format: english.localizedString(forKey: key, value: "<missing>", table: nil), locale: locale, count)
        }
        XCTAssertEqual(text("%lld Schuss", 1), "1 shot")
        XCTAssertEqual(text("%lld Schuss", 1234), "1,234 shots")
        XCTAssertEqual(text("%lld Schuss seither", 1), "1 shot since")
        XCTAssertEqual(text("%lld Schuss überfällig", 1), "1 shot overdue")
        XCTAssertEqual(text("in %lld Schuss", 1), "in 1 shot")
        XCTAssertEqual(text("in %lld Schuss", 40), "in 40 shots")
    }

    func testGermanFormsInTheCatalogue() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "de", ofType: "lproj"))
        let german = try XCTUnwrap(Bundle(path: path))
        let format = german.localizedString(forKey: "%lld Einträge", value: "<missing>", table: nil)
        XCTAssertEqual(String(format: format, locale: Locale(identifier: "de_CH"), 1), "1 Eintrag")
        XCTAssertEqual(String(format: format, locale: Locale(identifier: "de_CH"), 3), "3 Einträge")
    }
}
