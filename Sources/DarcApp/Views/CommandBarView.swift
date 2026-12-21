// CommandBarView.swift
// DarcApp — Floating frosted-glass Command Bar (⌘K / ⌘L) unifying Google Search,
// URL navigation, Town jumps (@pantry), inline life-OS capture (+exp/+todo/+note), and commands (>sleep).

import DarcCore
import SwiftUI

public struct CommandBarView: View {
    @Bindable public var store: BrowserStore
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var query: String = ""
    @FocusState private var isFocused: Bool

    private var palette: TownThemePalette { store.townStore.palette }
    private var intent: CommandBarIntent {
        CommandBarParser.parse(query, searchEngine: store.config.searchEngine)
    }

    public init(store: BrowserStore) {
        self.store = store
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()
                .onTapGesture {
                    store.isCommandBarVisible = false
                }

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: leadingIcon)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(badgeColor)

                    TextField("Search Google, URL, @pantry, +exp milk 4d, or >sleep…", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                        .foregroundStyle(palette.textPrimary)
                        .focused($isFocused)
                        .onSubmit {
                            store.executeCommandBarInput(query)
                            query = ""
                        }

                    Text(modeBadge)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(badgeColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(badgeColor.opacity(0.14), in: Capsule())
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)

                Divider().overlay(palette.borderHairline)

                VStack(alignment: .leading, spacing: 4) {
                    let matches = historySuggestions
                    if query.trimmingCharacters(in: .whitespaces).isEmpty {
                        quickHint("+exp oat milk 3d #fridge", label: "Add expiry to Pantry & Vault")
                        quickHint("+todo review architecture", label: "Add priority to Town Hall")
                        quickHint("@pantry", label: "Jump to Pantry & Vault district")
                        quickHint(">sleep", label: "Hibernate all background tabs")
                        quickHint(">studio", label: "Open Theme & Chrome Studio")
                    } else if !matches.isEmpty {
                        ForEach(matches) { entry in
                            Button {
                                if let url = URL(string: entry.urlString) {
                                    store.isCommandBarVisible = false
                                    store.openURLInNewTab(url, activate: true)
                                }
                            } label: {
                                HStack {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .font(.system(size: 11))
                                        .foregroundStyle(palette.textMuted)
                                    Text(entry.title)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(palette.textPrimary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(entry.urlString)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(palette.textMuted)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
            .frame(maxWidth: 560)
            .background(backgroundSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(palette.glassRim, lineWidth: 1))
            .shadow(color: .black.opacity(0.45), radius: 30, y: 16)
            .padding(.top, 90)
            .frame(maxHeight: .infinity, alignment: .top)
            .onAppear { isFocused = true }
            .onKeyPress(.escape) {
                store.isCommandBarVisible = false
                return .handled
            }
        }
    }

    private var backgroundSurface: Color {
        reduceTransparency ? palette.glassDrawerOpaque : palette.glassDrawer
    }

    private func quickHint(_ command: String, label: String) -> some View {
        Button {
            query = command
        } label: {
            HStack {
                Text(command)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Text(label)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textMuted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var historySuggestions: [HistoryEntryModel] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty, !q.hasPrefix("+"), !q.hasPrefix("@"), !q.hasPrefix(">") else { return [] }
        return Array(store.history.filter {
            $0.title.lowercased().contains(q) || $0.urlString.lowercased().contains(q)
        }.prefix(5))
    }

    private var modeBadge: String {
        switch intent {
        case .empty: return store.config.searchEngine.name
        case .addExpiry: return "Pantry +Exp"
        case .addFocus: return "Town Hall +Todo"
        case .addNote: return "Inbox +Note"
        case .jumpDistrict(let d): return "Jump · \(d.title)"
        case .runCommand: return "Command"
        case .navigateURL: return "Navigate"
        case .searchGoogle: return "\(store.config.searchEngine.name) Search"
        }
    }

    private var leadingIcon: String {
        switch intent {
        case .addExpiry: return "shippingbox"
        case .addFocus: return "checkmark.circle"
        case .addNote: return "tray.and.arrow.down"
        case .jumpDistrict: return "building.2"
        case .runCommand: return "terminal"
        case .navigateURL: return "arrow.up.right"
        case .empty, .searchGoogle: return "magnifyingglass"
        }
    }

    private var badgeColor: Color {
        switch intent {
        case .addExpiry: return palette.expiring
        case .addFocus, .jumpDistrict: return palette.calendarFocus
        case .addNote: return palette.healthy
        case .runCommand: return palette.neutral
        case .navigateURL: return palette.calendarFocus
        case .empty, .searchGoogle: return palette.textSecondary
        }
    }
}
