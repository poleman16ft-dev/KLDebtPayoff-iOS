import SwiftUI
import KLDebtPayoffCore

// Port of Common.kt: shared fields and rows.

extension LocalDate {
    /// Noon on that day in the local calendar (what DatePicker wants).
    var asDate: Date { Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? Date() }
    init(_ date: Date) {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        self.init(c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.headline).fontWeight(.semibold) }
}

struct StatRow: View {
    let label: String, value: String
    var bold = false
    init(_ label: String, _ value: String, bold: Bool = false) { self.label = label; self.value = value; self.bold = bold }
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
            Text(value).font(.subheadline).fontWeight(bold ? .bold : .regular).multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 3)
    }
}

struct CompareRow: View {
    let label: String, a: String, b: String
    var boldB = false
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
            Text(a).font(.subheadline).frame(maxWidth: .infinity, alignment: .trailing)
            Text(b).font(.subheadline).fontWeight(boldB ? .bold : .regular).foregroundStyle(KL.primary).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, 4)
    }
}

/// Amount field: only digits, '.' and ',' are accepted (same filter as Android's NumField).
struct NumField: View {
    let label: String
    @Binding var text: String
    var prefix: String? = nil
    var suffix: String? = nil
    var integer = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(KL.outline)
            HStack(spacing: 4) {
                if let prefix { Text(prefix).foregroundStyle(KL.outline) }
                TextField("", text: $text).keyboardType(integer ? .numberPad : .decimalPad)
                if let suffix { Text(suffix).foregroundStyle(KL.outline) }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(KL.outline, lineWidth: 1))
        .onChange(of: text) { _, v in
            if !isNumericInput(v) { text = v.filter { ($0.isNumber && $0.isASCII) || $0 == "." || $0 == "," } }
        }
    }
}

/// Outlined button that opens a calendar sheet ("Balance as of: Dec 6, 2026").
struct DateField: View {
    let label: String
    @Binding var date: LocalDate
    @State private var open = false
    @State private var picked = Date()

    var body: some View {
        Button { picked = date.asDate; open = true } label: { Text("\(label): \(dateText(date))") }
            .buttonStyle(OutlinedButtonStyle())
            .sheet(isPresented: $open) {
                NavigationStack {
                    DatePicker(label, selection: $picked, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .padding()
                        .navigationTitle(label).navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { open = false } }
                            ToolbarItem(placement: .confirmationAction) { Button("OK") { date = LocalDate(picked); open = false } }
                        }
                    Spacer()
                }
                .presentationDetents([.medium, .large])
            }
    }
}

/// Wraps its children onto new lines (Android's FlowRow).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, width: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > maxW && x > 0 { x = 0; y += rowH + spacing; rowH = 0 }
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
            width = max(width, x - spacing)
        }
        return CGSize(width: width, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > bounds.maxX && x > bounds.minX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
        }
    }
}

/// Small pill used for the extra-payment shortcuts and the entry-type picker.
struct Chip: View {
    let label: String
    var selected = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(label).font(.subheadline)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .foregroundStyle(selected ? KL.onPrimaryContainer : KL.onSurface)
                .background(selected ? KL.primaryContainer : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(KL.outline, lineWidth: selected ? 0 : 1))
        }
        .buttonStyle(.plain)
    }
}
