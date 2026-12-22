// SidebarView.swift
// DarcApp — Concept A (Tahoe Floating Glass) vertical sidebar overlay.
// Uses natural non-AI typography (Avenir Next by default, configurable via ChromeConfig.sidebarFontFamily),
// borderless Liquid Glass surfaces, Back/Forward/Reload + Pin controls, 2-up Pinned Favorites,
// collapsible folders, hibernated tab indicators, and an isolated RamTelemetryPill leaf view.

import AppKit
import DarcCore
import SwiftUI

private enum SidebarFont {
    static func font(family: String, size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let trimmed = family.trimmingCharacters(in: .whitespacesAndNewlines)
        switch trimmed.lowercased() {
        case "", "avenir next":
            let psName: String
            switch weight {
            case .bold, .heavy, .black: psName = "AvenirNext-Bold"
            case .semibold: psName = "AvenirNext-DemiBold"
            case .medium: psName = "AvenirNext-Medium"
            default: psName = "AvenirNext-Regular"
            }
            if NSFont(name: psName, size: size) != nil {
                return .custom(psName, size: size)
            }
            return .system(size: size, weight: weight)
        case "sf pro", "system":
            return .system(size: size, weight: weight)
        case "new york", "serif":
            return .system(size: size, weight: weight, design: .serif)
        case "sf pro rounded", "rounded":
            return .system(size: size, weight: weight, design: .rounded)
        case "optima":
            let psName = (weight == .semibold || weight == .bold) ? "Optima-Bold" : "Optima-Regular"
            if NSFont(name: psName, size: size) != nil {
                return .custom(psName, size: size)
            }
            return .system(size: size, weight: weight)
        case "charter":
            let psName = (weight == .semibold || weight == .bold) ? "Charter-Bold" : "Charter-Roman"
            if NSFont(name: psName, size: size) != nil {
                return .custom(psName, size: size)
            }
            return .system(size: size, weight: weight)
        default:
            if NSFont(name: trimmed, size: size) != nil {
                return .custom(trimmed, size: size)
            }
            return .system(size: size, weight: weight)
        }
    }
}

public struct SidebarView: View {
    @Bindable public var store: BrowserStore
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var hoveredTabID: UUID?

    private var palette: TownThemePalette { store.townStore.palette }
    private var fontFamily: String { store.config.chrome.sidebarFontFamily }
    private var sidebarWidth: CGFloat {
        CGFloat(max(200, min(300, store.config.chrome.sidebarWidthExpanded)))
    }
    private var cornerRadius: CGFloat {
        CGFloat(max(10, min(24, store.config.chrome.cornerRadius)))
    }
    private var accentColor: Color {
        Color(darcHexString: store.activeAccentHex, fallback: palette.calendarFocus)
    }
    private var isPinned: Bool {
        !store.config.chrome.sidebarAutoHide
    }
    private var subtleFill: Color {
        Color.primary.opacity(0.06)
    }
    private var activeRowFill: Color {
        Color.primary.opacity(0.11)
    }

    public init(store: BrowserStore) {
        self.store = store
    }

    public var body: some View {
        let shellShape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        VStack(alignment: .leading, spacing: 11) {
            topNavigationBar
            searchPill
            townShortcutRow
            pinnedFavoritesGrid

            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(store.activeWorkspaceFolders) { folder in
                        folderSection(folder)
                    }
                    ForEach(store.unpinnedRootTabs) { tab in
                        tabRow(tab)
                    }
                    newTabRow
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)

            Spacer(minLength: 0)

            Rectangle()
                .fill(palette.borderHairline.opacity(0.7))
                .frame(height: 1)

            footerUtilities

            if store.config.chrome.showRamTelemetry {
                RamTelemetryPill(
                    monitor: store.memoryMonitor,
                    liveTabCount: store.liveTabCount,
                    maxLiveTabs: store.config.memory.maxLiveTabs,
                    palette: palette,
                    accentColor: accentColor,
                    fontFamily: fontFamily,
                    onSleepAll: { store.sleepAllBackgroundTabs() }
                )
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 12)
        .frame(width: sidebarWidth)
        .frame(maxHeight: .infinity)
        .modifier(
            SidebarGlassBackground(
                shape: shellShape,
                presetBackground: Color(
                    darcHexString: store.activePresetDoc.chrome.sidebar.background,
                    fallback: palette.groundPad
                ),
                opaqueFallback: Color(
                    darcHexString: store.activePresetDoc.chrome.vibrancy.reduceTransparencyFallback,
                    fallback: palette.canvasGround
                ),
                rimColor: palette.glassRim,
                reduceTransparency: reduceTransparency
            )
        )
        .shadow(color: .black.opacity(0.36), radius: 26, x: 0, y: 12)
        .shadow(color: .black.opacity(0.18), radius: 6, x: 0, y: 2)
    }

    // MARK: 1. Top Navigation Bar (Traffic Light Clearance + Nav + Pin + Studio)

    private var topNavigationBar: some View {
        HStack(spacing: 2) {
            if store.config.chrome.sidebarPosition == .left {
                Color.clear.frame(width: 66, height: 18)
            }

            Spacer(minLength: 4)

            navIconButton(
                systemName: "chevron.left",
                enabled: store.activeCanGoBack,
                helpText: "Back (⌘[)"
            ) {
                store.goBackActiveWebView()
            }

            navIconButton(
                systemName: "chevron.right",
                enabled: store.activeCanGoForward,
                helpText: "Forward (⌘])"
            ) {
                store.goForwardActiveWebView()
            }

            navIconButton(
                systemName: store.activeIsLoading ? "xmark" : "arrow.clockwise",
                enabled: !store.isTownHomepageActive || store.peekWebView != nil,
                helpText: store.activeIsLoading ? "Stop Loading" : "Reload Page (⌘R)"
            ) {
                store.reloadOrStopActiveWebView()
            }

            Button {
                store.updateConfig { $0.chrome.sidebarAutoHide.toggle() }
            } label: {
                Image(systemName: isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isPinned ? accentColor : palette.textSecondary)
                    .frame(width: 24, height: 22)
                    .background(
                        isPinned ? accentColor.opacity(0.16) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .help(isPinned ? "Unpin sidebar (auto-hide on mouse-out · ⌘⌥S)" : "Pin sidebar open (⌘⌥S)")

            navIconButton(
                systemName: "slider.horizontal.3",
                enabled: true,
                helpText: "Theme & Chrome Studio (⌘⇧S)"
            ) {
                store.isStudioVisible.toggle()
            }
        }
        .frame(height: 24)
    }

    private func navIconButton(
        systemName: String,
        enabled: Bool,
        helpText: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(enabled ? palette.textSecondary : palette.textMuted.opacity(0.45))
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .help(helpText)
    }

    // MARK: 2. Borderless Search / Domain Pill

    private var searchPillLabel: String {
        if !store.isTownHomepageActive, let tab = store.activeTab {
            return tab.hostLabel
        }
        return "Search or enter URL"
    }

    private var searchPill: some View {
        Button {
            store.isCommandBarVisible = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.textMuted)
                Text(searchPillLabel)
                    .font(SidebarFont.font(family: fontFamily, size: 12.5, weight: .regular))
                    .foregroundStyle(
                        !store.isTownHomepageActive && store.activeTab != nil
                            ? palette.textPrimary
                            : palette.textSecondary
                    )
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 11)
            .frame(height: 34)
            .background(subtleFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Search Google or enter URL (⌘K / ⌘L)")
    }

    // MARK: 3. Little Town Shortcut

    private var townShortcutRow: some View {
        Button {
            store.showTownHomepage()
        } label: {
            HStack(spacing: 9) {
                Image(systemName: store.config.town.displayMode == .ambientTown ? "building.2" : "square.grid.2x2")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(store.isTownHomepageActive ? accentColor : palette.textSecondary)
                Text(store.config.town.displayMode == .ambientTown ? "Little Town" : "Minimal Home")
                    .font(SidebarFont.font(family: fontFamily, size: 13, weight: .medium))
                    .foregroundStyle(store.isTownHomepageActive ? palette.textPrimary : palette.textSecondary)
                Spacer()
                Circle()
                    .fill(store.townStore.lanternColor(for: .pantryVault))
                    .frame(width: 6, height: 6)
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(
                store.isTownHomepageActive ? accentColor.opacity(0.16) : Color.clear,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 4. Pinned Favorites (2-Up Glass Tiles)

    @ViewBuilder
    private var pinnedFavoritesGrid: some View {
        if !store.pinnedTabs.isEmpty {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 7), GridItem(.flexible(), spacing: 7)], spacing: 7) {
                ForEach(store.pinnedTabs) { tab in
                    let isActive = (tab.id == store.activeTabID && !store.isTownHomepageActive)
                    let badge = favoriteAccent(for: tab)
                    Button {
                        store.selectTab(tab.id)
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: tab.isSleeping ? "moon.zzz" : badge.symbol)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(badge.color)
                                .frame(width: 18, height: 18)
                                .background(badge.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                            Text(tab.title)
                                .font(SidebarFont.font(family: fontFamily, size: 12, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 36)
                        .background(
                            isActive ? activeRowFill : subtleFill,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(isActive ? accentColor.opacity(0.55) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Open in Split View") { store.openTabInSplitView(tab.id) }
                        Button("Unpin") { store.togglePinTab(tab.id) }
                        if !tab.isSleeping {
                            Button("Hibernate Tab (~0 MB)") { store.hibernateTab(tab.id) }
                        }
                        Divider()
                        Button("Close Tab", role: .destructive) { store.closeTab(tab.id) }
                    }
                }
            }
        }
    }

    private func favoriteAccent(for tab: BrowserTabModel) -> (symbol: String, color: Color) {
        let host = tab.hostLabel.lowercased()
        if host.contains("youtube") {
            return ("play.rectangle.fill", Color(darcHexString: "#E85D5D"))
        } else if host.contains("google") {
            return ("globe", Color(darcHexString: "#7BA4FF"))
        } else if host.contains("github") {
            return ("chevron.left.forwardslash.chevron.right", palette.textPrimary)
        } else if host.contains("apple") {
            return ("hammer.fill", Color(darcHexString: "#5BC28E"))
        }
        return ("globe", accentColor)
    }

    // MARK: 5. Folders & Tabs

    private func folderSection(_ folder: TabFolderModel) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Button {
                store.toggleFolderCollapsed(folder.id)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: folder.isCollapsed ? "chevron.right" : "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(palette.textMuted)
                    Text(folder.name)
                        .font(SidebarFont.font(family: fontFamily, size: 11.5, weight: .semibold))
                        .foregroundStyle(palette.textMuted)
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.top, 6)
                .padding(.bottom, 3)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !folder.isCollapsed {
                ForEach(store.tabs(in: folder.id)) { tab in
                    tabRow(tab)
                }
            }
        }
    }

    private func tabRow(_ tab: BrowserTabModel) -> some View {
        let isActive = (tab.id == store.activeTabID && !store.isTownHomepageActive)
        let isHovered = (hoveredTabID == tab.id)
        let dotColor = tab.isSleeping ? palette.textMuted.opacity(0.6) : favoriteAccent(for: tab).color

        return HStack(spacing: 9) {
            if tab.isPrivate {
                Image(systemName: "eye.slash")
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 14)
            } else {
                Circle()
                    .fill(dotColor)
                    .frame(width: 7, height: 7)
                    .frame(width: 14)
            }

            Text(tab.title)
                .font(SidebarFont.font(family: fontFamily, size: 13, weight: isActive ? .medium : .regular))
                .foregroundStyle(
                    isActive
                        ? palette.textPrimary
                        : (tab.isSleeping ? palette.textMuted : palette.textSecondary)
                )
                .lineLimit(1)

            Spacer(minLength: 0)

            if tab.isPlayingAudio {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(accentColor)
            } else if tab.isSleeping && !isHovered {
                Image(systemName: "moon")
                    .font(.system(size: 10))
                    .foregroundStyle(palette.textMuted.opacity(0.75))
            }

            if isHovered || isActive {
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
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(palette.textMuted)
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .frame(width: 18)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(
            isActive ? activeRowFill : (isHovered ? palette.rowHover : Color.clear),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .contentShape(Rectangle())
        .onHover { inside in
            if inside {
                hoveredTabID = tab.id
            } else if hoveredTabID == tab.id {
                hoveredTabID = nil
            }
        }
        .onTapGesture {
            store.selectTab(tab.id)
        }
    }

    private var newTabRow: some View {
        Button {
            store.isCommandBarVisible = true
        } label: {
            HStack(spacing: 9) {
                Image(systemName: "plus")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.textMuted)
                    .frame(width: 14)
                Text("New Tab")
                    .font(SidebarFont.font(family: fontFamily, size: 12.5, weight: .regular))
                    .foregroundStyle(palette.textMuted)
                Spacer()
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 6. Footer Utilities (Workspaces + Archive/Downloads/Private)

    private var footerUtilities: some View {
        HStack(spacing: 3) {
            ForEach(store.workspaces) { ws in
                let isSelected = (ws.id == store.activeWorkspaceID)
                let wsAccent = Color(darcHexString: ws.accentHex, fallback: accentColor)
                Button {
                    store.switchWorkspace(ws.id)
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        Image(systemName: ws.symbolName)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(isSelected ? wsAccent : palette.textMuted)
                            .frame(width: 26, height: 24)
                            .background(
                                isSelected ? wsAccent.opacity(0.16) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                            )
                        if ws.isolateCookies {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 6.5, weight: .bold))
                                .foregroundStyle(palette.healthy)
                                .offset(x: -2, y: -2)
                        }
                    }
                }
                .buttonStyle(.plain)
                .help("\(ws.name)\(ws.isolateCookies ? " (Isolated cookies)" : " (Shared cookies)")")
                .contextMenu {
                    Button(ws.isolateCookies ? "Share Cookies with Other Workspaces" : "Isolate Cookies for \(ws.name)") {
                        store.toggleWorkspaceCookieIsolation(ws.id)
                    }
                }
            }

            Spacer(minLength: 4)

            Button {
                store.showArchivePopover.toggle()
            } label: {
                Image(systemName: "archivebox")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help("Archived Tabs (\(store.archivedTabs.count))")
            .popover(isPresented: $store.showArchivePopover) {
                archivePopover
            }

            Button {
                store.showDownloadsPopover.toggle()
            } label: {
                Image(systemName: "arrow.down.circle")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help("Downloads (\(store.downloads.count))")
            .popover(isPresented: $store.showDownloadsPopover) {
                downloadsPopover
            }

            Button {
                store.openURLInNewTab(URL(string: "https://www.google.com")!, activate: true, isPrivate: true)
            } label: {
                Image(systemName: "eye.slash")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help("New Private Tab")
        }
    }

    private var archivePopover: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Auto-Archived Tabs (0 MB)")
                .font(SidebarFont.font(family: fontFamily, size: 12, weight: .semibold))
            if store.archivedTabs.isEmpty {
                Text("No archived tabs yet.")
                    .font(SidebarFont.font(family: fontFamily, size: 11.5))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.archivedTabs.prefix(12)) { item in
                    Button {
                        store.restoreArchivedTab(item)
                        store.showArchivePopover = false
                    } label: {
                        HStack {
                            Text(item.title)
                                .font(SidebarFont.font(family: fontFamily, size: 12))
                                .lineLimit(1)
                            Spacer()
                            Text("Restore")
                                .font(SidebarFont.font(family: fontFamily, size: 10.5))
                                .foregroundStyle(.secondary)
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
                .font(SidebarFont.font(family: fontFamily, size: 12, weight: .semibold))
            if store.downloads.isEmpty {
                Text("No downloads in this session.")
                    .font(SidebarFont.font(family: fontFamily, size: 11.5))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.downloads.prefix(10)) { item in
                    HStack {
                        Text(item.filename)
                            .font(SidebarFont.font(family: fontFamily, size: 12))
                            .lineLimit(1)
                        Spacer()
                        Text(item.status)
                            .font(SidebarFont.font(family: fontFamily, size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 260)
    }
}

// MARK: - Isolated Leaf RAM Telemetry Pill

/// Reads `MemoryMonitor.formattedShellMB` directly so 3-second polling invalidates ONLY this tiny capsule,
/// never forcing `SidebarView` or `BrowserWindowView` to re-evaluate.
private struct RamTelemetryPill: View {
    let monitor: MemoryMonitor
    let liveTabCount: Int
    let maxLiveTabs: Int
    let palette: TownThemePalette
    let accentColor: Color
    let fontFamily: String
    let onSleepAll: () -> Void

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(liveTabCount > maxLiveTabs ? palette.expiring : palette.healthy)
                .frame(width: 6, height: 6)

            Text("\(monitor.formattedShellMB) · \(liveTabCount)/\(maxLiveTabs) live")
                .font(SidebarFont.font(family: fontFamily, size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button(action: onSleepAll) {
                HStack(spacing: 3) {
                    Text("Sleep")
                        .font(SidebarFont.font(family: fontFamily, size: 11, weight: .semibold))
                    Image(systemName: "moon")
                        .font(.system(size: 9.5, weight: .medium))
                }
                .foregroundStyle(accentColor)
            }
            .buttonStyle(.plain)
            .help("Hibernate all background tabs (⌘⇧H)")
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }
}

// MARK: - macOS 26 Floating Glass Background

private struct SidebarGlassBackground<S: InsettableShape>: ViewModifier {
    let shape: S
    let presetBackground: Color
    let opaqueFallback: Color
    let rimColor: Color
    let reduceTransparency: Bool

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(opaqueFallback, in: shape)
                .overlay(shape.strokeBorder(rimColor, lineWidth: 1))
        } else {
            glassSurface(content)
                .overlay(shape.strokeBorder(rimColor, lineWidth: 1))
        }
    }

    @ViewBuilder
    private func glassSurface(_ content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
                .background(presetBackground.opacity(0.76), in: shape)
                .glassEffect(
                    Glass.regular.tint(presetBackground.opacity(0.55)),
                    in: shape
                )
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .background(presetBackground.opacity(0.72), in: shape)
        }
    }
}
