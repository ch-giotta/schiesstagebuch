import XCTest
import SwiftData
@testable import Schiesstagebuch

/// The calibre list adds one calibre per visit and never takes one away (Raven, 2026-12-21).
final class CaliberPickerTests: ModelTestCase {
    /// Its own defaults: the test host's start-up clean-up reads the standard ones.
    private let defaults = UserDefaults(suiteName: "CaliberPickerTests-\(UUID().uuidString)")!

    private func choice(_ query: String) throws -> CaliberChoice {
        let id = try XCTUnwrap(CaliberCatalog.match(query)).id
        return try XCTUnwrap(CaliberChoice.all([]).first { $0.catalogID == id })
    }

    func testPickingACatalogueEntryAddsItsRecord() throws {
        let picked = CaliberPicker.picking(try choice("9x19"), into: [], context: context, defaults: defaults)
        XCTAssertEqual(picked.map(\.name), ["9x19 mm"])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Caliber>()), 1)
    }

    func testPickingAddsToTheCalibresAlreadyChosen() throws {
        let first = CaliberPicker.picking(try choice(".308 Winchester"), into: [], context: context, defaults: defaults)
        let both = CaliberPicker.picking(try choice("7.62x51 mm NATO"), into: first, context: context, defaults: defaults)
        XCTAssertEqual(both.count, 2)
        XCTAssertTrue(both.isSuperset(of: first))
    }

    /// The old list switched a chosen calibre off again; now a second tap leaves it chosen.
    func testPickingAChosenCalibreKeepsIt() throws {
        let record = Caliber(name: "9x19 mm")
        context.insert(record)
        let picked = CaliberPicker.picking(CaliberChoice(record: record), into: [record], context: context, defaults: defaults)
        XCTAssertEqual(picked, [record])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Caliber>()), 1)
    }
}
