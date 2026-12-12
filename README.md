# KL Debt Payoff v1.1.4

Native iPhone version of the KL Debt Payoff Android app (credit-card payoff tracker + what-if calculator).
Same version number and versionCode as Android: **1.1.4 (6)**. Every change goes into both apps under the same version.

- **Tracker**: live balance (daily-compounding interest, updated every 30 s), payments / extra payments / new charges / statement-balance syncs, history with undo, payoff date at your usual payment.
- **What-If**: extra monthly payment (slider, chips, exact), one-time lump sum, plan vs. extras comparison, balance chart, side-by-side extras table, "pay it off by a target" calculator, month-by-month schedule.
- Deleted debts go to **Recently deleted** and can be restored.

## Layout
- `Packages/KLDebtPayoffCore`: shared logic (Calc, dates, formatting, Android-compatible JSON, storage). No UIKit/SwiftUI, so `swift test` runs on Linux.
- `App/`: SwiftUI app. `project.yml`: XcodeGen project (`xcodegen generate`).
- `AppTests/`: simulator tests (bundle, persistence, screens render).
- `codemagic.yaml`: Codemagic workflow (xcodegen, core `swift test`, simulator tests, unsigned build, unsigned `.ipa`).

## Android compatibility
Same storage key names as the Android SharedPreferences file `kl_debt_payoff`: `debts`, `trash` (JSON strings with identical field names), plus `debts_unreadable_backup` / `trash_unreadable_backup`. A backup of those values moves between the two apps unchanged.

## Not ported (see PORTING.md)
AdMob banner (Android only).

Android repo: poleman16ft-dev/KLDebtPayoff (package `com.klventures.debtpayoff`).
