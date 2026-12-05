import AppKit
import ApplicationServices
import NotchCore

struct Agent: Identifiable, Equatable {
    let id: String
    var state: AgentState
}

/// Watches the Claude and Gemini apps. It only notifies; approving stays with the user.
@MainActor
final class AgentStore: ObservableObject {
    static let names = ["Claude", "Gemini"]

    @Published private(set) var agents: [Agent] = []
    @Published private(set) var trusted = AXIsProcessTrusted()
    @Published private(set) var diagnostics = ""
    private let settings: Settings
    private var timer: Timer?
    private var scanning = false
    private var doneSince: [String: Date] = [:]
    private let queue = DispatchQueue(label: "agent-scan", qos: .utility)

    init(settings: Settings) {
        self.settings = settings
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.scan() }
        }
    }

    /// The most urgent state, used for the glow.
    var summary: AgentState {
        let states = agents.map(\.state)
        return [AgentState.waiting, .working, .done].first { states.contains($0) } ?? .idle
    }

    private func running() -> [(String, NSRunningApplication)] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular, let name = app.localizedName,
                  Self.names.contains(name) else { return nil }
            return (name, app)
        }
    }

    private func scan() {
        let allowed = AXIsProcessTrusted()
        if allowed != trusted { trusted = allowed }
        guard settings.agentsOn, allowed else {
            if !agents.isEmpty { agents = [] }
            return
        }
        guard !scanning else { return }
        scanning = true
        let targets = running().map { ($0.0, $0.1.processIdentifier) }
        queue.async { [weak self] in
            let found = targets.map { ($0.0, AgentState.detect(buttonLabels: AccessibilityScanner.buttonLabels(pid: $0.1))) }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.apply(found) }
            }
        }
    }

    private func apply(_ found: [(String, AgentState)]) {
        scanning = false
        guard settings.agentsOn else { return }
        let now = Date()
        let updated = found.map { name, detected -> Agent in
            var state = (agents.first { $0.id == name }?.state ?? .idle).next(detected: detected)
            if state == .done {
                // "Done" fades after a minute.
                let since = doneSince[name] ?? now
                doneSince[name] = since
                if now.timeIntervalSince(since) > 60 { state = .idle }
            } else {
                doneSince[name] = nil
            }
            return Agent(id: name, state: state)
        }
        if updated != agents { agents = updated }
    }

    func open(_ agent: Agent) {
        running().first { $0.0 == agent.id }?.1.activate()
        agents = agents.map { $0.id == agent.id && $0.state == .done ? Agent(id: $0.id, state: .idle) : $0 }
    }

    func requestPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    /// Copies short button labels to the clipboard so detection can be tuned.
    func runDiagnostics() {
        diagnostics = "Máš 8 sekúnd: daj Claude alebo Gemini dlhšiu otázku…"
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
            MainActor.assumeIsolated { self?.collectDiagnostics() }
        }
    }

    private func collectDiagnostics() {
        let targets = running().map { ($0.0, $0.1.processIdentifier) }
        queue.async { [weak self] in
            let report = targets.map { name, pid -> String in
                let labels = Set(AccessibilityScanner.buttonLabels(pid: pid).filter { $0.count <= 30 }).sorted()
                return "\(name): \(labels.count) tlačidiel\n" + labels.joined(separator: "\n")
            }.joined(separator: "\n\n")
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if targets.isEmpty {
                        self.diagnostics = "Nebeží appka Claude ani Gemini."
                        return
                    }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(report, forType: .string)
                    self.diagnostics = "Skopírované do schránky. Pred odoslaním skontroluj, či tam nie je nič osobné."
                }
            }
        }
    }
}
