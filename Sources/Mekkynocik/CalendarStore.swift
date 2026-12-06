import Combine
import Foundation
import NotchCore

/// Meetings from the calendars given by ICS address in the settings. Read only, nothing is written back.
@MainActor
final class CalendarStore: ObservableObject {
    @Published private(set) var meetings: [Meeting] = []
    @Published private(set) var failedNames: [String] = []
    @Published private(set) var loading = false
    /// First day shown in the grid of the month.
    @Published private(set) var rangeStart = Date()
    @Published private(set) var rangeEnd = Date()

    private let settings: Settings
    private var events: [(id: String, events: [ICSEvent])] = []
    private var loadedAt: Date?
    private var cancellables: Set<AnyCancellable> = []

    init(settings: Settings) {
        self.settings = settings
        settings.$calendars.removeDuplicates().dropFirst().debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.refresh(force: true) }
            .store(in: &cancellables)
    }

    /// Meetings are expanded for the visible grid, with a margin for the neighbouring days.
    func show(from start: Date, to end: Date) {
        rangeStart = start
        rangeEnd = end
        expand()
    }

    func refresh(force: Bool = false) {
        guard settings.calendarOn, !loading else { return }
        if !force, let loadedAt, Date().timeIntervalSince(loadedAt) < 900 { return }
        let sources = settings.calendars.filter { !$0.url.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !sources.isEmpty else {
            events = []
            failedNames = []
            expand()
            return
        }
        loading = true
        Task {
            var loaded: [(id: String, events: [ICSEvent])] = []
            var failed: [String] = []
            for source in sources {
                if let parsed = await Self.fetch(source.url) {
                    loaded.append((source.id.uuidString, parsed))
                } else {
                    failed.append(source.name.isEmpty ? "Kalendár" : source.name)
                }
            }
            events = loaded
            failedNames = failed
            loadedAt = Date()
            loading = false
            expand()
        }
    }

    private func expand() {
        let from = rangeStart.addingTimeInterval(-86_400), to = rangeEnd.addingTimeInterval(86_400)
        meetings = events.flatMap { ICS.meetings($0.events, from: from, to: to, calendarID: $0.id) }
            .sorted { ($0.allDay ? 0 : 1, $0.start) < ($1.allDay ? 0 : 1, $1.start) }
    }

    func day(_ day: Date) -> [Meeting] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return meetings.filter { $0.start < end && $0.end > start || ($0.start == $0.end && $0.start >= start && $0.start < end) }
            .sorted { ($0.allDay ? 0 : 1, $0.start) < ($1.allDay ? 0 : 1, $1.start) }
    }

    private static func fetch(_ address: String) async -> [ICSEvent]? {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.lowercased().hasPrefix("webcal://") { text = "https://" + text.dropFirst("webcal://".count) }
        guard text.lowercased().hasPrefix("http"), let url = URL(string: text) else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let body = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1),
              body.contains("BEGIN:VCALENDAR") else { return nil }
        return ICS.parse(body)
    }
}
