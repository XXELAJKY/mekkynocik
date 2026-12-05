import ApplicationServices
import SwiftUI

struct DictationView: View {
    @ObservedObject var store: DictationStore
    @ObservedObject var settings: Settings

    var body: some View {
        if !settings.dictationOn {
            Message(text: "Diktovanie je vypnuté v Nastaveniach.")
        } else {
            VStack(spacing: 12) {
                switch store.phase {
                case .noModel:
                    Text("Diktovanie po slovensky potrebuje model reči (približne 630 MB).\nStiahne sa raz z Hugging Face. Hlas sa spracúva len v tomto Macu.")
                        .multilineTextAlignment(.center)
                    Button("Stiahnuť model") { store.download() }
                case .downloading(let percent):
                    ProgressView(value: Double(percent), total: 100)
                    Text("Sťahujem model: \(percent) %")
                case .loading:
                    ProgressView()
                    Text("Pripravujem model. Prvýkrát to môže trvať niekoľko minút.")
                case .ready, .recording, .transcribing:
                    Text("Podrž pravý ⌘, hovor a pusti.").font(.headline)
                    if !AXIsProcessTrusted() {
                        Text("Treba aj povolenie Prístupnosť (záložka AI agenti).").foregroundStyle(.orange)
                    }
                    Text(status).foregroundStyle(.secondary)
                    ScrollView {
                        Text(store.lastText.isEmpty ? "Tu sa ukáže posledný prepis." : store.lastText)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(10)
                    .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                    Button(store.phase == .recording ? "Zastaviť" : "Skúšobná nahrávka") {
                        store.toggleTestRecording()
                    }
                    .disabled(store.phase == .transcribing)
                }
                if !store.message.isEmpty {
                    Text(store.message).font(.caption).foregroundStyle(.red)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var status: String {
        switch store.phase {
        case .recording: return "Počúvam…"
        case .transcribing: return "Prepisujem…"
        default: return "Pripravené"
        }
    }
}
