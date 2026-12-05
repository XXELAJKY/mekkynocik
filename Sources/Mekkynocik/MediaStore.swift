import AppKit
import Combine
import NotchCore

/// Reads and controls system "Now Playing" through the bundled mediaremote-adapter,
/// which has to run inside Apple's /usr/bin/perl.
@MainActor
final class MediaStore: ObservableObject {
    @Published private(set) var current: NowPlaying?
    @Published private(set) var unavailable = false
    private let settings: Settings
    private var process: Process?
    private var failures = 0
    private var cancellable: AnyCancellable?

    init(settings: Settings) {
        self.settings = settings
        cancellable = settings.$musicOn.sink { [weak self] on in
            if on { self?.start() } else { self?.stop() }
        }
    }

    private var adapterArguments: [String]? {
        guard let script = Bundle.main.url(forResource: "mediaremote-adapter", withExtension: "pl"),
              let framework = Bundle.main.privateFrameworksURL?.appendingPathComponent("MediaRemoteAdapter.framework")
        else { return nil }
        return [script.path, framework.path]
    }

    private func start() {
        guard process == nil else { return }
        guard let base = adapterArguments else {
            unavailable = true
            return
        }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        task.arguments = base + ["stream", "--no-diff", "--debounce=200"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice

        var buffer = Data()
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            buffer.append(chunk)
            while let end = buffer.firstIndex(of: 0x0A) {
                let line = Data(buffer[buffer.startIndex..<end])
                buffer.removeSubrange(buffer.startIndex...end)
                if let update = NowPlaying.parse(line: line) {
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated { self?.receive(update) }
                    }
                }
            }
        }
        task.terminationHandler = { [weak self] ended in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.ended(ended) }
            }
        }
        do {
            try task.run()
            process = task
        } catch {
            unavailable = true
        }
    }

    private func receive(_ update: NowPlaying?) {
        guard settings.musicOn else { return }
        failures = 0
        unavailable = false
        current = update
    }

    private func ended(_ task: Process) {
        guard process === task else { return }
        process = nil
        current = nil
        failures += 1
        if failures > 3 {
            unavailable = true
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            MainActor.assumeIsolated {
                if self?.settings.musicOn == true { self?.start() }
            }
        }
    }

    func stop() {
        let task = process
        process = nil
        task?.terminate()
        current = nil
        failures = 0
    }

    enum Command: String {
        case playPause = "2", next = "4", previous = "5"
    }

    func send(_ command: Command) {
        guard let base = adapterArguments else { return }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        task.arguments = base + ["send", command.rawValue]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try? task.run()
    }
}
