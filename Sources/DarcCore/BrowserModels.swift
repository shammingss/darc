// BrowserModels.swift
// DarcCore — Pure Swift 6 models for workspaces, tabs, folders, archive, history, downloads,
// session persistence, and WKContentRuleList allowlist compilation.

import Foundation

public struct WorkspaceModel: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var symbolName: String
    public var accentHex: String
    public var isolateCookies: Bool
    public var dataStoreUUID: UUID

    public init(
        id: UUID = UUID(),
        name: String,
        symbolName: String = "square.stack",
        accentHex: String = "#7BA4FF",
        isolateCookies: Bool = false,
        dataStoreUUID: UUID = UUID()
    ) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.accentHex = accentHex
        self.isolateCookies = isolateCookies
        self.dataStoreUUID = dataStoreUUID
    }

    public static let defaultWorkspaces: [WorkspaceModel] = [
        WorkspaceModel(name: "Personal", symbolName: "house", accentHex: "#7BA4FF", isolateCookies: false),
        WorkspaceModel(name: "Studio", symbolName: "sparkles", accentHex: "#9D8CFF", isolateCookies: false),
        WorkspaceModel(name: "Work", symbolName: "briefcase", accentHex: "#52B8C7", isolateCookies: true),
        WorkspaceModel(name: "Research", symbolName: "book", accentHex: "#8892A6", isolateCookies: false)
    ]
}

public struct TabFolderModel: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var workspaceID: UUID
    public var name: String
    public var isCollapsed: Bool

    public init(id: UUID = UUID(), workspaceID: UUID, name: String, isCollapsed: Bool = false) {
        self.id = id
        self.workspaceID = workspaceID
        self.name = name
        self.isCollapsed = isCollapsed
    }
}

public struct BrowserTabModel: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var workspaceID: UUID
    public var folderID: UUID?
    public var title: String
    public var urlString: String
    public var isPinned: Bool
    public var isPrivate: Bool
    public var isSleeping: Bool
    public var isPlayingAudio: Bool
    public var lastActiveAt: Date
    public var pageZoom: Double

    public init(
        id: UUID = UUID(),
        workspaceID: UUID,
        folderID: UUID? = nil,
        title: String,
        urlString: String,
        isPinned: Bool = false,
        isPrivate: Bool = false,
        isSleeping: Bool = false,
        isPlayingAudio: Bool = false,
        lastActiveAt: Date = Date(),
        pageZoom: Double = 1.0
    ) {
        self.id = id
        self.workspaceID = workspaceID
        self.folderID = folderID
        self.title = title
        self.urlString = urlString
        self.isPinned = isPinned
        self.isPrivate = isPrivate
        self.isSleeping = isSleeping
        self.isPlayingAudio = isPlayingAudio
        self.lastActiveAt = lastActiveAt
        self.pageZoom = pageZoom
    }

    public var url: URL? {
        URL(string: urlString)
    }

    public var hostLabel: String {
        url?.host?.replacingOccurrences(of: "www.", with: "") ?? urlString
    }
}

public struct ArchivedTabModel: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var workspaceID: UUID
    public var title: String
    public var urlString: String
    public var archivedAt: Date

    public init(id: UUID = UUID(), workspaceID: UUID, title: String, urlString: String, archivedAt: Date = Date()) {
        self.id = id
        self.workspaceID = workspaceID
        self.title = title
        self.urlString = urlString
        self.archivedAt = archivedAt
    }
}

public struct HistoryEntryModel: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    public var urlString: String
    public var visitedAt: Date

    public init(id: UUID = UUID(), title: String, urlString: String, visitedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.urlString = urlString
        self.visitedAt = visitedAt
    }
}

public struct DownloadItemModel: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var filename: String
    public var sourceURLString: String
    public var destinationPath: String?
    public var status: String
    public var startedAt: Date

    public init(
        id: UUID = UUID(),
        filename: String,
        sourceURLString: String,
        destinationPath: String? = nil,
        status: String = "Downloading",
        startedAt: Date = Date()
    ) {
        self.id = id
        self.filename = filename
        self.sourceURLString = sourceURLString
        self.destinationPath = destinationPath
        self.status = status
        self.startedAt = startedAt
    }
}

public struct SessionSnapshot: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var workspaces: [WorkspaceModel]
    public var activeWorkspaceID: UUID
    public var folders: [TabFolderModel]
    public var tabs: [BrowserTabModel]
    public var archivedTabs: [ArchivedTabModel]
    public var history: [HistoryEntryModel]
    public var activeTabID: UUID?
    public var isTownHomepageActive: Bool

    public init(
        schemaVersion: Int = 1,
        workspaces: [WorkspaceModel],
        activeWorkspaceID: UUID,
        folders: [TabFolderModel] = [],
        tabs: [BrowserTabModel] = [],
        archivedTabs: [ArchivedTabModel] = [],
        history: [HistoryEntryModel] = [],
        activeTabID: UUID? = nil,
        isTownHomepageActive: Bool = true
    ) {
        self.schemaVersion = schemaVersion
        self.workspaces = workspaces
        self.activeWorkspaceID = activeWorkspaceID
        self.folders = folders
        self.tabs = tabs
        self.archivedTabs = archivedTabs
        self.history = history
        self.activeTabID = activeTabID
        self.isTownHomepageActive = isTownHomepageActive
    }
}

// MARK: - Content Blocker Rule Builder

public enum ContentBlockerRuleBuilder {
    /// Merges the base offline WebKit content blocker JSON array with user allowlist domains
    /// using WebKit's `ignore-previous-rules` action for `top-url` matching.
    public static func buildRulesJSON(baseRulesJSON: String, allowlistDomains: [String]) -> String {
        let normalizedDomains = allowlistDomains
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
        guard !normalizedDomains.isEmpty,
              let baseData = baseRulesJSON.data(using: .utf8),
              var array = (try? JSONSerialization.jsonObject(with: baseData)) as? [[String: Any]]
        else {
            return baseRulesJSON
        }

        for domain in normalizedDomains {
            let escaped = NSRegularExpression.escapedPattern(for: domain)
            let rule: [String: Any] = [
                "trigger": [
                    "url-filter": ".*",
                    "if-top-url": ["^https?://([^/]+\\.)?\(escaped)(/|$)"]
                ],
                "action": [
                    "type": "ignore-previous-rules"
                ]
            ]
            array.append(rule)
        }

        guard let outData = try? JSONSerialization.data(withJSONObject: array, options: []),
              let outString = String(data: outData, encoding: .utf8)
        else {
            return baseRulesJSON
        }
        return outString
    }
}
