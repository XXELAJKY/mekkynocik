import AppKit
import NotchCore
import SwiftUI

/// Month in the middle, meetings of the chosen day on the left and of the next day on the right.
struct CalendarView: View {
    @ObservedObject var store: CalendarStore
    @ObservedObject var settings: Settings
    @State private var month = Calendar.current.startOfDay(for: Date())
    @State private var selected = Calendar.current.startOfDay(for: Date())
    @State private var expanded: String?

    private var calendar: Calendar {
        var c = Calendar.current
        c.firstWeekday = 2
        return c
    }

    var body: some View {
        VStack(spacing: 8) {
            if !store.failedNames.isEmpty {
                Text("Nepodarilo sa načítať: \(store.failedNames.joined(separator: ", "))")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            HStack(alignment: .top, spacing: 8) {
                dayColumn(selected)
                monthGrid.frame(width: 330)
                dayColumn(calendar.date(byAdding: .day, value: 1, to: selected) ?? selected)
            }
        }
        .onAppear {
            reload()
            store.refresh()
        }
        .onChange(of: month) { _, _ in reload() }
    }

    private var gridDays: [Date] {
        guard let first = calendar.dateInterval(of: .month, for: month)?.start else { return [] }
        let weekday = calendar.component(.weekday, from: first)
        let lead = (weekday - calendar.firstWeekday + 7) % 7
        let start = calendar.date(byAdding: .day, value: -lead, to: first) ?? first
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private func reload() {
        guard let first = gridDays.first, let last = gridDays.last else { return }
        store.show(from: first, to: last)
    }

    // MARK: Month

    private var monthGrid: some View {
        Card {
            VStack(spacing: 4) {
                HStack {
                    IconButton(symbol: "chevron.left", label: "Predchádzajúci mesiac") { shift(-1) }
                    Spacer()
                    Button(SlovakDate.monthTitle(month)) { goToday() }
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .help("Dnes")
                    Spacer()
                    IconButton(symbol: "chevron.right", label: "Nasledujúci mesiac") { shift(1) }
                }
                HStack(spacing: 0) {
                    ForEach(["Po", "Ut", "St", "Št", "Pi", "So", "Ne"], id: \.self) {
                        Text($0).font(.system(size: 10)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                    }
                }
                let days = gridDays
                ForEach(0..<6, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { column in
                            if days.indices.contains(row * 7 + column) { cell(days[row * 7 + column]) }
                        }
                    }
                }
            }
            .padding(8)
        }
    }

    private func cell(_ day: Date) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: selected)
        let isToday = calendar.isDateInToday(day)
        let inMonth = calendar.isDate(day, equalTo: month, toGranularity: .month)
        let busy = !store.day(day).isEmpty
        return Button {
            selected = calendar.startOfDay(for: day)
            expanded = nil
        } label: {
            VStack(spacing: 1) {
                Text("\(calendar.component(.day, from: day))")
                    .font(.system(size: 12, weight: isToday ? .bold : .regular))
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white)
                                     : isToday ? AnyShapeStyle(Color.accentColor)
                                     : inMonth ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                Circle().fill(busy ? (isSelected ? Color.white : Color.accentColor) : .clear).frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(isSelected ? Color.accentColor : .clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func shift(_ months: Int) {
        month = calendar.date(byAdding: .month, value: months, to: month) ?? month
    }

    private func goToday() {
        month = Date()
        selected = calendar.startOfDay(for: Date())
    }

    // MARK: Days

    private func dayColumn(_ day: Date) -> some View {
        let items = store.day(day)
        return VStack(spacing: 6) {
            SectionHeader(title: "\(SlovakDate.dayLabel(day)) · \(SlovakDate.long(day))")
            if settings.calendars.isEmpty {
                Message(text: "Pridaj kalendár (ICS adresu) v Nastaveniach.")
            } else if items.isEmpty {
                Message(text: store.loading ? "Načítavam…" : "Žiadne stretnutia.")
            } else {
                FittingScroll(maxHeight: 280) {
                    VStack(spacing: 6) {
                        ForEach(items) { meeting in row(meeting) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func clock(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute())
    }

    private func row(_ meeting: Meeting) -> some View {
        let open = expanded == meeting.id
        return Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(meeting.title).font(.system(size: 12, weight: .medium)).lineLimit(open ? 3 : 1)
                        Text(meeting.allDay ? "Celý deň" : "\(clock(meeting.start)) – \(clock(meeting.end))")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    if meeting.joinURL != nil { joinButton(meeting) }
                }
                if open { detail(meeting) }
            }
            .padding(8)
            .contentShape(Rectangle())
            .onTapGesture { expanded = open ? nil : meeting.id }
        }
    }

    private func joinLabel(_ kind: JoinKind) -> String {
        switch kind {
        case .teams: return "Teams"
        case .zoom: return "Zoom"
        case .meet: return "Meet"
        case .webex: return "Webex"
        default: return "Pripojiť"
        }
    }

    private func joinButton(_ meeting: Meeting) -> some View {
        Button {
            if let url = meeting.appURL { NSWorkspace.shared.open(url) }
        } label: {
            Label(joinLabel(meeting.joinKind), systemImage: "video.fill")
                .font(.system(size: 11, weight: .medium))
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Color.accentColor, in: Capsule())
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .help("Pripojiť sa na stretnutie")
    }

    private func detail(_ meeting: Meeting) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Divider()
            if !meeting.location.isEmpty { line("mappin.and.ellipse", meeting.location) }
            if !meeting.organizer.isEmpty { line("person", "Organizátor: \(meeting.organizer)") }
            if meeting.attendees > 0 { line("person.2", "Účastníkov: \(meeting.attendees)") }
            if !meeting.details.isEmpty {
                Text(String(meeting.details.prefix(400)))
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let web = meeting.joinURL, meeting.joinKind == .teams {
                Button("Otvoriť v prehliadači") { NSWorkspace.shared.open(web) }
                    .buttonStyle(.link).font(.system(size: 11))
            }
        }
    }

    private func line(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 5) {
            Image(systemName: symbol).font(.system(size: 10)).foregroundStyle(.secondary).frame(width: 12)
            Text(text).font(.system(size: 11)).fixedSize(horizontal: false, vertical: true)
        }
    }
}
