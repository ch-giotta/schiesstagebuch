import Foundation
import SwiftData

/// Deleting records has side effects beyond the store: reminders must be cancelled or
/// recalculated. Keeping that in one place lets the views stay simple and the rules testable.
enum Deletion {
    /// Deletes a weapon with its maintenance records; entries keep existing without a weapon.
    /// Pending reminder notifications for the weapon are cancelled.
    static func delete(_ weapon: Weapon, in context: ModelContext) throws {
        MaintenanceNotifier.cancel(weapon)
        context.delete(weapon)
        try context.save()
    }

    /// Deletes a barrel. Entries that named it explicitly fall back to matching by calibre and date; the
    /// firearm's default passes to its next barrel, so it never has none.
    static func delete(_ barrel: Barrel, in context: ModelContext) throws {
        let weapon = barrel.weapon, wasDefault = barrel.isDefault
        context.delete(barrel)
        if wasDefault, let weapon, let next = weapon.sortedBarrels.first(where: { $0 != barrel }) { weapon.makeDefault(next) }
        try context.save()
    }

    /// Deletes entries and recalculates the shot-based reminders of the weapons they belonged to.
    /// Their event stays, even without a Stich left (Raven 2026-11-09): on its page the next Stich is added,
    /// and «Löschen» there deletes it. A swipe in the journal is `deleteJournalRow`.
    static func delete(_ entries: [Entry], in context: ModelContext) throws {
        let weapons = Set(entries.compactMap(\.weapon))
        entries.forEach(context.delete)
        try context.save()
        weapons.forEach { MaintenanceNotifier.refresh($0) }
    }

    /// Deletes an event with all its Stiche.
    static func delete(_ event: ShootingEvent, in context: ModelContext) throws {
        try delete(event.entries ?? [], in: context)
        context.delete(event)
        try context.save()
    }

    static func delete(_ entry: Entry, in context: ModelContext) throws {
        try delete([entry], in: context)
    }

    /// Whether `shown` are all the Stiche `event` has: its journal row is the whole event. An event without
    /// a Stich is one too. False while a filter or the search hides some of them.
    static func isWholeEvent(_ shown: [Entry], of event: ShootingEvent) -> Bool {
        Set(shown.map(\.persistentModelID)).isSuperset(of: (event.entries ?? []).map(\.persistentModelID))
    }

    /// A swipe on a journal row. The row is the event, so the event goes with its Stiche: the swipe left
    /// «Test · 0 Schuss» behind, to be swiped a second time (Raven 2026-11-28, build 1228). Stiche a filter
    /// or the search hides are not deleted unseen; then only the ones shown go and the event stays.
    static func deleteJournalRow(event: ShootingEvent?, shown: [Entry], in context: ModelContext) throws {
        if let event, isWholeEvent(shown, of: event) { try delete(event, in: context) } else { try delete(shown, in: context) }
    }
}
