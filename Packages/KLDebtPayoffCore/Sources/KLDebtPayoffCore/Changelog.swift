import Foundation

public struct ChangelogEntry: Equatable, Sendable {
    public let title: String
    public let lines: [String]
}

public enum Changelog {
    /// Parses CHANGELOG.md: "## title" starts an entry, "- text" lines belong to it.
    public static func parse(_ text: String) -> [ChangelogEntry] {
        var out: [ChangelogEntry] = []
        var title: String?
        var lines: [String] = []
        func flush() { if let t = title { out.append(ChangelogEntry(title: t, lines: lines)) }; lines = [] }
        for raw in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let l = raw.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("## ") { flush(); title = String(l.dropFirst(3)) }
            else if l.hasPrefix("- "), title != nil { lines.append(String(l.dropFirst(2))) }
        }
        flush()
        return out
    }
}
