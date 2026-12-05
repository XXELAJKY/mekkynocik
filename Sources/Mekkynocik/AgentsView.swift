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
        if !settings.agentsOn {
            Message(text: "AI agenti sú vypnutí v Nastaveniach.")
        } else if !store.trusted {
            VStack(spacing: 12) {
                Text("Na sledovanie appiek Claude a Gemini treba povolenie Prístupnosť.\nAppka číta len názvy tlačidiel a nič neschvaľuje.")
                    .multilineTextAlignment(.center)
                Button("Požiadať o povolenie") { store.requestPermission() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 8) {
                if store.agents.isEmpty {
                    Message(text: "Nebeží appka Claude ani Gemini.")
                }
                ForEach(store.agents) { agent in
                    HStack(spacing: 10) {
                        Circle().fill(agent.state.color).frame(width: 12, height: 12)
                        VStack(alignment: .leading) {
                            Text(agent.id).font(.headline)
                            Text(agent.state.title).font(.caption)
                        }
                        Spacer()
                        Button("Otvoriť") { store.open(agent) }
                    }
                    .padding(10)
                    .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                }
                Spacer(minLength: 0)
                Button("Diagnostika") { store.runDiagnostics() }
                Text(store.diagnostics).font(.caption).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }
}
