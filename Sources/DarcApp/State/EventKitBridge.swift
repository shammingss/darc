// EventKitBridge.swift
// DarcApp — Zero-overhead native macOS EventKit calendar bridge for Clocktower Plaza.
// Reads Apple, Google, and Exchange calendars already synced via macOS Internet Accounts.

import DarcCore
@preconcurrency import EventKit
import Foundation

@MainActor
public final class EventKitBridge {
    private let store = EKEventStore()
    private var changeObserver: NSObjectProtocol?
    private var onEventsUpdated: (@MainActor ([CalendarEventSummary], String?) -> Void)?

    public init() {}

    public func startSync(onUpdate: @escaping @MainActor ([CalendarEventSummary], String?) -> Void) {
        self.onEventsUpdated = onUpdate
        let status = EKEventStore.authorizationStatus(for: .event)

        if status == .fullAccess || status == .authorized {
            registerObserver()
            fetchUpcomingEvents()
            return
        }

        if status == .notDetermined {
            Task { [weak self] in
                guard let self else { return }
                let granted = (try? await self.store.requestFullAccessToEvents()) ?? false
                if granted {
                    self.registerObserver()
                    self.fetchUpcomingEvents()
                }
            }
        }
    }

    public func stopSync() {
        if let observer = changeObserver {
            NotificationCenter.default.removeObserver(observer)
            changeObserver = nil
        }
    }

    public func fetchUpcomingEvents() {
        let now = Date()
        let calendar = Calendar.current
        let endOfTomorrow = calendar.date(byAdding: .hour, value: 24, to: now) ?? now.addingTimeInterval(86400)
        let predicate = store.predicateForEvents(withStart: now, end: endOfTomorrow, calendars: nil)
        let rawEvents = store.events(matching: predicate)
            .filter { !$0.isAllDay }
            .sorted { $0.startDate < $1.startDate }

        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"

        let summaries: [CalendarEventSummary] = rawEvents.prefix(8).map { event in
            let minutesUntil = Int(round(event.startDate.timeIntervalSince(now) / 60.0))
            return CalendarEventSummary(
                timeLabel: timeFormatter.string(from: event.startDate),
                title: event.title ?? "Untitled Event",
                minutesUntilStart: minutesUntil,
                meetingURL: extractMeetingURL(from: event)
            )
        }

        let freeBlock = computeFreeBlockSummary(events: rawEvents, now: now, formatter: timeFormatter)
        onEventsUpdated?(summaries, freeBlock)
    }

    private func registerObserver() {
        stopSync()
        changeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: store,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.fetchUpcomingEvents()
            }
        }
    }

    private func computeFreeBlockSummary(events: [EKEvent], now: Date, formatter: DateFormatter) -> String? {
        guard let first = events.first else {
            return "Open schedule today"
        }
        let gapMinutes = Int(first.startDate.timeIntervalSince(now) / 60.0)
        if gapMinutes >= 30 {
            let hours = gapMinutes / 60
            let mins = gapMinutes % 60
            return hours > 0 ? "\(hours)h \(mins)m free until \(formatter.string(from: first.startDate))" : "\(mins)m free until \(formatter.string(from: first.startDate))"
        }
        if events.count >= 2 {
            let second = events[1]
            let afterGap = Int(second.startDate.timeIntervalSince(first.endDate) / 60.0)
            if afterGap >= 45 {
                let hours = afterGap / 60
                return "\(hours >= 1 ? "\(hours)h" : "\(afterGap)m") free after \(formatter.string(from: first.endDate))"
            }
        }
        return "Next at \(formatter.string(from: first.startDate))"
    }

    private func extractMeetingURL(from event: EKEvent) -> URL? {
        if let url = event.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
            return url
        }
        guard let text = [event.location, event.notes].compactMap({ $0 }).joined(separator: " ") as String?,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return detector.matches(in: text, options: [], range: range).first?.url
    }
}
