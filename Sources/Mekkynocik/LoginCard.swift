import ServiceManagement
import SwiftUI

/// "Open at login", as registered with macOS itself.
struct LoginCard: View {
    @State private var enabled = false
    @State private var needsApproval = false
    @State private var error = ""

    var body: some View {
        Card {
            CardRow {
                Text("Spustiť po prihlásení")
                Spacer()
                Toggle("Spustiť po prihlásení", isOn: Binding(get: { enabled }, set: set))
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
            }
            if needsApproval {
                note("Treba to ešte povoliť v Nastaveniach systému → Všeobecné → Položky po prihlásení.")
                Button("Otvoriť nastavenia") { SMAppService.openSystemSettingsLoginItems() }
                    .padding(.bottom, 6)
            }
            if !error.isEmpty { note(error) }
            if !Bundle.main.bundlePath.hasPrefix("/Applications/") {
                note("Presuň appku do priečinka Aplikácie, inak sa nemusí spustiť.")
            }
        }
        .onAppear(perform: refresh)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 9)
            .padding(.bottom, 6)
    }

    private func set(_ on: Bool) {
        error = ""
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            self.error = "Nepodarilo sa to nastaviť: \(error.localizedDescription)"
        }
        refresh()
    }

    private func refresh() {
        let status = SMAppService.mainApp.status
        enabled = status == .enabled
        needsApproval = status == .requiresApproval
    }
}
