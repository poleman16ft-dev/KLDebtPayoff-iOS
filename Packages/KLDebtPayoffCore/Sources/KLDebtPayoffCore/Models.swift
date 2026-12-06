import Foundation

/// Port of Calc.kt data classes. Declaration order of EventType matters: same-day events sort by it.
public enum EventType: String, CaseIterable, Sendable {
    case PAYMENT, CHARGE, STATEMENT
    public var ordinal: Int { switch self { case .PAYMENT: return 0; case .CHARGE: return 1; case .STATEMENT: return 2 } }
}

/// One thing that happened to a debt: a payment (regular or extra), a new charge, or a statement balance sync.
public struct DebtEvent: Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    public var type: EventType
    public var date: LocalDate
    public var amount: Double
    public var note: String
    public var extra: Bool
    public init(id: String, type: EventType, date: LocalDate, amount: Double, note: String = "", extra: Bool = false) {
        self.id = id; self.type = type; self.date = date; self.amount = amount; self.note = note; self.extra = extra
    }
}

public struct Debt: Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var startBalance: Double
    public var startDate: LocalDate
    /// Annual percentage rate, e.g. 24.99
    public var apr: Double
    /// What the user normally pays each month
    public var usualPayment: Double
    public var events: [DebtEvent]
    public init(id: String, name: String, startBalance: Double, startDate: LocalDate, apr: Double, usualPayment: Double, events: [DebtEvent] = []) {
        self.id = id; self.name = name; self.startBalance = startBalance; self.startDate = startDate
        self.apr = apr; self.usualPayment = usualPayment; self.events = events
    }
}

public struct Snapshot: Equatable, Sendable {
    public let balance: Double
    public let totalPaid: Double
    public let extraPaid: Double
    public let totalInterest: Double
    public let totalCharges: Double
    /// Net change from "statement balance" syncs (positive = statement was higher than we computed)
    public let adjustments: Double
    public let dailyInterest: Double
}

public struct Row: Equatable, Sendable, Identifiable {
    public let month: Int
    public let date: LocalDate
    public let payment: Double
    public let interest: Double
    public let principal: Double
    public let balance: Double
    public var id: Int { month }
}

public struct Projection: Equatable, Sendable {
    public let months: Int
    public let totalInterest: Double
    public let totalPaid: Double
    public let payoffDate: LocalDate?
    public let rows: [Row]
    public let paysOff: Bool
}

public func newId() -> String { UUID().uuidString.lowercased() }
