import Foundation

public enum AgentState: Equatable {
    case idle, working, waiting, done

    static let workingLabels: Set<String> = [
        "stop", "stop response", "stop responding", "stop generating", "stop streaming",
        "zastavit", "zastavit odpoved", "zastavit generovanie",
    ]
    static let waitingLabels: Set<String> = [
        "allow once", "always allow", "allow for this chat", "povolit raz", "vzdy povolit",
    ]

    static func normalize(_ label: String) -> String {
        label.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// What the visible button labels of an app say about it right now.
    public static func detect(buttonLabels: [String]) -> AgentState {
        let labels = Set(buttonLabels.map(normalize))
        if !labels.isDisjoint(with: waitingLabels) { return .waiting }
        if !labels.isDisjoint(with: workingLabels) { return .working }
        return .idle
    }

    /// Turns "it stopped working" into `done`, which stays until it is acknowledged.
    public func next(detected: AgentState) -> AgentState {
        if detected != .idle { return detected }
        return self == .working || self == .waiting || self == .done ? .done : .idle
    }
}
