import SwiftUI
import KLDebtPayoffCore

struct HomeView: View {
    @Environment(AppState.self) private var app
    @Binding var path: [String]
    @State private var showAdd = false
    @State private var showTrash = false

    var body: some View {
        let today = LocalDate.today()
        let snaps = app.debts.map { ($0, Calc.snapshot($0, today)) }

        ZStack(alignment: .bottomTrailing) {
            ScrollView {
                LazyVStack(spacing: 12) {
                    if snaps.isEmpty {
                        CardBox {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionTitle("Add your first debt")
                                Text("Enter the starting balance and the card's interest rate (APR). Then log payments as you make them to watch the balance fall, and use the What-If tab to try extra payments.")
                                    .font(.subheadline)
                            }
                        }
                    } else {
                        let total = snaps.reduce(0.0) { $0 + $1.1.balance }
                        let perDay = snaps.reduce(0.0) { $0 + $1.1.dailyInterest }
                        let perMonth = snaps.reduce(0.0) { $0 + $1.1.balance * $1.0.apr / 100.0 / 12.0 }
                        CardBox(container: KL.primaryContainer, textColor: KL.onPrimaryContainer) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Total owed").font(.subheadline.weight(.medium))
                                Text(money(total)).font(.title.weight(.bold))
                                Text("Interest is costing about \(money(perDay))/day (\(money(perMonth))/mo)").font(.subheadline)
                            }
                        }
                        ForEach(snaps, id: \.0.id) { d, s in
                            Button { path.append(d.id) } label: { DebtCard(d: d, s: s) }.buttonStyle(.plain)
                        }
                    }
                    if !app.trash.isEmpty {
                        Button("Recently deleted (\(app.trash.count))") { showTrash = true }
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 96)
            }

            Button { showAdd = true } label: {
                Label("Add debt", systemImage: "plus").font(.headline)
                    .padding(.horizontal, 20).frame(height: 56)
                    .foregroundStyle(KL.onPrimaryContainer)
                    .background(KL.primaryContainer, in: RoundedRectangle(cornerRadius: 16))
                    .shadow(radius: 3, y: 2)
            }
            .padding(16)
        }
        .background(KL.background)
        .navigationTitle("KL Debt Payoff")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAdd) {
            DebtDialog(initial: nil, onSave: { d in app.upsert(d); showAdd = false; path.append(d.id) }, onDelete: nil)
        }
        .sheet(isPresented: $showTrash) { TrashSheet() }
    }
}

private struct DebtCard: View {
    let d: Debt, s: Snapshot
    var body: some View {
        let proj = Calc.project(s.balance, d.apr, d.usualPayment)
        let denom = s.totalPaid + s.balance
        let progress = denom > 0 ? min(max(s.totalPaid / denom, 0), 1) : 0
        CardBox {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(d.name).font(.headline).fontWeight(.semibold)
                    Spacer()
                    Text(money(s.balance)).font(.headline).fontWeight(.bold)
                }
                Text("\(fmtNum(d.apr))% APR  •  usual payment \(money(d.usualPayment))").font(.caption)
                ProgressView(value: progress).tint(KL.primary)
                Text(s.balance <= 0.0 ? "Paid off"
                     : proj.paysOff ? "Debt-free \(projDate(proj)) (\(durationText(proj.months)))"
                     : "Usual payment doesn't cover the interest")
                    .font(.subheadline)
            }
        }
    }
}

private struct TrashSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if app.trash.isEmpty { Text("Nothing here.") }
                    ForEach(app.trash) { d in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(d.name).fontWeight(.semibold)
                            Text("Started at \(money(d.startBalance)), \(d.events.count) entries").font(.caption)
                            HStack {
                                Button("Restore") { app.restore(d.id) }
                                Button("Delete forever", role: .destructive) { app.deleteForever(d.id) }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding()
            }
            .navigationTitle("Recently deleted").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
