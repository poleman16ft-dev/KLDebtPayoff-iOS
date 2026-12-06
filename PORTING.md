# KL Debt Payoff iOS port: progress log

Source of truth: Android KL Debt Payoff 1.1.3 (versionCode 5), repo poleman16ft-dev/KLDebtPayoff.
iOS repo: KLDebtPayoff-iOS (separate). Same version numbers; every change is made in both.

## Mapping
| Android | iOS |
|---|---|
| Calc.kt | Packages/KLDebtPayoffCore/Sources/KLDebtPayoffCore/Calc.swift, Models.swift |
| Store.kt (DebtJson, AppState) | DebtJson.swift, DebtStore.swift, Prefs.swift (same keys) |
| Common.kt (formatters) | Format.swift; fields in App/Sources/Common.swift |
| java.time.LocalDate | LocalDate.swift |
| HomeScreen / DetailScreen / TrackerTab / WhatIfTab | HomeView / DetailView / TrackerTab / WhatIfTab |
| CalcTest.kt | Tests/KLDebtPayoffCoreTests/CalcTests.swift (test for test) |

## Not ported
- AdMob banner: Google Mobile Ads SDK + an iOS AdMob app/ad unit are needed (no Apple developer account here; unsigned sideload build).
- No widget, sign-in or email in the Android app, so none here.
