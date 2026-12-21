// MinimalTextTownView.swift
// DarcApp — Ultra-light zero-canvas Minimal Text fallback homepage (⌘⇧T),
// sharing the exact live TownStore data (~3–6 MB RAM, 0 FPS idle).

import DarcCore
import SwiftUI

public struct MinimalTextTownView: View {
    @Bindable public var store: TownStore
    public var onSearchOrNavigate: (String) -> Void
    public var onSwitchWorkspace: (String) -> Void

    @State private var searchQuery: String = ""
    @State private var pantryInput: String = ""
    @State private var inboxInput: String = ""

    private var palette: TownThemePalette { store.palette }

    public init(
        store: TownStore,
        onSearchOrNavigate: @escaping (String) -> Void = { _ in },
        onSwitchWorkspace: @escaping (String) -> Void = { _ in }
    ) {
        self.store = store
        self.onSearchOrNavigate = onSearchOrNavigate
        self.onSwitchWorkspace = onSwitchWorkspace
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(palette.textMuted)
                    TextField("Search Google, type a URL, or +exp milk 4d…", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .foregroundStyle(palette.textPrimary)
                        .onSubmit {
                            let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !q.isEmpty else { return }
                            onSearchOrNavigate(q)
                            searchQuery = ""
                        }
                    Text("⌘K")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(palette.textMuted)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background(palette.glassPill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(palette.borderControl, lineWidth: 1))

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 14)], spacing: 14) {
                    if store.isDistrictEnabled(.clocktowerPlaza) {
                        sectionCard(title: "Clocktower Plaza", subtitle: store.freeBlockSummary ?? "Today's Timeline", dot: palette.calendarFocus) {
                            ForEach(store.calendarEvents.prefix(4)) { event in
                                HStack {
                                    Text(event.timeLabel)
                                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(palette.calendarFocus)
                                    Text(event.title)
                                        .font(.system(size: 13))
                                        .foregroundStyle(palette.textPrimary)
                                    Spacer()
                                    if let url = event.meetingURL {
                                        Button("Join") { store.onOpenURL?(url, true) }
                                            .buttonStyle(.plain)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(palette.calendarFocus)
                                    }
                                }
                            }
                        }
                    }

                    if store.isDistrictEnabled(.pantryVault) {
                        sectionCard(title: "Pantry & Vault", subtitle: "\(store.expiringSoonCount) expiring soon", dot: store.lanternColor(for: .pantryVault)) {
                            HStack(spacing: 6) {
                                TextField("e.g. oat milk 3d #fridge", text: $pantryInput)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.textPrimary)
                                    .onSubmit {
                                        store.addQuickPantryItem(rawInput: pantryInput)
                                        pantryInput = ""
                                    }
                                Button("Add") {
                                    store.addQuickPantryItem(rawInput: pantryInput)
                                    pantryInput = ""
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                            ForEach(store.pantryItems.prefix(6)) { item in
                                HStack {
                                    Text(item.name)
                                        .font(.system(size: 13))
                                        .foregroundStyle(palette.textPrimary)
                                    Spacer()
                                    Text(item.countdownLabel)
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(item.urgency == .overdue ? palette.overdue : (item.urgency == .expiringSoon ? palette.expiring : palette.healthy))
                                    Button { store.consumePantryItem(id: item.id) } label: {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(palette.textMuted)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    if store.isDistrictEnabled(.townHall) {
                        sectionCard(title: "Town Hall", subtitle: "\(store.completedFocusCount)/\(store.topThreeFocus.count) focus done", dot: palette.calendarFocus) {
                            ForEach(store.topThreeFocus) { item in
                                Button { store.toggleFocusItem(id: item.id) } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(item.isDone ? palette.healthy : palette.textMuted)
                                        Text(item.title)
                                            .font(.system(size: 13))
                                            .foregroundStyle(item.isDone ? palette.textMuted : palette.textPrimary)
                                            .strikethrough(item.isDone)
                                        Spacer()
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if store.isDistrictEnabled(.postOffice) {
                        sectionCard(title: "Post Office", subtitle: store.inboxItems.isEmpty ? "Inbox zero" : "\(store.inboxItems.count) unread", dot: store.lanternColor(for: .postOffice)) {
                            HStack(spacing: 6) {
                                TextField("Quick note…", text: $inboxInput)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.textPrimary)
                                    .onSubmit {
                                        store.addInboxNote(inboxInput)
                                        inboxInput = ""
                                    }
                                Button("Save") {
                                    store.addInboxNote(inboxInput)
                                    inboxInput = ""
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                            ForEach(store.inboxItems.prefix(5)) { note in
                                HStack {
                                    Text(note.text)
                                        .font(.system(size: 12))
                                        .foregroundStyle(palette.textPrimary)
                                    Spacer()
                                    Button("Done") { store.archiveInboxNote(id: note.id) }
                                        .buttonStyle(.plain)
                                        .font(.system(size: 11))
                                        .foregroundStyle(palette.textMuted)
                                }
                            }
                        }
                    }

                    if store.isDistrictEnabled(.greenhouse) {
                        sectionCard(title: "Greenhouse", subtitle: "\(store.completedHabitCount)/\(store.habits.count) habits", dot: palette.healthy) {
                            ForEach(store.habits) { habit in
                                Button { store.toggleHabit(id: habit.id) } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: habit.isCompletedToday ? "leaf.fill" : "leaf")
                                            .foregroundStyle(habit.isCompletedToday ? palette.healthy : palette.textMuted)
                                        Text(habit.title)
                                            .font(.system(size: 13))
                                            .foregroundStyle(palette.textPrimary)
                                        Spacer()
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if store.isDistrictEnabled(.centralStation) {
                        sectionCard(title: "Central Station", subtitle: "Workspaces", dot: palette.neutral) {
                            ForEach(store.workspaces) { ws in
                                Button { onSwitchWorkspace(ws.id) } label: {
                                    HStack {
                                        Text(ws.name)
                                            .font(.system(size: 13, weight: ws.name == store.activeWorkspaceName ? .semibold : .regular))
                                            .foregroundStyle(palette.textPrimary)
                                        Spacer()
                                        Text("\(ws.activeTabs) live · \(ws.hibernatedTabs) sleep")
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(palette.textMuted)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: 1020)
            .frame(maxWidth: .infinity)
        }
        .background(palette.canvasGround)
    }

    private func sectionCard<Content: View>(
        title: String,
        subtitle: String,
        dot: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle().fill(dot).frame(width: 8, height: 8)
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Text(subtitle)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(palette.textMuted)
            }
            Divider().overlay(palette.borderHairline)
            content()
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 165, alignment: .topLeading)
        .background(palette.groundPad, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.borderHairline, lineWidth: 1)
        )
    }
}
