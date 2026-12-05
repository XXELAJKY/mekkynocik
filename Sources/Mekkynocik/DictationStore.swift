import AppKit
import ApplicationServices
import AVFoundation
import Combine
import NotchCore
import WhisperKit

/// Slovak dictation processed on this Mac. Hold the right Command key, speak, release.
@MainActor
final class DictationStore: ObservableObject {
    enum Phase: Equatable {
        case noModel, downloading(Int), loading, ready, recording, transcribing
    }

    static let model = "large-v3-v20240930_626MB"
    private static let rightCommandKey: UInt16 = 54

    @Published private(set) var phase = Phase.noModel
    @Published private(set) var lastText = ""
    @Published private(set) var message = ""

    private let settings: Settings
    private var whisper: WhisperKit?
    private var recorder: AVAudioRecorder?
    private var monitors: [Any] = []
    private var holdWork: DispatchWorkItem?
    private var typeResult = true
    private var cancellable: AnyCancellable?
    private let audioFile = FileManager.default.temporaryDirectory.appendingPathComponent("mekkynocik-dictation.wav")
    private let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Mekkynocik/models", isDirectory: true)

    init(settings: Settings) {
        self.settings = settings
        installKeyMonitors()
        // Also runs once now; switching off frees the model from memory.
        cancellable = settings.$dictationOn.removeDuplicates().sink { [weak self] on in
            if on { self?.enable() } else { self?.disable() }
        }
    }

    private func enable() {
        if phase == .noModel, savedModelFolder != nil {
            phase = .loading
            Task { await load() }
        }
    }

    private func disable() {
        holdWork?.cancel()
        recorder?.stop()
        recorder = nil
        try? FileManager.default.removeItem(at: audioFile)
        whisper = nil
        // A running download or load finishes on its own and checks the setting.
        if phase == .ready || phase == .recording || phase == .transcribing { phase = .noModel }
    }

    private var savedModelFolder: String? {
        guard let path = UserDefaults.standard.string(forKey: "modelFolder"),
              FileManager.default.fileExists(atPath: path) else { return nil }
        return path
    }

    // MARK: Model

    func download() {
        guard phase == .noModel else { return }
        phase = .downloading(0)
        message = ""
        Task {
            do {
                try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
                let folder = try await WhisperKit.download(variant: Self.model, downloadBase: base,
                                                           progressCallback: { [weak self] progress in
                    let percent = Int(progress.fractionCompleted * 100)
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated {
                            if case .downloading = self?.phase { self?.phase = .downloading(percent) }
                        }
                    }
                })
                UserDefaults.standard.set(folder.path, forKey: "modelFolder")
                await load()
            } catch {
                phase = .noModel
                message = "Sťahovanie zlyhalo: \(error.localizedDescription)"
            }
        }
    }

    private func load() async {
        guard let folder = savedModelFolder else { return }
        phase = .loading
        do {
            let loaded = try await WhisperKit(WhisperKitConfig(downloadBase: base, modelFolder: folder,
                                                               tokenizerFolder: base, verbose: false,
                                                               load: true, download: false))
            guard settings.dictationOn else {
                phase = .noModel
                return
            }
            whisper = loaded
            phase = .ready
        } catch {
            phase = .noModel
            message = "Model sa nepodarilo načítať: \(error.localizedDescription)"
        }
    }

    // MARK: Hold-to-talk

    private func installKeyMonitors() {
        let handle: (NSEvent) -> Void = { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
        }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged, .keyDown], handler: handle) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown],
                                                        handler: { event in handle(event); return event }) {
            monitors.append(local)
        }
    }

    private func handle(_ event: NSEvent) {
        if event.type == .keyDown {
            // Right Command used as an ordinary shortcut: do not dictate.
            holdWork?.cancel()
            return
        }
        guard event.keyCode == Self.rightCommandKey else { return }
        if event.modifierFlags.contains(.command) {
            let work = DispatchWorkItem { [weak self] in
                MainActor.assumeIsolated { self?.startRecording(typing: true) }
            }
            holdWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
        } else {
            holdWork?.cancel()
            if phase == .recording && typeResult { finishRecording() }
        }
    }

    // MARK: Recording

    func toggleTestRecording() {
        if phase == .recording { finishRecording() } else { startRecording(typing: false) }
    }

    private func startRecording(typing: Bool) {
        guard settings.dictationOn, phase == .ready else { return }
        AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    guard granted else {
                        self.message = "Povoľ mikrofón: Nastavenia systému → Súkromie a bezpečnosť → Mikrofón."
                        return
                    }
                    // The key may have been released while macOS was asking.
                    if typing && !NSEvent.modifierFlags.contains(.command) { return }
                    self.record(typing: typing)
                }
            }
        }
    }

    private func record(typing: Bool) {
        guard phase == .ready else { return }
        let format: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16_000,
                                     AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16]
        do {
            let recorder = try AVAudioRecorder(url: audioFile, settings: format)
            guard recorder.record(forDuration: 120) else {
                message = "Nahrávanie sa nespustilo."
                return
            }
            self.recorder = recorder
            typeResult = typing
            message = ""
            phase = .recording
        } catch {
            message = "Nahrávanie sa nespustilo: \(error.localizedDescription)"
        }
    }

    private func finishRecording() {
        guard let recorder, let whisper else { return }
        let length = recorder.currentTime
        let stoppedByLimit = !recorder.isRecording
        recorder.stop()
        self.recorder = nil
        if length < 0.4 && !stoppedByLimit {
            try? FileManager.default.removeItem(at: audioFile)
            phase = .ready
            return
        }
        phase = .transcribing
        let typing = typeResult
        Task {
            defer {
                try? FileManager.default.removeItem(at: audioFile)
                phase = settings.dictationOn && self.whisper != nil ? .ready : .noModel
            }
            do {
                let options = DecodingOptions(task: .transcribe, language: "sk", detectLanguage: false)
                let results = try await whisper.transcribe(audioPath: audioFile.path, decodeOptions: options)
                let text = DictationText.clean(results.map { $0.text }.joined(separator: " "))
                guard settings.dictationOn else { return }
                lastText = text
                if text.isEmpty {
                    message = "Nerozumel som, skús znova."
                } else if typing {
                    type(text)
                }
            } catch {
                message = "Prepis zlyhal: \(error.localizedDescription)"
            }
        }
    }

    /// Types into the active app without touching the clipboard.
    private func type(_ text: String) {
        guard AXIsProcessTrusted() else {
            message = "Na vkladanie textu treba povolenie Prístupnosť."
            return
        }
        for chunk in DictationText.chunks(text) {
            let units = Array(chunk.utf16)
            for down in [true, false] {
                guard let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down) else { continue }
                event.flags = []
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
                event.post(tap: .cghidEventTap)
            }
        }
    }
}
