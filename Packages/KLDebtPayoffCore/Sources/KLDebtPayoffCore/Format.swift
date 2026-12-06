import Foundation

// Port of Common.kt text helpers. Hand-rolled (no DateFormatter/NumberFormatter) so output is identical on Linux and iOS.

private let monthShort = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
private let dayShort = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

/// "MMM d, yyyy" (US), e.g. "Dec 6, 2026".
public func dateText(_ d: LocalDate) -> String { "\(monthShort[d.month - 1]) \(d.day), \(d.year)" }

/// "EEE MMM d, h:mm a" (US), e.g. "Sun Dec 6, 3:41 PM".
public func stampText(_ t: LocalDateTime) -> String {
    let h12 = t.hour % 12 == 0 ? 12 : t.hour % 12
    return "\(dayShort[t.date.weekday]) \(monthShort[t.date.month - 1]) \(t.date.day), \(h12):" + String(format: "%02d", t.minute) + " \(t.hour < 12 ? "AM" : "PM")"
}

/// US currency like NumberFormat.getCurrencyInstance(Locale.US): "$1,234.56", "-$5.00".
public func money(_ x: Double) -> String {
    let neg = x < 0 && String(format: "%.2f", abs(x)) != "0.00"
    let s = String(format: "%.2f", abs(x))
    let parts = s.split(separator: ".")
    var whole = String(parts[0])
    var grouped = ""
    while whole.count > 3 { grouped = "," + whole.suffix(3) + grouped; whole = String(whole.dropLast(3)) }
    grouped = whole + grouped
    return (neg ? "-" : "") + "$" + grouped + "." + parts[1]
}

public func fmtNum(_ x: Double) -> String { String(format: "%.2f", x) }

/// "12,345.6" -> 12345.6; nil when it isn't a number (Kotlin's String.num()).
public func parseNum(_ s: String) -> Double? {
    let t = s.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)
    return t.isEmpty ? nil : Double(t)
}

public func durationText(_ months: Int) -> String {
    let y = months / 12
    let m = months % 12
    if months <= 0 { return "0 months" }
    if y == 0 { return "\(m) \(m == 1 ? "month" : "months")" }
    if m == 0 { return "\(y) \(y == 1 ? "year" : "years")" }
    return "\(y) yr\(y == 1 ? "" : "s") \(m) mo"
}

public func projText(_ p: Projection) -> String { p.paysOff ? durationText(p.months) : "Never" }

public func projDate(_ p: Projection) -> String { p.payoffDate.map(dateText) ?? "-" }

/// Characters the amount fields accept (digits, '.', ',').
public func isNumericInput(_ s: String) -> Bool { s.allSatisfy { $0.isNumber && $0.isASCII || $0 == "." || $0 == "," } }
