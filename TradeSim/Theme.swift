import SwiftUI

extension Color {
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.replacingOccurrences(of: "#", with: "")).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255)
    }
}

enum Theme {
    static let bg = Color(hex: "0B0E11")
    static let card = Color(hex: "161A1F")
    static let card2 = Color(hex: "1F242B")
    static let accent = Color(hex: "27D17F")
    static let red = Color(hex: "FF4D5E")
    static let text2 = Color(hex: "8A94A6")

    static func color(for value: Double) -> Color { value >= 0 ? accent : red }
}

enum Fmt {
    private static var cache: [Int: NumberFormatter] = [:]

    private static func formatter(_ digits: Int) -> NumberFormatter {
        if let f = cache[digits] { return f }
        let f = NumberFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.numberStyle = .currency
        f.currencyCode = "EUR"
        f.minimumFractionDigits = digits
        f.maximumFractionDigits = digits
        cache[digits] = f
        return f
    }

    static func eur(_ v: Double) -> String {
        let a = abs(v)
        let d = (a == 0 || a >= 1) ? 2 : (a < 0.01 ? 6 : 4)
        return formatter(d).string(from: NSNumber(value: v)) ?? "\(v) €"
    }

    static func signedEur(_ v: Double) -> String { (v >= 0 ? "+" : "") + eur(v) }

    static func pct(_ v: Double) -> String {
        (v >= 0 ? "+" : "") + String(format: "%.2f", v * 100).replacingOccurrences(of: ".", with: ",") + " %"
    }

    static func qty(_ v: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.maximumFractionDigits = v < 1 ? 8 : 4
        f.minimumFractionDigits = 0
        return f.string(from: NSNumber(value: v)) ?? "\(v)"
    }

    static func lev(_ v: Double) -> String { "\(Int(v))x" }

    static func date(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "dd.MM.yy, HH:mm"
        return f.string(from: d)
    }
}
