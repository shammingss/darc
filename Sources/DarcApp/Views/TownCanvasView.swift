// TownCanvasView.swift
// Darc Browser — "Moveable Little Town" Homepage
// SwiftUI Canvas + macOS 26 Tahoe view blueprint: procedural 1px architectural vector rendering,
// trackpad MagnifyGesture + AppKit scroll-wheel pan/zoom + ProMotion CADisplayLink (0 FPS idle),
// keyboard shortcuts (1–6, 0, /, Esc), and lazy frosted-glass Level 3 inspector drawer.
//
// Target: macOS 26 Tahoe (26.6.2+) | Pure Swift 6 (@MainActor, @Observable) | Zero third-party dependencies.

import AppKit
import DarcCore
import Observation
import QuartzCore
import SwiftUI

// MARK: - Design Tokens & Theme Presets (`figma-tokens.json` Parity)

public enum TownThemePreset: String, CaseIterable, Identifiable, Sendable, Codable {
    case obsidianDusk = "obsidian-dusk"
    case warmPaperBlueprint = "warm-paper-blueprint"
    case midnightBlueprint = "midnight-blueprint"
    case mossMonolith = "moss-monolith"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .obsidianDusk: return "Obsidian Dusk"
        case .warmPaperBlueprint: return "Warm Paper Blueprint"
        case .midnightBlueprint: return "Midnight Blueprint"
        case .mossMonolith: return "Moss Monolith"
        }
    }
}

/// Complete semantic color contract mirroring `figma-tokens.json` (40/40 token parity).
public struct TownThemePalette: Sendable, Equatable {
    public let preset: TownThemePreset

    // Surfaces
    public let canvasGround: Color
    public let canvasGrid: Color
    public let glassDrawer: Color
    public let glassDrawerOpaque: Color
    public let glassPill: Color
    public let glassPillOpaque: Color
    public let rowHover: Color

    // Architecture
    public let planeTop: Color
    public let planeLeft: Color
    public let planeRight: Color
    public let groundPad: Color
    public let edgeHairline: Color
    public let edgeSubtle: Color
    public let edgeSelected: Color
    public let castShadow: Color

    // Borders
    public let borderHairline: Color
    public let glassRim: Color
    public let borderControl: Color

    // Typography
    public let textPrimary: Color
    public let textSecondary: Color
    public let textMuted: Color
    public let textInverted: Color

    // Semantic Lanterns
    public let expiring: Color
    public let expiringTint: Color
    public let overdue: Color
    public let overdueTint: Color
    public let healthy: Color
    public let healthyTint: Color
    public let calendarFocus: Color
    public let calendarFocusTint: Color
    public let neutral: Color
    public let neutralTint: Color

    /// Preset A (Default): "Obsidian Dusk"
    public static let obsidianDusk = TownThemePalette(
        preset: .obsidianDusk,
        canvasGround: Color(darcHex: 0x0E1015),
        canvasGrid: Color(darcHex: 0x1C212E),
        glassDrawer: Color(darcHex: 0x161B26, alpha: 0.85),
        glassDrawerOpaque: Color(darcHex: 0x161B26, alpha: 1.0),
        glassPill: Color(darcHex: 0x181C26, alpha: 0.80),
        glassPillOpaque: Color(darcHex: 0x181C26, alpha: 1.0),
        rowHover: Color(darcHex: 0xFFFFFF, alpha: 0.04),
        planeTop: Color(darcHex: 0x252B3B),
        planeLeft: Color(darcHex: 0x1E2330),
        planeRight: Color(darcHex: 0x181C26),
        groundPad: Color(darcHex: 0x131720),
        edgeHairline: Color(darcHex: 0x364057),
        edgeSubtle: Color(darcHex: 0x252C3D),
        edgeSelected: Color(darcHex: 0x7BA4FF),
        castShadow: Color(darcHex: 0x07090D, alpha: 0.60),
        borderHairline: Color(darcHex: 0x2A3142),
        glassRim: Color(darcHex: 0xFFFFFF, alpha: 0.10),
        borderControl: Color(darcHex: 0x333C52),
        textPrimary: Color(darcHex: 0xEEF1F7),
        textSecondary: Color(darcHex: 0x9BA3B5),
        textMuted: Color(darcHex: 0x687185),
        textInverted: Color(darcHex: 0x0E1015),
        expiring: Color(darcHex: 0xF5A623),
        expiringTint: Color(darcHex: 0xF5A623, alpha: 0.14),
        overdue: Color(darcHex: 0xE85D5D),
        overdueTint: Color(darcHex: 0xE85D5D, alpha: 0.14),
        healthy: Color(darcHex: 0x5BC28E),
        healthyTint: Color(darcHex: 0x5BC28E, alpha: 0.13),
        calendarFocus: Color(darcHex: 0x7BA4FF),
        calendarFocusTint: Color(darcHex: 0x7BA4FF, alpha: 0.14),
        neutral: Color(darcHex: 0x8892A6),
        neutralTint: Color(darcHex: 0x8892A6, alpha: 0.12)
    )

    /// Preset B (Light/Alternative): "Warm Paper Blueprint"
    public static let warmPaperBlueprint = TownThemePalette(
        preset: .warmPaperBlueprint,
        canvasGround: Color(darcHex: 0xF4F1EA),
        canvasGrid: Color(darcHex: 0xDED8CB),
        glassDrawer: Color(darcHex: 0xFAF8F3, alpha: 0.88),
        glassDrawerOpaque: Color(darcHex: 0xFAF8F3, alpha: 1.0),
        glassPill: Color(darcHex: 0xFCFBF7, alpha: 0.85),
        glassPillOpaque: Color(darcHex: 0xFCFBF7, alpha: 1.0),
        rowHover: Color(darcHex: 0x1A1D24, alpha: 0.04),
        planeTop: Color(darcHex: 0xFCFBF7),
        planeLeft: Color(darcHex: 0xEFECE3),
        planeRight: Color(darcHex: 0xE2DDD1),
        groundPad: Color(darcHex: 0xE9E4D9),
        edgeHairline: Color(darcHex: 0x3B404C),
        edgeSubtle: Color(darcHex: 0xB5AFA1),
        edgeSelected: Color(darcHex: 0x2F55B0),
        castShadow: Color(darcHex: 0x2C2820, alpha: 0.12),
        borderHairline: Color(darcHex: 0xD4CEC0),
        glassRim: Color(darcHex: 0x1A1D24, alpha: 0.10),
        borderControl: Color(darcHex: 0xC4BEB0),
        textPrimary: Color(darcHex: 0x1A1D24),
        textSecondary: Color(darcHex: 0x525866),
        textMuted: Color(darcHex: 0x7D8391),
        textInverted: Color(darcHex: 0xFAF8F3),
        expiring: Color(darcHex: 0xC87414),
        expiringTint: Color(darcHex: 0xC87414, alpha: 0.12),
        overdue: Color(darcHex: 0xC24538),
        overdueTint: Color(darcHex: 0xC24538, alpha: 0.11),
        healthy: Color(darcHex: 0x2E7D5B),
        healthyTint: Color(darcHex: 0x2E7D5B, alpha: 0.11),
        calendarFocus: Color(darcHex: 0x2F55B0),
        calendarFocusTint: Color(darcHex: 0x2F55B0, alpha: 0.11),
        neutral: Color(darcHex: 0x686F7E),
        neutralTint: Color(darcHex: 0x686F7E, alpha: 0.10)
    )

    public static func palette(for preset: TownThemePreset) -> TownThemePalette {
        switch preset {
        case .obsidianDusk, .midnightBlueprint, .mossMonolith: return .obsidianDusk
        case .warmPaperBlueprint: return .warmPaperBlueprint
        }
    }

    public static func from(presetDocument doc: ThemePresetDocument) -> TownThemePalette {
        let presetID = TownThemePreset(rawValue: doc.id) ?? (doc.isDark ? .obsidianDusk : .warmPaperBlueprint)
        let base = palette(for: presetID)
        let town = doc.town
        let chrome = doc.chrome
        let drawerRaw = Color(darcHexString: town.glassCard.drawerSurface, fallback: base.glassDrawer)
        let drawerOpaque = Color(darcHexString: town.glassCard.drawerSurface, alphaOverride: 1.0, fallback: base.glassDrawerOpaque)
        let pillRaw = Color(darcHexString: town.glassCard.pillSurface, fallback: base.glassPill)
        let pillOpaque = Color(darcHexString: town.glassCard.pillSurface, alphaOverride: 1.0, fallback: base.glassPillOpaque)

        return TownThemePalette(
            preset: presetID,
            canvasGround: Color(darcHexString: town.ground.canvas, fallback: base.canvasGround),
            canvasGrid: Color(darcHexString: town.ground.grid, fallback: base.canvasGrid),
            glassDrawer: drawerRaw,
            glassDrawerOpaque: drawerOpaque,
            glassPill: pillRaw,
            glassPillOpaque: pillOpaque,
            rowHover: Color(darcHexString: town.glassCard.rowHover, fallback: base.rowHover),
            planeTop: Color(darcHexString: town.buildingFaces.top, fallback: base.planeTop),
            planeLeft: Color(darcHexString: town.buildingFaces.left, fallback: base.planeLeft),
            planeRight: Color(darcHexString: town.buildingFaces.right, fallback: base.planeRight),
            groundPad: Color(darcHexString: town.ground.plinth, fallback: base.groundPad),
            edgeHairline: Color(darcHexString: town.outline.hairline, fallback: base.edgeHairline),
            edgeSubtle: Color(darcHexString: town.outline.subtle, fallback: base.edgeSubtle),
            edgeSelected: Color(darcHexString: town.outline.selected, fallback: base.edgeSelected),
            castShadow: Color(darcHexString: town.ground.castShadow, fallback: base.castShadow),
            borderHairline: Color(darcHexString: town.glassCard.divider, fallback: base.borderHairline),
            glassRim: Color(darcHexString: town.glassCard.rimBorder, fallback: base.glassRim),
            borderControl: Color(darcHexString: chrome.sidebar.controlBorder, fallback: base.borderControl),
            textPrimary: Color(darcHexString: chrome.text.primary, fallback: base.textPrimary),
            textSecondary: Color(darcHexString: chrome.text.secondary, fallback: base.textSecondary),
            textMuted: Color(darcHexString: chrome.text.muted, fallback: base.textMuted),
            textInverted: Color(darcHexString: chrome.text.inverted, fallback: base.textInverted),
            expiring: Color(darcHexString: town.lanterns.expiring, fallback: base.expiring),
            expiringTint: Color(darcHexString: town.lanterns.expiringTint, fallback: base.expiringTint),
            overdue: Color(darcHexString: town.lanterns.overdue, fallback: base.overdue),
            overdueTint: Color(darcHexString: town.lanterns.overdueTint, fallback: base.overdueTint),
            healthy: Color(darcHexString: town.lanterns.healthy, fallback: base.healthy),
            healthyTint: Color(darcHexString: town.lanterns.healthyTint, fallback: base.healthyTint),
            calendarFocus: Color(darcHexString: town.lanterns.calendarFocus, fallback: base.calendarFocus),
            calendarFocusTint: Color(darcHexString: town.lanterns.calendarFocusTint, fallback: base.calendarFocusTint),
            neutral: Color(darcHexString: town.lanterns.neutral, fallback: base.neutral),
            neutralTint: Color(darcHexString: town.lanterns.neutralTint, fallback: base.neutralTint)
        )
    }
}

extension Color {
    init(darcHex hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    init(darcHexString hex: String, alphaOverride: Double? = nil, fallback: Color = .gray) {
        let trimmed = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { self = fallback; return }
        let c = RGBAColorComponents.parse(hex: trimmed)
        self.init(.sRGB, red: c.red, green: c.green, blue: c.blue, opacity: alphaOverride ?? c.alpha)
    }
}

// MARK: - Lightweight Town Domain Models (Zero Retained EventKit / WebKit Graphs)

public enum TownUrgencyTier: String, Sendable, Equatable {
    case healthy
    case upcoming
    case expiringSoon
    case overdue
}

public struct PantryExpiryItem: Identifiable, Sendable, Equatable {
    public let id: UUID
    public var name: String
    public var daysRemaining: Int
    public var categoryLabel: String
    public var recurrenceDays: Int?
    public var urlString: String?

    public init(
        id: UUID = UUID(),
        name: String,
        daysRemaining: Int,
        categoryLabel: String,
        recurrenceDays: Int? = nil,
        urlString: String? = nil
    ) {
        self.id = id
        self.name = name
        self.daysRemaining = daysRemaining
        self.categoryLabel = categoryLabel
        self.recurrenceDays = recurrenceDays
        self.urlString = urlString
    }

    public var urgency: TownUrgencyTier {
        if daysRemaining <= 0 { return .overdue }
        if daysRemaining <= 7 { return .expiringSoon }
        if daysRemaining <= 21 { return .upcoming }
        return .healthy
    }

    public var countdownLabel: String {
        daysRemaining < 0 ? "\(abs(daysRemaining))d late" : "\(daysRemaining)d"
    }
}

public struct CalendarEventSummary: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let timeLabel: String
    public let title: String
    public let minutesUntilStart: Int
    public let meetingURL: URL?

    public init(
        id: UUID = UUID(),
        timeLabel: String,
        title: String,
        minutesUntilStart: Int,
        meetingURL: URL? = nil
    ) {
        self.id = id
        self.timeLabel = timeLabel
        self.title = title
        self.minutesUntilStart = minutesUntilStart
        self.meetingURL = meetingURL
    }
}

public struct FocusPriorityItem: Identifiable, Sendable, Equatable {
    public let id: UUID
    public var title: String
    public var isDone: Bool

    public init(id: UUID = UUID(), title: String, isDone: Bool) {
        self.id = id
        self.title = title
        self.isDone = isDone
    }
}

public struct InboxCaptureItem: Identifiable, Sendable, Equatable {
    public let id: UUID
    public var text: String
    public var tag: String?
    public var urlString: String?

    public init(id: UUID = UUID(), text: String, tag: String? = nil, urlString: String? = nil) {
        self.id = id
        self.text = text
        self.tag = tag
        self.urlString = urlString
    }
}

public struct HabitItem: Identifiable, Sendable, Equatable {
    public let id: UUID
    public var title: String
    public var isCompletedToday: Bool

    public init(id: UUID = UUID(), title: String, isCompletedToday: Bool) {
        self.id = id
        self.title = title
        self.isCompletedToday = isCompletedToday
    }
}

public struct WorkspacePortalSummary: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let activeTabs: Int
    public let hibernatedTabs: Int

    public init(id: String, name: String, activeTabs: Int, hibernatedTabs: Int) {
        self.id = id
        self.name = name
        self.activeTabs = activeTabs
        self.hibernatedTabs = hibernatedTabs
    }
}

/// Compact `@Observable` store powering the 6 districts (< 1 MB in RAM, survives tab switches).
@MainActor
@Observable
public final class TownStore {
    public var themePreset: TownThemePreset = .obsidianDusk
    public var customPaletteOverride: TownThemePalette?
    public var displayMode: TownDisplayMode = .ambientTown
    public var hideGlancePillsAtRest: Bool = false
    public var lanternIntensity: Double = 0.85
    public var activeWorkspaceName: String = "Personal"
    public var currentClockDate: Date = Date()
    public var freeBlockSummary: String?
    public var districtEnabledMap: [String: Bool] = [:]
    public var customSVGs: [String: ParsedSVGDocument] = [:]
    public var pendingDistrictJump: TownDistrictID?

    public var calendarEvents: [CalendarEventSummary]
    public var pantryItems: [PantryExpiryItem]
    public var topThreeFocus: [FocusPriorityItem]
    public var parkingLot: [FocusPriorityItem] = []
    public var inboxItems: [InboxCaptureItem]
    public var habits: [HabitItem]
    public var workspaces: [WorkspacePortalSummary]

    public var onMutated: (() -> Void)?
    public var onOpenURL: ((URL, Bool) -> Void)?

    public var palette: TownThemePalette {
        customPaletteOverride ?? TownThemePalette.palette(for: themePreset)
    }

    public init() {
        self.calendarEvents = [
            CalendarEventSummary(timeLabel: "14:30", title: "Design Review", minutesUntilStart: 18),
            CalendarEventSummary(timeLabel: "17:00", title: "Grocery Pickup", minutesUntilStart: 168),
        ]
        self.pantryItems = [
            PantryExpiryItem(name: "Oat Milk", daysRemaining: 2, categoryLabel: "Fridge"),
            PantryExpiryItem(name: "Domain Renewal", daysRemaining: 5, categoryLabel: "Digital", recurrenceDays: 365, urlString: "https://dash.cloudflare.com"),
            PantryExpiryItem(name: "Passport", daysRemaining: 45, categoryLabel: "Document"),
            PantryExpiryItem(name: "Coffee Beans", daysRemaining: 14, categoryLabel: "Pantry"),
        ]
        self.topThreeFocus = [
            FocusPriorityItem(title: "Finalize Darc Town Canvas vector paths", isDone: true),
            FocusPriorityItem(title: "Benchmark WKWebView hibernation on Tahoe", isDone: true),
            FocusPriorityItem(title: "Renew passport photos & book slot", isDone: false),
        ]
        self.inboxItems = []
        self.habits = [
            HabitItem(title: "Morning sunlight & 20m walk", isCompletedToday: true),
            HabitItem(title: "Vitamin D + hydration", isCompletedToday: true),
            HabitItem(title: "Zero-distraction deep block", isCompletedToday: true),
            HabitItem(title: "30m evening reading", isCompletedToday: false),
        ]
        self.workspaces = [
            WorkspacePortalSummary(id: "ws_personal", name: "Personal", activeTabs: 2, hibernatedTabs: 7),
            WorkspacePortalSummary(id: "ws_studio", name: "Studio", activeTabs: 3, hibernatedTabs: 11),
            WorkspacePortalSummary(id: "ws_research", name: "Research", activeTabs: 1, hibernatedTabs: 14),
        ]
    }

    public func isDistrictEnabled(_ district: TownDistrictID) -> Bool {
        districtEnabledMap[district.rawValue] ?? true
    }

    public func applyPersistedData(_ data: TownPersistedData) {
        pantryItems = data.pantryItems.map {
            PantryExpiryItem(
                id: $0.id,
                name: $0.name,
                daysRemaining: $0.daysRemaining,
                categoryLabel: $0.categoryLabel,
                recurrenceDays: $0.recurrenceDays,
                urlString: $0.urlString
            )
        }.sorted { $0.daysRemaining < $1.daysRemaining }
        topThreeFocus = data.topThreeFocus.map { FocusPriorityItem(id: $0.id, title: $0.title, isDone: $0.isDone) }
        parkingLot = data.parkingLot.map { FocusPriorityItem(id: $0.id, title: $0.title, isDone: $0.isDone) }
        inboxItems = data.inboxItems.map { InboxCaptureItem(id: $0.id, text: $0.text, tag: $0.tag, urlString: $0.urlString) }
        habits = data.habits.map { HabitItem(id: $0.id, title: $0.title, isCompletedToday: $0.isCompletedToday) }
        if !data.customCalendarNotes.isEmpty {
            calendarEvents = data.customCalendarNotes.map {
                CalendarEventSummary(
                    id: $0.id,
                    timeLabel: $0.timeLabel,
                    title: $0.title,
                    minutesUntilStart: $0.minutesUntilStart,
                    meetingURL: $0.meetingURLString.flatMap(URL.init)
                )
            }
        }
    }

    public func toPersistedData() -> TownPersistedData {
        TownPersistedData(
            pantryItems: pantryItems.map {
                PersistedPantryItem(
                    id: $0.id,
                    name: $0.name,
                    daysRemaining: $0.daysRemaining,
                    categoryLabel: $0.categoryLabel,
                    recurrenceDays: $0.recurrenceDays,
                    urlString: $0.urlString
                )
            },
            topThreeFocus: topThreeFocus.map { PersistedFocusItem(id: $0.id, title: $0.title, isDone: $0.isDone) },
            parkingLot: parkingLot.map { PersistedFocusItem(id: $0.id, title: $0.title, isDone: $0.isDone) },
            inboxItems: inboxItems.map { PersistedInboxItem(id: $0.id, text: $0.text, tag: $0.tag, urlString: $0.urlString) },
            habits: habits.map { PersistedHabitItem(id: $0.id, title: $0.title, isCompletedToday: $0.isCompletedToday) },
            customCalendarNotes: calendarEvents.map {
                PersistedCalendarNote(
                    id: $0.id,
                    timeLabel: $0.timeLabel,
                    title: $0.title,
                    minutesUntilStart: $0.minutesUntilStart,
                    meetingURLString: $0.meetingURL?.absoluteString
                )
            }
        )
    }

    // MARK: Computed Visual Lantern Signals

    public var pantryUrgency: TownUrgencyTier {
        if pantryItems.contains(where: { $0.daysRemaining <= 0 }) { return .overdue }
        if pantryItems.contains(where: { $0.daysRemaining <= 7 }) { return .expiringSoon }
        return .healthy
    }

    public var expiringSoonCount: Int {
        pantryItems.filter { $0.daysRemaining <= 7 }.count
    }

    public var completedFocusCount: Int {
        topThreeFocus.filter(\.isDone).count
    }

    public var completedHabitCount: Int {
        habits.filter(\.isCompletedToday).count
    }

    public var habitCompletionRatio: CGFloat {
        guard !habits.isEmpty else { return 0 }
        return CGFloat(completedHabitCount) / CGFloat(habits.count)
    }

    public var nextCalendarEvent: CalendarEventSummary? {
        calendarEvents.first
    }

    public var isNextEventImminent: Bool {
        guard let next = nextCalendarEvent else { return false }
        return next.minutesUntilStart >= 0 && next.minutesUntilStart <= 15
    }

    /// Returns `nil` when a district is completely silent (anti-clutter guardrail: "Silent When Clear").
    public func glancePillText(for district: TownDistrictID) -> String? {
        switch district {
        case .clocktowerPlaza:
            guard let next = nextCalendarEvent else { return nil }
            return "\(next.title) · \(next.timeLabel)"
        case .pantryVault:
            let count = expiringSoonCount
            return count > 0 ? "\(count) expiring soon" : nil
        case .townHall:
            guard !topThreeFocus.isEmpty else { return nil }
            return "\(completedFocusCount) / \(topThreeFocus.count) focus done"
        case .postOffice:
            return inboxItems.isEmpty ? nil : "\(inboxItems.count) unread"
        case .greenhouse:
            guard !habits.isEmpty else { return nil }
            return "\(completedHabitCount) / \(habits.count) habits"
        case .centralStation:
            return nil
        }
    }

    public func lanternColor(for district: TownDistrictID) -> Color {
        switch district {
        case .clocktowerPlaza:
            return palette.calendarFocus
        case .pantryVault:
            switch pantryUrgency {
            case .overdue: return palette.overdue
            case .expiringSoon: return palette.expiring
            case .upcoming, .healthy: return palette.healthy
            }
        case .townHall:
            return palette.calendarFocus
        case .postOffice:
            return inboxItems.isEmpty ? palette.neutral : palette.expiring
        case .greenhouse:
            return palette.healthy
        case .centralStation:
            return palette.neutral
        }
    }

    // MARK: Fast Local Mutations

    public func addQuickPantryItem(rawInput: String) {
        guard let parsed = PantryQuickAddParser.parse(rawInput) else { return }
        pantryItems.insert(
            PantryExpiryItem(
                name: parsed.name,
                daysRemaining: parsed.daysRemaining,
                categoryLabel: parsed.categoryLabel,
                recurrenceDays: parsed.recurrenceDays
            ),
            at: 0
        )
        pantryItems.sort { $0.daysRemaining < $1.daysRemaining }
        onMutated?()
    }

    public func consumePantryItem(id: UUID) {
        if let idx = pantryItems.firstIndex(where: { $0.id == id }),
           let repeatDays = pantryItems[idx].recurrenceDays {
            pantryItems[idx].daysRemaining = repeatDays
            pantryItems.sort { $0.daysRemaining < $1.daysRemaining }
        } else {
            pantryItems.removeAll { $0.id == id }
        }
        onMutated?()
    }

    public func toggleFocusItem(id: UUID) {
        guard let index = topThreeFocus.firstIndex(where: { $0.id == id }) else { return }
        topThreeFocus[index].isDone.toggle()
        onMutated?()
    }

    public func toggleHabit(id: UUID) {
        guard let index = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[index].isCompletedToday.toggle()
        onMutated?()
    }

    public func addInboxNote(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        inboxItems.insert(InboxCaptureItem(text: trimmed), at: 0)
        onMutated?()
    }

    public func archiveInboxNote(id: UUID) {
        inboxItems.removeAll { $0.id == id }
        onMutated?()
    }
}

// MARK: - Lifecycle Container (Tab-Switch Teardown & 1-Minute Coalesced Clock)

/// Mounts `TownCanvasView` strictly while `isActiveTab == true` (`darc://town`).
/// Switching to any `WKWebView` tab tears down the entire SwiftUI Canvas, AppKit tracking view,
/// `CADisplayLink`, and Level 3 inspector—dropping footprint to ~1–2 MB (`TownStore` only).
public struct TownSurfaceContainer: View {
    public let isActiveTab: Bool
    @Bindable public var store: TownStore
    public var onSearchOrNavigate: (String) -> Void
    public var onSwitchWorkspace: (String) -> Void

    @State private var cameraEngine = TownCameraEngine()
    @State private var minuteTicker = AlignedMinuteTicker()

    public init(
        isActiveTab: Bool,
        store: TownStore,
        onSearchOrNavigate: @escaping (String) -> Void = { _ in },
        onSwitchWorkspace: @escaping (String) -> Void = { _ in }
    ) {
        self.isActiveTab = isActiveTab
        self.store = store
        self.onSearchOrNavigate = onSearchOrNavigate
        self.onSwitchWorkspace = onSwitchWorkspace
    }

    public var body: some View {
        Group {
            if isActiveTab {
                if store.displayMode == .minimalText {
                    MinimalTextTownView(
                        store: store,
                        onSearchOrNavigate: onSearchOrNavigate,
                        onSwitchWorkspace: onSwitchWorkspace
                    )
                } else {
                    TownCanvasView(
                        store: store,
                        cameraEngine: cameraEngine,
                        onSearchOrNavigate: onSearchOrNavigate,
                        onSwitchWorkspace: onSwitchWorkspace
                    )
                }
            } else {
                // Zero-footprint placeholder when viewing any WKWebView tab.
                Color.clear
            }
        }
        .onChange(of: isActiveTab, initial: true) { _, visible in
            if visible {
                store.currentClockDate = Date()
                cameraEngine.notifyMinuteTick()
                let storeRef = store
                let engineRef = cameraEngine
                minuteTicker.start { [weak storeRef, weak engineRef] in
                    storeRef?.currentClockDate = Date()
                    engineRef?.notifyMinuteTick()
                }
            } else {
                minuteTicker.stop()
                cameraEngine.suspend()
            }
        }
        .onDisappear {
            minuteTicker.stop()
            cameraEngine.suspend()
        }
    }
}

/// Coalesced 1×/minute timer aligned to `:00` with 2-second leeway for macOS App Nap efficiency.
@MainActor
private final class AlignedMinuteTicker {
    private var timer: DispatchSourceTimer?

    func start(onTick: @escaping @MainActor () -> Void) {
        stop()
        let source = DispatchSource.makeTimerSource(queue: .main)
        let now = Date().timeIntervalSinceReferenceDate
        let secondsUntilNextMinute = 60.0 - now.truncatingRemainder(dividingBy: 60.0)
        source.schedule(
            deadline: .now() + secondsUntilNextMinute,
            repeating: 60.0,
            leeway: .seconds(2)
        )
        source.setEventHandler {
            MainActor.assumeIsolated {
                onTick()
            }
        }
        source.resume()
        timer = source
    }

    func stop() {
        timer?.cancel()
        timer = nil
    }
}

// MARK: - Main SwiftUI Canvas + macOS 26 Tahoe View Blueprint

fileprivate enum TownFocusTarget: Hashable {
    case canvas
    case searchBar
    case inspectorInput
}

public struct TownCanvasView: View {
    @Bindable public var store: TownStore
    public let cameraEngine: TownCameraEngine
    public var onSearchOrNavigate: (String) -> Void
    public var onSwitchWorkspace: (String) -> Void

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @FocusState private var focusTarget: TownFocusTarget?
    @GestureState private var isPinching: Bool = false
    @State private var viewportSize: CGSize = CGSize(width: 1200, height: 760)
    @State private var searchQuery: String = ""

    public init(
        store: TownStore,
        cameraEngine: TownCameraEngine,
        onSearchOrNavigate: @escaping (String) -> Void = { _ in },
        onSwitchWorkspace: @escaping (String) -> Void = { _ in }
    ) {
        self.store = store
        self.cameraEngine = cameraEngine
        self.onSearchOrNavigate = onSearchOrNavigate
        self.onSwitchWorkspace = onSwitchWorkspace
    }

    private var palette: TownThemePalette { store.palette }

    public var body: some View {
        ZStack {
            // 1. Native AppKit trackpad scroll-wheel pan/zoom, hover, click, & ProMotion CADisplayLink host.
            //    Placed behind floating overlays so drawer scrolling never pans the town beneath it.
            TownAppKitInteractionBridge(
                cameraEngine: cameraEngine,
                onDistrictTap: { district in
                    focusTarget = .canvas
                    cameraEngine.focusDistrict(district, viewportSize: viewportSize)
                },
                onGroundTap: {
                    focusTarget = .canvas
                    cameraEngine.dismissInspector(resetToOverview: false)
                }
            )
            .ignoresSafeArea()

            // 2. Explicit 0-FPS Procedural Architectural Vector Canvas.
            //    `opaque: true` skips alpha composition; `colorMode: .nonLinear` forces 8-bit BGRA8Unorm
            //    (halving Retina 2× IOSurface memory vs. 16-bit EDR).
            Canvas(opaque: true, colorMode: .nonLinear, rendersAsynchronously: true) { context, size in
                let _ = cameraEngine.redrawController.frameNonce
                TownVectorRenderer.render(
                    in: &context,
                    viewportSize: size,
                    engine: cameraEngine,
                    store: store
                )
            }
            .allowsHitTesting(false)
            .ignoresSafeArea()

            // 3. Level 2 Floating Glass Glance Pills (mounted ONLY in `.district` tier).
            if cameraEngine.zoomTier.showsGlancePills,
               cameraEngine.selectedDistrict == nil,
               !store.hideGlancePillsAtRest {
                TownGlancePillsLayer(
                    store: store,
                    cameraEngine: cameraEngine,
                    viewportSize: viewportSize,
                    reduceTransparency: reduceTransparency
                ) { district in
                    focusTarget = .canvas
                    cameraEngine.focusDistrict(district, viewportSize: viewportSize)
                }
                .transition(.opacity)
            }

            // 4. VoiceOver Spatial Accessibility Proxies (zero visual footprint).
            TownAccessibilityOverlay(
                store: store,
                cameraEngine: cameraEngine,
                viewportSize: viewportSize
            ) { district in
                cameraEngine.focusDistrict(district, viewportSize: viewportSize)
            }

            // 5. Floating Chrome: Top Search Pill (Levels 1–2) or Breadcrumb (Level 3),
            //    Right-Side Lazy Frosted Inspector Drawer, and Bottom-Right Zoom Control Pill.
            chromeOverlay
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.canvasGround)
        // Trackpad Pinch-to-Zoom (`MagnifyGesture`) anchored smoothly under the cursor,
        // with `@GestureState` safety so system interruptions (Mission Control) cleanly end pinch sessions.
        .gesture(
            MagnifyGesture(minimumScaleDelta: 0.005)
                .updating($isPinching) { _, state, _ in
                    state = true
                }
                .onChanged { value in
                    cameraEngine.updatePinchZoom(
                        magnification: value.magnification,
                        anchorScreen: value.startLocation,
                        viewportSize: viewportSize
                    )
                }
                .onEnded { value in
                    cameraEngine.endPinchZoom(velocity: value.velocity)
                }
        )
        .onChange(of: isPinching) { wasPinching, nowPinching in
            if wasPinching && !nowPinching {
                cameraEngine.endPinchZoom(velocity: 0.0)
            }
        }
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { newSize in
            if newSize != viewportSize {
                viewportSize = newSize
                cameraEngine.notifyViewportResized()
            }
        }
        .onChange(of: systemReduceMotion, initial: true) { _, reduced in
            cameraEngine.reduceMotion = reduced
        }
        .onChange(of: store.themePreset) { _, _ in
            cameraEngine.notifyThemeChanged()
        }
        .onChange(of: store.customPaletteOverride) { _, _ in
            cameraEngine.notifyThemeChanged()
        }
        .onChange(of: store.customSVGs) { _, _ in
            cameraEngine.notifyDataMutation()
        }
        .onChange(of: store.districtEnabledMap) { _, _ in
            cameraEngine.notifyDataMutation()
        }
        .onChange(of: store.pendingDistrictJump) { _, district in
            guard let district else { return }
            cameraEngine.focusDistrict(district, viewportSize: viewportSize)
            store.pendingDistrictJump = nil
        }
        .focusable()
        .focusEffectDisabled()
        .focused($focusTarget, equals: .canvas)
        .onAppear {
            focusTarget = .canvas
        }
        .onKeyPress { keyPress in
            handleKeyPress(keyPress)
        }
    }

    // MARK: Floating Chrome Overlay

    private var chromeOverlay: some View {
        ZStack {
            // Always-mounted global `⌘K` shortcut bridge (active in Levels 1, 2, AND Level 3).
            Button("", action: focusCommandBar)
                .keyboardShortcut("k", modifiers: .command)
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)

            // Top bar: Breadcrumb when focused in Level 3, else centered Google Search / Command pill.
            VStack {
                HStack {
                    if let selected = cameraEngine.selectedDistrict {
                        breadcrumbPill(for: selected)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        Spacer()
                    } else {
                        Spacer()
                        floatingSearchPill
                            .transition(.opacity)
                        Spacer()
                    }
                }
                .padding(.top, 16)
                .padding(.horizontal, 16)

                Spacer()
            }

            // Right-hand Level 3 Lazy Frosted-Glass Inspector Drawer (0 bytes allocated when closed).
            if let selected = cameraEngine.selectedDistrict {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    TownInspectorDrawer(
                        district: selected,
                        store: store,
                        cameraEngine: cameraEngine,
                        reduceTransparency: reduceTransparency,
                        inspectorInputFocused: $focusTarget,
                        onClose: {
                            focusTarget = .canvas
                            cameraEngine.dismissInspector(resetToOverview: false)
                        },
                        onSwitchWorkspace: onSwitchWorkspace
                    )
                    .id(selected)
                    .frame(width: 360)
                    .padding(16)
                }
                .transition(
                    systemReduceMotion
                        ? .opacity
                        : .move(edge: .trailing).combined(with: .opacity)
                )
            }

            // Bottom-Right Zoom Pill (`- 100% +`) + always-mounted `⌘0` reset shortcut.
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    zoomControlPill
                }
                .padding(16)
            }
        }
        .animation(
            systemReduceMotion
                ? .easeOut(duration: 0.10)
                : .timingCurve(0.16, 1.0, 0.30, 1.0, duration: 0.24),
            value: cameraEngine.selectedDistrict
        )
    }

    private func focusCommandBar() {
        if cameraEngine.selectedDistrict != nil {
            cameraEngine.dismissInspector(resetToOverview: false)
            Task { @MainActor in
                focusTarget = .searchBar
            }
        } else {
            focusTarget = .searchBar
        }
    }

    private var floatingSearchPill: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textMuted)

            TextField("Search Google or type a URL…", text: $searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(palette.textPrimary)
                .focused($focusTarget, equals: .searchBar)
                .onSubmit {
                    let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !query.isEmpty else { return }
                    onSearchOrNavigate(query)
                    searchQuery = ""
                    focusTarget = .canvas
                }

            Button(action: focusCommandBar) {
                Text("⌘K")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(palette.textMuted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(palette.borderControl, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .help("Focus Google Search & Command Bar (/ or ⌘K)")
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: 480)
        .frame(height: 40)
        .modifier(
            TownGlassSurfaceModifier(
                shape: Capsule(),
                tint: palette.glassPill,
                opaqueFallback: palette.glassPillOpaque,
                rimColor: palette.glassRim,
                isInteractive: true,
                reduceTransparency: reduceTransparency
            )
        )
    }

    private func breadcrumbPill(for district: TownDistrictID) -> some View {
        HStack(spacing: 8) {
            Button {
                focusTarget = .canvas
                cameraEngine.dismissInspector(resetToOverview: true)
            } label: {
                Text("Town")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }
            .buttonStyle(.plain)

            Text("/")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(palette.textMuted)

            Text(district.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .modifier(
            TownGlassSurfaceModifier(
                shape: Capsule(),
                tint: palette.glassPill,
                opaqueFallback: palette.glassPillOpaque,
                rimColor: palette.glassRim,
                isInteractive: true,
                reduceTransparency: reduceTransparency
            )
        )
    }

    private var zoomControlPill: some View {
        HStack(spacing: 10) {
            Button {
                cameraEngine.stepZoom(byMultiplier: 1.0 / 1.18)
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Zoom Out (-)")

            Button {
                focusTarget = .canvas
                cameraEngine.resetCamera()
            } label: {
                Text("\(Int((cameraEngine.camera.zoom * 100).rounded()))%")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
                    .frame(minWidth: 38)
            }
            .buttonStyle(.plain)
            .keyboardShortcut("0", modifiers: .command)
            .help("Reset Camera to 100% (0 or ⌘0)")

            Button {
                cameraEngine.stepZoom(byMultiplier: 1.18)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Zoom In (+)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .modifier(
            TownGlassSurfaceModifier(
                shape: Capsule(),
                tint: palette.glassPill,
                opaqueFallback: palette.glassPillOpaque,
                rimColor: palette.glassRim,
                isInteractive: true,
                reduceTransparency: reduceTransparency
            )
        )
    }

    // MARK: Keyboard Navigation (`1`–`6` / `⌘⌥1`–`⌘⌥6`, `0` / `⌘0`, `/` / `⌘K`, `+`/`-`, `Esc`)

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        // Escape works regardless of focused field: exit text field -> close inspector -> reset camera.
        if press.key == .escape {
            if focusTarget == .searchBar || focusTarget == .inspectorInput {
                focusTarget = .canvas
                return .handled
            }
            if cameraEngine.selectedDistrict != nil {
                cameraEngine.dismissInspector(resetToOverview: false)
                return .handled
            }
            cameraEngine.resetCamera()
            return .handled
        }

        // `⌘K` works in all zoom levels (including Level 3 focused inspector).
        if press.characters.lowercased() == "k" && press.modifiers == .command {
            focusCommandBar()
            return .handled
        }

        // Never hijack typing when a text input is active unless Command is held.
        let isEditingText = (focusTarget == .searchBar || focusTarget == .inspectorInput)
        if isEditingText && !press.modifiers.contains(.command) {
            return .ignored
        }

        let chars = press.characters
        if chars == "/" && press.modifiers.isEmpty {
            focusCommandBar()
            return .handled
        }

        if chars == "0" && (press.modifiers.isEmpty || press.modifiers == .command) {
            focusTarget = .canvas
            cameraEngine.resetCamera()
            return .handled
        }

        // Bare `1`–`6` on Town canvas or global `⌘⌥1`–`⌘⌥6` (preserving `⌘1`–`⌘9` for pinned sidebar tabs).
        if let digit = Int(chars), let district = TownDistrictID(hotkeyDigit: digit),
           (press.modifiers.isEmpty || press.modifiers == [.command, .option]) {
            focusTarget = .canvas
            cameraEngine.focusDistrict(district, viewportSize: viewportSize)
            return .handled
        }

        if (chars == "+" || chars == "=") && (press.modifiers.isEmpty || press.modifiers == .command) {
            cameraEngine.stepZoom(byMultiplier: 1.18)
            return .handled
        }

        if chars == "-" && (press.modifiers.isEmpty || press.modifiers == .command) {
            cameraEngine.stepZoom(byMultiplier: 1.0 / 1.18)
            return .handled
        }

        return .ignored
    }
}

// MARK: - macOS 26 Tahoe Frosted Glass Modifier

/// Applies native macOS 26 Tahoe Liquid Glass (`.glassEffect`) with crisp 1px specular rim border,
/// switching to an explicit `alpha == 1.0` solid fallback when macOS Reduce Transparency is enabled.
private struct TownGlassSurfaceModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    let tint: Color
    let opaqueFallback: Color
    let rimColor: Color
    let isInteractive: Bool
    let reduceTransparency: Bool

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(opaqueFallback, in: shape)
                .overlay(shape.strokeBorder(rimColor, lineWidth: 1))
        } else {
            glassContent(content)
                .overlay(shape.strokeBorder(rimColor, lineWidth: 1))
        }
    }

    @ViewBuilder
    private func glassContent(_ content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
                .glassEffect(
                    Glass.regular.tint(tint.opacity(0.42)).interactive(isInteractive),
                    in: shape
                )
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .background(tint.opacity(0.65), in: shape)
        }
    }
}

// MARK: - Level 2 Floating Glass Glance Pills

private struct TownGlancePillsLayer: View {
    let store: TownStore
    let cameraEngine: TownCameraEngine
    let viewportSize: CGSize
    let reduceTransparency: Bool
    let onSelect: (TownDistrictID) -> Void

    var body: some View {
        ZStack {
            ForEach(cameraEngine.hitVolumes) { volume in
                if store.isDistrictEnabled(volume.id), let label = store.glancePillText(for: volume.id) {
                    let anchorCanvas = CGPoint(
                        x: volume.canvasOrigin.x + volume.id.glancePillCanvasOffset.x,
                        y: volume.canvasOrigin.y + volume.id.glancePillCanvasOffset.y
                    )
                    let screenPoint = cameraEngine.projection.canvasToScreen(
                        anchorCanvas,
                        camera: cameraEngine.camera,
                        viewportSize: viewportSize
                    )
                    let isHovered = (cameraEngine.hoveredDistrict == volume.id)

                    Button {
                        onSelect(volume.id)
                    } label: {
                        HStack(spacing: 7) {
                            Circle()
                                .fill(store.lanternColor(for: volume.id))
                                .frame(width: 7, height: 7)

                            Text(label)
                                .font(.system(size: 12, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(store.palette.textPrimary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            reduceTransparency ? store.palette.glassPillOpaque : store.palette.glassPill,
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                isHovered ? store.palette.edgeSelected : store.palette.glassRim,
                                lineWidth: 1
                            )
                        )
                        .shadow(color: .black.opacity(0.22), radius: 6, y: 2)
                    }
                    .buttonStyle(.plain)
                    .position(screenPoint)
                }
            }
        }
    }
}

// MARK: - Level 3 Lazy Frosted-Glass Inspector Drawer

private struct TownInspectorDrawer: View {
    let district: TownDistrictID
    @Bindable var store: TownStore
    let cameraEngine: TownCameraEngine
    let reduceTransparency: Bool
    var inspectorInputFocused: FocusState<TownFocusTarget?>.Binding
    let onClose: () -> Void
    let onSwitchWorkspace: (String) -> Void

    @State private var quickInputText: String = ""

    private var palette: TownThemePalette { store.palette }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            Divider().overlay(palette.borderHairline)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    districtContent
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(16)
        .frame(maxHeight: 540, alignment: .top)
        .modifier(
            TownGlassSurfaceModifier(
                shape: RoundedRectangle(cornerRadius: 16, style: .continuous),
                tint: palette.glassDrawer,
                opaqueFallback: palette.glassDrawerOpaque,
                rimColor: palette.glassRim,
                isInteractive: false,
                reduceTransparency: reduceTransparency
            )
        )
        .shadow(color: Color.black.opacity(palette.preset == .obsidianDusk ? 0.45 : 0.12), radius: 20, x: 0, y: 12)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            Circle()
                .fill(store.lanternColor(for: district))
                .frame(width: 9, height: 9)

            VStack(alignment: .leading, spacing: 2) {
                Text(district.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                Text(district.subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer()

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 24, height: 24)
                    .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(palette.borderControl, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .help("Close Inspector (Esc)")
        }
    }

    @ViewBuilder
    private var districtContent: some View {
        switch district {
        case .pantryVault:
            pantryInspectorBody
        case .clocktowerPlaza:
            clocktowerInspectorBody
        case .townHall:
            townHallInspectorBody
        case .postOffice:
            postOfficeInspectorBody
        case .greenhouse:
            greenhouseInspectorBody
        case .centralStation:
            centralStationInspectorBody
        }
    }

    private var pantryInspectorBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Ultra-fast 1-line quick-add ("milk 4d", "adobe trial 12d")
            HStack(spacing: 8) {
                TextField("Quick add (e.g. milk 4d)…", text: $quickInputText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textPrimary)
                    .focused(inspectorInputFocused, equals: .inspectorInput)
                    .onSubmit { submitPantryQuickAdd() }

                Button("+ Add") { submitPantryQuickAdd() }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(palette.borderControl, lineWidth: 1)
                    )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(palette.borderControl, lineWidth: 1)
            )

            ForEach(store.pantryItems) { item in
                HStack(spacing: 10) {
                    Text(item.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Text(item.countdownLabel)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(urgencyForeground(item.urgency))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(urgencyTint(item.urgency), in: Capsule())

                    Button {
                        store.consumePantryItem(id: item.id)
                        cameraEngine.notifyDataMutation()
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(palette.textMuted)
                    }
                    .buttonStyle(.plain)
                    .help("Mark consumed / renewed")
                }
                .padding(.vertical, 4)
            }

            Divider().overlay(palette.borderHairline)

            // Linked Clocktower Calendar Preview (matching `darc_town_inspector.png`)
            Text("CALENDAR PREVIEW")
                .font(.system(size: 11, weight: .medium))
                .tracking(0.66)
                .foregroundStyle(palette.textMuted)

            ForEach(store.calendarEvents.prefix(2)) { event in
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(palette.calendarFocus)
                        .frame(width: 2, height: 14)
                    Text(event.timeLabel)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(palette.textSecondary)
                    Text(event.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                }
            }
        }
    }

    private var clocktowerInspectorBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TODAY'S TIMELINE")
                .font(.system(size: 11, weight: .medium))
                .tracking(0.66)
                .foregroundStyle(palette.textMuted)

            ForEach(store.calendarEvents) { event in
                HStack(spacing: 10) {
                    Text(event.timeLabel)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(palette.calendarFocus)
                    Text(event.title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Text("in \(event.minutesUntilStart)m")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.textMuted)
                }
                .padding(.vertical, 5)
            }
        }
    }

    private var townHallInspectorBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("STRICT TOP 3 TODAY")
                .font(.system(size: 11, weight: .medium))
                .tracking(0.66)
                .foregroundStyle(palette.textMuted)

            ForEach(store.topThreeFocus) { item in
                Button {
                    store.toggleFocusItem(id: item.id)
                    cameraEngine.notifyDataMutation()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(item.isDone ? palette.healthy : palette.textMuted)
                        Text(item.title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(item.isDone ? palette.textMuted : palette.textPrimary)
                            .strikethrough(item.isDone)
                            .multilineTextAlignment(.leading)
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var postOfficeInspectorBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                TextField("Capture thought or errand…", text: $quickInputText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textPrimary)
                    .focused(inspectorInputFocused, equals: .inspectorInput)
                    .onSubmit { submitInboxCapture() }

                Button("Capture") { submitInboxCapture() }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(palette.borderControl, lineWidth: 1)
            )

            if store.inboxItems.isEmpty {
                Text("Inbox zero — lantern resting dark.")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textMuted)
                    .padding(.vertical, 8)
            } else {
                ForEach(store.inboxItems) { item in
                    HStack {
                        Text(item.text)
                            .font(.system(size: 13))
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Button("Done") {
                            store.archiveInboxNote(id: item.id)
                            cameraEngine.notifyDataMutation()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    }
                    .padding(.vertical, 3)
                }
            }
        }
    }

    private var greenhouseInspectorBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DAILY ANCHOR HABITS")
                .font(.system(size: 11, weight: .medium))
                .tracking(0.66)
                .foregroundStyle(palette.textMuted)

            ForEach(store.habits) { habit in
                Button {
                    store.toggleHabit(id: habit.id)
                    cameraEngine.notifyDataMutation()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: habit.isCompletedToday ? "leaf.fill" : "leaf")
                            .foregroundStyle(habit.isCompletedToday ? palette.healthy : palette.textMuted)
                        Text(habit.title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var centralStationInspectorBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DARC WORKSPACES")
                .font(.system(size: 11, weight: .medium))
                .tracking(0.66)
                .foregroundStyle(palette.textMuted)

            ForEach(store.workspaces) { workspace in
                Button {
                    store.activeWorkspaceName = workspace.name
                    cameraEngine.notifyDataMutation()
                    onSwitchWorkspace(workspace.id)
                } label: {
                    HStack {
                        Text(workspace.name)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("\(workspace.activeTabs) live · \(workspace.hibernatedTabs) sleep")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(palette.textMuted)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        workspace.name == store.activeWorkspaceName ? palette.calendarFocusTint : palette.rowHover,
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func submitPantryQuickAdd() {
        store.addQuickPantryItem(rawInput: quickInputText)
        quickInputText = ""
        cameraEngine.notifyDataMutation()
    }

    private func submitInboxCapture() {
        store.addInboxNote(quickInputText)
        quickInputText = ""
        cameraEngine.notifyDataMutation()
    }

    private func urgencyForeground(_ urgency: TownUrgencyTier) -> Color {
        switch urgency {
        case .overdue: return palette.overdue
        case .expiringSoon: return palette.expiring
        case .upcoming: return palette.neutral
        case .healthy: return palette.healthy
        }
    }

    private func urgencyTint(_ urgency: TownUrgencyTier) -> Color {
        switch urgency {
        case .overdue: return palette.overdueTint
        case .expiringSoon: return palette.expiringTint
        case .upcoming: return palette.neutralTint
        case .healthy: return palette.healthyTint
        }
    }
}

// MARK: - VoiceOver Spatial Accessibility Overlay

private struct TownAccessibilityOverlay: View {
    let store: TownStore
    let cameraEngine: TownCameraEngine
    let viewportSize: CGSize
    let onActivate: (TownDistrictID) -> Void

    var body: some View {
        ZStack {
            ForEach(cameraEngine.hitVolumes) { volume in
                let center = cameraEngine.projection.canvasToScreen(
                    volume.canvasOrigin,
                    camera: cameraEngine.camera,
                    viewportSize: viewportSize
                )
                let summary = store.glancePillText(for: volume.id) ?? "Quiet"
                Color.clear
                    .frame(width: 72, height: 72)
                    .position(center)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(volume.id.title), \(volume.id.subtitle)")
                    .accessibilityValue(summary)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onActivate(volume.id) }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Procedural Architectural Vector Renderer (`GraphicsContext`)

/// Pure CoreGraphics / SwiftUI `GraphicsContext` isometric vector renderer.
/// Zero bitmap textures, zero `CIGaussianBlur` chains, viewport-clipped drafting grid,
/// and 3-plane matte architecture bounded by razor-sharp 1px hairlines.
@MainActor
private enum TownVectorRenderer {
    static func render(
        in context: inout GraphicsContext,
        viewportSize: CGSize,
        engine: TownCameraEngine,
        store: TownStore
    ) {
        let palette = store.palette
        let camera = engine.camera
        let projection = engine.projection
        let boundsRect = CGRect(origin: .zero, size: viewportSize)

        // 1. Matte architectural ground fill.
        context.fill(Path(boundsRect), with: .color(palette.canvasGround))

        // 2. Viewport-clipped isometric drafting dot grid (skips all offscreen grid dots).
        drawDraftingGrid(
            in: &context,
            viewportSize: viewportSize,
            camera: camera,
            projection: projection,
            palette: palette
        )

        // 3. Isometric walkways & crosswalk ticks connecting the 6 districts.
        drawWalkways(
            in: &context,
            viewportSize: viewportSize,
            camera: camera,
            projection: projection,
            palette: palette,
            showCrosswalkTicks: camera.zoom >= engine.configuration.districtTierMinZoom
        )

        // 4. Painter-sorted architectural districts (back-to-front by `u + v`).
        let focusedDistrict = engine.selectedDistrict
        let detailLevel = engine.zoomTier

        for volume in engine.hitVolumes {
            let district = volume.id
            let isSelected = (focusedDistrict == district)
            let hover = engine.hoverIntensities[district] ?? 0.0
            let isDimmed = (focusedDistrict != nil && !isSelected)

            if isDimmed {
                context.drawLayer { layerContext in
                    layerContext.opacity = 0.65
                    drawDistrict(
                        district,
                        volume: volume,
                        in: &layerContext,
                        viewportSize: viewportSize,
                        camera: camera,
                        projection: projection,
                        store: store,
                        hoverIntensity: hover,
                        isSelected: false,
                        zoomTier: detailLevel
                    )
                }
            } else {
                drawDistrict(
                    district,
                    volume: volume,
                    in: &context,
                    viewportSize: viewportSize,
                    camera: camera,
                    projection: projection,
                    store: store,
                    hoverIntensity: hover,
                    isSelected: isSelected,
                    zoomTier: detailLevel
                )
            }
        }
    }

    private static func drawDraftingGrid(
        in context: inout GraphicsContext,
        viewportSize: CGSize,
        camera: TownCameraState,
        projection: IsometricProjection,
        palette: TownThemePalette
    ) {
        let corners = [
            projection.screenToWorld(CGPoint(x: 0, y: 0), camera: camera, viewportSize: viewportSize),
            projection.screenToWorld(CGPoint(x: viewportSize.width, y: 0), camera: camera, viewportSize: viewportSize),
            projection.screenToWorld(CGPoint(x: viewportSize.width, y: viewportSize.height), camera: camera, viewportSize: viewportSize),
            projection.screenToWorld(CGPoint(x: 0, y: viewportSize.height), camera: camera, viewportSize: viewportSize),
        ]
        guard let minU = corners.map(\.u).min(),
              let maxU = corners.map(\.u).max(),
              let minV = corners.map(\.v).min(),
              let maxV = corners.map(\.v).max() else { return }

        let uStart = max(-16, Int(floor(minU)) - 1)
        let uEnd   = min(16, Int(ceil(maxU)) + 1)
        let vStart = max(-16, Int(floor(minV)) - 1)
        let vEnd   = min(16, Int(ceil(maxV)) + 1)

        var dotsPath = Path()
        let dotDiameter: CGFloat = camera.zoom >= 1.35 ? 1.5 : 1.0
        let halfDot = dotDiameter * 0.5

        for u in uStart...uEnd {
            for v in vStart...vEnd {
                let pt = projection.worldToScreen(
                    TownWorldPoint(u: CGFloat(u), v: CGFloat(v), z: 0),
                    camera: camera,
                    viewportSize: viewportSize
                )
                if pt.x >= -4 && pt.x <= viewportSize.width + 4 && pt.y >= -4 && pt.y <= viewportSize.height + 4 {
                    dotsPath.addRect(CGRect(x: pt.x - halfDot, y: pt.y - halfDot, width: dotDiameter, height: dotDiameter))
                }
            }
        }
        context.fill(dotsPath, with: .color(palette.canvasGrid))
    }

    private static func drawWalkways(
        in context: inout GraphicsContext,
        viewportSize: CGSize,
        camera: TownCameraState,
        projection: IsometricProjection,
        palette: TownThemePalette,
        showCrosswalkTicks: Bool
    ) {
        var streetPath = Path()
        let roadOffsets: [CGFloat] = [-2.1, 2.1]
        let spanMin: CGFloat = -6.2
        let spanMax: CGFloat = 6.2

        for axis in roadOffsets {
            // Corridor edges along u-axis
            for delta in [-0.28, 0.28] as [CGFloat] {
                let p0 = projection.worldToScreen(TownWorldPoint(u: spanMin, v: axis + delta), camera: camera, viewportSize: viewportSize)
                let p1 = projection.worldToScreen(TownWorldPoint(u: spanMax, v: axis + delta), camera: camera, viewportSize: viewportSize)
                streetPath.move(to: p0)
                streetPath.addLine(to: p1)

                let q0 = projection.worldToScreen(TownWorldPoint(u: axis + delta, v: spanMin), camera: camera, viewportSize: viewportSize)
                let q1 = projection.worldToScreen(TownWorldPoint(u: axis + delta, v: spanMax), camera: camera, viewportSize: viewportSize)
                streetPath.move(to: q0)
                streetPath.addLine(to: q1)
            }
        }

        context.stroke(streetPath, with: .color(palette.edgeSubtle), lineWidth: 1.0)

        guard showCrosswalkTicks else { return }
        var ticks = Path()
        let crossings: [(CGFloat, CGFloat)] = [(-2.1, -2.1), (-2.1, 2.1), (2.1, -2.1), (2.1, 2.1)]
        for (cu, cv) in crossings {
            for idx in -1...1 {
                let offset = CGFloat(idx) * 0.14
                let a = projection.worldToScreen(TownWorldPoint(u: cu - 0.18, v: cv + offset), camera: camera, viewportSize: viewportSize)
                let b = projection.worldToScreen(TownWorldPoint(u: cu + 0.18, v: cv + offset), camera: camera, viewportSize: viewportSize)
                ticks.move(to: a)
                ticks.addLine(to: b)
            }
        }
        context.stroke(ticks, with: .color(palette.edgeSubtle.opacity(0.8)), lineWidth: 1.0)
    }

    private static func drawDistrict(
        _ district: TownDistrictID,
        volume: TownDistrictHitVolume,
        in context: inout GraphicsContext,
        viewportSize: CGSize,
        camera: TownCameraState,
        projection: IsometricProjection,
        store: TownStore,
        hoverIntensity: CGFloat,
        isSelected: Bool,
        zoomTier: SemanticZoomTier
    ) {
        guard store.isDistrictEnabled(district) else { return }

        let palette = store.palette
        let center = district.gridCenter
        let footprint = district.footprintTiles
        let strokeColor: Color = (isSelected || hoverIntensity > 0.35) ? palette.edgeSelected : palette.edgeHairline
        let strokeWidth: CGFloat = (isSelected || hoverIntensity > 0.35) ? 1.5 : 1.0

        // Ground plinth slab + soft isometric shadow
        let plinthPts = volume.plinth.vertices.map {
            projection.canvasToScreen($0, camera: camera, viewportSize: viewportSize)
        }
        let shadowOffset = CGSize(width: 8 * camera.zoom, height: 5 * camera.zoom)
        let shadowPath = closedPath(plinthPts.map { CGPoint(x: $0.x + shadowOffset.width, y: $0.y + shadowOffset.height) })
        context.fill(shadowPath, with: .color(palette.castShadow))
        let plinthPath = closedPath(plinthPts)
        context.fill(plinthPath, with: .color(palette.groundPad))
        context.stroke(
            plinthPath,
            with: .color(isSelected ? palette.edgeSelected : palette.edgeSubtle),
            lineWidth: isSelected ? 1.5 : 1.0
        )

        // Optional hot-swappable user SVG override (zero recompile from ~/.config/darc/assets/svg/)
        if let customSVG = store.customSVGs[district.rawValue], !customSVG.shapes.isEmpty {
            drawCustomSVG(
                customSVG,
                centeredAt: projection.worldToScreen(center, camera: camera, viewportSize: viewportSize),
                cameraZoom: camera.zoom,
                palette: palette,
                in: &context
            )
        } else {
            // District-specific Dieter-Rams-meets-Monument-Valley architectural geometry
            switch district {
            case .clocktowerPlaza:
                drawClocktower(
                    center: center, footprint: footprint, wallHeight: district.wallHeight,
                    roofHeight: district.roofApexHeight, in: &context, viewportSize: viewportSize,
                    camera: camera, projection: projection, store: store,
                    strokeColor: strokeColor, strokeWidth: strokeWidth
                )
            case .pantryVault:
                drawPantryVault(
                    center: center, footprint: footprint, wallHeight: district.wallHeight,
                    in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
                    store: store, strokeColor: strokeColor, strokeWidth: strokeWidth,
                    showFineRibs: zoomTier != .macro
                )
            case .townHall:
                drawTownHall(
                    center: center, footprint: footprint, wallHeight: district.wallHeight,
                    roofHeight: district.roofApexHeight, in: &context, viewportSize: viewportSize,
                    camera: camera, projection: projection, store: store,
                    strokeColor: strokeColor, strokeWidth: strokeWidth
                )
            case .postOffice:
                drawPostOffice(
                    center: center, footprint: footprint, wallHeight: district.wallHeight,
                    in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
                    store: store, strokeColor: strokeColor, strokeWidth: strokeWidth
                )
            case .greenhouse:
                drawGreenhouse(
                    center: center, footprint: footprint, wallHeight: district.wallHeight,
                    roofHeight: district.roofApexHeight, in: &context, viewportSize: viewportSize,
                    camera: camera, projection: projection, store: store,
                    strokeColor: strokeColor, strokeWidth: strokeWidth
                )
            case .centralStation:
                drawCentralStation(
                    center: center, footprint: footprint, wallHeight: district.wallHeight,
                    roofHeight: district.roofApexHeight, in: &context, viewportSize: viewportSize,
                    camera: camera, projection: projection, store: store,
                    strokeColor: strokeColor, strokeWidth: strokeWidth
                )
            }
        }

        // Level 3 architectural coordinate engraving (`PANTRY & VAULT // 34° N`)
        if isSelected || zoomTier.showsArchitecturalDetails {
            let engravingWorld = TownWorldPoint(
                u: center.u + footprint.width * 0.55,
                v: center.v + footprint.height * 0.72,
                z: 0
            )
            let engravingPoint = projection.worldToScreen(engravingWorld, camera: camera, viewportSize: viewportSize)
            let label = Text(district.coordinateEngraving)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(isSelected ? palette.textSecondary : palette.textMuted)
            context.draw(label, at: engravingPoint, anchor: .topLeading)
        }
    }

    private static func drawCustomSVG(
        _ document: ParsedSVGDocument,
        centeredAt screenCenter: CGPoint,
        cameraZoom: CGFloat,
        palette: TownThemePalette,
        in context: inout GraphicsContext
    ) {
        let vb = document.viewBox
        guard vb.width > 0, vb.height > 0 else { return }
        let targetSize: CGFloat = 152.0 * cameraZoom
        let scale = min(targetSize / vb.width, targetSize / vb.height)
        let originX = screenCenter.x - (vb.midX * scale)
        let originY = screenCenter.y - (vb.midY * scale) - (36.0 * cameraZoom)

        func mapPoint(_ pt: CGPoint) -> CGPoint {
            CGPoint(x: originX + pt.x * scale, y: originY + pt.y * scale)
        }

        for shape in document.shapes {
            var path = Path()
            for cmd in shape.commands {
                switch cmd {
                case .moveTo(let pt): path.move(to: mapPoint(pt))
                case .lineTo(let pt): path.addLine(to: mapPoint(pt))
                case .quadCurveTo(let c, let end): path.addQuadCurve(to: mapPoint(end), control: mapPoint(c))
                case .cubicCurveTo(let c1, let c2, let end): path.addCurve(to: mapPoint(end), control1: mapPoint(c1), control2: mapPoint(c2))
                case .close: path.closeSubpath()
                }
            }
            if let fillHex = shape.fillHex {
                let color = Color(darcHexString: fillHex, fallback: palette.planeTop).opacity(Double(shape.opacity))
                context.fill(path, with: .color(color))
            }
            if let strokeHex = shape.strokeHex {
                let color = Color(darcHexString: strokeHex, fallback: palette.edgeHairline).opacity(Double(shape.opacity))
                context.stroke(path, with: .color(color), lineWidth: max(0.75, shape.strokeWidth * scale))
            }
        }
    }

    // MARK: 6 Architectural Building Primitives

    private static func drawIsometricBox(
        center: TownWorldPoint,
        sizeU: CGFloat,
        sizeV: CGFloat,
        zBottom: CGFloat,
        zTop: CGFloat,
        in context: inout GraphicsContext,
        viewportSize: CGSize,
        camera: TownCameraState,
        projection: IsometricProjection,
        palette: TownThemePalette,
        strokeColor: Color,
        strokeWidth: CGFloat,
        topTint: Color? = nil,
        leftTint: Color? = nil,
        rightTint: Color? = nil
    ) {
        let hu = sizeU * 0.5
        let hv = sizeV * 0.5

        func p(_ du: CGFloat, _ dv: CGFloat, _ z: CGFloat) -> CGPoint {
            projection.worldToScreen(
                TownWorldPoint(u: center.u + du, v: center.v + dv, z: z),
                camera: camera,
                viewportSize: viewportSize
            )
        }

        let tN = p(-hu, -hv, zTop)
        let tE = p( hu, -hv, zTop)
        let tS = p( hu,  hv, zTop)
        let tW = p(-hu,  hv, zTop)

        let bE = p( hu, -hv, zBottom)
        let bS = p( hu,  hv, zBottom)
        let bW = p(-hu,  hv, zBottom)

        let leftFace  = closedPath([tW, tS, bS, bW])
        let rightFace = closedPath([tS, tE, bE, bS])
        let topFace   = closedPath([tN, tE, tS, tW])

        context.fill(leftFace, with: .color(leftTint ?? palette.planeLeft))
        context.fill(rightFace, with: .color(rightTint ?? palette.planeRight))
        context.fill(topFace, with: .color(topTint ?? palette.planeTop))

        let style = StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round)
        context.stroke(leftFace, with: .color(strokeColor), style: style)
        context.stroke(rightFace, with: .color(strokeColor), style: style)
        context.stroke(topFace, with: .color(strokeColor), style: style)
    }

    /// 1. Clocktower Plaza — Slender vertical spire, pyramidal cap, dual Cool Ice clock rings + live hands.
    private static func drawClocktower(
        center: TownWorldPoint,
        footprint: CGSize,
        wallHeight: CGFloat,
        roofHeight: CGFloat,
        in context: inout GraphicsContext,
        viewportSize: CGSize,
        camera: TownCameraState,
        projection: IsometricProjection,
        store: TownStore,
        strokeColor: Color,
        strokeWidth: CGFloat
    ) {
        let palette = store.palette
        let shaftU = footprint.width * 0.62
        let shaftV = footprint.height * 0.62

        drawIsometricBox(
            center: center, sizeU: shaftU, sizeV: shaftV, zBottom: 0, zTop: wallHeight,
            in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
            palette: palette, strokeColor: strokeColor, strokeWidth: strokeWidth
        )

        // Pyramidal spire cap
        let hu = shaftU * 0.5
        let hv = shaftV * 0.5
        let tE = projection.worldToScreen(TownWorldPoint(u: center.u + hu, v: center.v - hv, z: wallHeight), camera: camera, viewportSize: viewportSize)
        let tS = projection.worldToScreen(TownWorldPoint(u: center.u + hu, v: center.v + hv, z: wallHeight), camera: camera, viewportSize: viewportSize)
        let tW = projection.worldToScreen(TownWorldPoint(u: center.u - hu, v: center.v + hv, z: wallHeight), camera: camera, viewportSize: viewportSize)
        let apex = projection.worldToScreen(TownWorldPoint(u: center.u, v: center.v, z: wallHeight + roofHeight), camera: camera, viewportSize: viewportSize)

        let leftRoof = closedPath([tW, tS, apex])
        let rightRoof = closedPath([tS, tE, apex])
        context.fill(leftRoof, with: .color(palette.planeLeft))
        context.fill(rightRoof, with: .color(palette.planeRight))
        context.stroke(leftRoof, with: .color(strokeColor), lineWidth: strokeWidth)
        context.stroke(rightRoof, with: .color(strokeColor), lineWidth: strokeWidth)

        // Dual circular clock faces with live minute/hour hands (`calendarFocus` Cool Ice `#7BA4FF`)
        let clockZ = wallHeight * 0.78
        let leftClockCenter = projection.worldToScreen(TownWorldPoint(u: center.u, v: center.v + hv, z: clockZ), camera: camera, viewportSize: viewportSize)
        let rightClockCenter = projection.worldToScreen(TownWorldPoint(u: center.u + hu, v: center.v, z: clockZ), camera: camera, viewportSize: viewportSize)
        let glowRadius = (store.isNextEventImminent ? 20.0 : 12.0) * camera.zoom
        let faceRadius = 8.5 * camera.zoom

        let calendar = Calendar.current
        let comps = calendar.dateComponents([.hour, .minute], from: store.currentClockDate)
        let minuteAngle = (Double(comps.minute ?? 0) / 60.0) * 2.0 * .pi - .pi / 2.0
        let hourAngle = (Double((comps.hour ?? 10) % 12) / 12.0 + Double(comps.minute ?? 0) / 720.0) * 2.0 * .pi - .pi / 2.0

        for dialCenter in [leftClockCenter, rightClockCenter] {
            drawStaticLanternGlow(in: &context, center: dialCenter, radius: glowRadius, color: palette.calendarFocus, intensity: store.isNextEventImminent ? 0.34 : 0.18)
            let dialRect = CGRect(x: dialCenter.x - faceRadius, y: dialCenter.y - faceRadius, width: faceRadius * 2, height: faceRadius * 2)
            context.stroke(Path(ellipseIn: dialRect), with: .color(palette.calendarFocus), lineWidth: 1.0)

            var hands = Path()
            hands.move(to: dialCenter)
            hands.addLine(to: CGPoint(x: dialCenter.x + CGFloat(cos(hourAngle)) * faceRadius * 0.52, y: dialCenter.y + CGFloat(sin(hourAngle)) * faceRadius * 0.52))
            hands.move(to: dialCenter)
            hands.addLine(to: CGPoint(x: dialCenter.x + CGFloat(cos(minuteAngle)) * faceRadius * 0.78, y: dialCenter.y + CGFloat(sin(minuteAngle)) * faceRadius * 0.78))
            context.stroke(hands, with: .color(palette.calendarFocus), lineWidth: 1.0)
        }
    }

    /// 2. Pantry & Vault — Vertically ribbed cubic storehouse with recessed Warm Amber / Coral lightwell slit.
    private static func drawPantryVault(
        center: TownWorldPoint,
        footprint: CGSize,
        wallHeight: CGFloat,
        in context: inout GraphicsContext,
        viewportSize: CGSize,
        camera: TownCameraState,
        projection: IsometricProjection,
        store: TownStore,
        strokeColor: Color,
        strokeWidth: CGFloat,
        showFineRibs: Bool
    ) {
        let palette = store.palette
        let uSize = footprint.width * 0.86
        let vSize = footprint.height * 0.86
        let hu = uSize * 0.5
        let hv = vSize * 0.5

        drawIsometricBox(
            center: center, sizeU: uSize, sizeV: vSize, zBottom: 0, zTop: wallHeight,
            in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
            palette: palette, strokeColor: strokeColor, strokeWidth: strokeWidth
        )

        // Subtle architectural vertical ribs on left facade (fades out at Macro to prevent moiré)
        if showFineRibs {
            var ribs = Path()
            for step in 1...5 {
                let frac = CGFloat(step) / 6.0
                let u = center.u - hu + uSize * frac
                let a = projection.worldToScreen(TownWorldPoint(u: u, v: center.v + hv, z: 6), camera: camera, viewportSize: viewportSize)
                let b = projection.worldToScreen(TownWorldPoint(u: u, v: center.v + hv, z: wallHeight - 6), camera: camera, viewportSize: viewportSize)
                ribs.move(to: a)
                ribs.addLine(to: b)
            }
            context.stroke(ribs, with: .color(palette.edgeSubtle), lineWidth: 1.0)
        }

        // Recessed vertical lightwell slit on right facade emitting static semantic lantern glow
        let slitCenterWorld = TownWorldPoint(u: center.u + hu, v: center.v, z: wallHeight * 0.50)
        let slitCenter = projection.worldToScreen(slitCenterWorld, camera: camera, viewportSize: viewportSize)
        let lantern = store.lanternColor(for: .pantryVault)
        let isUrgent = (store.pantryUrgency == .expiringSoon || store.pantryUrgency == .overdue)

        if isUrgent {
            let blurRadius: CGFloat = (store.pantryUrgency == .overdue ? 24.0 : 18.0) * camera.zoom
            drawStaticLanternGlow(in: &context, center: slitCenter, radius: blurRadius, color: lantern, intensity: 0.42)
        }

        let slitCorners = [
            projection.worldToScreen(TownWorldPoint(u: center.u + hu, v: center.v - 0.16, z: wallHeight * 0.72), camera: camera, viewportSize: viewportSize),
            projection.worldToScreen(TownWorldPoint(u: center.u + hu, v: center.v + 0.16, z: wallHeight * 0.72), camera: camera, viewportSize: viewportSize),
            projection.worldToScreen(TownWorldPoint(u: center.u + hu, v: center.v + 0.16, z: wallHeight * 0.24), camera: camera, viewportSize: viewportSize),
            projection.worldToScreen(TownWorldPoint(u: center.u + hu, v: center.v - 0.16, z: wallHeight * 0.24), camera: camera, viewportSize: viewportSize),
        ]
        let slitPath = closedPath(slitCorners)
        context.fill(slitPath, with: .color(isUrgent ? lantern : palette.groundPad))
        context.stroke(slitPath, with: .color(isUrgent ? lantern : palette.edgeSubtle), lineWidth: 1.0)
    }

    /// 3. Town Hall — Stepped modernist colonnade pavilion with illuminated Top-3 roofline slit.
    private static func drawTownHall(
        center: TownWorldPoint,
        footprint: CGSize,
        wallHeight: CGFloat,
        roofHeight: CGFloat,
        in context: inout GraphicsContext,
        viewportSize: CGSize,
        camera: TownCameraState,
        projection: IsometricProjection,
        store: TownStore,
        strokeColor: Color,
        strokeWidth: CGFloat
    ) {
        let palette = store.palette
        let uSize = footprint.width * 0.88
        let vSize = footprint.height * 0.84

        // Stepped base podium
        drawIsometricBox(
            center: center, sizeU: uSize, sizeV: vSize, zBottom: 0, zTop: 8,
            in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
            palette: palette, strokeColor: strokeColor, strokeWidth: strokeWidth
        )
        // Main modernist colonnade mass
        drawIsometricBox(
            center: center, sizeU: uSize * 0.86, sizeV: vSize * 0.84, zBottom: 8, zTop: wallHeight,
            in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
            palette: palette, strokeColor: strokeColor, strokeWidth: strokeWidth
        )
        // Pediment roof cap
        drawIsometricBox(
            center: center, sizeU: uSize * 0.92, sizeV: vSize * 0.90, zBottom: wallHeight, zTop: wallHeight + roofHeight * 0.55,
            in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
            palette: palette, strokeColor: strokeColor, strokeWidth: strokeWidth
        )

        // Three colonnade priority bays along front-left facade reflecting Top 3 completion
        let hu = uSize * 0.43
        let hv = vSize * 0.42
        let doneCount = store.completedFocusCount
        for slot in 0..<3 {
            let uPos = center.u - hu * 0.65 + CGFloat(slot) * (hu * 0.65)
            let bayCenter = projection.worldToScreen(TownWorldPoint(u: uPos, v: center.v + hv, z: wallHeight * 0.56), camera: camera, viewportSize: viewportSize)
            if slot < doneCount {
                drawStaticLanternGlow(in: &context, center: bayCenter, radius: 10 * camera.zoom, color: palette.calendarFocus, intensity: 0.30)
            }
            let p0 = projection.worldToScreen(TownWorldPoint(u: uPos - 0.14, v: center.v + hv, z: wallHeight - 6), camera: camera, viewportSize: viewportSize)
            let p1 = projection.worldToScreen(TownWorldPoint(u: uPos + 0.14, v: center.v + hv, z: wallHeight - 6), camera: camera, viewportSize: viewportSize)
            let p2 = projection.worldToScreen(TownWorldPoint(u: uPos + 0.14, v: center.v + hv, z: 14), camera: camera, viewportSize: viewportSize)
            let p3 = projection.worldToScreen(TownWorldPoint(u: uPos - 0.14, v: center.v + hv, z: 14), camera: camera, viewportSize: viewportSize)
            let bay = closedPath([p0, p1, p2, p3])
            context.fill(bay, with: .color(slot < doneCount ? palette.calendarFocusTint : palette.groundPad))
            context.stroke(bay, with: .color(slot < doneCount ? palette.calendarFocus : palette.edgeSubtle), lineWidth: 1.0)
        }
    }

    /// 4. Post Office — Low-slung dispatch kiosk with horizontal mail slot & silent-when-zero amber beacon.
    private static func drawPostOffice(
        center: TownWorldPoint,
        footprint: CGSize,
        wallHeight: CGFloat,
        in context: inout GraphicsContext,
        viewportSize: CGSize,
        camera: TownCameraState,
        projection: IsometricProjection,
        store: TownStore,
        strokeColor: Color,
        strokeWidth: CGFloat
    ) {
        let palette = store.palette
        let uSize = footprint.width * 0.82
        let vSize = footprint.height * 0.82
        drawIsometricBox(
            center: center, sizeU: uSize, sizeV: vSize, zBottom: 0, zTop: wallHeight,
            in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
            palette: palette, strokeColor: strokeColor, strokeWidth: strokeWidth
        )
        // Subtle cantilevered overhang roof
        drawIsometricBox(
            center: center, sizeU: uSize * 1.08, sizeV: vSize * 1.08, zBottom: wallHeight, zTop: wallHeight + 4.5,
            in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
            palette: palette, strokeColor: strokeColor, strokeWidth: strokeWidth
        )

        // Horizontal mail slot on left facade + amber dot strictly when unread > 0
        let slotA = projection.worldToScreen(TownWorldPoint(u: center.u - 0.35, v: center.v + vSize * 0.5, z: wallHeight * 0.52), camera: camera, viewportSize: viewportSize)
        let slotB = projection.worldToScreen(TownWorldPoint(u: center.u + 0.35, v: center.v + vSize * 0.5, z: wallHeight * 0.52), camera: camera, viewportSize: viewportSize)
        var slotPath = Path()
        slotPath.move(to: slotA)
        slotPath.addLine(to: slotB)
        context.stroke(slotPath, with: .color(palette.edgeHairline), lineWidth: 1.5)

        if !store.inboxItems.isEmpty {
            let dotCenter = projection.worldToScreen(TownWorldPoint(u: center.u, v: center.v + vSize * 0.5, z: wallHeight * 0.76), camera: camera, viewportSize: viewportSize)
            drawStaticLanternGlow(in: &context, center: dotCenter, radius: 12 * camera.zoom, color: palette.expiring, intensity: 0.35)
            let r = 2.6 * camera.zoom
            context.fill(Path(ellipseIn: CGRect(x: dotCenter.x - r, y: dotCenter.y - r, width: r * 2, height: r * 2)), with: .color(palette.expiring))
        }
    }

    /// 5. Greenhouse — Translucent pitched-roof glass pavilion with fine 1px mullions & Calm Sage glow.
    private static func drawGreenhouse(
        center: TownWorldPoint,
        footprint: CGSize,
        wallHeight: CGFloat,
        roofHeight: CGFloat,
        in context: inout GraphicsContext,
        viewportSize: CGSize,
        camera: TownCameraState,
        projection: IsometricProjection,
        store: TownStore,
        strokeColor: Color,
        strokeWidth: CGFloat
    ) {
        let palette = store.palette
        let uSize = footprint.width * 0.86
        let vSize = footprint.height * 0.84
        let ratio = store.habitCompletionRatio

        // Soft static Calm Sage botanical glow scaling smoothly with daily habit completion
        let glowCenter = projection.worldToScreen(TownWorldPoint(u: center.u, v: center.v, z: wallHeight * 0.55), camera: camera, viewportSize: viewportSize)
        if ratio > 0.01 {
            drawStaticLanternGlow(in: &context, center: glowCenter, radius: 26 * camera.zoom, color: palette.healthy, intensity: 0.16 + 0.24 * Double(ratio))
        }

        drawIsometricBox(
            center: center, sizeU: uSize, sizeV: vSize, zBottom: 0, zTop: wallHeight,
            in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
            palette: palette, strokeColor: strokeColor, strokeWidth: strokeWidth,
            topTint: palette.healthyTint, leftTint: palette.healthyTint, rightTint: palette.planeRight.opacity(0.82)
        )

        // Pitched glass ridge roof
        let hu = uSize * 0.5
        let hv = vSize * 0.5
        let ridgeStart = projection.worldToScreen(TownWorldPoint(u: center.u - hu, v: center.v, z: wallHeight + roofHeight), camera: camera, viewportSize: viewportSize)
        let ridgeEnd   = projection.worldToScreen(TownWorldPoint(u: center.u + hu, v: center.v, z: wallHeight + roofHeight), camera: camera, viewportSize: viewportSize)
        let eW = projection.worldToScreen(TownWorldPoint(u: center.u - hu, v: center.v + hv, z: wallHeight), camera: camera, viewportSize: viewportSize)
        let eS = projection.worldToScreen(TownWorldPoint(u: center.u + hu, v: center.v + hv, z: wallHeight), camera: camera, viewportSize: viewportSize)
        let eE = projection.worldToScreen(TownWorldPoint(u: center.u + hu, v: center.v - hv, z: wallHeight), camera: camera, viewportSize: viewportSize)

        let frontPitch = closedPath([ridgeStart, ridgeEnd, eS, eW])
        let gable      = closedPath([ridgeEnd, eE, eS])
        context.fill(frontPitch, with: .color(palette.healthyTint))
        context.fill(gable, with: .color(palette.planeRight.opacity(0.75)))
        context.stroke(frontPitch, with: .color(strokeColor), lineWidth: strokeWidth)
        context.stroke(gable, with: .color(strokeColor), lineWidth: strokeWidth)
    }

    /// 6. Central Station — Twin-arched minimalist transit canopy with hairline rail tracks.
    private static func drawCentralStation(
        center: TownWorldPoint,
        footprint: CGSize,
        wallHeight: CGFloat,
        roofHeight: CGFloat,
        in context: inout GraphicsContext,
        viewportSize: CGSize,
        camera: TownCameraState,
        projection: IsometricProjection,
        store: TownStore,
        strokeColor: Color,
        strokeWidth: CGFloat
    ) {
        let palette = store.palette
        let uSize = footprint.width * 0.88
        let vSize = footprint.height * 0.80

        // Hairline rail tracks extending cleanly beyond the transit canopy
        var rails = Path()
        for railOffset in [-0.22, 0.22] as [CGFloat] {
            let r0 = projection.worldToScreen(TownWorldPoint(u: center.u - uSize * 0.85, v: center.v + railOffset, z: 0.5), camera: camera, viewportSize: viewportSize)
            let r1 = projection.worldToScreen(TownWorldPoint(u: center.u + uSize * 0.85, v: center.v + railOffset, z: 0.5), camera: camera, viewportSize: viewportSize)
            rails.move(to: r0)
            rails.addLine(to: r1)
        }
        context.stroke(rails, with: .color(palette.edgeSubtle), lineWidth: 1.0)

        // Minimalist vaulted transit canopy
        drawIsometricBox(
            center: center, sizeU: uSize, sizeV: vSize, zBottom: 0, zTop: wallHeight,
            in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
            palette: palette, strokeColor: strokeColor, strokeWidth: strokeWidth
        )
        drawIsometricBox(
            center: center, sizeU: uSize * 0.96, sizeV: vSize * 0.68, zBottom: wallHeight, zTop: wallHeight + roofHeight * 0.48,
            in: &context, viewportSize: viewportSize, camera: camera, projection: projection,
            palette: palette, strokeColor: strokeColor, strokeWidth: strokeWidth
        )

        // Subtle workspace accent strip along canopy roofline
        let s0 = projection.worldToScreen(TownWorldPoint(u: center.u - uSize * 0.42, v: center.v + vSize * 0.5, z: wallHeight - 3), camera: camera, viewportSize: viewportSize)
        let s1 = projection.worldToScreen(TownWorldPoint(u: center.u + uSize * 0.42, v: center.v + vSize * 0.5, z: wallHeight - 3), camera: camera, viewportSize: viewportSize)
        var strip = Path()
        strip.move(to: s0)
        strip.addLine(to: s1)
        context.stroke(strip, with: .color(palette.neutral), lineWidth: 1.5)
    }

    // MARK: Vector Helpers

    /// Static 2-stop radial gradient lantern halo (~0 KB offscreen texture cost, zero `CIGaussianBlur`).
    private static func drawStaticLanternGlow(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        color: Color,
        intensity: Double
    ) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(
            Path(ellipseIn: rect),
            with: .radialGradient(
                Gradient(colors: [color.opacity(intensity), color.opacity(0.0)]),
                center: center,
                startRadius: 0,
                endRadius: radius
            )
        )
    }

    private static func closedPath(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for pt in points.dropFirst() {
            path.addLine(to: pt)
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - AppKit Trackpad Scroll-Wheel Pan/Zoom + ProMotion `CADisplayLink` Bridge

/// Bridges native macOS trackpad scroll-wheel physics, pointer hover/drag, and `NSView.displayLink`
/// into `TownCameraEngine` while guaranteeing immediate teardown on tab switch.
private struct TownAppKitInteractionBridge: NSViewRepresentable {
    let cameraEngine: TownCameraEngine
    let onDistrictTap: (TownDistrictID) -> Void
    let onGroundTap: () -> Void

    func makeNSView(context: Context) -> TownInteractionNSView {
        let view = TownInteractionNSView()
        view.configure(
            cameraEngine: cameraEngine,
            onDistrictTap: onDistrictTap,
            onGroundTap: onGroundTap
        )
        return view
    }

    func updateNSView(_ nsView: TownInteractionNSView, context: Context) {
        nsView.configure(
            cameraEngine: cameraEngine,
            onDistrictTap: onDistrictTap,
            onGroundTap: onGroundTap
        )
    }

    static func dismantleNSView(_ nsView: TownInteractionNSView, coordinator: ()) {
        nsView.teardown()
    }
}

/// Weak-target trampoline preventing retain cycles with `CADisplayLink`.
@MainActor
private final class DisplayLinkTargetProxy: NSObject {
    private let callback: @MainActor (CADisplayLink) -> Void

    init(callback: @escaping @MainActor (CADisplayLink) -> Void) {
        self.callback = callback
    }

    @objc func handleDisplayLink(_ link: CADisplayLink) {
        callback(link)
    }
}

/// Concrete macOS 14+/26 `NSView.displayLink` driver conforming to `TownFramePacingDriver`.
/// Automatically adapts between 60 Hz external displays and 120 Hz ProMotion panels,
/// and invalidates cleanly the instant `stop()` is called (strict 0 FPS idle).
@MainActor
private final class AppKitDisplayLinkDriver: TownFramePacingDriver {
    private weak var hostView: NSView?
    private var displayLink: CADisplayLink?
    private var lastTimestamp: CFTimeInterval = 0
    private var frameHandler: (@MainActor (TimeInterval) -> Void)?

    var isRunning: Bool { displayLink != nil }

    var nominalFramesPerSecond: Int {
        let maxFPS = hostView?.window?.screen?.maximumFramesPerSecond ?? 60
        return max(60, maxFPS)
    }

    init(hostView: NSView) {
        self.hostView = hostView
    }

    func start(onFrame: @escaping @MainActor (TimeInterval) -> Void) {
        frameHandler = onFrame
        guard displayLink == nil, let hostView else { return }

        lastTimestamp = 0
        let proxy = DisplayLinkTargetProxy { [weak self] link in
            self?.tick(link)
        }
        let link = hostView.displayLink(target: proxy, selector: #selector(DisplayLinkTargetProxy.handleDisplayLink(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        lastTimestamp = 0
    }

    private func tick(_ link: CADisplayLink) {
        let dt: TimeInterval
        if lastTimestamp == 0 {
            dt = max(1.0 / 240.0, link.targetTimestamp - link.timestamp)
        } else {
            dt = max(1.0 / 240.0, link.timestamp - lastTimestamp)
        }
        lastTimestamp = link.timestamp
        frameHandler?(dt)
    }
}

/// Flipped `NSView` matching SwiftUI's top-left coordinate origin so hit-testing,
/// scroll-wheel panning, drag inertia, and cursor anchors stay 100% unified.
@MainActor
private final class TownInteractionNSView: NSView {
    private weak var cameraEngine: TownCameraEngine?
    private var onDistrictTap: ((TownDistrictID) -> Void)?
    private var onGroundTap: (() -> Void)?
    private var displayLinkDriver: AppKitDisplayLinkDriver?
    private var trackingArea: NSTrackingArea?

    private var dragOrigin: CGPoint?
    private var lastDragPoint: CGPoint?
    private var lastDragTimestamp: TimeInterval = 0
    private var dragVelocity: CGSize = .zero
    private var didExceedClickThreshold: Bool = false

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { false }

    func configure(
        cameraEngine: TownCameraEngine,
        onDistrictTap: @escaping (TownDistrictID) -> Void,
        onGroundTap: @escaping () -> Void
    ) {
        let engineChanged = (self.cameraEngine !== cameraEngine)
        self.cameraEngine = cameraEngine
        self.onDistrictTap = onDistrictTap
        self.onGroundTap = onGroundTap

        if displayLinkDriver == nil {
            displayLinkDriver = AppKitDisplayLinkDriver(hostView: self)
        }
        if engineChanged, let driver = displayLinkDriver {
            cameraEngine.backingScaleFactor = window?.backingScaleFactor ?? 2.0
            cameraEngine.attachFrameDriver(driver)
        }
    }

    func teardown() {
        displayLinkDriver?.stop()
        cameraEngine?.redrawController.detachDriver()
        if let trackingArea {
            removeTrackingArea(trackingArea)
            self.trackingArea = nil
        }
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil {
            teardown()
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, let cameraEngine else { return }
        cameraEngine.backingScaleFactor = window.backingScaleFactor
        if let driver = displayLinkDriver {
            cameraEngine.attachFrameDriver(driver)
        }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        if let scale = window?.backingScaleFactor {
            cameraEngine?.backingScaleFactor = scale
            cameraEngine?.notifyViewportResized()
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    // MARK: Scroll-Wheel Pan (Trackpad) & Cursor-Anchored Zoom (⌘/⌥ or Discrete Wheel)

    override func scrollWheel(with event: NSEvent) {
        guard let cameraEngine else {
            super.scrollWheel(with: event)
            return
        }

        let localPoint = convert(event.locationInWindow, from: nil)
        let zoomModifierHeld = event.modifierFlags.contains(.command) || event.modifierFlags.contains(.option)

        if zoomModifierHeld || !event.hasPreciseScrollingDeltas {
            let scaledDelta = event.hasPreciseScrollingDeltas
                ? event.scrollingDeltaY
                : event.scrollingDeltaY * 14.0
            cameraEngine.applyWheelZoom(
                scrollDeltaY: scaledDelta,
                anchorScreen: localPoint,
                viewportSize: bounds.size
            )
            return
        }

        let isMomentum = !event.momentumPhase.isEmpty
        let phase = mapScrollPhase(isMomentum ? event.momentumPhase : event.phase)
        cameraEngine.applyPan(
            screenDelta: CGSize(width: event.scrollingDeltaX, height: event.scrollingDeltaY),
            phase: phase,
            isSystemMomentum: isMomentum
        )
    }

    // MARK: Pointer Hover, Click-to-Focus & Click-Drag Pan

    override func mouseMoved(with event: NSEvent) {
        guard let cameraEngine else { return }
        let localPoint = convert(event.locationInWindow, from: nil)
        let hovered = cameraEngine.updateHover(screenPoint: localPoint, viewportSize: bounds.size)
        if hovered != nil {
            NSCursor.pointingHand.set()
        } else {
            NSCursor.arrow.set()
        }
    }

    override func mouseExited(with event: NSEvent) {
        cameraEngine?.updateHover(screenPoint: nil, viewportSize: bounds.size)
        NSCursor.arrow.set()
    }

    override func mouseDown(with event: NSEvent) {
        let localPoint = convert(event.locationInWindow, from: nil)
        dragOrigin = localPoint
        lastDragPoint = localPoint
        lastDragTimestamp = event.timestamp
        dragVelocity = .zero
        didExceedClickThreshold = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let cameraEngine, let origin = dragOrigin, let previous = lastDragPoint else { return }
        let current = convert(event.locationInWindow, from: nil)

        if !didExceedClickThreshold && hypot(current.x - origin.x, current.y - origin.y) > 4.0 {
            didExceedClickThreshold = true
            NSCursor.closedHand.set()
            cameraEngine.applyPan(screenDelta: .zero, phase: .began)
        }

        if didExceedClickThreshold {
            let dx = current.x - previous.x
            let dy = current.y - previous.y
            let dt = max(1.0 / 240.0, event.timestamp - lastDragTimestamp)
            dragVelocity = CGSize(
                width: dragVelocity.width * 0.35 + (dx / dt) * 0.65,
                height: dragVelocity.height * 0.35 + (dy / dt) * 0.65
            )
            cameraEngine.applyPan(
                screenDelta: CGSize(width: dx, height: dy),
                phase: .changed
            )
        }

        lastDragPoint = current
        lastDragTimestamp = event.timestamp
    }

    override func mouseUp(with event: NSEvent) {
        defer {
            dragOrigin = nil
            lastDragPoint = nil
            didExceedClickThreshold = false
        }
        guard let cameraEngine else { return }

        if didExceedClickThreshold {
            NSCursor.arrow.set()
            cameraEngine.applyPan(
                screenDelta: .zero,
                phase: .ended,
                isSystemMomentum: false,
                estimatedScreenVelocity: dragVelocity
            )
            return
        }

        let localPoint = convert(event.locationInWindow, from: nil)
        if let district = cameraEngine.hitTestDistrict(at: localPoint, viewportSize: bounds.size) {
            onDistrictTap?(district)
        } else {
            onGroundTap?()
        }
    }

    private func mapScrollPhase(_ phase: NSEvent.Phase) -> TownGesturePhase {
        if phase.contains(.began) || phase.contains(.mayBegin) { return .began }
        if phase.contains(.ended) { return .ended }
        if phase.contains(.cancelled) { return .cancelled }
        return .changed
    }
}
