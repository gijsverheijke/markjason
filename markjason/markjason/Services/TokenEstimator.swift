import Foundation

struct TokenEstimator {
    /// Estimate token count using words × 1.3 heuristic
    /// ~90% accurate for English markdown
    static func estimate(_ text: String) -> Int {
        let words = text.split(whereSeparator: \.isWhitespace).count
        return Int(Double(words) * 1.3)
    }

    /// Format token count as "~847" or "~2.4k" or "~15k"
    static func format(_ count: Int) -> String {
        if count < 1000 {
            return "~\(count)"
        } else if count < 10000 {
            let k = Double(count) / 1000.0
            return "~\(String(format: "%.1f", k))k"
        } else {
            return "~\(count / 1000)k"
        }
    }
}
