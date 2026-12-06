import XCTest
import SwiftUI
import UIKit
@testable import KLDebtPayoff
import KLDebtPayoffCore

/// Runs on the iPhone simulator in Codemagic: things that need Apple frameworks (bundle, SwiftUI screens, UserDefaults storage).
/// This app uses no Keychain, so there are no Keychain tests to skip.
final class AppTests: XCTestCase {
    func testChangelogIsBundledAndStartsAtThisVersion() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "CHANGELOG", withExtension: "md"))
        let entries = Changelog.parse(try String(contentsOf: url, encoding: .utf8))
        XCTAssertFalse(entries.isEmpty)
        XCTAssertTrue(try XCTUnwrap(entries.first).title.contains("v\(AppInfo.version)"), "newest CHANGELOG entry is for \(AppInfo.version)")
        XCTAssertTrue(entries[0].title.contains("versionCode \(AppInfo.versionCode)"))
    }

    func testVersionMatchesAndroid() {
        XCTAssertEqual(AppInfo.version, "1.1.3")
        XCTAssertEqual(AppInfo.versionCode, 5)
        XCTAssertEqual(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String, "1.1.3")
        XCTAssertEqual(Bundle.main.infoDictionary?["CFBundleVersion"] as? String, "5")
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.klventures.debtpayoff")
    }

    @MainActor func testAppStatePersistsLikeAndroid() {
        let prefs = MemoryPrefStorage()
        let s = AppState(prefs: prefs)
        s.upsert(Debt(id: "a", name: "Card", startBalance: 100, startDate: LocalDate(2026, 1, 1), apr: 10, usualPayment: 20))
        s.addEvent("a", DebtEvent(id: "e", type: .PAYMENT, date: LocalDate(2026, 1, 2), amount: 20))
        XCTAssertNotNil(prefs.string("debts"))   // same key as Android
        XCTAssertEqual(AppState(prefs: prefs).debts.first?.events.count, 1)
        s.moveToTrash("a")
        XCTAssertEqual(s.trash.count, 1)
        XCTAssertNotNil(prefs.string("trash"))
        s.restore("a"); XCTAssertEqual(s.debts.count, 1)
    }

    @MainActor func testDefaultsStorageUsesTheAndroidSuiteName() {
        let p = DefaultsPrefStorage(suite: PrefKeys.suite)
        p.setString("__test", "x"); XCTAssertEqual(UserDefaults(suiteName: "kl_debt_payoff")?.string(forKey: "__test"), "x")
        p.setString("__test", nil)
    }

    @MainActor private func seeded() -> (AppState, String) {
        let s = AppState(prefs: MemoryPrefStorage())
        let start = LocalDate.today().plusDays(-40)
        s.upsert(Debt(id: "d1", name: "Chase card", startBalance: 5000, startDate: start, apr: 24.99, usualPayment: 150, events: [
            DebtEvent(id: "p1", type: .PAYMENT, date: start.plusDays(10), amount: 150),
            DebtEvent(id: "p2", type: .PAYMENT, date: start.plusDays(20), amount: 50, extra: true),
            DebtEvent(id: "c1", type: .CHARGE, date: start.plusDays(25), amount: 30, note: "gas"),
            DebtEvent(id: "s1", type: .STATEMENT, date: start.plusDays(30), amount: 4900),
            DebtEvent(id: "f1", type: .PAYMENT, date: LocalDate.today().plusDays(5), amount: 100),
        ]))
        s.upsert(Debt(id: "d2", name: "Store card", startBalance: 800, startDate: start, apr: 0, usualPayment: 0))
        return (s, "d1")
    }

    @MainActor private func render<V: View>(_ v: V, _ name: String) {
        let w = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let vc = UIHostingController(rootView: v)
        w.rootViewController = vc; w.makeKeyAndVisible()
        vc.view.setNeedsLayout(); vc.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertGreaterThan(vc.view.bounds.height, 0, name)
        let size = vc.sizeThatFits(in: CGSize(width: 390, height: 10_000))
        XCTAssertGreaterThan(size.height, 100, "\(name) has content")
        w.isHidden = true
    }

    @MainActor func testScreensRenderWithoutCrashing() {
        let (s, id) = seeded()
        let debt = s.debts.first { $0.id == id }!
        render(RootView().environment(s), "home")
        render(NavigationStack { DetailView(debtId: id) }.environment(s), "detail")
        render(NavigationStack { TrackerTab(debt: debt, onAddEvent: { _ in }, onDeleteEvent: { _ in }) }, "tracker")
        render(NavigationStack { WhatIfTab(debt: debt) }, "what-if")
        render(DebtDialog(initial: debt, onSave: { _ in }, onDelete: {}), "edit dialog")
        render(DebtDialog(initial: nil, onSave: { _ in }, onDelete: nil), "add dialog")
        render(EventDialog(initial: .payment, usualPayment: 150, onSave: { _ in }), "event dialog")
        render(BalanceChart(a: Calc.project(5000, 24.99, 150), b: Calc.project(5000, 24.99, 150, extraMonthly: 100), start: 5000), "chart")
        let empty = AppState(prefs: MemoryPrefStorage())
        render(RootView().environment(empty), "empty home")
    }
}
