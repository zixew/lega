import SwiftUI
import Contacts
import EventKit

struct ContactsView: View {
    private enum State { case loading, denied, ready }
    private let service = ContactsService()
    @SwiftUI.State private var state = State.loading
    @SwiftUI.State private var groups: [[ContactInfo]] = []
    @SwiftUI.State private var empties: [ContactInfo] = []
    @SwiftUI.State private var pendingMerge: [ContactInfo]?
    @SwiftUI.State private var confirmEmpties = false
    @SwiftUI.State private var message: String?

    var body: some View {
        LegaScreen {
            switch state {
            case .loading: ProgressView()
            case .denied:
                PermissionState(symbol: "person.crop.circle.badge.exclamationmark", title: "Contacts access is off", message: "Turn on contacts access in Settings to find duplicates.")
            case .ready:
                if groups.isEmpty && empties.isEmpty {
                    EmptyState(symbol: "person.crop.circle.badge.checkmark", title: "Contacts are tidy", message: "No duplicates or empty contacts found.")
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            if !empties.isEmpty {
                                Card {
                                    VStack(alignment: .leading, spacing: 10) {
                                        Text("\(empties.count) empty contacts").font(Lega.body(.headline))
                                        Text("No name, number or email.").font(Lega.label()).foregroundStyle(Lega.fgMuted)
                                        Button("Delete empty contacts") { confirmEmpties = true }
                                            .buttonStyle(QuietButtonStyle())
                                    }
                                    .foregroundStyle(Lega.fg)
                                }
                            }
                            ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                                Card {
                                    VStack(alignment: .leading, spacing: 10) {
                                        ForEach(group) { contact in
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(contact.name.isEmpty ? contact.organization : contact.name).font(Lega.body(.headline))
                                                Text((contact.phones + contact.emails).joined(separator: ", "))
                                                    .font(Lega.label()).foregroundStyle(Lega.fgMuted)
                                            }
                                        }
                                        Button("Merge into one") { pendingMerge = group }
                                            .buttonStyle(PrimaryButtonStyle())
                                    }
                                    .foregroundStyle(Lega.fg)
                                }
                            }
                        }
                        .padding(Lega.gutter)
                        .frame(maxWidth: 560)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .navigationTitle("Contacts")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert("Merge these contacts?", isPresented: Binding(get: { pendingMerge != nil }, set: { if !$0 { pendingMerge = nil } })) {
            Button("Merge", role: .destructive) {
                if let group = pendingMerge { merge(group) }
                pendingMerge = nil
            }
            Button("Cancel", role: .cancel) { pendingMerge = nil }
        } message: {
            Text("The first contact keeps all numbers and emails. The others are deleted.")
        }
        .alert("Delete empty contacts?", isPresented: $confirmEmpties) {
            Button("Delete", role: .destructive) { deleteEmpties() }
            Button("Cancel", role: .cancel) {}
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func load() async {
        guard await service.requestAccess() else { state = .denied; return }
        reload()
    }

    private func reload() {
        do {
            let all = try service.load()
            groups = ContactMatcher.duplicateGroups(all)
            empties = all.filter(\.isEmpty)
            state = .ready
        } catch {
            message = error.localizedDescription
            state = .ready
        }
    }

    private func merge(_ group: [ContactInfo]) {
        do {
            try service.merge(group)
        } catch {
            message = tr("Could not merge. These contacts may belong to a read-only account.")
        }
        reload()
    }

    private func deleteEmpties() {
        do {
            try service.delete(empties)
        } catch {
            message = tr("Could not delete. Some contacts may belong to a read-only account.")
        }
        reload()
    }
}

struct AgendaView: View {
    private let store = EKEventStore()
    private enum State { case loading, denied, ready }
    @SwiftUI.State private var state = State.loading
    @SwiftUI.State private var events: [EKEvent] = []
    @SwiftUI.State private var repeating = 0
    @SwiftUI.State private var reminders: [EKReminder] = []
    @SwiftUI.State private var confirmEvents = false
    @SwiftUI.State private var confirmReminders = false
    @SwiftUI.State private var message: String?

    private var cutoff: Date { Calendar.current.date(byAdding: .year, value: -1, to: Date()) ?? Date() }

    var body: some View {
        LegaScreen {
            switch state {
            case .loading: ProgressView()
            case .denied:
                PermissionState(symbol: "calendar.badge.exclamationmark", title: "Calendar access is off", message: "Turn on calendar and reminders access in Settings.")
            case .ready:
                if events.isEmpty && reminders.isEmpty {
                    EmptyState(symbol: "calendar.badge.checkmark", title: "Nothing old to remove", message: "No events or finished reminders older than a year.")
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            if !events.isEmpty {
                                Card {
                                    VStack(alignment: .leading, spacing: 10) {
                                        Text("\(events.count) events older than a year").font(Lega.body(.headline))
                                        if repeating > 0 {
                                            Text("\(repeating) repeating events are kept.").font(Lega.label()).foregroundStyle(Lega.fgMuted)
                                        }
                                        Button("Delete old events") { confirmEvents = true }.buttonStyle(PrimaryButtonStyle())
                                    }
                                    .foregroundStyle(Lega.fg)
                                }
                            }
                            if !reminders.isEmpty {
                                Card {
                                    VStack(alignment: .leading, spacing: 10) {
                                        Text("\(reminders.count) finished reminders older than a year").font(Lega.body(.headline))
                                        Button("Delete finished reminders") { confirmReminders = true }.buttonStyle(PrimaryButtonStyle())
                                    }
                                    .foregroundStyle(Lega.fg)
                                }
                            }
                        }
                        .padding(Lega.gutter)
                        .frame(maxWidth: 560)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .navigationTitle("Calendar and reminders")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert("Delete old events?", isPresented: $confirmEvents) {
            Button("Delete", role: .destructive) { removeEvents() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This cannot be undone.")
        }
        .alert("Delete finished reminders?", isPresented: $confirmReminders) {
            Button("Delete", role: .destructive) { removeReminders() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This cannot be undone.")
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func load() async {
        let eventsOK = (try? await store.requestFullAccessToEvents()) ?? false
        let remindersOK = (try? await store.requestFullAccessToReminders()) ?? false
        guard eventsOK || remindersOK else { state = .denied; return }
        await reload(eventsOK: eventsOK, remindersOK: remindersOK)
    }

    private func reload(eventsOK: Bool = true, remindersOK: Bool = true) async {
        if eventsOK {
            let start = Calendar.current.date(byAdding: .year, value: -4, to: cutoff) ?? .distantPast
            let predicate = store.predicateForEvents(withStart: start, end: cutoff, calendars: nil)
            let found = store.events(matching: predicate)
            let editable = found.filter { $0.calendar.allowsContentModifications }
            repeating = editable.filter(\.hasRecurrenceRules).count
            events = editable.filter { !$0.hasRecurrenceRules }
        }
        if remindersOK {
            let predicate = store.predicateForCompletedReminders(withCompletionDateStarting: nil, ending: cutoff, calendars: nil)
            reminders = await withCheckedContinuation { continuation in
                store.fetchReminders(matching: predicate) { continuation.resume(returning: $0 ?? []) }
            }.filter { $0.calendar.allowsContentModifications }
        }
        state = .ready
    }

    private func removeEvents() {
        var failed = 0
        for event in events {
            do { try store.remove(event, span: .thisEvent, commit: false) } catch { failed += 1 }
        }
        do { try store.commit() } catch { failed = events.count }
        if failed > 0 { message = tr("\(failed) events could not be deleted.") }
        Task { await reload() }
    }

    private func removeReminders() {
        var failed = 0
        for reminder in reminders {
            do { try store.remove(reminder, commit: false) } catch { failed += 1 }
        }
        do { try store.commit() } catch { failed = reminders.count }
        if failed > 0 { message = tr("\(failed) reminders could not be deleted.") }
        Task { await reload() }
    }
}
