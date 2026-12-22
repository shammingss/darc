// ConfigModels.swift
// DarcCore — Pure Swift 6 configuration & theme preset models
// Backed by live-watched ~/.config/darc/config.json and ~/.config/darc/presets/*.json.

import Foundation

// MARK: - Root Configuration (~/.config/darc/config.json)

public struct DarcConfig: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var activePreset: String
    public var searchEngine: SearchEngineConfig
    public var chrome: ChromeConfig
    public var peek: PeekConfig
    public var splitView: SplitViewConfig
    public var memory: MemoryPolicyConfig
    public var town: TownPreferencesConfig
    public var keybindings: [String: String]

    public init(
        schemaVersion: Int = 2,
        activePreset: String = "obsidian-dusk",
        searchEngine: SearchEngineConfig = SearchEngineConfig(),
        chrome: ChromeConfig = ChromeConfig(),
        peek: PeekConfig = PeekConfig(),
        splitView: SplitViewConfig = SplitViewConfig(),
        memory: MemoryPolicyConfig = MemoryPolicyConfig(),
        town: TownPreferencesConfig = TownPreferencesConfig(),
        keybindings: [String: String] = DarcConfig.defaultKeybindings
    ) {
        self.schemaVersion = schemaVersion
        self.activePreset = activePreset
        self.searchEngine = searchEngine
        self.chrome = chrome
        self.peek = peek
        self.splitView = splitView
        self.memory = memory
        self.town = town
        self.keybindings = keybindings
    }

    public static let defaultKeybindings: [String: String] = [
        "commandBar.openUniversal": "Cmd+K",
        "commandBar.openLocation": "Cmd+L",
        "tabs.new": "Cmd+T",
        "tabs.close": "Cmd+W",
        "tabs.sleepAll": "Cmd+Shift+H",
        "tabs.findInPage": "Cmd+F",
        "peek.promoteToWorkspace": "Cmd+O",
        "splitView.toggle": "Cmd+\\",
        "studio.open": "Cmd+Shift+S",
        "town.toggleDisplayMode": "Cmd+Shift+T",
        "town.resetCamera": "0",
        "web.inspector": "Cmd+Option+I",
        "web.zoomIn": "Cmd+=",
        "web.zoomOut": "Cmd+-",
        "web.zoomReset": "Cmd+0"
    ]
}

// MARK: - Search Engine

public struct SearchEngineConfig: Codable, Sendable, Equatable {
    public var name: String
    public var queryTemplate: String
    public var bangs: [String: String]

    public init(
        name: String = "Google",
        queryTemplate: String = "https://www.google.com/search?q={query}",
        bangs: [String: String] = [
            "!g": "https://www.google.com/search?q={query}",
            "!gh": "https://github.com/search?q={query}",
            "!yt": "https://www.youtube.com/results?search_query={query}",
            "!mdn": "https://developer.mozilla.org/en-US/search?q={query}"
        ]
    ) {
        self.name = name
        self.queryTemplate = queryTemplate
        self.bangs = bangs
    }

    public func searchURL(for query: String) -> URL? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let parts = trimmed.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        if parts.count == 2, let bangTemplate = bangs[String(parts[0]).lowercased()] {
            return expandTemplate(bangTemplate, query: String(parts[1]))
        }
        return expandTemplate(queryTemplate, query: trimmed)
    }

    private func expandTemplate(_ template: String, query: String) -> URL? {
        let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&+=#?"))
        let encoded = query.addingPercentEncoding(withAllowedCharacters: allowed) ?? query
        return URL(string: template.replacingOccurrences(of: "{query}", with: encoded))
    }
}

// MARK: - Browser Chrome Preferences

public enum SidebarPosition: String, Codable, Sendable, CaseIterable {
    case left
    case right
}

public struct ChromeConfig: Codable, Sendable, Equatable {
    public var sidebarPosition: SidebarPosition
    public var sidebarWidthExpanded: Double
    public var sidebarWidthCollapsed: Double
    public var sidebarAutoHide: Bool
    public var sidebarFontFamily: String
    public var compactMode: Bool
    public var showRamTelemetry: Bool
    public var cornerRadius: Double
    public var vibrancyBlurRadius: Double
    public var vibrancyTintOpacity: Double
    public var workspaceTintEnabled: Bool

    public init(
        sidebarPosition: SidebarPosition = .left,
        sidebarWidthExpanded: Double = 240,
        sidebarWidthCollapsed: Double = 56,
        sidebarAutoHide: Bool = true,
        sidebarFontFamily: String = "Avenir Next",
        compactMode: Bool = false,
        showRamTelemetry: Bool = true,
        cornerRadius: Double = 18,
        vibrancyBlurRadius: Double = 24,
        vibrancyTintOpacity: Double = 0.90,
        workspaceTintEnabled: Bool = true
    ) {
        self.sidebarPosition = sidebarPosition
        self.sidebarWidthExpanded = sidebarWidthExpanded
        self.sidebarWidthCollapsed = sidebarWidthCollapsed
        self.sidebarAutoHide = sidebarAutoHide
        self.sidebarFontFamily = sidebarFontFamily
        self.compactMode = compactMode
        self.showRamTelemetry = showRamTelemetry
        self.cornerRadius = cornerRadius
        self.vibrancyBlurRadius = vibrancyBlurRadius
        self.vibrancyTintOpacity = vibrancyTintOpacity
        self.workspaceTintEnabled = workspaceTintEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case sidebarPosition
        case sidebarWidthExpanded
        case sidebarWidthCollapsed
        case sidebarAutoHide
        case sidebarFontFamily
        case compactMode
        case showRamTelemetry
        case cornerRadius
        case vibrancyBlurRadius
        case vibrancyTintOpacity
        case workspaceTintEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.sidebarPosition = try container.decodeIfPresent(SidebarPosition.self, forKey: .sidebarPosition) ?? .left
        self.sidebarWidthExpanded = try container.decodeIfPresent(Double.self, forKey: .sidebarWidthExpanded) ?? 240
        self.sidebarWidthCollapsed = try container.decodeIfPresent(Double.self, forKey: .sidebarWidthCollapsed) ?? 56
        self.sidebarAutoHide = try container.decodeIfPresent(Bool.self, forKey: .sidebarAutoHide) ?? true
        self.sidebarFontFamily = try container.decodeIfPresent(String.self, forKey: .sidebarFontFamily) ?? "Avenir Next"
        self.compactMode = try container.decodeIfPresent(Bool.self, forKey: .compactMode) ?? false
        self.showRamTelemetry = try container.decodeIfPresent(Bool.self, forKey: .showRamTelemetry) ?? true
        self.cornerRadius = try container.decodeIfPresent(Double.self, forKey: .cornerRadius) ?? 18
        self.vibrancyBlurRadius = try container.decodeIfPresent(Double.self, forKey: .vibrancyBlurRadius) ?? 24
        self.vibrancyTintOpacity = try container.decodeIfPresent(Double.self, forKey: .vibrancyTintOpacity) ?? 0.90
        self.workspaceTintEnabled = try container.decodeIfPresent(Bool.self, forKey: .workspaceTintEnabled) ?? true
    }
}

// MARK: - Peek (Little Arc Overlay)

public enum PeekTriggerMode: String, Codable, Sendable, CaseIterable {
    case shortcutOnly = "shortcut-only"
    case autoPeek = "auto-peek"

    public var displayName: String {
        switch self {
        case .shortcutOnly: return "Shortcut Only (⇧+Click)"
        case .autoPeek: return "Auto-Peek Links"
        }
    }
}

public struct PeekConfig: Codable, Sendable, Equatable {
    public var mode: PeekTriggerMode
    public var invertModifier: String
    public var widthRatio: Double
    public var heightRatio: Double
    public var maxWidthPt: Double
    public var autoDismissOnNativeAppHandoffMs: Int
    public var destroyWebViewOnDismiss: Bool
    public var autoPeekDomains: [String]

    public init(
        mode: PeekTriggerMode = .shortcutOnly,
        invertModifier: String = "shift",
        widthRatio: Double = 0.78,
        heightRatio: Double = 0.84,
        maxWidthPt: Double = 1100,
        autoDismissOnNativeAppHandoffMs: Int = 800,
        destroyWebViewOnDismiss: Bool = true,
        autoPeekDomains: [String] = []
    ) {
        self.mode = mode
        self.invertModifier = invertModifier
        self.widthRatio = widthRatio
        self.heightRatio = heightRatio
        self.maxWidthPt = maxWidthPt
        self.autoDismissOnNativeAppHandoffMs = autoDismissOnNativeAppHandoffMs
        self.destroyWebViewOnDismiss = destroyWebViewOnDismiss
        self.autoPeekDomains = autoPeekDomains
    }

    public func shouldOpenInPeek(url: URL, isNewWindow: Bool, shiftHeld: Bool) -> Bool {
        let host = url.host?.lowercased() ?? ""
        let matchesDomain = autoPeekDomains.contains { domain in
            let normalized = domain.lowercased()
            return host == normalized || host.hasSuffix("." + normalized)
        }
        let defaultPeek: Bool
        switch mode {
        case .autoPeek:
            defaultPeek = isNewWindow || matchesDomain
        case .shortcutOnly:
            defaultPeek = matchesDomain
        }
        return shiftHeld ? !defaultPeek : defaultPeek
    }
}

// MARK: - Split View

public struct SplitViewConfig: Codable, Sendable, Equatable {
    public var townSplitDefaultRatio: Double
    public var townPaneMinWidthPt: Double
    public var townPaneDefaultSide: String
    public var mountFullCanvasAboveWidthPt: Double
    public var unmountFullCanvasBelowWidthPt: Double
    public var autoMinimalTextBelowWidthPt: Double
    public var dividerWidth: Double
    public var highlightActivePaneWithWorkspaceTint: Bool
    public var preventDuplicateTownPanes: Bool

    public init(
        townSplitDefaultRatio: Double = 0.68,
        townPaneMinWidthPt: Double = 320,
        townPaneDefaultSide: String = "right",
        mountFullCanvasAboveWidthPt: Double = 640,
        unmountFullCanvasBelowWidthPt: Double = 560,
        autoMinimalTextBelowWidthPt: Double = 420,
        dividerWidth: Double = 1,
        highlightActivePaneWithWorkspaceTint: Bool = true,
        preventDuplicateTownPanes: Bool = true
    ) {
        self.townSplitDefaultRatio = townSplitDefaultRatio
        self.townPaneMinWidthPt = townPaneMinWidthPt
        self.townPaneDefaultSide = townPaneDefaultSide
        self.mountFullCanvasAboveWidthPt = mountFullCanvasAboveWidthPt
        self.unmountFullCanvasBelowWidthPt = unmountFullCanvasBelowWidthPt
        self.autoMinimalTextBelowWidthPt = autoMinimalTextBelowWidthPt
        self.dividerWidth = dividerWidth
        self.highlightActivePaneWithWorkspaceTint = highlightActivePaneWithWorkspaceTint
        self.preventDuplicateTownPanes = preventDuplicateTownPanes
    }
}

// MARK: - Smart Balanced Memory Policy

public struct MemoryPolicyConfig: Codable, Sendable, Equatable {
    public var idleHibernationMinutes: Int
    public var maxLiveTabs: Int
    public var exemptAudioTabs: Bool
    public var exemptPinnedTabs: Bool
    public var enableContentBlocker: Bool
    public var contentBlockerAllowlist: [String]
    public var autoArchiveHours: Int

    public init(
        idleHibernationMinutes: Int = 5,
        maxLiveTabs: Int = 6,
        exemptAudioTabs: Bool = true,
        exemptPinnedTabs: Bool = true,
        enableContentBlocker: Bool = true,
        contentBlockerAllowlist: [String] = [],
        autoArchiveHours: Int = 24
    ) {
        self.idleHibernationMinutes = idleHibernationMinutes
        self.maxLiveTabs = maxLiveTabs
        self.exemptAudioTabs = exemptAudioTabs
        self.exemptPinnedTabs = exemptPinnedTabs
        self.enableContentBlocker = enableContentBlocker
        self.contentBlockerAllowlist = contentBlockerAllowlist
        self.autoArchiveHours = autoArchiveHours
    }
}

// MARK: - Town Homepage Preferences

public enum TownDisplayMode: String, Codable, Sendable, CaseIterable {
    case ambientTown = "ambient-town"
    case minimalText = "minimal-text"

    public var displayName: String {
        switch self {
        case .ambientTown: return "Ambient Town"
        case .minimalText: return "Minimal Text"
        }
    }
}

public struct DistrictLayoutConfig: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var x: Double
    public var y: Double
    public var customSVGFilename: String?

    public init(enabled: Bool, x: Double, y: Double, customSVGFilename: String? = nil) {
        self.enabled = enabled
        self.x = x
        self.y = y
        self.customSVGFilename = customSVGFilename
    }
}

public struct TownPreferencesConfig: Codable, Sendable, Equatable {
    public var displayMode: TownDisplayMode
    public var lineStyle: String
    public var lanternIntensity: Double
    public var hideGlancePillsAtRest: Bool
    public var enableEventKitSync: Bool
    public var districts: [String: DistrictLayoutConfig]

    public init(
        displayMode: TownDisplayMode = .ambientTown,
        lineStyle: String = "hairline-architectural",
        lanternIntensity: Double = 0.85,
        hideGlancePillsAtRest: Bool = false,
        enableEventKitSync: Bool = true,
        districts: [String: DistrictLayoutConfig] = TownPreferencesConfig.defaultDistricts
    ) {
        self.displayMode = displayMode
        self.lineStyle = lineStyle
        self.lanternIntensity = lanternIntensity
        self.hideGlancePillsAtRest = hideGlancePillsAtRest
        self.enableEventKitSync = enableEventKitSync
        self.districts = districts
    }

    public static let defaultDistricts: [String: DistrictLayoutConfig] = [
        "clocktower": DistrictLayoutConfig(enabled: true, x: 0, y: -170),
        "pantry": DistrictLayoutConfig(enabled: true, x: 235, y: -55),
        "town-hall": DistrictLayoutConfig(enabled: true, x: -235, y: -55),
        "post-office": DistrictLayoutConfig(enabled: true, x: 215, y: 115),
        "greenhouse": DistrictLayoutConfig(enabled: true, x: -215, y: 115),
        "central-station": DistrictLayoutConfig(enabled: true, x: 0, y: 195),
        "clearinghouse": DistrictLayoutConfig(enabled: false, x: 420, y: 30),
        "athenaeum": DistrictLayoutConfig(enabled: false, x: -420, y: 30),
        "observatory": DistrictLayoutConfig(enabled: false, x: 0, y: -300)
    ]

    public func isDistrictEnabled(_ id: String) -> Bool {
        districts[id]?.enabled ?? true
    }
}

// MARK: - Theme Preset Document (matches presets/*.json verbatim)

public struct ThemePresetDocument: Codable, Sendable, Equatable, Identifiable {
    public var schemaVersion: Int
    public var id: String
    public var name: String
    public var author: String
    public var appearance: String
    public var description: String
    public var tokensRef: String?
    public var chrome: PresetChromeSection
    public var town: PresetTownSection

    public var isDark: Bool {
        appearance.lowercased() == "dark"
    }
}

public struct PresetShadow: Codable, Sendable, Equatable {
    public var color: String
    public var offsetX: Double
    public var offsetY: Double
    public var blur: Double
    public var spread: Double
}

public struct PresetChromeSection: Codable, Sendable, Equatable {
    public var sidebar: PresetSidebar
    public var vibrancy: PresetVibrancy
    public var cornerRadius: PresetCornerRadius
    public var workspaceTint: PresetWorkspaceTint
    public var peekChrome: PresetPeekChrome
    public var text: PresetText
    public var commandBar: PresetCommandBar
}

public struct PresetSidebar: Codable, Sendable, Equatable {
    public var background: String
    public var tile: String
    public var rowHover: String
    public var divider: String
    public var controlBorder: String
    public var widthExpanded: Double
    public var widthCollapsed: Double
    public var position: String
    public var compactMode: Bool
    public var showRamTelemetry: Bool
}

public struct PresetVibrancy: Codable, Sendable, Equatable {
    public var material: String
    public var blendingMode: String
    public var blurRadius: Double
    public var pillBlurRadius: Double
    public var tintOpacity: Double
    public var glassRim: String
    public var reduceTransparencyFallback: String
}

public struct PresetCornerRadius: Codable, Sendable, Equatable {
    public var windowInset: Double
    public var sidebar: Double
    public var drawer: Double
    public var card: Double
    public var tile: Double
    public var chip: Double
    public var pill: Double
    public var peekSheet: Double
}

public struct PresetWorkspaceTint: Codable, Sendable, Equatable {
    public var mode: String
    public var intensity: Double
    public var inheritToCentralStation: Bool
    public var lockSemanticStatusColors: Bool
    public var defaultAccent: String
    public var workspaces: [String: String]
}

public struct PresetPeekChrome: Codable, Sendable, Equatable {
    public var backdropScrim: String
    public var surface: String
    public var headerBar: String
    public var border: String
    public var shadow: PresetShadow
    public var cornerRadius: Double
    public var widthRatio: Double
    public var heightRatio: Double
    public var promoteBadgeColor: String
    public var showMemoryDisposalHint: Bool
}

public struct PresetText: Codable, Sendable, Equatable {
    public var primary: String
    public var secondary: String
    public var muted: String
    public var inverted: String
}

public struct PresetCommandBar: Codable, Sendable, Equatable {
    public var surface: String
    public var border: String
    public var focusedBorder: String
    public var maxWidth: Double
    public var height: Double
}

public struct PresetTownSection: Codable, Sendable, Equatable {
    public var paletteInheritance: String
    public var displayMode: String
    public var lineStyle: String
    public var ground: PresetTownGround
    public var road: PresetTownRoad
    public var buildingFaces: PresetTownBuildingFaces
    public var outline: PresetTownOutline
    public var lanterns: PresetTownLanterns
    public var glassCard: PresetTownGlassCard
    public var districts: [String: PresetDistrictPlacement]
    public var zoom: PresetZoomBounds
}

public struct PresetTownGround: Codable, Sendable, Equatable {
    public var canvas: String
    public var grid: String
    public var gridPattern: String
    public var gridDotSize: Double
    public var plinth: String
    public var castShadow: String
}

public struct PresetTownRoad: Codable, Sendable, Equatable {
    public var stroke: String
    public var fill: String
    public var crosswalkTick: String
    public var strokeWidth: Double
    public var style: String
}

public struct PresetTownBuildingFaces: Codable, Sendable, Equatable {
    public var top: String
    public var left: String
    public var right: String
    public var greenhouseGlass: String
}

public struct PresetTownOutline: Codable, Sendable, Equatable {
    public var hairline: String
    public var subtle: String
    public var selected: String
    public var widthDefault: Double
    public var widthFocused: Double
    public var dashPattern: [Double]
}

public struct PresetTownLanterns: Codable, Sendable, Equatable {
    public var intensity: Double
    public var blurRest: Double
    public var blurUrgent: Double
    public var expiring: String
    public var expiringTint: String
    public var overdue: String
    public var overdueTint: String
    public var healthy: String
    public var healthyTint: String
    public var calendarFocus: String
    public var calendarFocusTint: String
    public var neutral: String
    public var neutralTint: String
    public var districts: [String: String]
}

public struct PresetTownGlassCard: Codable, Sendable, Equatable {
    public var drawerSurface: String
    public var pillSurface: String
    public var rimBorder: String
    public var divider: String
    public var rowHover: String
    public var blurRadius: Double
    public var pillBlurRadius: Double
    public var drawerShadow: PresetShadow
    public var pillShadow: PresetShadow
}

public struct PresetDistrictPlacement: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var x: Double
    public var y: Double
}

public struct PresetZoomBounds: Codable, Sendable, Equatable {
    public var `default`: Double
    public var macroMin: Double
    public var macroMax: Double
    public var districtMin: Double
    public var districtMax: Double
    public var inspectorMin: Double
    public var inspectorMax: Double
}

public extension ThemePresetDocument {
    static let defaultObsidianDusk: ThemePresetDocument = {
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
                sidebar: PresetSidebar(background: "#12151DE6", tile: "#1A1F2B", rowHover: "#FFFFFF0A", divider: "#2A3142", controlBorder: "#333C52", widthExpanded: 240, widthCollapsed: 56, position: "left", compactMode: false, showRamTelemetry: true),
                vibrancy: PresetVibrancy(material: "hudWindow", blendingMode: "behindWindow", blurRadius: 24, pillBlurRadius: 16, tintOpacity: 0.9, glassRim: "#FFFFFF1A", reduceTransparencyFallback: "#12151D"),
                cornerRadius: PresetCornerRadius(windowInset: 12, sidebar: 18, drawer: 16, card: 10, tile: 6, chip: 4, pill: 9999, peekSheet: 16),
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
    }()
}

// MARK: - Hex Color Parsing Helper (Pure Swift)

public struct RGBAColorComponents: Sendable, Equatable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    /// Parses `#RGB`, `#RRGGBB`, or `#RRGGBBAA` strings into normalized sRGB components.
    public static func parse(hex: String, fallback: RGBAColorComponents = RGBAColorComponents(red: 0.5, green: 0.5, blue: 0.5)) -> RGBAColorComponents {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard let value = UInt64(cleaned, radix: 16) else {
            return fallback
        }
        switch cleaned.count {
        case 6:
            let r = Double((value >> 16) & 0xFF) / 255.0
            let g = Double((value >> 8) & 0xFF) / 255.0
            let b = Double(value & 0xFF) / 255.0
            return RGBAColorComponents(red: r, green: g, blue: b, alpha: 1.0)
        case 8:
            let r = Double((value >> 24) & 0xFF) / 255.0
            let g = Double((value >> 16) & 0xFF) / 255.0
            let b = Double((value >> 8) & 0xFF) / 255.0
            let a = Double(value & 0xFF) / 255.0
            return RGBAColorComponents(red: r, green: g, blue: b, alpha: a)
        case 3:
            let r = Double(((value >> 8) & 0xF) * 17) / 255.0
            let g = Double(((value >> 4) & 0xF) * 17) / 255.0
            let b = Double((value & 0xF) * 17) / 255.0
            return RGBAColorComponents(red: r, green: g, blue: b, alpha: 1.0)
        default:
            return fallback
        }
    }
}
