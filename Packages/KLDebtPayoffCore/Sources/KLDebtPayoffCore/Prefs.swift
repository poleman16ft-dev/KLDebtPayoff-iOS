import Foundation

/// Key-value storage behind the app. Key names and value types match the Android SharedPreferences file "kl_debt_payoff":
///   "debts" (JSON string), "trash" (JSON string), and "debts_unreadable_backup" / "trash_unreadable_backup" (raw JSON kept
///   when a value couldn't be read). Keep these names in sync with Store.kt so backups work across both apps.
public enum PrefKeys {
    public static let suite = "kl_debt_payoff"
    public static let debts = "debts"
    public static let trash = "trash"
    public static func unreadableBackup(_ key: String) -> String { "\(key)_unreadable_backup" }
}

public protocol PrefStorage: AnyObject {
    func string(_ key: String) -> String?
    func setString(_ key: String, _ v: String?)
}

public final class MemoryPrefStorage: PrefStorage, @unchecked Sendable {
    private var m: [String: String] = [:]
    private let lock = NSLock()
    public init() {}
    public func string(_ key: String) -> String? { lock.lock(); defer { lock.unlock() }; return m[key] }
    public func setString(_ key: String, _ v: String?) { lock.lock(); m[key] = v; lock.unlock() }
}

/// UserDefaults suite "kl_debt_payoff".
public final class DefaultsPrefStorage: PrefStorage, @unchecked Sendable {
    let d: UserDefaults
    public init(suite: String = PrefKeys.suite) { d = UserDefaults(suiteName: suite) ?? .standard }
    public func string(_ key: String) -> String? { d.string(forKey: key) }
    public func setString(_ key: String, _ v: String?) { if let v { d.set(v, forKey: key) } else { d.removeObject(forKey: key) } }
}
