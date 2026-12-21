import XCTest
@testable import Schiesstagebuch

final class CaliberSearchTests: ModelTestCase {
    private func catalogue(_ text: String) throws -> Caliber {
        let item = try XCTUnwrap(CaliberCatalog.match(text), text)
        let c = Caliber(name: item.name, category: item.category)
        c.catalogID = item.id
        context.insert(c)
        return c
    }

    func testFindsCatalogueCalibresByTheirSearchNames() throws {
        let gp11 = try catalogue("GP 11")
        XCTAssertTrue(gp11.matches("K31"), "search name")
        XCTAssertTrue(gp11.matches("gp 11"), "printed name")
        XCTAssertTrue(gp11.matches("7,5x55"), "comma for the decimal point")
        XCTAssertFalse(gp11.matches("GP 90"))
    }

    func testSpacesCaseAndMillimetresDoNotMatter() throws {
        let nine = try catalogue("9x19")
        XCTAssertTrue(nine.matches("9 x 19"))
        XCTAssertTrue(nine.matches("9MM PARA"))
        XCTAssertTrue(nine.matches(""))
        XCTAssertTrue(nine.matches("mm"), "nothing left to search for")
        XCTAssertFalse(nine.matches("9x21"))
    }

    func testSwissArmyNameFindsTheNineMillimetre() throws {
        let nine = try catalogue("9x19")
        XCTAssertTrue(nine.matches("Pist Pat 41"))
        XCTAssertTrue(nine.matches("pistolenpatrone 41"))
        XCTAssertFalse(try catalogue("7.65 Parabellum").matches("Pist Pat 41"))
    }

    func testFindsCalibresByTheirTypeInEveryLanguage() throws {
        let blank = try catalogue(".22 Long Knall")
        let lr = try catalogue(".22 LR")
        for query in ["Platzpatrone", "Knall", "blank", "à blanc", "a blanc", "a salve"] {
            XCTAssertTrue(blank.matches(query), query)
            XCTAssertFalse(lr.matches(query), query)
        }
        XCTAssertTrue(blank.matches(".22 Platzpatrone"), "the words in any order, in name and type")
        XCTAssertTrue(blank.matches("Platzpatrone .22"))
        XCTAssertFalse(try catalogue(".45 Knall").matches(".22 Platzpatrone"))
        XCTAssertFalse(lr.matches(".22 Platzpatrone"))
        XCTAssertTrue(try catalogue("4.5 mm Diabolo").matches("air rifle"))
        // A type word from its start and from four letters, not a few letters somewhere inside it
        // («Schrot», «cartouche de chasse», «shotgun shell»).
        let shell = try catalogue("12/70")
        XCTAssertTrue(shell.matches("cart"))
        XCTAssertTrue(shell.matches("12 Schrotpatrone"))
        for query in ["rot", "car", "gun", "shell", "chasse", "patrone"] {
            XCTAssertFalse(shell.matches(query), query)
        }
    }

    /// calibre-data's shot loads (the .22 Long Shot, the Flobert à plombs rounds; `shotLoad` in the catalogue) are
    /// blanks to draw, but they have the shot words («Schrot»), not the blank words.
    func testShotLoadsHaveTheShotWordsNotTheBlankWords() throws {
        func item(_ fields: String) throws -> CaliberCatalog.Item {
            let json = #"{"calibers": [{"id": ".22 Long Shot", "name": ".22 Long Shot", "category": "Randfeuer", "aliases": [],"#
                + #" "kind": "rimfire", "outline": {"width": 7.06, "height": 22.38}, "blank": true"# + fields + "}]}"
            return try XCTUnwrap(CaliberCatalog.decodeFile(Data(json.utf8))?.calibers.first)
        }
        let shotLoad = try item(#", "shotLoad": true"#)
        let blank = try item("")
        XCTAssertEqual(shotLoad.typeKey, CaliberCatalog.Item.typeKey("shot"))
        XCTAssertEqual(blank.typeKey, CaliberCatalog.Item.typeKey("blank"))
        let words = CaliberCatalog.typeWords(try XCTUnwrap(shotLoad.typeKey)).map(CaliberCatalog.searchKey)
        for word in ["Schrot", "shotgun shell", "cartouche"] {
            XCTAssertTrue(words.contains { $0.hasPrefix(CaliberCatalog.searchKey(word)) }, word)
        }
        XCTAssertFalse(words.contains { $0.hasPrefix(CaliberCatalog.searchKey("Platzpatrone")) })
        // The catalogue's own shot loads (from the calibre-data that brings them) have the shot words too.
        for item in CaliberCatalog.items where item.shotLoad == true {
            XCTAssertEqual(item.typeKey, CaliberCatalog.Item.typeKey("shot"), item.id)
        }
    }

    func testFindsCalibresByTheirCategoryInEveryLanguage() throws {
        let shotgun = try catalogue("12/70")
        let nine = try catalogue("9x19")
        for query in ["Flinte", "shotgun", "Schrot"] {
            XCTAssertTrue(shotgun.matches(query), query)
            XCTAssertFalse(nine.matches(query), query)
        }
        XCTAssertTrue(nine.matches("Kurzwaffe"))
        XCTAssertTrue(nine.matches("handgun"))
        XCTAssertTrue(nine.matches("arme de poing"))
        // Not a word inside a category name: «long» is in «arme longue», «kurz» in «Kurzwaffe» (review of PR 211).
        let rem = try catalogue(".223 Remington")
        XCTAssertFalse(rem.matches(".22 Long Rifle"))
        XCTAssertFalse(rem.matches("long"))
        XCTAssertFalse(nine.matches("9 mm kurz"))
        XCTAssertTrue(try catalogue("9 mm kurz").matches("9 mm kurz"))
        XCTAssertTrue(try catalogue(".22 LR").matches(".22 Long Rifle"))
        XCTAssertFalse(nine.matches("/"), "nothing but separators")
        XCTAssertTrue(try catalogue("12/70").matches("/"))
        let own = Caliber(name: "6.5 Wildcat", category: CaliberCatalog.Category.rifle.rawValue)
        context.insert(own)
        XCTAssertTrue(own.matches("Langwaffe"), "an own calibre by the category the user chose")
        XCTAssertFalse(own.matches("Kurzwaffe"))
    }

    func testFindsCaseNumbersOnlyWithTheirMaker() {
        let keys = ["DWM 480C", "DWM 480D", "GR 927"].map(CaliberCatalog.caseNumberKey)
        // The maker and the number, spelled any way, or the start of a number.
        for query in ["DWM 480C", "dwm480c", "DWM 480 C", "DWM 480", "dwm 48", "GR 927", "gr927"] {
            XCTAssertTrue(CaliberCatalog.findsCaseNumber(query, in: keys), query)
        }
        // A number or a maker alone, another maker's number, or an ordinary search.
        for query in ["480", "927", "480C", "DWM", "GR", "HP 480", "GR 480", "", "9x19", "Pist Pat 41"] {
            XCTAssertFalse(CaliberCatalog.findsCaseNumber(query, in: keys), query)
        }
        XCTAssertFalse(CaliberCatalog.findsCaseNumber("DWM 480", in: []), "a calibre without case numbers")
    }

    func testCatalogueCalibresAreFoundByTheirCaseNumbers() throws {
        let json = #"{"calibers": [{"id": "9x19 mm", "name": "9x19 mm", "category": "Kurzwaffe", "aliases": [],"#
            + #" "kind": "cartridge", "outline": {"width": 9.96, "height": 29.69}, "caseNumbers": ["DWM 480C", "GR 927"]}]}"#
        let item = try XCTUnwrap(CaliberCatalog.decodeFile(Data(json.utf8))?.calibers.first)
        XCTAssertEqual(item.caseNumbers, ["DWM 480C", "GR 927"])
        // Every calibre the catalogue gives case numbers to (from the calibre-data that brings [case_numbers] on)
        // is found by each of them, and only those calibres have any.
        for item in CaliberCatalog.items {
            let numbers = item.caseNumbers ?? []
            XCTAssertEqual(CaliberCatalog.caseNumberKeys(id: item.id), numbers.map(CaliberCatalog.caseNumberKey), item.id)
            let choice = CaliberChoice(item: item)
            for number in numbers {
                XCTAssertTrue(choice.matches(number), "\(item.id): \(number)")
            }
        }
    }

    func testOwnCalibresMatchOnTheirName() {
        let own = Caliber(name: "6.5 Wildcat")
        context.insert(own)
        XCTAssertTrue(own.matches("wildcat"))
        XCTAssertFalse(own.matches("K31"))
    }
}
