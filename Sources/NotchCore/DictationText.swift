import Foundation

public enum DictationText {
    /// Removes markers such as [BLANK_AUDIO] or <|sk|> that the speech model may emit.
    public static func clean(_ raw: String) -> String {
        raw.replacingOccurrences(of: "<\\|[^|]*\\|>|\\[[^\\]]*\\]", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    /// Splits text into pieces of at most `size` UTF-16 units without breaking characters.
    public static func chunks(_ text: String, size: Int = 20) -> [String] {
        var result: [String] = []
        var current = ""
        for character in text {
            if !current.isEmpty && current.utf16.count + String(character).utf16.count > size {
                result.append(current)
                current = ""
            }
            current.append(character)
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}
