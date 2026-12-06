import Foundation

/// Port of Store.kt DebtJson. Same JSON as Android (field names, ISO dates, type names), so data moves between the apps.
public enum DebtJson {
    public struct DecodeError: Error { public let message: String }

    public static func encode(_ debts: [Debt]) -> String {
        let arr: [[String: Any]] = debts.map { d in
            [
                "id": d.id, "name": d.name, "startBalance": NSNumber(value: d.startBalance),
                "startDate": d.startDate.description, "apr": NSNumber(value: d.apr), "usualPayment": NSNumber(value: d.usualPayment),
                "events": d.events.map { e -> [String: Any] in
                    ["id": e.id, "type": e.type.rawValue, "date": e.date.description, "amount": NSNumber(value: e.amount),
                     "note": e.note, "extra": e.extra]
                },
            ]
        }
        let data = (try? JSONSerialization.data(withJSONObject: arr, options: [.withoutEscapingSlashes, .sortedKeys])) ?? Data("[]".utf8)
        return String(decoding: data, as: UTF8.self)
    }

    public static func decode(_ s: String) throws -> [Debt] {
        guard let root = try JSONSerialization.jsonObject(with: Data(s.utf8)) as? [[String: Any]] else { throw DecodeError(message: "not an array") }
        func str(_ o: [String: Any], _ k: String) throws -> String { guard let v = o[k] as? String else { throw DecodeError(message: "missing \(k)") }; return v }
        func num(_ o: [String: Any], _ k: String) throws -> Double { guard let v = o[k] as? NSNumber else { throw DecodeError(message: "missing \(k)") }; return v.doubleValue }
        func date(_ o: [String: Any], _ k: String) throws -> LocalDate { guard let v = LocalDate.parse(try str(o, k)) else { throw DecodeError(message: "bad date \(k)") }; return v }
        return try root.map { o in
            let events: [DebtEvent] = try ((o["events"] as? [[String: Any]]) ?? []).map { e in
                guard let t = EventType(rawValue: try str(e, "type")) else { throw DecodeError(message: "bad type") }
                return DebtEvent(id: try str(e, "id"), type: t, date: try date(e, "date"), amount: try num(e, "amount"),
                                 note: (e["note"] as? String) ?? "", extra: (e["extra"] as? Bool) ?? false)
            }
            return Debt(id: try str(o, "id"), name: try str(o, "name"), startBalance: try num(o, "startBalance"),
                        startDate: try date(o, "startDate"), apr: try num(o, "apr"), usualPayment: try num(o, "usualPayment"), events: events)
        }
    }
}
