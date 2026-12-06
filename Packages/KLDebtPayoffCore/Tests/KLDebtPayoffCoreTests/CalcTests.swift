import XCTest
@testable import KLDebtPayoffCore

/// Port of CalcTest.kt (Android) test for test.
final class CalcTests: XCTestCase {
    let d0 = LocalDate(2026, 1, 1)

    func debt(_ bal: Double, _ apr: Double, _ pay: Double = 0.0, events: [DebtEvent] = []) -> Debt {
        Debt(id: "id", name: "Card", startBalance: bal, startDate: d0, apr: apr, usualPayment: pay, events: events)
    }
    func ev(_ t: EventType, _ date: LocalDate, _ amt: Double, extra: Bool = false) -> DebtEvent {
        DebtEvent(id: newId(), type: t, date: date, amount: amt, note: "", extra: extra)
    }
    func proj(_ b: Double, _ a: Double, _ p: Double, extra: Double = 0, lump: Double = 0, lumpMonth: Int = 1) -> Projection {
        Calc.project(b, a, p, extraMonthly: extra, lump: lump, lumpMonth: lumpMonth, startDate: d0)
    }

    // ---------- projection ----------
    func testZeroInterestPaysEvenly() {
        let p = proj(1200, 0, 100)
        XCTAssertEqual(p.months, 12)
        XCTAssertEqual(p.totalInterest, 0, accuracy: 0.001)
        XCTAssertEqual(p.totalPaid, 1200, accuracy: 0.001)
        XCTAssertEqual(p.payoffDate, LocalDate(2027, 1, 1))
        XCTAssertEqual(p.rows.last!.balance, 0)
    }
    func testMatchesStandardLoanFormula() {
        let p = proj(10000, 12, 888.49)
        XCTAssertEqual(p.months, 12)
        XCTAssertEqual(p.totalInterest, 661.9, accuracy: 1.0)
        XCTAssertTrue(p.paysOff)
    }
    func testPaymentBelowInterestNeverPaysOff() {
        let p = proj(5000, 24, 50)
        XCTAssertFalse(p.paysOff)
        XCTAssertNil(p.payoffDate)
        XCTAssertTrue(p.rows.count < 10)
    }
    func testPaymentEqualToInterestNeverPaysOff() { XCTAssertFalse(proj(5000, 24, 100).paysOff) }
    func testZeroPaymentNeverPaysOff() { XCTAssertFalse(proj(1000, 18, 0).paysOff) }
    func testExtraPaymentsSaveTimeAndInterest() {
        let base = proj(5000, 19.99, 150)
        let more = proj(5000, 19.99, 150, extra: 100)
        XCTAssertTrue(base.paysOff && more.paysOff)
        XCTAssertTrue(more.months < base.months)
        XCTAssertTrue(more.totalInterest < base.totalInterest)
        XCTAssertEqual(5000 + more.totalInterest, more.totalPaid, accuracy: 0.05)
        XCTAssertEqual(5000 + base.totalInterest, base.totalPaid, accuracy: 0.05)
    }
    func testLumpSumHelps() {
        let base = proj(5000, 19.99, 150)
        let lump = proj(5000, 19.99, 150, lump: 1000, lumpMonth: 3)
        XCTAssertTrue(lump.months < base.months)
        XCTAssertTrue(lump.totalInterest < base.totalInterest)
        XCTAssertEqual(lump.rows[2].payment, 1150, accuracy: 0.001)
    }
    func testLumpSumRescuesUnpayableDebtLaterOn() { XCTAssertFalse(proj(5000, 24, 50, lump: 500, lumpMonth: 4).paysOff) }
    func testLumpSumThatClearsEverything() {
        let p = proj(5000, 24, 50, lump: 6000, lumpMonth: 2)
        XCTAssertTrue(p.paysOff)
        XCTAssertEqual(p.months, 2)
    }
    func testLastPaymentIsTrimmedToBalance() {
        let p = proj(250, 0, 100)
        XCTAssertEqual(p.months, 3)
        XCTAssertEqual(p.rows.last!.payment, 50, accuracy: 0.001)
    }
    func testAlreadyPaidOff() {
        let p = proj(0, 20, 100)
        XCTAssertEqual(p.months, 0)
        XCTAssertTrue(p.paysOff)
    }
    func testRequiredPaymentActuallyWorks() {
        for (bal, apr, n) in [(8000.0, 22.9, 24), (1500.0, 0.0, 10), (25000.0, 7.5, 60)] {
            let pay = Calc.requiredPayment(bal, apr, n)
            let ok = proj(bal, apr, pay)
            XCTAssertTrue(ok.paysOff && ok.months <= n, "n=\(n) should finish in <= \(n) months, got \(ok.months)")
            let short = proj(bal, apr, pay - 1.0)
            XCTAssertTrue(!short.paysOff || short.months > n, "a dollar less should take longer than \(n)")
        }
    }

    // ---------- live tracker ----------
    func testNoEventsNoInterestAtZeroApr() {
        let s = Calc.snapshot(debt(1000, 0), LocalDate(2026, 6, 1))
        XCTAssertEqual(s.balance, 0 + 1000)
        XCTAssertEqual(s.totalInterest, 0)
    }
    func testDailyInterestAccrues() {
        let s = Calc.snapshot(debt(1000, 36.5), d0.plusDays(10))
        XCTAssertEqual(s.balance, 1010.05, accuracy: 0.011)
        XCTAssertEqual(s.totalInterest, 10.05, accuracy: 0.011)
        XCTAssertEqual(s.dailyInterest, 1.01, accuracy: 0.011)
    }
    func testPaymentsChargesAndExtrasTracked() {
        let events = [ev(.PAYMENT, d0.plusDays(1), 100), ev(.PAYMENT, d0.plusDays(2), 50, extra: true), ev(.CHARGE, d0.plusDays(3), 25)]
        let s = Calc.snapshot(debt(1000, 0, events: events), d0.plusDays(30))
        XCTAssertEqual(s.balance, 875, accuracy: 0.001)
        XCTAssertEqual(s.totalPaid, 150, accuracy: 0.001)
        XCTAssertEqual(s.extraPaid, 50, accuracy: 0.001)
        XCTAssertEqual(s.totalCharges, 25, accuracy: 0.001)
    }
    func testFutureEventsAreIgnoredUntilTheirDate() {
        let events = [ev(.PAYMENT, d0.plusDays(20), 500)]
        XCTAssertEqual(Calc.snapshot(debt(1000, 0, events: events), d0.plusDays(10)).balance, 1000, accuracy: 0.001)
        XCTAssertEqual(Calc.snapshot(debt(1000, 0, events: events), d0.plusDays(20)).balance, 500, accuracy: 0.001)
    }
    func testPaymentLargerThanBalanceClampsToZero() {
        let s = Calc.snapshot(debt(100, 0, events: [ev(.PAYMENT, d0.plusDays(1), 150)]), d0.plusDays(2))
        XCTAssertEqual(s.balance, 0)
        XCTAssertEqual(s.totalPaid, 100, accuracy: 0.001)
    }
    func testStatementBalanceOverridesComputedBalance() {
        let events = [ev(.PAYMENT, d0.plusDays(5), 100), ev(.STATEMENT, d0.plusDays(10), 950)]
        let s = Calc.snapshot(debt(1000, 0, events: events), d0.plusDays(10))
        XCTAssertEqual(s.balance, 950, accuracy: 0.001)
        XCTAssertEqual(s.adjustments, 50, accuracy: 0.001)
    }
    func testSameDayStatementComesAfterPayment() {
        let day = d0.plusDays(4)
        let events = [ev(.STATEMENT, day, 800), ev(.PAYMENT, day, 200)]
        XCTAssertEqual(Calc.snapshot(debt(1000, 0, events: events), day).balance, 800, accuracy: 0.001)
    }
    func testInterestKeepsAccruingAfterPayments() {
        let s = Calc.snapshot(debt(1000, 36.5, events: [ev(.PAYMENT, d0.plusDays(5), 500)]), d0.plusDays(10))
        let expected = (1000.0 * pow(1.001, 5.0) - 500.0) * pow(1.001, 5.0)
        XCTAssertEqual(s.balance, expected, accuracy: 0.02)
    }

    // ---------- storage ----------
    func testJsonRoundTrip() throws {
        var first = debt(1234.56, 24.99, 75, events: [
            ev(.PAYMENT, d0.plusDays(3), 75), ev(.PAYMENT, d0.plusDays(9), 20, extra: true),
            ev(.CHARGE, d0.plusDays(12), 9.99), ev(.STATEMENT, d0.plusDays(15), 1100)])
        first.name = "Chase \"Sapphire\" card"
        let original = [first, debt(0, 0)]
        XCTAssertEqual(try DebtJson.decode(DebtJson.encode(original)), original)
    }
}
