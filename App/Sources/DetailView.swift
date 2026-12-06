import SwiftUI
import KLDebtPayoffCore

struct DetailView: View {
    let debtId: String
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var tab = 0
    @State private var showEdit = false
    @State private var undo: DebtEvent?

    var body: some View {
        Group {
            if let debt = app.debts.first(where: { $0.id == debtId }) {
                TabView(selection: $tab) {
                    TrackerTab(debt: debt, onAddEvent: { app.addEvent(debt.id, $0) }, onDeleteEvent: { e in delete(e, from: debt) })
                        .tabItem { Label("Tracker", systemImage: "list.bullet") }.tag(0)
                    WhatIfTab(debt: debt)
                        .tabItem { Label("What-If", systemImage: "wrench.and.screwdriver") }.tag(1)
                }
                .overlay(alignment: .bottom) { if let e = undo { snackbar(e, debt) } }
                .navigationTitle(debt.name).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showEdit = true } label: { Image(systemName: "pencil") }.accessibilityLabel("Edit debt")
                    }
                }
                .sheet(isPresented: $showEdit) {
                    DebtDialog(initial: debt, onSave: { app.upsert($0); showEdit = false },
                               onDelete: { app.moveToTrash(debt.id); showEdit = false; dismiss() })
                }
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .background(KL.background)
    }

    private func delete(_ e: DebtEvent, from debt: Debt) {
        app.removeEvent(debt.id, e.id)
        undo = e
        let id = e.id
        Task {
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            if undo?.id == id { undo = nil }
        }
    }

    private func snackbar(_ e: DebtEvent, _ debt: Debt) -> some View {
        HStack {
            Text("Entry deleted").foregroundStyle(KL.background)
            Spacer()
            Button("Undo") { app.addEvent(debt.id, e); undo = nil }.fontWeight(.semibold).foregroundStyle(KL.primary)
        }
        .padding(.horizontal, 16).frame(height: 48)
        .background(KL.onSurface, in: RoundedRectangle(cornerRadius: 4))
        .padding(.horizontal, 8).padding(.bottom, 58)
        .transition(.move(edge: .bottom))
    }
}

/// Add / edit a debt (Android's DebtDialog).
struct DebtDialog: View {
    let initial: Debt?
    let onSave: (Debt) -> Void
    let onDelete: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var bal: String
    @State private var apr: String
    @State private var pay: String
    @State private var start: LocalDate
    @State private var confirmDelete = false

    init(initial: Debt?, onSave: @escaping (Debt) -> Void, onDelete: (() -> Void)?) {
        self.initial = initial; self.onSave = onSave; self.onDelete = onDelete
        _name = State(initialValue: initial?.name ?? "")
        _bal = State(initialValue: initial.map { fmtNum($0.startBalance) } ?? "")
        _apr = State(initialValue: initial.map { fmtNum($0.apr) } ?? "")
        _pay = State(initialValue: initial.map { fmtNum($0.usualPayment) } ?? "")
        _start = State(initialValue: initial?.startDate ?? LocalDate.today())
    }

    var body: some View {
        let b = parseNum(bal), a = parseNum(apr), p = parseNum(pay) ?? 0.0
        let valid = (b.map { $0 >= 0 } ?? false) && (a.map { (0.0...200.0).contains($0) } ?? false) && p >= 0
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Name (e.g. Chase card)").font(.caption).foregroundStyle(KL.outline)
                        TextField("", text: $name)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(KL.outline, lineWidth: 1))
                    NumField(label: "Starting balance", text: $bal, prefix: "$")
                    DateField(label: "Balance as of", date: $start)
                    NumField(label: "Interest rate (APR)", text: $apr, suffix: "%")
                    NumField(label: "Usual monthly payment", text: $pay, prefix: "$")
                    if onDelete != nil {
                        Button("Delete this debt", role: .destructive) { confirmDelete = true }
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding()
            }
            .navigationTitle(initial == nil ? "Add debt" : "Edit debt").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = name.trimmingCharacters(in: .whitespaces)
                        onSave(Debt(id: initial?.id ?? newId(), name: trimmed.isEmpty ? "Credit card" : trimmed,
                                    startBalance: b ?? 0.0, startDate: start, apr: a ?? 0.0, usualPayment: p,
                                    events: initial?.events ?? []))
                    }.disabled(!valid)
                }
            }
            .alert("Delete \"\(initial?.name ?? "")\"?", isPresented: $confirmDelete) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) { onDelete?() }
            } message: { Text("It moves to Recently deleted on the main screen, where you can restore it.") }
        }
        .presentationDetents([.large])
    }
}
