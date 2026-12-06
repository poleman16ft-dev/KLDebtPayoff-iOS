import Foundation

/// Kotlin's Math.round(x * 100) / 100: halves round toward +infinity.
public func round2(_ x: Double) -> Double { ((x * 100.0) + 0.5).rounded(.down) / 100.0 }

public enum Calc {
    public static let MAX_MONTHS = 1200

    /// Live balance as of `asOf`. Interest accrues daily at APR/365, compounding daily (how cards behave).
    /// Events dated after `asOf` are ignored. Same-day order: payments, charges, then statement sync (EventType order).
    public static func snapshot(_ debt: Debt, _ asOf: LocalDate) -> Snapshot {
        var bal = debt.startBalance
        var cursor = debt.startDate
        var paid = 0.0, extra = 0.0, interest = 0.0, charges = 0.0, adj = 0.0
        let daily = 1.0 + debt.apr / 100.0 / 365.0

        func accrue(_ to: LocalDate) {
            if to.isAfter(cursor) {
                let days = Double(LocalDate.daysBetween(cursor, to))
                let i = bal * (pow(daily, days) - 1.0)
                bal += i
                interest += i
                cursor = to
            }
        }

        // Stable sort by (date, type ordinal): ties keep their insertion order, like Kotlin's sortedWith.
        let sorted = debt.events.enumerated()
            .filter { !$0.element.date.isAfter(asOf) }
            .sorted { a, b in
                if a.element.date != b.element.date { return a.element.date < b.element.date }
                if a.element.type.ordinal != b.element.type.ordinal { return a.element.type.ordinal < b.element.type.ordinal }
                return a.offset < b.offset
            }
            .map { $0.element }

        for e in sorted {
            accrue(e.date)
            bal = round2(bal)
            switch e.type {
            case .PAYMENT:
                let applied = min(e.amount, bal)
                bal -= applied
                paid += applied
                if e.extra { extra += applied }
            case .CHARGE:
                bal += e.amount
                charges += e.amount
            case .STATEMENT:
                adj += e.amount - bal
                bal = e.amount
            }
            bal = round2(bal)
        }
        accrue(asOf)
        bal = round2(bal)
        return Snapshot(
            balance: bal, totalPaid: round2(paid), extraPaid: round2(extra), totalInterest: round2(interest),
            totalCharges: round2(charges), adjustments: round2(adj), dailyInterest: round2(bal * debt.apr / 100.0 / 365.0))
    }

    /// Month-by-month payoff projection (interest = balance x APR/12 each month).
    /// First payment lands one month after `startDate`.
    /// `lump` is a one-time extra payment made in month `lumpMonth` (1 = first payment).
    public static func project(
        _ balance: Double, _ apr: Double, _ payment: Double,
        extraMonthly: Double = 0.0, lump: Double = 0.0, lumpMonth: Int = 1, startDate: LocalDate = .today()
    ) -> Projection {
        var bal = round2(balance)
        if bal <= 0.0 { return Projection(months: 0, totalInterest: 0.0, totalPaid: 0.0, payoffDate: startDate, rows: [], paysOff: true) }
        let r = apr / 100.0 / 12.0
        var rows: [Row] = []
        var totInterest = 0.0, totPaid = 0.0
        var m = 0
        let lastSpecial = lump > 0.0 ? lumpMonth : 1
        var paysOff = true

        while bal > 0.0 {
            if m >= MAX_MONTHS { paysOff = false; break }
            m += 1
            let prev = bal
            let interest = round2(bal * r)
            var pay = payment + extraMonthly + (m == lumpMonth ? lump : 0.0)
            pay = min(pay, round2(bal + interest))
            if pay < 0.0 { pay = 0.0 }
            bal = round2(bal + interest - pay)
            totInterest += interest
            totPaid += pay
            rows.append(Row(month: m, date: startDate.plusMonths(m), payment: round2(pay), interest: interest, principal: round2(pay - interest), balance: bal))
            // Once every special payment is behind us, a balance that isn't falling never will.
            if m > lastSpecial && bal >= prev { paysOff = false; break }
        }
        let months = rows.count
        return Projection(
            months: months, totalInterest: round2(totInterest), totalPaid: round2(totPaid),
            payoffDate: paysOff ? startDate.plusMonths(months) : nil, rows: rows, paysOff: paysOff)
    }

    /// Monthly payment (rounded up to the cent) that clears `balance` in `months` months.
    public static func requiredPayment(_ balance: Double, _ apr: Double, _ months: Int) -> Double {
        if balance <= 0.0 || months <= 0 { return 0.0 }
        let r = apr / 100.0 / 12.0
        let raw = r == 0.0 ? balance / Double(months) : balance * r / (1.0 - pow(1.0 + r, -Double(months)))
        return (raw * 100.0 - 1e-9).rounded(.up) / 100.0
    }
}
