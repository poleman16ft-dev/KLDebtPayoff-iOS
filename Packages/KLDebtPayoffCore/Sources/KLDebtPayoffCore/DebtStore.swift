import Foundation

/// Port of Store.kt AppState: app data. Debts that are deleted go to `trash` (recoverable) instead of vanishing.
public final class DebtStore {
    public private(set) var debts: [Debt] = []
    public private(set) var trash: [Debt] = []
    private let prefs: PrefStorage

    public init(_ prefs: PrefStorage) {
        self.prefs = prefs
        debts = load(PrefKeys.debts)
        trash = load(PrefKeys.trash)
    }

    private func load(_ key: String) -> [Debt] {
        guard let raw = prefs.string(key) else { return [] }
        do { return try DebtJson.decode(raw) } catch {
            // Never throw away data we couldn't read: keep a copy and start clean.
            prefs.setString(PrefKeys.unreadableBackup(key), raw)
            return []
        }
    }

    private func persist() {
        prefs.setString(PrefKeys.debts, DebtJson.encode(debts))
        prefs.setString(PrefKeys.trash, DebtJson.encode(trash))
    }

    public func upsert(_ d: Debt) {
        if debts.contains(where: { $0.id == d.id }) { debts = debts.map { $0.id == d.id ? d : $0 } } else { debts.append(d) }
        persist()
    }

    public func moveToTrash(_ id: String) {
        guard let d = debts.first(where: { $0.id == id }) else { return }
        debts.removeAll { $0.id == id }
        trash.append(d)
        persist()
    }

    public func restore(_ id: String) {
        guard let d = trash.first(where: { $0.id == id }) else { return }
        trash.removeAll { $0.id == id }
        debts.append(d)
        persist()
    }

    public func deleteForever(_ id: String) {
        trash.removeAll { $0.id == id }
        persist()
    }

    public func addEvent(_ debtId: String, _ e: DebtEvent) {
        guard var d = debts.first(where: { $0.id == debtId }) else { return }
        d.events.append(e)
        upsert(d)
    }

    public func removeEvent(_ debtId: String, _ eventId: String) {
        guard var d = debts.first(where: { $0.id == debtId }) else { return }
        d.events.removeAll { $0.id == eventId }
        upsert(d)
    }
}
