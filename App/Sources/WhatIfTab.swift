import SwiftUI
import KLDebtPayoffCore

struct WhatIfTab: View {
    let debt: Debt
    @State private var balStr: String
    @State private var aprStr: String
    @State private var payStr: String
    @State private var extraStr = "0"
    @State private var lumpStr = "0"
    @State private var lumpMonthStr = "1"
    @State private var goalStr = "24"
    @State private var showSchedule = false

    init(debt: Debt) {
        self.debt = debt
        let s = Calc.snapshot(debt, LocalDate.today())
        _balStr = State(initialValue: fmtNum(s.balance))
        _aprStr = State(initialValue: fmtNum(debt.apr))
        _payStr = State(initialValue: fmtNum(debt.usualPayment))
    }

    var body: some View {
        let today = LocalDate.today()
        let bal = parseNum(balStr) ?? 0.0
        let apr = parseNum(aprStr) ?? 0.0
        let pay = parseNum(payStr) ?? 0.0
        let extra = parseNum(extraStr) ?? 0.0
        let lump = parseNum(lumpStr) ?? 0.0
        let lumpMonth = max(Int(lumpMonthStr) ?? 1, 1)
        let goalMonths = min(max(Int(goalStr) ?? 0, 0), Calc.MAX_MONTHS)
        let base = Calc.project(bal, apr, pay, startDate: today)
        let scen = Calc.project(bal, apr, pay, extraMonthly: extra, lump: lump, lumpMonth: lumpMonth, startDate: today)
        let monthlyInterest = bal * apr / 100.0 / 12.0

        ScrollView {
            LazyVStack(spacing: 12) {
                // ---- Inputs: your numbers ----
                CardBox {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle("Starting point")
                        Text("Pre-filled from your tracker. Change anything to play around - nothing here touches your real data.").font(.caption)
                        NumField(label: "Balance", text: $balStr, prefix: "$")
                        HStack(spacing: 8) {
                            NumField(label: "APR", text: $aprStr, suffix: "%")
                            NumField(label: "Monthly payment", text: $payStr, prefix: "$")
                        }
                        Button("Reset to tracker values") {
                            let s = Calc.snapshot(debt, LocalDate.today())
                            balStr = fmtNum(s.balance); aprStr = fmtNum(debt.apr); payStr = fmtNum(debt.usualPayment)
                            extraStr = "0"; lumpStr = "0"; lumpMonthStr = "1"
                        }
                        .buttonStyle(OutlinedButtonStyle()).fixedSize()
                    }
                }

                // ---- Inputs: extras ----
                CardBox {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle("Try extra payments")
                        Text("Extra each month: \(money(extra))").font(.subheadline)
                        Slider(value: Binding(
                            get: { min(max(extra, 0), 1000) },
                            set: { extraStr = fmtNum(($0 / 5).rounded() * 5) }
                        ), in: 0...1000).tint(KL.primary)
                        FlowLayout {
                            ForEach([25, 50, 100, 250], id: \.self) { inc in
                                Chip(label: "+$\(inc)") { extraStr = fmtNum(extra + Double(inc)) }
                            }
                            Chip(label: "Clear") { extraStr = "0" }
                        }
                        NumField(label: "Extra per month (exact)", text: $extraStr, prefix: "$")
                        Divider().padding(.vertical, 4)
                        Text("One-time lump sum (tax refund, bonus...)").font(.subheadline)
                        HStack(spacing: 8) {
                            NumField(label: "Amount", text: $lumpStr, prefix: "$")
                            NumField(label: "In month #", text: $lumpMonthStr, integer: true)
                        }
                    }
                }

                // ---- Results ----
                CardBox(container: KL.primaryContainer, textColor: KL.onPrimaryContainer) {
                    VStack(alignment: .leading, spacing: 0) {
                        SectionTitle("Result")
                        if bal <= 0.0 {
                            Text("Enter a balance above zero to see results.").font(.subheadline)
                        } else {
                            HStack {
                                Text("").frame(maxWidth: .infinity)
                                Text("Current plan").frame(maxWidth: .infinity, alignment: .trailing)
                                Text("With extras").frame(maxWidth: .infinity, alignment: .trailing)
                            }
                            .font(.subheadline.weight(.medium)).padding(.top, 8)
                            Divider()
                            CompareRow(label: "Time to pay off", a: projText(base), b: projText(scen), boldB: true)
                            CompareRow(label: "Debt-free on", a: projDate(base), b: projDate(scen))
                            CompareRow(label: "Total interest", a: base.paysOff ? money(base.totalInterest) : "-", b: scen.paysOff ? money(scen.totalInterest) : "-")
                            CompareRow(label: "Total paid", a: base.paysOff ? money(base.totalPaid) : "-", b: scen.paysOff ? money(scen.totalPaid) : "-")
                            Divider().padding(.vertical, 6)
                            Text(verdict(base, scen, pay, extra, monthlyInterest)).font(.subheadline).fontWeight(.semibold)
                        }
                    }
                }

                if bal > 0.0 {
                    // ---- Chart ----
                    CardBox {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle("Balance over time")
                            BalanceChart(a: base, b: scen, start: bal)
                            HStack(spacing: 16) {
                                Text("— Current plan").foregroundStyle(KL.outline)
                                Text("— With extras").foregroundStyle(KL.primary)
                            }
                            .font(.caption)
                        }
                    }

                    // ---- Quick compare ----
                    CardBox {
                        VStack(alignment: .leading, spacing: 0) {
                            SectionTitle("Extra per month, side by side")
                            HStack {
                                Text("Extra").frame(maxWidth: .infinity, alignment: .leading)
                                Text("Time").frame(maxWidth: .infinity, alignment: .trailing)
                                Text("Interest saved").frame(maxWidth: .infinity, alignment: .trailing)
                            }
                            .font(.subheadline.weight(.medium)).padding(.top, 8)
                            Divider()
                            ForEach([0, 25, 50, 100, 250, 500], id: \.self) { x in
                                let p = Calc.project(bal, apr, pay, extraMonthly: Double(x), startDate: today)
                                HStack {
                                    Text("+$\(x)").frame(maxWidth: .infinity, alignment: .leading)
                                    Text(projText(p)).frame(maxWidth: .infinity, alignment: .trailing)
                                    Text(p.paysOff && base.paysOff ? money(base.totalInterest - p.totalInterest) : "-").frame(maxWidth: .infinity, alignment: .trailing)
                                }
                                .font(.subheadline).padding(.vertical, 4)
                            }
                        }
                    }

                    // ---- Target date ----
                    CardBox {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle("Pay it off by a target")
                            NumField(label: "Months from now", text: $goalStr, integer: true)
                            if goalMonths > 0 {
                                let need = Calc.requiredPayment(bal, apr, goalMonths)
                                let p = Calc.project(bal, apr, need, startDate: today)
                                StatRow("Monthly payment needed", money(need), bold: true)
                                StatRow("Debt-free on", projDate(p))
                                StatRow("Total interest", money(p.totalInterest))
                                if pay > 0 {
                                    let diff = need - pay
                                    StatRow("Compared to your payment", diff > 0 ? "\(money(diff)) more per month" : "\(money(-diff)) less per month")
                                }
                            }
                        }
                    }

                    // ---- Schedule ----
                    HStack {
                        SectionTitle("Payment schedule (with extras)")
                        Spacer()
                        Toggle("", isOn: $showSchedule).labelsHidden().tint(KL.primary)
                    }
                    if showSchedule {
                        Grid(alignment: .trailing, horizontalSpacing: 8, verticalSpacing: 4) {
                            GridRow {
                                Text("#").gridColumnAlignment(.leading)
                                Text("Date").gridColumnAlignment(.leading)
                                Text("Paid"); Text("Interest"); Text("Balance")
                            }
                            .font(.caption.weight(.medium))
                            ForEach(scen.rows) { r in
                                GridRow {
                                    Text("\(r.month)")
                                    Text(dateText(r.date))
                                    Text(money(r.payment)); Text(money(r.interest)); Text(money(r.balance))
                                }
                                .font(.caption)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Text("Estimates use monthly interest of APR/12 on the balance, with the first payment one month from today.")
                        .font(.caption).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(16)
        }
        .background(KL.background)
        .scrollDismissesKeyboard(.interactively)
    }

    private func verdict(_ base: Projection, _ scen: Projection, _ pay: Double, _ extra: Double, _ monthlyInterest: Double) -> String {
        if base.paysOff && scen.paysOff {
            let saved = base.totalInterest - scen.totalInterest
            let mo = base.months - scen.months
            if saved <= 0.005 && mo <= 0 { return "No change yet - add an extra payment above." }
            return "You'd save \(money(saved)) in interest and finish \(durationText(mo)) sooner."
        } else if !base.paysOff && scen.paysOff {
            return "Your current payment never clears this debt (interest is about \(money(monthlyInterest))/mo). With the extras you'd be done in \(durationText(scen.months))."
        } else {
            return "Payments of \(money(pay + extra))/mo don't beat the interest (about \(money(monthlyInterest))/mo). You need more than that each month."
        }
    }
}

struct BalanceChart: View {
    let a: Projection, b: Projection, start: Double

    var body: some View {
        let maxM = max(1, max(a.months, b.months))
        VStack {
            Canvas { ctx, size in
                let w = size.width, h = size.height
                func y(_ v: Double) -> CGFloat { h * CGFloat(1.0 - min(max(v / start, 0.0), 1.0)) }
                func x(_ m: Int) -> CGFloat { w * CGFloat(m) / CGFloat(maxM) }
                var axis = Path(); axis.move(to: CGPoint(x: 0, y: h)); axis.addLine(to: CGPoint(x: w, y: h))
                ctx.stroke(axis, with: .color(KL.outlineVariant), lineWidth: 2)
                var mid = Path(); mid.move(to: CGPoint(x: 0, y: h / 2)); mid.addLine(to: CGPoint(x: w, y: h / 2))
                ctx.stroke(mid, with: .color(KL.outlineVariant), lineWidth: 1)
                func line(_ p: Projection) -> Path {
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: y(start)))
                    for r in p.rows { path.addLine(to: CGPoint(x: x(r.month), y: y(r.balance))) }
                    return path
                }
                let style = StrokeStyle(lineWidth: 3, lineCap: .round)
                ctx.stroke(line(a), with: .color(KL.outline), style: style)
                ctx.stroke(line(b), with: .color(KL.primary), style: style)
            }
            .frame(height: 180)
            HStack {
                Text("Today").font(.caption)
                Spacer()
                Text(durationText(maxM)).font(.caption)
            }
        }
    }
}
