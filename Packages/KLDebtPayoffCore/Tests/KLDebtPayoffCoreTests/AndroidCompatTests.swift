import XCTest
@testable import KLDebtPayoffCore

/// iOS-side checks: dates, text formatting, Android JSON compatibility, prefs keys, store behaviour.
final class AndroidCompatTests: XCTestCase {
    func testVersionMatchesAndroid() {
        XCTAssertEqual(AppInfo.version, "1.1.4")
        XCTAssertEqual(AppInfo.versionCode, 6)
    }

    func testLocalDateMath() {
        XCTAssertEqual(LocalDate(2026, 1, 31).plusMonths(1), LocalDate(2026, 2, 28))
        XCTAssertEqual(LocalDate(2024, 1, 31).plusMonths(1), LocalDate(2024, 2, 29))
        XCTAssertEqual(LocalDate(2026, 12, 6).plusMonths(1), LocalDate(2027, 1, 6))
        XCTAssertEqual(LocalDate(2026, 3, 15).plusMonths(-4), LocalDate(2025, 11, 15))
        XCTAssertEqual(LocalDate(2026, 1, 1).plusDays(365), LocalDate(2027, 1, 1))
        XCTAssertEqual(LocalDate.daysBetween(LocalDate(2026, 1, 1), LocalDate(2026, 3, 1)), 59)
        XCTAssertEqual(LocalDate(1970, 1, 1).epochDay, 0)
        XCTAssertEqual(LocalDate.ofEpochDay(LocalDate(2026, 12, 6).epochDay), LocalDate(2026, 12, 6))
        XCTAssertEqual(LocalDate.parse("2026-12-06"), LocalDate(2026, 12, 6))
        XCTAssertNil(LocalDate.parse("2026-02-30"))
        XCTAssertEqual(LocalDate(2026, 12, 6).description, "2026-12-06")
    }

    func testTextFormats() {
        XCTAssertEqual(dateText(LocalDate(2026, 12, 6)), "Dec 6, 2026")
        XCTAssertEqual(stampText(LocalDateTime(LocalDate(2026, 12, 6), hour: 15, minute: 5)), "Sun Dec 6, 3:05 PM")
        XCTAssertEqual(stampText(LocalDateTime(LocalDate(2026, 12, 5), hour: 0, minute: 30)), "Sat Dec 5, 12:30 AM")
        XCTAssertEqual(money(9400), "$9,400.00")
        XCTAssertEqual(money(1234567.891), "$1,234,567.89")
        XCTAssertEqual(money(0), "$0.00")
        XCTAssertEqual(money(-5), "-$5.00")
        XCTAssertEqual(fmtNum(24.9), "24.90")
        XCTAssertEqual(parseNum("1,234.5"), 1234.5)
        XCTAssertNil(parseNum(""))
        XCTAssertNil(parseNum("abc"))
        XCTAssertEqual(durationText(0), "0 months")
        XCTAssertEqual(durationText(1), "1 month")
        XCTAssertEqual(durationText(7), "7 months")
        XCTAssertEqual(durationText(12), "1 year")
        XCTAssertEqual(durationText(24), "2 years")
        XCTAssertEqual(durationText(13), "1 yr 1 mo")
        XCTAssertEqual(durationText(30), "2 yrs 6 mo")
        XCTAssertTrue(isNumericInput("12,345.6"))
        XCTAssertFalse(isNumericInput("12a"))
    }

    func testProjTextAndDate() {
        let ok = Calc.project(1200, 0, 100, startDate: LocalDate(2026, 1, 1))
        XCTAssertEqual(projText(ok), "1 year")
        XCTAssertEqual(projDate(ok), "Jan 1, 2027")
        let never = Calc.project(5000, 24, 50, startDate: LocalDate(2026, 1, 1))
        XCTAssertEqual(projText(never), "Never")
        XCTAssertEqual(projDate(never), "-")
    }

    func testDecodesJsonWrittenByAndroid() throws {
        // Exactly the shape Store.kt's DebtJson.encode produces (ints for whole numbers, optional fields).
        let json = """
        [{"id":"d1","name":"Chase","startBalance":5000,"startDate":"2026-01-01","apr":24.99,"usualPayment":150,
          "events":[{"id":"e1","type":"PAYMENT","date":"2026-02-01","amount":150.0,"note":"","extra":false},
                    {"id":"e2","type":"STATEMENT","date":"2026-02-10","amount":4900}]}]
        """
        let d = try DebtJson.decode(json)
        XCTAssertEqual(d.count, 1)
        XCTAssertEqual(d[0].startBalance, 5000)
        XCTAssertEqual(d[0].events.count, 2)
        XCTAssertEqual(d[0].events[1].type, .STATEMENT)
        XCTAssertEqual(d[0].events[1].note, "")
        XCTAssertFalse(d[0].events[1].extra)
    }

    func testEncodedJsonHasAndroidFieldNames() throws {
        let d = Debt(id: "d1", name: "A", startBalance: 10, startDate: LocalDate(2026, 1, 1), apr: 1, usualPayment: 2,
                     events: [DebtEvent(id: "e", type: .CHARGE, date: LocalDate(2026, 1, 2), amount: 3, note: "n", extra: true)])
        let obj = try JSONSerialization.jsonObject(with: Data(DebtJson.encode([d]).utf8)) as! [[String: Any]]
        XCTAssertEqual(Set(obj[0].keys), ["id", "name", "startBalance", "startDate", "apr", "usualPayment", "events"])
        let e = (obj[0]["events"] as! [[String: Any]])[0]
        XCTAssertEqual(Set(e.keys), ["id", "type", "date", "amount", "note", "extra"])
        XCTAssertEqual(e["type"] as? String, "CHARGE")
        XCTAssertEqual(e["date"] as? String, "2026-01-02")
    }

    func testBadJsonThrows() {
        XCTAssertThrowsError(try DebtJson.decode("not json"))
        XCTAssertThrowsError(try DebtJson.decode("[{\"id\":\"x\"}]"))
    }

    func testPrefKeyNamesMatchAndroid() {
        XCTAssertEqual(PrefKeys.suite, "kl_debt_payoff")
        XCTAssertEqual(PrefKeys.debts, "debts")
        XCTAssertEqual(PrefKeys.trash, "trash")
        XCTAssertEqual(PrefKeys.unreadableBackup("debts"), "debts_unreadable_backup")
    }

    func testStoreTrashRestoreAndPersistence() {
        let prefs = MemoryPrefStorage()
        let s = DebtStore(prefs)
        let d = Debt(id: "a", name: "Card", startBalance: 100, startDate: LocalDate(2026, 1, 1), apr: 10, usualPayment: 20)
        s.upsert(d)
        s.upsert(Debt(id: "b", name: "Other", startBalance: 5, startDate: LocalDate(2026, 1, 1), apr: 0, usualPayment: 1))
        s.addEvent("a", DebtEvent(id: "e1", type: .PAYMENT, date: LocalDate(2026, 1, 5), amount: 20))
        XCTAssertEqual(s.debts.first { $0.id == "a" }!.events.count, 1)
        s.removeEvent("a", "e1")
        XCTAssertEqual(s.debts.first { $0.id == "a" }!.events.count, 0)
        s.moveToTrash("a")
        XCTAssertEqual(s.debts.map(\.id), ["b"])
        XCTAssertEqual(s.trash.map(\.id), ["a"])
        // reload from the same prefs: data survives
        let s2 = DebtStore(prefs)
        XCTAssertEqual(s2.debts.map(\.id), ["b"])
        XCTAssertEqual(s2.trash.map(\.id), ["a"])
        s2.restore("a")
        XCTAssertEqual(Set(s2.debts.map(\.id)), ["a", "b"])
        XCTAssertTrue(s2.trash.isEmpty)
        s2.moveToTrash("b"); s2.deleteForever("b")
        XCTAssertTrue(s2.trash.isEmpty)
        XCTAssertEqual(DebtStore(prefs).debts.map(\.id), ["a"])
    }

    func testUnreadableDataIsKeptNotThrownAway() {
        let prefs = MemoryPrefStorage()
        prefs.setString("debts", "{garbage")
        let s = DebtStore(prefs)
        XCTAssertTrue(s.debts.isEmpty)
        XCTAssertEqual(prefs.string("debts_unreadable_backup"), "{garbage")
    }

    func testUpsertReplacesById() {
        let s = DebtStore(MemoryPrefStorage())
        s.upsert(Debt(id: "a", name: "One", startBalance: 1, startDate: LocalDate(2026, 1, 1), apr: 0, usualPayment: 0))
        s.upsert(Debt(id: "a", name: "Two", startBalance: 1, startDate: LocalDate(2026, 1, 1), apr: 0, usualPayment: 0))
        XCTAssertEqual(s.debts.count, 1)
        XCTAssertEqual(s.debts[0].name, "Two")
    }

    func testChangelogParse() {
        let e = Changelog.parse("# Changelog\n\n## v1.1.3 (versionCode 5) - 2026-12-05\n- one\n- two\n\n## v1.1.2\n- x\n")
        XCTAssertEqual(e.count, 2)
        XCTAssertEqual(e[0].title, "v1.1.3 (versionCode 5) - 2026-12-05")
        XCTAssertEqual(e[0].lines, ["one", "two"])
    }

    func testDefaultsStorageRoundTrip() {
        let p = DefaultsPrefStorage(suite: "kl_debt_payoff_tests")
        p.setString("k", "v"); XCTAssertEqual(p.string("k"), "v")
        p.setString("k", nil); XCTAssertNil(p.string("k"))
    }
}
