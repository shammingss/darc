// TownDataModels.swift
// DarcCore — Persisted ~/.config/darc/town.json schema, Pantry natural-language parser,
// and unified Command Bar intent parser (Google Search default, +capture, @district, >cmd).

import Foundation

// MARK: - Persisted Town Data (~/.config/darc/town.json)

public struct PersistedPantryItem: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var daysRemaining: Int
    public var categoryLabel: String
    public var recurrenceDays: Int?
    public var urlString: String?

    public init(
        id: UUID = UUID(),
        name: String,
        daysRemaining: Int,
        categoryLabel: String = "Fridge",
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
}

public struct PersistedFocusItem: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    public var isDone: Bool

    public init(id: UUID = UUID(), title: String, isDone: Bool = false) {
        self.id = id
        self.title = title
        self.isDone = isDone
    }
}

public struct PersistedInboxItem: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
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

public struct PersistedHabitItem: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    public var isCompletedToday: Bool

    public init(id: UUID = UUID(), title: String, isCompletedToday: Bool = false) {
        self.id = id
        self.title = title
        self.isCompletedToday = isCompletedToday
    }
}

public struct PersistedCalendarNote: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var timeLabel: String
    public var title: String
    public var minutesUntilStart: Int
    public var meetingURLString: String?

    public init(
        id: UUID = UUID(),
        timeLabel: String,
        title: String,
        minutesUntilStart: Int,
        meetingURLString: String? = nil
    ) {
        self.id = id
        self.timeLabel = timeLabel
        self.title = title
        self.minutesUntilStart = minutesUntilStart
        self.meetingURLString = meetingURLString
    }
}

public struct TownPersistedData: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var pantryItems: [PersistedPantryItem]
    public var topThreeFocus: [PersistedFocusItem]
    public var parkingLot: [PersistedFocusItem]
    public var inboxItems: [PersistedInboxItem]
    public var habits: [PersistedHabitItem]
    public var customCalendarNotes: [PersistedCalendarNote]
    public var updatedAt: Date

    public init(
        schemaVersion: Int = 1,
        pantryItems: [PersistedPantryItem] = TownPersistedData.samplePantry,
        topThreeFocus: [PersistedFocusItem] = TownPersistedData.sampleFocus,
        parkingLot: [PersistedFocusItem] = [],
        inboxItems: [PersistedInboxItem] = [],
        habits: [PersistedHabitItem] = TownPersistedData.sampleHabits,
        customCalendarNotes: [PersistedCalendarNote] = TownPersistedData.sampleCalendar,
        updatedAt: Date = Date()
    ) {
        self.schemaVersion = schemaVersion
        self.pantryItems = pantryItems
        self.topThreeFocus = topThreeFocus
        self.parkingLot = parkingLot
        self.inboxItems = inboxItems
        self.habits = habits
        self.customCalendarNotes = customCalendarNotes
        self.updatedAt = updatedAt
    }

    public static let samplePantry: [PersistedPantryItem] = [
        PersistedPantryItem(name: "Oat Milk", daysRemaining: 2, categoryLabel: "Fridge"),
        PersistedPantryItem(name: "Domain Renewal", daysRemaining: 5, categoryLabel: "Digital", recurrenceDays: 365, urlString: "https://dash.cloudflare.com"),
        PersistedPantryItem(name: "Coffee Beans", daysRemaining: 14, categoryLabel: "Pantry"),
        PersistedPantryItem(name: "Passport", daysRemaining: 45, categoryLabel: "Document")
    ]

    public static let sampleFocus: [PersistedFocusItem] = [
        PersistedFocusItem(title: "Finalize Darc Town Canvas vector paths", isDone: true),
        PersistedFocusItem(title: "Benchmark WKWebView hibernation on Tahoe", isDone: true),
        PersistedFocusItem(title: "Renew passport photos & book slot", isDone: false)
    ]

    public static let sampleHabits: [PersistedHabitItem] = [
        PersistedHabitItem(title: "Morning sunlight & 20m walk", isCompletedToday: true),
        PersistedHabitItem(title: "Vitamin D + hydration", isCompletedToday: true),
        PersistedHabitItem(title: "Zero-distraction deep block", isCompletedToday: true),
        PersistedHabitItem(title: "30m evening reading", isCompletedToday: false)
    ]

    public static let sampleCalendar: [PersistedCalendarNote] = [
        PersistedCalendarNote(timeLabel: "14:30", title: "Design Review", minutesUntilStart: 18),
        PersistedCalendarNote(timeLabel: "17:00", title: "Grocery Pickup", minutesUntilStart: 168)
    ]
}

// MARK: - Pantry 1-Line Natural Language Quick-Add Parser

public struct ParsedPantryEntry: Sendable, Equatable {
    public let name: String
    public let daysRemaining: Int
    public let categoryLabel: String
    public let recurrenceDays: Int?

    public init(name: String, daysRemaining: Int, categoryLabel: String, recurrenceDays: Int? = nil) {
        self.name = name
        self.daysRemaining = daysRemaining
        self.categoryLabel = categoryLabel
        self.recurrenceDays = recurrenceDays
    }
}

public enum PantryQuickAddParser {
    /// Parses compact natural-language inputs such as:
    /// - `"milk 4d"`
    /// - `"oat milk 3d #fridge"`
    /// - `"adobe trial 12d #sub"`
    /// - `"passport 2027-05-01 #doc"`
    /// - `"water filter every 60d"`
    /// - `"coffee beans 2w"`
    public static func parse(_ rawInput: String, now: Date = Date(), calendar: Calendar = .current) -> ParsedPantryEntry? {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let tokens = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !tokens.isEmpty else { return nil }

        var nameTokens: [String] = []
        var parsedDays: Int?
        var recurrenceDays: Int?
        var explicitCategory: String?

        let isoFormatter = DateFormatter()
        isoFormatter.calendar = calendar
        isoFormatter.locale = Locale(identifier: "en_US_POSIX")
        isoFormatter.timeZone = calendar.timeZone
        isoFormatter.dateFormat = "yyyy-MM-dd"

        var i = 0
        while i < tokens.count {
            let token = tokens[i]
            let lower = token.lowercased()

            // Category hashtag
            if lower.hasPrefix("#"), lower.count > 1 {
                explicitCategory = mapCategoryTag(String(lower.dropFirst()))
                i += 1
                continue
            }

            // Recurrence: "every 60d" / "every 2w" / "every 1m"
            if lower == "every", i + 1 < tokens.count, let duration = parseRelativeDays(tokens[i + 1]) {
                recurrenceDays = duration
                if parsedDays == nil {
                    parsedDays = duration
                }
                i += 2
                continue
            }

            // Shorthand recurrence: "~60d"
            if lower.hasPrefix("~"), let duration = parseRelativeDays(String(lower.dropFirst())) {
                recurrenceDays = duration
                if parsedDays == nil {
                    parsedDays = duration
                }
                i += 1
                continue
            }

            // ISO absolute date: YYYY-MM-DD
            if token.count == 10, let targetDate = isoFormatter.date(from: token) {
                let startToday = calendar.startOfDay(for: now)
                let startTarget = calendar.startOfDay(for: targetDate)
                parsedDays = calendar.dateComponents([.day], from: startToday, to: startTarget).day ?? 0
                i += 1
                continue
            }

            // Relative duration: 4d, 2w, 3m
            if let duration = parseRelativeDays(lower) {
                parsedDays = duration
                i += 1
                continue
            }

            nameTokens.append(token)
            i += 1
        }

        let name = nameTokens.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }

        let finalCategory = explicitCategory ?? inferCategory(from: name)
        return ParsedPantryEntry(
            name: name,
            daysRemaining: parsedDays ?? 7,
            categoryLabel: finalCategory,
            recurrenceDays: recurrenceDays
        )
    }

    private static func parseRelativeDays(_ token: String) -> Int? {
        let lower = token.lowercased()
        guard lower.count >= 2 else { return nil }
        let suffix = lower.last!
        let numberPart = String(lower.dropLast())
        guard let value = Int(numberPart), value >= -3650, value <= 36500 else { return nil }
        switch suffix {
        case "d": return value
        case "w": return value * 7
        case "m": return value * 30
        case "y": return value * 365
        default: return nil
        }
    }

    private static func mapCategoryTag(_ tag: String) -> String {
        switch tag {
        case "fridge", "food", "fresh", "perishable": return "Fridge"
        case "med", "meds", "medicine", "health", "rx": return "Medicine"
        case "doc", "docs", "document", "id": return "Document"
        case "warranty", "return", "receipt": return "Warranty"
        case "sub", "subs", "trial", "digital", "domain", "renewal": return "Digital"
        case "pantry", "home": return "Pantry"
        default: return tag.prefix(1).uppercased() + tag.dropFirst()
        }
    }

    private static func inferCategory(from name: String) -> String {
        let lower = name.lowercased()
        if ["trial", "domain", "subscription", "adobe", "figma", "hosting", "ssl", "netflix", "spotify", "icloud"].contains(where: lower.contains) {
            return "Digital"
        }
        if ["passport", "license", "visa", "insurance", "id card", "registration"].contains(where: lower.contains) {
            return "Document"
        }
        if ["vitamin", "med", "prescription", "inhaler", "ibuprofen", "sunscreen", "contact"].contains(where: lower.contains) {
            return "Medicine"
        }
        if ["warranty", "return", "receipt"].contains(where: lower.contains) {
            return "Warranty"
        }
        if ["milk", "spinach", "berry", "yogurt", "bread", "cheese", "egg", "chicken", "avocado"].contains(where: lower.contains) {
            return "Fridge"
        }
        return "Quick"
    }
}

// MARK: - Unified Command Bar Grammar

public enum DarcCommandAction: String, Sendable, Equatable {
    case sleepAllTabs
    case openStudio
    case toggleMinimalText
    case toggleSplitView
    case togglePeekMode
    case openTownHomepage
}

public enum CommandBarIntent: Sendable, Equatable {
    case empty
    case addExpiry(raw: String, parsed: ParsedPantryEntry?)
    case addFocus(title: String)
    case addNote(text: String)
    case jumpDistrict(district: TownDistrictID)
    case runCommand(DarcCommandAction)
    case navigateURL(URL)
    case searchGoogle(query: String, url: URL)
}

public enum CommandBarParser {
    public static func parse(
        _ rawInput: String,
        searchEngine: SearchEngineConfig = SearchEngineConfig()
    ) -> CommandBarIntent {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }

        let lower = trimmed.lowercased()

        // Inline captures from anywhere in Darc
        if lower.hasPrefix("+exp ") {
            let body = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            return .addExpiry(raw: body, parsed: PantryQuickAddParser.parse(body))
        }
        if lower.hasPrefix("+todo ") {
            let body = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            return .addFocus(title: body)
        }
        if lower.hasPrefix("+note ") {
            let body = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            return .addNote(text: body)
        }

        // Town district jumps (@pantry, @calendar, @focus, @inbox, @habits, @station)
        if lower.hasPrefix("@") {
            let alias = String(lower.dropFirst()).trimmingCharacters(in: .whitespaces)
            if let district = matchDistrictAlias(alias) {
                return .jumpDistrict(district: district)
            }
        }

        // Quick browser commands (>sleep, >studio, >minimal, >split, >peek, >town)
        if lower.hasPrefix(">") {
            let cmd = String(lower.dropFirst()).trimmingCharacters(in: .whitespaces)
            if let action = matchCommand(cmd) {
                return .runCommand(action)
            }
        }

        // Direct URL detection
        if let url = parseDirectURL(trimmed) {
            return .navigateURL(url)
        }

        // Default: Google Search (or bang template)
        let fallbackURL = searchEngine.searchURL(for: trimmed)
            ?? URL(string: "https://www.google.com")!
        return .searchGoogle(query: trimmed, url: fallbackURL)
    }

    private static func matchDistrictAlias(_ alias: String) -> TownDistrictID? {
        switch alias {
        case "clocktower", "calendar", "cal", "schedule", "events":
            return .clocktowerPlaza
        case "pantry", "vault", "expiry", "exp", "inventory":
            return .pantryVault
        case "town-hall", "townhall", "hall", "focus", "top3", "todo":
            return .townHall
        case "post-office", "postoffice", "post", "inbox", "notes":
            return .postOffice
        case "greenhouse", "habits", "habit", "energy":
            return .greenhouse
        case "central-station", "station", "workspaces", "home", "search":
            return .centralStation
        default:
            return TownDistrictID.allCases.first { $0.rawValue.hasPrefix(alias) && !alias.isEmpty }
        }
    }

    private static func matchCommand(_ command: String) -> DarcCommandAction? {
        if command.hasPrefix("sleep") || command.hasPrefix("hibernate") { return .sleepAllTabs }
        if command.hasPrefix("studio") || command.hasPrefix("theme") || command.hasPrefix("settings") { return .openStudio }
        if command.hasPrefix("minimal") || command.hasPrefix("text") || command.hasPrefix("mode") { return .toggleMinimalText }
        if command.hasPrefix("split") { return .toggleSplitView }
        if command.hasPrefix("peek") { return .togglePeekMode }
        if command.hasPrefix("town") || command.hasPrefix("home") { return .openTownHomepage }
        return nil
    }

    private static func parseDirectURL(_ text: String) -> URL? {
        guard !text.contains(" ") else { return nil }
        if text.hasPrefix("http://") || text.hasPrefix("https://") {
            return URL(string: text)
        }
        if text == "localhost" || text.hasPrefix("localhost:") {
            return URL(string: "http://" + text)
        }
        // Check for host.tld pattern (avoid turning "v1.2" or bare words into URLs)
        let hostPart = text.split(separator: "/").first.map(String.init) ?? text
        let dotParts = hostPart.split(separator: ".")
        guard dotParts.count >= 2,
              let tld = dotParts.last,
              tld.count >= 2,
              tld.allSatisfy({ $0.isLetter })
        else {
            return nil
        }
        return URL(string: "https://" + text)
    }
}
