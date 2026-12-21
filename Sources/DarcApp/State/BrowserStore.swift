// BrowserStore.swift
// DarcApp — Central @MainActor @Observable coordinator tying together DarcConfig,
// TownStore, live ~/.config/darc/ hot-reload, WKWebView lifecycle, Smart Balanced
// tab hibernation (interactionState), Auto-Archive, Peek (zero-reload promote),
// Split View, Find-in-Page, Downloads, History, and EventKit.

import AppKit
import DarcCore
import Foundation
import Observation
@preconcurrency import WebKit

@MainActor
@Observable
public final class BrowserStore {
    // MARK: Dependencies & Live Config
    public let configStore: ConfigFileStore
    public let webKitCoordinator = WebKitCoordinator()
    public let memoryMonitor = MemoryMonitor()
    public let eventKitBridge = EventKitBridge()

    public var config: DarcConfig
    public var availablePresets: [ThemePresetDocument] = []
    public var activePresetDoc: ThemePresetDocument
    public var injections: DropInInjectionBundle = .empty
    public var customSVGs: [String: ParsedSVGDocument] = [:]

    // MARK: Town State
    public let townStore = TownStore()
    public var isTownHomepageActive: Bool = true

    // MARK: Workspaces, Tabs, Folders & Archive
    public var workspaces: [WorkspaceModel] = []
    public var activeWorkspaceID: UUID
    public var folders: [TabFolderModel] = []
    public var tabs: [BrowserTabModel] = []
    public var archivedTabs: [ArchivedTabModel] = []
    public var history: [HistoryEntryModel] = []
    public var downloads: [DownloadItemModel] = []

    public var activeTabID: UUID?
    public var splitTabID: UUID?
    public var splitRatio: Double = 0.50

    // Live WKWebView pool & opaque interactionState snapshots for ~0 MB sleeping tabs
    public var liveWebViews: [UUID: WKWebView] = [:]
    private var interactionStates: [UUID: Any] = [:]

    // MARK: Overlays & Chrome UI State
    public var isCommandBarVisible: Bool = false
    public var isStudioVisible: Bool = false
    public var isFindBarVisible: Bool = false
    public var findQuery: String = ""
    public var isSidebarVisible: Bool = true
    public var showArchivePopover: Bool = false
    public var showDownloadsPopover: Bool = false

    // Peek (Little Arc-Style Overlay)
    public var peekWebView: WKWebView?
    public var peekURL: URL?
    public var peekTitle: String = "Peek"
    public var peekIsLoading: Bool = false
    public var lastToastMessage: String?

    // Coalesced Smart Balanced hibernation timer
    private var maintenanceTimer: DispatchSourceTimer?
    private var toastClearTask: Task<Void, Never>?

    // MARK: Bundled Resource URLs
    private var bundledPresetsURL: URL? {
        Bundle.module.url(forResource: "Presets", withExtension: nil, subdirectory: "Resources")
    }

    private var bundledSVGsURL: URL? {
        Bundle.module.url(forResource: "SVG", withExtension: nil, subdirectory: "Resources")
    }

    private var bundledRulesURL: URL? {
        Bundle.module.url(forResource: "content-blocker-rules", withExtension: "json", subdirectory: "Resources")
    }

    // MARK: Init

    public init(configStore: ConfigFileStore = ConfigFileStore()) {
        self.configStore = configStore
        configStore.ensureSeeded(
            bundledPresetsURL: Bundle.module.url(forResource: "Presets", withExtension: nil, subdirectory: "Resources"),
            bundledSVGsURL: Bundle.module.url(forResource: "SVG", withExtension: nil, subdirectory: "Resources")
        )

        let loadedConfig = configStore.loadConfig()
        let loadedPresets = configStore.loadPresets(
            bundledPresetsURL: Bundle.module.url(forResource: "Presets", withExtension: nil, subdirectory: "Resources")
        )
        let fallbackPreset = loadedPresets.first(where: { $0.id == loadedConfig.activePreset })
            ?? loadedPresets.first
            ?? Self.emergencyPreset()

        self.config = loadedConfig
        self.availablePresets = loadedPresets.isEmpty ? [fallbackPreset] : loadedPresets
        self.activePresetDoc = fallbackPreset
        self.injections = configStore.loadInjections()
        self.customSVGs = configStore.loadCustomSVGs()

        if let session = configStore.loadSession(), !session.workspaces.isEmpty {
            self.workspaces = session.workspaces
            self.activeWorkspaceID = session.activeWorkspaceID
            self.folders = session.folders
            self.tabs = session.tabs.map { tab in
                var copy = tab
                copy.isSleeping = true
                copy.isPlayingAudio = false
                return copy
            }
            self.archivedTabs = session.archivedTabs
            self.history = session.history
            self.activeTabID = session.activeTabID
            self.isTownHomepageActive = session.isTownHomepageActive
        } else {
            let defaults = WorkspaceModel.defaultWorkspaces
            self.workspaces = defaults
            self.activeWorkspaceID = defaults[0].id
            let sampleFolder = TabFolderModel(workspaceID: defaults[0].id, name: "Reading")
            self.folders = [sampleFolder]
            self.tabs = [
                BrowserTabModel(
                    workspaceID: defaults[0].id,
                    title: "Apple Developer",
                    urlString: "https://developer.apple.com",
                    isPinned: true,
                    isSleeping: true
                ),
                BrowserTabModel(
                    workspaceID: defaults[0].id,
                    folderID: sampleFolder.id,
                    title: "Google",
                    urlString: "https://www.google.com",
                    isSleeping: true
                )
            ]
            self.activeTabID = nil
            self.isTownHomepageActive = true
        }

        // Seed town data and wire persistence + URL open callbacks
        let persistedTown = configStore.loadTownData()
        townStore.applyPersistedData(persistedTown)
        applyThemeToTownStore()
        syncWorkspaceSummariesToTown()

        townStore.onMutated = { [weak self] in
            self?.persistTownData()
        }
        townStore.onOpenURL = { [weak self] url, preferPeek in
            guard let self else { return }
            if preferPeek || self.config.peek.shouldOpenInPeek(url: url, isNewWindow: true, shiftHeld: false) {
                self.openInPeek(url: url)
            } else {
                self.openURLInNewTab(url, activate: true)
            }
        }

        Task { [weak self] in
            guard let self else { return }
            _ = await self.webKitCoordinator.compileContentBlocker(
                enabled: self.config.memory.enableContentBlocker,
                allowlist: self.config.memory.contentBlockerAllowlist,
                bundledRulesURL: self.bundledRulesURL
            )
        }

        if config.town.enableEventKitSync {
            eventKitBridge.startSync { [weak self] events, freeSummary in
                guard let self else { return }
                if !events.isEmpty {
                    self.townStore.calendarEvents = events
                }
                self.townStore.freeBlockSummary = freeSummary
            }
        }

        startFileWatching()
        startMaintenanceTimer()
        memoryMonitor.startMonitoring()
    }

    // MARK: Computed Properties

    public var activeWorkspace: WorkspaceModel? {
        workspaces.first(where: { $0.id == activeWorkspaceID }) ?? workspaces.first
    }

    public var activeTab: BrowserTabModel? {
        guard let activeTabID else { return nil }
        return tabs.first(where: { $0.id == activeTabID })
    }

    public var splitTab: BrowserTabModel? {
        guard let splitTabID else { return nil }
        return tabs.first(where: { $0.id == splitTabID })
    }

    public var activeWorkspaceTabs: [BrowserTabModel] {
        tabs.filter { $0.workspaceID == activeWorkspaceID }
    }

    public var pinnedTabs: [BrowserTabModel] {
        activeWorkspaceTabs.filter(\.isPinned)
    }

    public var unpinnedRootTabs: [BrowserTabModel] {
        activeWorkspaceTabs.filter { !$0.isPinned && $0.folderID == nil }
    }

    public var activeWorkspaceFolders: [TabFolderModel] {
        folders.filter { $0.workspaceID == activeWorkspaceID }
    }

    public func tabs(in folderID: UUID) -> [BrowserTabModel] {
        activeWorkspaceTabs.filter { !$0.isPinned && $0.folderID == folderID }
    }

    public var liveTabCount: Int {
        liveWebViews.count
    }

    public var sleepingTabCount: Int {
        tabs.filter(\.isSleeping).count
    }

    public var activeAccentHex: String {
        if config.chrome.workspaceTintEnabled, let ws = activeWorkspace {
            return ws.accentHex
        }
        return activePresetDoc.chrome.workspaceTint.defaultAccent
    }

    // MARK: Theme & Config Live Actions

    public func selectPreset(id: String) {
        guard let match = availablePresets.first(where: { $0.id == id }) else { return }
        activePresetDoc = match
        config.activePreset = match.id
        applyThemeToTownStore()
        persistConfig()
    }

    public func updateConfig(_ mutate: (inout DarcConfig) -> Void) {
        let oldBlocker = config.memory.enableContentBlocker
        let oldAllowlist = config.memory.contentBlockerAllowlist
        mutate(&config)
        applyThemeToTownStore()
        persistConfig()

        if oldBlocker != config.memory.enableContentBlocker || oldAllowlist != config.memory.contentBlockerAllowlist {
            Task { [weak self] in
                guard let self else { return }
                _ = await self.webKitCoordinator.compileContentBlocker(
                    enabled: self.config.memory.enableContentBlocker,
                    allowlist: self.config.memory.contentBlockerAllowlist,
                    bundledRulesURL: self.bundledRulesURL
                )
            }
        }
    }

    public func toggleTownDisplayMode() {
        updateConfig { cfg in
            cfg.town.displayMode = (cfg.town.displayMode == .ambientTown) ? .minimalText : .ambientTown
        }
        showToast("Town mode: \(config.town.displayMode.displayName)")
    }

    public func revealConfigFolder() {
        NSWorkspace.shared.open(configStore.rootURL)
    }

    private func applyThemeToTownStore() {
        let mappedPreset: TownThemePreset = TownThemePreset(rawValue: activePresetDoc.id) ?? .obsidianDusk
        townStore.themePreset = mappedPreset
        townStore.customPaletteOverride = TownThemePalette.from(presetDocument: activePresetDoc)
        townStore.displayMode = config.town.displayMode
        townStore.hideGlancePillsAtRest = config.town.hideGlancePillsAtRest
        townStore.lanternIntensity = config.town.lanternIntensity
        var overrides: [String: ParsedSVGDocument] = [:]
        for (districtID, layout) in config.town.districts {
            guard let filename = layout.customSVGFilename, !filename.isEmpty else { continue }
            let stem = URL(fileURLWithPath: filename).deletingPathExtension().lastPathComponent.lowercased()
            if let doc = customSVGs[stem] {
                overrides[districtID] = doc
            }
        }
        townStore.customSVGs = overrides
        townStore.districtEnabledMap = Dictionary(
            uniqueKeysWithValues: config.town.districts.map { ($0.key, $0.value.enabled) }
        )
    }

    // MARK: Workspace & Folder Actions

    public func switchWorkspace(_ workspaceID: UUID) {
        guard workspaces.contains(where: { $0.id == workspaceID }) else { return }
        activeWorkspaceID = workspaceID
        activeTabID = nil
        isTownHomepageActive = true
        syncWorkspaceSummariesToTown()
        persistSession()
    }

    public func toggleWorkspaceCookieIsolation(_ workspaceID: UUID) {
        guard let idx = workspaces.firstIndex(where: { $0.id == workspaceID }) else { return }
        workspaces[idx].isolateCookies.toggle()
        showToast(workspaces[idx].isolateCookies ? "Isolated cookies for \(workspaces[idx].name)" : "Shared cookies for \(workspaces[idx].name)")
        persistSession()
    }

    public func toggleFolderCollapsed(_ folderID: UUID) {
        guard let idx = folders.firstIndex(where: { $0.id == folderID }) else { return }
        folders[idx].isCollapsed.toggle()
        persistSession()
    }

    public func createFolder(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        folders.append(TabFolderModel(workspaceID: activeWorkspaceID, name: trimmed))
        persistSession()
    }

    // MARK: Navigation & Tab Lifecycle

    public func showTownHomepage() {
        isTownHomepageActive = true
        persistSession()
    }

    public func openURLInNewTab(_ url: URL, activate: Bool = true, isPrivate: Bool = false) {
        let tab = BrowserTabModel(
            workspaceID: activeWorkspaceID,
            title: url.host?.replacingOccurrences(of: "www.", with: "") ?? url.absoluteString,
            urlString: url.absoluteString,
            isPrivate: isPrivate,
            isSleeping: !activate
        )
        tabs.insert(tab, at: 0)
        recordHistory(title: tab.title, url: url)
        if activate {
            selectTab(tab.id)
        } else {
            syncWorkspaceSummariesToTown()
            persistSession()
        }
    }

    public func selectTab(_ tabID: UUID) {
        guard let idx = tabs.firstIndex(where: { $0.id == tabID }) else { return }
        activeWorkspaceID = tabs[idx].workspaceID
        tabs[idx].lastActiveAt = Date()
        tabs[idx].isSleeping = false
        activeTabID = tabID
        isTownHomepageActive = false
        _ = ensureWebView(for: tabID)
        enforceLiveTabCap()
        syncWorkspaceSummariesToTown()
        persistSession()
    }

    public func closeTab(_ tabID: UUID) {
        if activeTabID == tabID {
            activeTabID = nil
            isTownHomepageActive = true
        }
        if splitTabID == tabID {
            splitTabID = nil
        }
        destroyWebView(for: tabID, saveState: false)
        tabs.removeAll { $0.id == tabID }
        syncWorkspaceSummariesToTown()
        persistSession()
    }

    public func togglePinTab(_ tabID: UUID) {
        guard let idx = tabs.firstIndex(where: { $0.id == tabID }) else { return }
        tabs[idx].isPinned.toggle()
        persistSession()
    }

    public func openTabInSplitView(_ tabID: UUID) {
        guard tabs.contains(where: { $0.id == tabID }) else { return }
        if splitTabID == tabID {
            splitTabID = nil
        } else {
            splitTabID = tabID
            _ = ensureWebView(for: tabID)
        }
    }

    public func closeSplitView() {
        splitTabID = nil
    }

    public func restoreArchivedTab(_ archived: ArchivedTabModel) {
        archivedTabs.removeAll { $0.id == archived.id }
        if let url = URL(string: archived.urlString) {
            openURLInNewTab(url, activate: true)
        }
    }

    // MARK: Smart Balanced Hibernation (WKWebView.interactionState -> ~0 MB)

    public func ensureWebView(for tabID: UUID) -> WKWebView? {
        if let existing = liveWebViews[tabID] {
            return existing
        }
        guard let tab = tabs.first(where: { $0.id == tabID }) else { return nil }
        let workspace = workspaces.first(where: { $0.id == tab.workspaceID })
        let webView = webKitCoordinator.makeWebView(
            workspace: workspace,
            isPrivate: tab.isPrivate,
            contentBlockerEnabled: config.memory.enableContentBlocker,
            injections: injections,
            targetHost: tab.url?.host
        )
        webView.pageZoom = tab.pageZoom
        liveWebViews[tabID] = webView

        if let savedState = interactionStates[tabID] {
            webView.interactionState = savedState
        } else if let url = tab.url {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    public func hibernateTab(_ tabID: UUID) {
        guard tabID != activeTabID, tabID != splitTabID else { return }
        guard let idx = tabs.firstIndex(where: { $0.id == tabID }) else { return }
        destroyWebView(for: tabID, saveState: true)
        tabs[idx].isSleeping = true
        tabs[idx].isPlayingAudio = false
        syncWorkspaceSummariesToTown()
    }

    public func sleepAllBackgroundTabs() {
        var sleptCount = 0
        for tab in tabs where liveWebViews[tab.id] != nil {
            if tab.id == activeTabID && !isTownHomepageActive { continue }
            if tab.id == splitTabID { continue }
            if config.memory.exemptAudioTabs && tab.isPlayingAudio { continue }
            destroyWebView(for: tab.id, saveState: true)
            if let idx = tabs.firstIndex(where: { $0.id == tab.id }) {
                tabs[idx].isSleeping = true
            }
            sleptCount += 1
        }
        syncWorkspaceSummariesToTown()
        memoryMonitor.refresh()
        showToast(sleptCount > 0 ? "Slept \(sleptCount) background tab\(sleptCount == 1 ? "" : "s")" : "All background tabs already sleeping")
    }

    public func runSmartBalancedMaintenance() {
        let now = Date()
        let idleSeconds = TimeInterval(max(1, config.memory.idleHibernationMinutes) * 60)
        let archiveSeconds = TimeInterval(max(1, config.memory.autoArchiveHours) * 3600)

        // 1. Hibernate idle live tabs
        for tab in tabs where liveWebViews[tab.id] != nil {
            if isExemptFromAutoSleep(tab) { continue }
            if now.timeIntervalSince(tab.lastActiveAt) >= idleSeconds {
                hibernateTab(tab.id)
            }
        }
        enforceLiveTabCap()

        // 2. Auto-archive stale unpinned tabs into 0-MB metadata
        var archivedAny = false
        let staleIDs = tabs.filter { tab in
            !tab.isPinned &&
            tab.id != activeTabID &&
            tab.id != splitTabID &&
            !tab.isPlayingAudio &&
            now.timeIntervalSince(tab.lastActiveAt) >= archiveSeconds
        }.map(\.id)

        for id in staleIDs {
            if let tab = tabs.first(where: { $0.id == id }) {
                archivedTabs.insert(
                    ArchivedTabModel(workspaceID: tab.workspaceID, title: tab.title, urlString: tab.urlString),
                    at: 0
                )
                destroyWebView(for: id, saveState: false)
                tabs.removeAll { $0.id == id }
                archivedAny = true
            }
        }
        if archivedAny {
            syncWorkspaceSummariesToTown()
            persistSession()
        }
    }

    private func isExemptFromAutoSleep(_ tab: BrowserTabModel) -> Bool {
        if tab.id == activeTabID && !isTownHomepageActive { return true }
        if tab.id == splitTabID { return true }
        if config.memory.exemptPinnedTabs && tab.isPinned { return true }
        if config.memory.exemptAudioTabs && tab.isPlayingAudio { return true }
        return false
    }

    private func enforceLiveTabCap() {
        let cap = max(1, config.memory.maxLiveTabs)
        guard liveWebViews.count > cap else { return }

        let candidates = tabs
            .filter { liveWebViews[$0.id] != nil && !isExemptFromAutoSleep($0) }
            .sorted { $0.lastActiveAt < $1.lastActiveAt }

        var excess = liveWebViews.count - cap
        for candidate in candidates where excess > 0 {
            hibernateTab(candidate.id)
            excess -= 1
        }
    }

    private func destroyWebView(for tabID: UUID, saveState: Bool) {
        guard let webView = liveWebViews.removeValue(forKey: tabID) else { return }
        if saveState, let state = webView.interactionState {
            interactionStates[tabID] = state
        } else if !saveState {
            interactionStates.removeValue(forKey: tabID)
        }
        webView.stopLoading()
        webView.removeFromSuperview()
    }

    // MARK: Peek (Little Arc-Style Overlay — Zero-Reload Promote & Instant RAM Free)

    public func openInPeek(url: URL) {
        dismissPeek()
        let webView = webKitCoordinator.makeWebView(
            workspace: activeWorkspace,
            isPrivate: false,
            contentBlockerEnabled: config.memory.enableContentBlocker,
            injections: injections,
            targetHost: url.host
        )
        peekWebView = webView
        peekURL = url
        peekTitle = url.host?.replacingOccurrences(of: "www.", with: "") ?? url.absoluteString
        peekIsLoading = true
        webView.load(URLRequest(url: url))
    }

    public func dismissPeek() {
        if let webView = peekWebView {
            webView.stopLoading()
            webView.removeFromSuperview()
        }
        peekWebView = nil
        peekURL = nil
        peekTitle = "Peek"
        peekIsLoading = false
        memoryMonitor.refresh()
    }

    /// Moves the exact live Peek `WKWebView` straight into the active Workspace with zero reload.
    public func promotePeekToWorkspace() {
        guard let webView = peekWebView else { return }
        let finalURL = webView.url ?? peekURL ?? URL(string: "https://www.google.com")!
        let finalTitle = webView.title?.isEmpty == false ? (webView.title ?? peekTitle) : peekTitle

        let newTab = BrowserTabModel(
            workspaceID: activeWorkspaceID,
            title: finalTitle,
            urlString: finalURL.absoluteString,
            isSleeping: false
        )
        webView.removeFromSuperview()
        tabs.insert(newTab, at: 0)
        liveWebViews[newTab.id] = webView
        recordHistory(title: finalTitle, url: finalURL)

        peekWebView = nil
        peekURL = nil
        peekIsLoading = false

        activeTabID = newTab.id
        isTownHomepageActive = false
        enforceLiveTabCap()
        syncWorkspaceSummariesToTown()
        persistSession()
        showToast("Promoted to \(activeWorkspace?.name ?? "Workspace") (zero reload)")
    }

    // MARK: Web Actions (Zoom, Find-in-Page, Inspector, Metadata Callbacks)

    public func activeOrPeekWebView() -> WKWebView? {
        if let peekWebView { return peekWebView }
        guard !isTownHomepageActive, let activeTabID else { return nil }
        return liveWebViews[activeTabID]
    }

    public func adjustPageZoom(delta: Double?) {
        guard let wv = activeOrPeekWebView() else { return }
        let newZoom = delta.map { max(0.5, min(2.5, wv.pageZoom + $0)) } ?? 1.0
        wv.pageZoom = newZoom
        if !isTownHomepageActive, let activeTabID,
           let idx = tabs.firstIndex(where: { $0.id == activeTabID }) {
            tabs[idx].pageZoom = newZoom
        }
    }

    public func executeFindInPage(backwards: Bool = false) {
        let query = findQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, let wv = activeOrPeekWebView() else { return }
        let findConfig = WKFindConfiguration()
        findConfig.backwards = backwards
        findConfig.wraps = true
        findConfig.caseSensitive = false
        wv.find(query, configuration: findConfig) { _ in }
    }

    public func openWebInspector() {
        guard let wv = activeOrPeekWebView() else { return }
        // Uses WebKit's built-in inspector selector when Developer Extras / isInspectable is enabled.
        wv.isInspectable = true
        showToast("Web Inspector enabled — right-click page → Inspect Element")
    }

    public func updateTabMetadata(tabID: UUID, title: String?, url: URL?) {
        guard let idx = tabs.firstIndex(where: { $0.id == tabID }) else { return }
        if let title, !title.isEmpty {
            tabs[idx].title = title
        }
        if let url {
            tabs[idx].urlString = url.absoluteString
            recordHistory(title: tabs[idx].title, url: url)
        }
    }

    public func registerDownload(filename: String, sourceURL: URL, destinationURL: URL?) {
        downloads.insert(
            DownloadItemModel(
                filename: filename,
                sourceURLString: sourceURL.absoluteString,
                destinationPath: destinationURL?.path,
                status: destinationURL == nil ? "Downloading" : "Completed"
            ),
            at: 0
        )
        showToast("Saved \(filename)")
    }

    // MARK: Unified Command Bar Execution

    public func executeCommandBarInput(_ rawInput: String) {
        isCommandBarVisible = false
        let intent = CommandBarParser.parse(rawInput, searchEngine: config.searchEngine)
        switch intent {
        case .empty:
            break
        case .addExpiry(let raw, let parsed):
            if let entry = parsed {
                townStore.pantryItems.insert(
                    PantryExpiryItem(
                        name: entry.name,
                        daysRemaining: entry.daysRemaining,
                        categoryLabel: entry.categoryLabel,
                        recurrenceDays: entry.recurrenceDays
                    ),
                    at: 0
                )
                townStore.pantryItems.sort { $0.daysRemaining < $1.daysRemaining }
                persistTownData()
                showToast("Added \(entry.name) (\(entry.daysRemaining)d) to Pantry & Vault")
            } else {
                townStore.addQuickPantryItem(rawInput: raw)
                persistTownData()
                showToast("Added item to Pantry & Vault")
            }
        case .addFocus(let title):
            guard !title.isEmpty else { return }
            if townStore.topThreeFocus.count < 3 {
                townStore.topThreeFocus.append(FocusPriorityItem(title: title, isDone: false))
                showToast("Added to Town Hall Top 3")
            } else {
                townStore.parkingLot.append(FocusPriorityItem(title: title, isDone: false))
                showToast("Top 3 full — parked in Town Hall Parking Lot")
            }
            persistTownData()
        case .addNote(let text):
            guard !text.isEmpty else { return }
            townStore.addInboxNote(text)
            persistTownData()
            showToast("Captured to Post Office Inbox")
        case .jumpDistrict(let district):
            isTownHomepageActive = true
            townStore.pendingDistrictJump = district
            showToast("Jumped to \(district.title)")
        case .runCommand(let action):
            switch action {
            case .sleepAllTabs: sleepAllBackgroundTabs()
            case .openStudio: isStudioVisible = true
            case .toggleMinimalText: toggleTownDisplayMode()
            case .toggleSplitView:
                if splitTabID != nil {
                    closeSplitView()
                } else if let candidate = activeWorkspaceTabs.first(where: { $0.id != activeTabID }) {
                    openTabInSplitView(candidate.id)
                }
            case .togglePeekMode:
                updateConfig { cfg in
                    cfg.peek.mode = (cfg.peek.mode == .autoPeek) ? .shortcutOnly : .autoPeek
                }
                showToast("Peek mode: \(config.peek.mode.displayName)")
            case .openTownHomepage:
                showTownHomepage()
            }
        case .navigateURL(let url):
            openURLInNewTab(url, activate: true)
        case .searchGoogle(_, let url):
            openURLInNewTab(url, activate: true)
        }
    }

    // MARK: Persistence & Hot-Reload

    public func persistConfig() {
        configStore.saveConfig(config)
    }

    public func persistTownData() {
        configStore.saveTownData(townStore.toPersistedData())
    }

    public func persistSession() {
        let snapshot = SessionSnapshot(
            workspaces: workspaces,
            activeWorkspaceID: activeWorkspaceID,
            folders: folders,
            tabs: tabs.filter { !$0.isPrivate },
            archivedTabs: Array(archivedTabs.prefix(200)),
            history: Array(history.prefix(500)),
            activeTabID: activeTabID,
            isTownHomepageActive: isTownHomepageActive
        )
        configStore.saveSession(snapshot)
    }

    private func recordHistory(title: String, url: URL) {
        history.removeAll { $0.urlString == url.absoluteString }
        history.insert(HistoryEntryModel(title: title, urlString: url.absoluteString), at: 0)
        if history.count > 500 {
            history.removeLast(history.count - 500)
        }
    }

    private func syncWorkspaceSummariesToTown() {
        townStore.activeWorkspaceName = activeWorkspace?.name ?? "Personal"
        townStore.workspaces = workspaces.map { ws in
            let wsTabs = tabs.filter { $0.workspaceID == ws.id }
            let liveCount = wsTabs.filter { liveWebViews[$0.id] != nil }.count
            return WorkspacePortalSummary(
                id: ws.id.uuidString,
                name: ws.name,
                activeTabs: liveCount,
                hibernatedTabs: max(0, wsTabs.count - liveCount)
            )
        }
    }

    private func showToast(_ message: String) {
        lastToastMessage = message
        toastClearTask?.cancel()
        toastClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.2))
            if !Task.isCancelled {
                self?.lastToastMessage = nil
            }
        }
    }

    private func startFileWatching() {
        configStore.startWatching { [weak self] events in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if events.contains(.presetsChanged) {
                    self.availablePresets = self.configStore.loadPresets(bundledPresetsURL: self.bundledPresetsURL)
                }
                if events.contains(.configChanged) {
                    self.config = self.configStore.loadConfig()
                    if let matched = self.availablePresets.first(where: { $0.id == self.config.activePreset }) {
                        self.activePresetDoc = matched
                    }
                }
                if events.contains(.townDataChanged) {
                    self.townStore.applyPersistedData(self.configStore.loadTownData())
                }
                if events.contains(.injectionsChanged) {
                    self.injections = self.configStore.loadInjections()
                }
                if events.contains(.customSVGsChanged) {
                    self.customSVGs = self.configStore.loadCustomSVGs()
                }
                self.applyThemeToTownStore()
                self.showToast("Hot-reloaded ~/.config/darc/")
            }
        }
    }

    private func startMaintenanceTimer() {
        maintenanceTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 30.0, repeating: 30.0, leeway: .seconds(5))
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.runSmartBalancedMaintenance()
            }
        }
        timer.resume()
        maintenanceTimer = timer
    }

    private static func emergencyPreset() -> ThemePresetDocument {
        let shadow = PresetShadow(color: "#00000073", offsetX: 0, offsetY: 16, blur: 40, spread: 0)
        return ThemePresetDocument(
            schemaVersion: 1,
            id: "obsidian-dusk",
            name: "Obsidian Dusk",
            author: "Darc Studio",
            appearance: "dark",
            description: "Default matte obsidian minimalist preset.",
            tokensRef: nil,
            chrome: PresetChromeSection(
                sidebar: PresetSidebar(background: "#12151DE6", tile: "#1A1F2B", rowHover: "#FFFFFF0A", divider: "#2A3142", controlBorder: "#333C52", widthExpanded: 224, widthCollapsed: 56, position: "left", compactMode: false, showRamTelemetry: true),
                vibrancy: PresetVibrancy(material: "hudWindow", blendingMode: "behindWindow", blurRadius: 24, pillBlurRadius: 16, tintOpacity: 0.9, glassRim: "#FFFFFF1A", reduceTransparencyFallback: "#12151D"),
                cornerRadius: PresetCornerRadius(windowInset: 12, sidebar: 16, drawer: 16, card: 10, tile: 6, chip: 4, pill: 9999, peekSheet: 16),
                workspaceTint: PresetWorkspaceTint(mode: "subtle-rail", intensity: 0.16, inheritToCentralStation: true, lockSemanticStatusColors: true, defaultAccent: "#7BA4FF", workspaces: ["personal": "#7BA4FF"]),
                peekChrome: PresetPeekChrome(backdropScrim: "#07090D99", surface: "#161B26D9", headerBar: "#12151DE6", border: "#FFFFFF1A", shadow: shadow, cornerRadius: 16, widthRatio: 0.78, heightRatio: 0.84, promoteBadgeColor: "#7BA4FF", showMemoryDisposalHint: true),
                text: PresetText(primary: "#EEF1F7", secondary: "#9BA3B5", muted: "#687185", inverted: "#0E1015"),
                commandBar: PresetCommandBar(surface: "#181C26CC", border: "#333C52", focusedBorder: "#7BA4FF", maxWidth: 480, height: 40)
            ),
            town: PresetTownSection(
                paletteInheritance: "preset",
                displayMode: "ambient-town",
                lineStyle: "hairline-architectural",
                ground: PresetTownGround(canvas: "#0E1015", grid: "#1C212E", gridPattern: "dots", gridDotSize: 1, plinth: "#131720", castShadow: "#07090D99"),
                road: PresetTownRoad(stroke: "#252C3D", fill: "#131720", crosswalkTick: "#364057", strokeWidth: 1, style: "solid"),
                buildingFaces: PresetTownBuildingFaces(top: "#252B3B", left: "#1E2330", right: "#181C26", greenhouseGlass: "#5BC28E22"),
                outline: PresetTownOutline(hairline: "#364057", subtle: "#252C3D", selected: "#7BA4FF", widthDefault: 1, widthFocused: 1.5, dashPattern: []),
                lanterns: PresetTownLanterns(intensity: 0.85, blurRest: 12, blurUrgent: 20, expiring: "#F5A623", expiringTint: "#F5A62324", overdue: "#E85D5D", overdueTint: "#E85D5D24", healthy: "#5BC28E", healthyTint: "#5BC28E22", calendarFocus: "#7BA4FF", calendarFocusTint: "#7BA4FF24", neutral: "#8892A6", neutralTint: "#8892A61F", districts: [:]),
                glassCard: PresetTownGlassCard(drawerSurface: "#161B26D9", pillSurface: "#181C26CC", rimBorder: "#FFFFFF1A", divider: "#2A3142", rowHover: "#FFFFFF0A", blurRadius: 24, pillBlurRadius: 16, drawerShadow: shadow, pillShadow: shadow),
                districts: [:],
                zoom: PresetZoomBounds(default: 1.0, macroMin: 0.65, macroMax: 0.84, districtMin: 0.85, districtMax: 1.34, inspectorMin: 1.35, inspectorMax: 1.8)
            )
        )
    }
}
