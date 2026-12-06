import Foundation

/// A calendar date with no time zone, like java.time.LocalDate (the Android app's date type).
public struct LocalDate: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int   // 1...12
    public let day: Int     // 1...31

    public init(_ year: Int, _ month: Int, _ day: Int) { self.year = year; self.month = month; self.day = day }

    public static func isLeap(_ y: Int) -> Bool { (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 }
    public static func daysIn(_ y: Int, _ m: Int) -> Int {
        switch m { case 2: return isLeap(y) ? 29 : 28; case 4, 6, 9, 11: return 30; default: return 31 }
    }

    /// Days since 1970-01-01 (Howard Hinnant's civil-from-days algorithm).
    public var epochDay: Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }

    public static func ofEpochDay(_ z0: Int) -> LocalDate {
        let z = z0 + 719468
        let era = (z >= 0 ? z : z - 146096) / 146097
        let doe = z - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
        let y = yoe + era * 400
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        return LocalDate(m <= 2 ? y + 1 : y, m, d)
    }

    public func plusDays(_ n: Int) -> LocalDate { LocalDate.ofEpochDay(epochDay + n) }

    /// Like java.time: add months, then clamp the day to the length of the target month.
    public func plusMonths(_ n: Int) -> LocalDate {
        let total = year * 12 + (month - 1) + n
        let y = Int((Double(total) / 12).rounded(.down))
        let m = total - y * 12 + 1
        return LocalDate(y, m, min(day, LocalDate.daysIn(y, m)))
    }

    public func isAfter(_ o: LocalDate) -> Bool { self > o }
    public static func daysBetween(_ a: LocalDate, _ b: LocalDate) -> Int { b.epochDay - a.epochDay }

    /// 0 = Sunday ... 6 = Saturday.
    public var weekday: Int { ((epochDay % 7) + 7 + 4) % 7 }

    public static func < (a: LocalDate, b: LocalDate) -> Bool { a.epochDay < b.epochDay }

    /// ISO yyyy-MM-dd, the same text LocalDate.toString() writes on Android.
    public var description: String { String(format: "%04d-%02d-%02d", year, month, day) }

    public static func parse(_ s: String) -> LocalDate? {
        let p = s.split(separator: "-", omittingEmptySubsequences: false)
        guard p.count == 3, p[0].count == 4, p[1].count == 2, p[2].count == 2,
              let y = Int(p[0]), let m = Int(p[1]), let d = Int(p[2]),
              (1...12).contains(m), d >= 1, d <= daysIn(y, m) else { return nil }
        return LocalDate(y, m, d)
    }

    public static func today(_ cal: Calendar = .current, now: Date = Date()) -> LocalDate {
        let c = cal.dateComponents([.year, .month, .day], from: now)
        return LocalDate(c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }
}

/// Local date plus time of day, for the "Updated Sat Dec 6, 3:41 PM" stamp.
public struct LocalDateTime: Hashable, Sendable {
    public let date: LocalDate
    public let hour: Int
    public let minute: Int
    public init(_ date: LocalDate, hour: Int, minute: Int) { self.date = date; self.hour = hour; self.minute = minute }
    public static func now(_ cal: Calendar = .current, now: Date = Date()) -> LocalDateTime {
        let c = cal.dateComponents([.hour, .minute], from: now)
        return LocalDateTime(LocalDate.today(cal, now: now), hour: c.hour ?? 0, minute: c.minute ?? 0)
    }
}
