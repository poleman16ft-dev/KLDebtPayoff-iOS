import SwiftUI
import KLDebtPayoffCore

enum Kind: CaseIterable {
    case payment, extra, charge, statement
    var label: String {
        switch self { case .payment: return "Payment"; case .extra: return "Extra payment"; case .charge: return "New charge"; case .statement: return "Statement balance" }
    }
}

struct TrackerTab: View {
    let debt: Debt
    let onAddEvent: (DebtEvent) -> Void
    let onDeleteEvent: (DebtEvent) -> Void
    @Environment(\.scenePhase) private var phase
    // "Live": re-check the clock every 30s so interest accrual and the timestamp stay current.
    @State private var now = LocalDateTime.now()
    @State private var dialogKind: Kind?

    var body: some View {
        let today = now.date
        let snap = Calc.snapshot(debt, today)
        let proj = Calc.project(snap.balance, debt.apr, debt.usualPayment, startDate: today)
        let history = debt.events.enumerated().sorted { a, b in
            if a.element.date != b.element.date { return a.element.date > b.element.date }
            if a.element.type.ordinal != b.element.type.ordinal { return a.element.type.ordinal > b.element.type.ordinal }
            return a.offset < b.offset
        }.map { $0.element }
        let owedSoFar = snap.totalPaid + snap.balance
        let progress = owedSoFar > 0 ? min(max(snap.totalPaid / owedSoFar, 0), 1) : 0

        ScrollView {
            LazyVStack(spacing: 12) {
                CardBox(container: KL.primaryContainer, textColor: KL.onPrimaryContainer) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("LIVE BALANCE").font(.subheadline.weight(.medium))
                        Text(money(snap.balance)).font(.system(size: 36, weight: .bold))
                        Text("Updated \(stampText(now))").font(.caption)
                        ProgressView(value: progress).tint(KL.primary).padding(.top, 8)
                        Text("\(Int(progress * 100))% of what you've owed so far is paid").font(.caption)
                        Divider().padding(.vertical, 8)
                        StatRow("Started at", "\(money(debt.startBalance)) (\(dateText(debt.startDate)))")
                        StatRow("Total paid", money(snap.totalPaid))
                        StatRow("   of which extra", money(snap.extraPaid))
                        StatRow("Interest accrued", money(snap.totalInterest))
                        StatRow("Interest per day now", money(snap.dailyInterest))
                        if snap.totalCharges > 0 { StatRow("New charges added", money(snap.totalCharges)) }
                        if snap.adjustments != 0.0 {
                            StatRow("Statement adjustments", (snap.adjustments > 0 ? "+" : "") + money(snap.adjustments))
                        }
                    }
                }
                CardBox {
                    VStack(alignment: .leading, spacing: 4) {
                        SectionTitle("At your usual payment (\(money(debt.usualPayment))/mo)")
                        if snap.balance <= 0.0 {
                            Text("This debt is paid off.").font(.subheadline)
                        } else if debt.usualPayment <= 0.0 {
                            Text("Set a usual monthly payment (pencil icon) to see a payoff date.").font(.subheadline)
                        } else if !proj.paysOff {
                            Text("That payment doesn't cover the interest (about \(money(snap.balance * debt.apr / 100.0 / 12.0))/mo), so the balance never goes down. Try a bigger payment on the What-If tab.")
                                .font(.subheadline)
                        } else {
                            StatRow("Debt-free on", projDate(proj), bold: true)
                            StatRow("Time left", durationText(proj.months))
                            StatRow("Interest still to pay", money(proj.totalInterest))
                            StatRow("Total still to pay", money(proj.totalPaid))
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    SectionTitle("Log something")
                    HStack(spacing: 8) {
                        Button("Payment") { dialogKind = .payment }.buttonStyle(FilledButtonStyle())
                        Button("Extra payment") { dialogKind = .extra }.buttonStyle(FilledButtonStyle())
                    }
                    HStack(spacing: 8) {
                        Button("New charge") { dialogKind = .charge }.buttonStyle(OutlinedButtonStyle())
                        Button("Statement balance") { dialogKind = .statement }.buttonStyle(OutlinedButtonStyle())
                    }
                    Text("Tip: the balance is estimated from your APR. When your real statement arrives, log its balance to line things up exactly.")
                        .font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                SectionTitle("History").frame(maxWidth: .infinity, alignment: .leading)
                if history.isEmpty { Text("Nothing logged yet.").font(.subheadline).frame(maxWidth: .infinity, alignment: .leading) }
                ForEach(history) { e in EventRow(e: e, scheduled: e.date.isAfter(today), onDelete: { onDeleteEvent(e) }) }
            }
            .padding(16)
        }
        .background(KL.background)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                now = LocalDateTime.now()
            }
        }
        .onChange(of: phase) { _, p in if p == .active { now = LocalDateTime.now() } }
        .sheet(item: $dialogKind) { k in EventDialog(initial: k, usualPayment: debt.usualPayment, onSave: { onAddEvent($0); dialogKind = nil }) }
    }
}

extension Kind: Identifiable { var id: String { label } }

private struct EventRow: View {
    let e: DebtEvent
    let scheduled: Bool
    let onDelete: () -> Void
    var body: some View {
        let label: String = {
            switch e.type {
            case .PAYMENT: return e.extra ? "Extra payment" : "Payment"
            case .CHARGE: return "New charge"
            case .STATEMENT: return "Statement balance"
            }
        }()
        let amountText = (e.type == .PAYMENT ? "-" : e.type == .CHARGE ? "+" : "= ") + money(e.amount)
        let amountColor: Color = e.type == .PAYMENT ? KL.primary : e.type == .CHARGE ? KL.error : KL.onSurface
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(label + (scheduled ? " (scheduled)" : "")).fontWeight(.semibold)
                Text(dateText(e.date) + (e.note.trimmingCharacters(in: .whitespaces).isEmpty ? "" : "  •  \(e.note)")).font(.caption)
            }
            Spacer()
            Text(amountText).font(.headline).foregroundStyle(amountColor)
            Button(action: onDelete) { Image(systemName: "trash") }.accessibilityLabel("Delete entry").padding(.leading, 4)
        }
        .padding(.leading, 16).padding(.vertical, 8).padding(.trailing, 12)
        .background(KL.card, in: RoundedRectangle(cornerRadius: 12))
        .foregroundStyle(KL.onSurface)
    }
}

struct EventDialog: View {
    let usualPayment: Double
    let onSave: (DebtEvent) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var kind: Kind
    @State private var amount: String
    @State private var date = LocalDate.today()
    @State private var note = ""

    init(initial: Kind, usualPayment: Double, onSave: @escaping (DebtEvent) -> Void) {
        self.usualPayment = usualPayment; self.onSave = onSave
        _kind = State(initialValue: initial)
        _amount = State(initialValue: initial == .payment && usualPayment > 0 ? fmtNum(usualPayment) : "")
    }

    var body: some View {
        let v = parseNum(amount)
        let valid = v.map { $0 > 0 || (kind == .statement && $0 >= 0) } ?? false
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    FlowLayout { ForEach(Kind.allCases) { k in Chip(label: k.label, selected: kind == k) { kind = k } } }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    NumField(label: kind == .statement ? "Balance on statement" : "Amount", text: $amount, prefix: "$")
                    DateField(label: "Date", date: $date)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Note (optional)").font(.caption).foregroundStyle(KL.outline)
                        TextField("", text: $note)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(KL.outline, lineWidth: 1))
                }
                .padding()
            }
            .navigationTitle("Add entry").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let t: EventType = (kind == .payment || kind == .extra) ? .PAYMENT : kind == .charge ? .CHARGE : .STATEMENT
                        onSave(DebtEvent(id: newId(), type: t, date: date, amount: v ?? 0.0,
                                         note: note.trimmingCharacters(in: .whitespaces), extra: kind == .extra))
                    }.disabled(!valid)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
