import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

private func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
}

/// The Android app's Material3 colours (MainActivity.kt: teal primary; the rest are Material3 baseline defaults).
enum KL {
    static let primary = dyn(0x0F766E, 0x5EEAD4)
    static let onPrimary = dyn(0xFFFFFF, 0x042F2E)
    static let primaryContainer = dyn(0xEADDFF, 0x4F378B)
    static let onPrimaryContainer = dyn(0x21005D, 0xEADDFF)
    static let background = dyn(0xFFFBFE, 0x1C1B1F)
    static let onSurface = dyn(0x1C1B1F, 0xE6E1E5)
    static let card = dyn(0xE6E0E9, 0x36343B)
    static let error = dyn(0xB3261E, 0xF2B8B5)
    static let outline = dyn(0x79747E, 0x938F99)
    static let outlineVariant = dyn(0xCAC4D0, 0x49454F)
}

/// Material-style filled card.
struct CardBox<Content: View>: View {
    var container: Color = KL.card
    var textColor: Color = KL.onSurface
    @ViewBuilder var content: Content
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(container, in: RoundedRectangle(cornerRadius: 12))
            .foregroundStyle(textColor)
    }
}

struct FilledButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 40)
            .foregroundStyle(KL.onPrimary)
            .background(KL.primary.opacity(configuration.isPressed ? 0.8 : 1), in: Capsule())
    }
}

struct OutlinedButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 40)
            .foregroundStyle(KL.primary)
            .overlay(Capsule().stroke(KL.outline, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
