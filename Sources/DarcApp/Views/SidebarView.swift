// SidebarView.swift
// DarcApp — Arc/Zen-style collapsible vertical sidebar with Workspaces (optional cookie isolation),
// Pinned Tabs, Collapsible Folders, hibernated tab indicators, Archive/Downloads popovers,
// and live RAM badge + Sleep All action.

import DarcCore
import SwiftUI

public struct SidebarView: View {
    @Bindable public var store: BrowserStore
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var palette: TownThemePalette { store.townStore.palette }
    private var sidebarWidth: CGFloat {
        CGFloat(max(180, min(300, store.config.chrome.sidebarWidthExpanded)))
    }
    private var accentColor: Color {
        Color(darcHexString: store.activeAccentHex, fallback: palette.calendarFocus)
    }

    public init(store: BrowserStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerBar
            commandBarTrigger
            townHomeButton
            workspaceStrip
            pinnedTabsGrid

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(store.activeWorkspaceFolders) { folder in
                        folderSection(folder)
                    }
                    ForEach(store.unpinnedRootTabs) { tab in
                        tabRow(tab)
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)

            Divider().overlay(palette.borderHairline)
            footerUtilities
        }
        .padding(.horizontal, 12)
        .padding(.top, 38)
        .padding(.bottom, 12)
        .frame(width: sidebarWidth)
        .frame(maxHeight: .infinity)
        .background(sidebarBackground)
        .overlay(alignment: store.config.chrome.sidebarPosition == .left ? .trailing : .leading) {
            Rectangle().fill(palette.borderHairline).frame(width: 1)
        }
    }

    @ViewBuilder
    private var sidebarBackground: some View {
        if reduceTransparency {
            Color(darcHexString: store.activePresetDoc.chrome.vibrancy.reduceTransparencyFallback, fallback: palette.canvasGround)
        } else {
            Color(darcHexString: store.activePresetDoc.chrome.sidebar.background, fallback: palette.groundPad)
        }
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .strokeBorder(accentColor, lineWidth: 1.5)
                .frame(width: 16, height: 16)
                .overlay(Circle().fill(accentColor).frame(width: 4, height: 4))

            Text("Darc")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.textPrimary)

            Spacer()

            Button {
                store.isStudioVisible.toggle()
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }
            .buttonStyle(.plain)
            .help("Theme & Chrome Studio (⌘⇧S)")
        }
    }

    private var commandBarTrigger: some View {
        Button {
            store.isCommandBarVisible = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.textMuted)
                Text("Search or command…")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                Spacer()
                Text("⌘K")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(palette.textMuted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(palette.borderControl, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var townHomeButton: some View {
        Button {
            store.showTownHomepage()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: store.config.town.displayMode == .ambientTown ? "building.2" : "square.grid.2x2")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(store.isTownHomepageActive ? accentColor : palette.textSecondary)
                Text(store.config.town.displayMode == .ambientTown ? "Little Town" : "Minimal Home")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(store.isTownHomepageActive ? palette.textPrimary : palette.textSecondary)
                Spacer()
                Circle()
                    .fill(store.townStore.lanternColor(for: .pantryVault))
                    .frame(width: 6, height: 6)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                store.isTownHomepageActive ? accentColor.opacity(0.14) : Color.clear,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    private var workspaceStrip: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("WORKSPACES")
                    .font(.system(size: 10, weight: .medium))
                    .tracking(0.6)
                    .foregroundStyle(palette.textMuted)
                Spacer()
                if let ws = store.activeWorkspace {
                    Button {
                        store.toggleWorkspaceCookieIsolation(ws.id)
                    } label: {
                        Image(systemName: ws.isolateCookies ? "lock.shield.fill" : "lock.open")
                            .font(.system(size: 10))
                            .foregroundStyle(ws.isolateCookies ? palette.healthy : palette.textMuted)
                    }
                    .buttonStyle(.plain)
                    .help(ws.isolateCookies ? "Isolated cookies active (click to share)" : "Shared cookies (click to isolate)")
                }
            }

            HStack(spacing: 5) {
                ForEach(store.workspaces) { ws in
                    let isSelected = (ws.id == store.activeWorkspaceID)
                    Button {
                        store.switchWorkspace(ws.id)
                    } label: {
                        Image(systemName: ws.symbolName)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(isSelected ? Color(darcHexString: ws.accentHex, fallback: accentColor) : palette.textMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? palette.rowHover : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(isSelected ? palette.borderControl : Color.clear, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("\(ws.name)\(ws.isolateCookies ? " (Isolated)" : "")")
                }
            }
        }
    }

    @ViewBuilder
    private var pinnedTabsGrid: some View {
        if !store.pinnedTabs.isEmpty {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(store.pinnedTabs) { tab in
                    Button {
                        store.selectTab(tab.id)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.isSleeping ? "moon.zzz" : "globe")
                                .font(.system(size: 10))
                                .foregroundStyle(tab.id == store.activeTabID && !store.isTownHomepageActive ? accentColor : palette.textMuted)
                            Text(tab.title)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(tab.id == store.activeTabID && !store.isTownHomepageActive ? accentColor.opacity(0.6) : palette.borderHairline, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func folderSection(_ folder: TabFolderModel) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Button {
                store.toggleFolderCollapsed(folder.id)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: folder.isCollapsed ? "chevron.right" : "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(palette.textMuted)
                    Image(systemName: "folder")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.textSecondary)
                    Text(folder.name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)

            if !folder.isCollapsed {
                ForEach(store.tabs(in: folder.id)) { tab in
                    tabRow(tab)
                        .padding(.leading, 12)
                }
            }
        }
    }

    private func tabRow(_ tab: BrowserTabModel) -> some View {
        let isActive = (tab.id == store.activeTabID && !store.isTownHomepageActive)
        return HStack(spacing: 7) {
            Image(systemName: tab.isPrivate ? "eye.slash" : (tab.isSleeping ? "moon.zzz" : "circle.fill"))
                .font(.system(size: tab.isSleeping ? 10 : 7))
                .foregroundStyle(tab.isSleeping ? palette.textMuted : accentColor)
                .frame(width: 14)

            Text(tab.title)
                .font(.system(size: 12, weight: isActive ? .semibold : .regular))
                .foregroundStyle(tab.isSleeping ? palette.textSecondary : palette.textPrimary)
                .lineLimit(1)

            Spacer()

            Menu {
                Button("Open in Split View") { store.openTabInSplitView(tab.id) }
                Button(tab.isPinned ? "Unpin" : "Pin Tab") { store.togglePinTab(tab.id) }
                if !tab.isSleeping {
                    Button("Hibernate Tab (~0 MB)") { store.hibernateTab(tab.id) }
                }
                Divider()
                Button("Close Tab", role: .destructive) { store.closeTab(tab.id) }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 10))
                    .foregroundStyle(palette.textMuted)
            }
            .menuStyle(.borderlessButton)
            .frame(width: 16)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(isActive ? palette.rowHover : Color.clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            store.selectTab(tab.id)
        }
    }

    private var footerUtilities: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Button {
                    store.showArchivePopover.toggle()
                } label: {
                    Label("\(store.archivedTabs.count)", systemImage: "archivebox")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(palette.textSecondary)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $store.showArchivePopover) {
                    archivePopover
                }

                Spacer()

                Button {
                    store.showDownloadsPopover.toggle()
                } label: {
                    Label("\(store.downloads.count)", systemImage: "arrow.down.circle")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(palette.textSecondary)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $store.showDownloadsPopover) {
                    downloadsPopover
                }

                Spacer()

                Button {
                    store.openURLInNewTab(URL(string: "https://www.google.com")!, activate: true, isPrivate: true)
                } label: {
                    Image(systemName: "eye.slash")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.textSecondary)
                }
                .buttonStyle(.plain)
                .help("New Private Tab")
            }

            if store.config.chrome.showRamTelemetry {
                HStack(spacing: 6) {
                    Circle()
                        .fill(store.liveTabCount > store.config.memory.maxLiveTabs ? palette.expiring : palette.healthy)
                        .frame(width: 6, height: 6)
                    Text("\(store.memoryMonitor.formattedShellMB) · \(store.liveTabCount)/\(store.config.memory.maxLiveTabs) live")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Button("Sleep All") {
                        store.sleepAllBackgroundTabs()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(accentColor)
                    .help("Hibernate all background tabs (⌘⇧H)")
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(palette.rowHover, in: Capsule())
                .overlay(Capsule().strokeBorder(palette.borderHairline, lineWidth: 1))
            }
        }
    }

    private var archivePopover: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Auto-Archived Tabs (0 MB)")
                .font(.system(size: 12, weight: .semibold))
            if store.archivedTabs.isEmpty {
                Text("No archived tabs yet.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.archivedTabs.prefix(12)) { item in
                    Button {
                        store.restoreArchivedTab(item)
                        store.showArchivePopover = false
                    } label: {
                        HStack {
                            Text(item.title).lineLimit(1)
                            Spacer()
                            Text("Restore").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(12)
        .frame(width: 260)
    }

    private var downloadsPopover: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Downloads")
                .font(.system(size: 12, weight: .semibold))
            if store.downloads.isEmpty {
                Text("No downloads in this session.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.downloads.prefix(10)) { item in
                    HStack {
                        Text(item.filename).lineLimit(1)
                        Spacer()
                        Text(item.status).font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 260)
    }
}
