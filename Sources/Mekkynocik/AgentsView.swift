import NotchCore
import SwiftUI

extension AgentState {
    var color: Color {
        switch self {
        case .idle: return .gray
        case .working: return .purple
        case .waiting: return .orange
        case .done: return .green
        }
    }
    var title: String {
        switch self {
        case .idle: return "Nečinný"
        case .working: return "Pracuje"
        case .waiting: return "Čaká na teba"
        case .done: return "Hotovo"
        }
    }
}

struct AgentsView: View {
    @ObservedObject var store: AgentStore
    @ObservedObject var settings: Settings

    var body: some View {
        VStack(spacing: 6) {
            SectionHeader(title: Tab.agents.rawValue) {
                if settings.agentsOn && store.trusted {
                    Button("Diagnostika") { store.runDiagnostics() }
                        .buttonStyle(.link)
                        .font(.system(size: 12))
                }
            }
            content
        }
    }

    @ViewBuilder private var content: some View {
        if !settings.agentsOn {
            Message(text: "AI agenti sú vypnutí v Nastaveniach.")
        } else if !store.trusted {
            Card {
                VStack(spacing: 8) {
                    Text("Na sledovanie appiek Claude a Gemini treba povolenie Prístupnosť.\nAppka číta len názvy tlačidiel a nič neschvaľuje.")
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Požiadať o povolenie") { store.requestPermission() }
                }
                .padding(10)
            }
        } else {
            if store.agents.isEmpty {
                Message(text: "Nebeží appka Claude ani Gemini.")
            } else {
                Card {
                    ForEach(store.agents) { agent in
                        CardRow(divider: agent.id != store.agents.first?.id) {
                            Text(agent.id)
                            Spacer()
                            Circle().fill(agent.state.color).frame(width: 8, height: 8)
                            Text(agent.state.title).font(.system(size: 11)).foregroundStyle(.secondary)
                            IconButton(symbol: "arrow.up.forward.app", label: "Otvoriť") { store.open(agent) }
                        }
                    }
                }
            }
            if !store.diagnostics.isEmpty {
                Text(store.diagnostics).font(.caption).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
