// ConfigFileStore.swift
// DarcCore — Manages live-editable ~/.config/darc/ directory, first-launch seeding,
// atomic 0600 saves, inode-safe DispatchSource hot-reload watcher, and drop-in CSS/JS discovery.

import Darwin
import Foundation

// MARK: - Drop-In Styles & Scripts Bundle

public struct DropInInjectionBundle: Sendable, Equatable {
    public let globalCSS: [String]
    public let domainCSS: [String: [String]]
    public let globalJS: [String]
    public let domainJS: [String: [String]]

    public init(
        globalCSS: [String] = [],
        domainCSS: [String: [String]] = [:],
        globalJS: [String] = [],
        domainJS: [String: [String]] = [:]
    ) {
        self.globalCSS = globalCSS
        self.domainCSS = domainCSS
        self.globalJS = globalJS
        self.domainJS = domainJS
    }

    public static let empty = DropInInjectionBundle()

    public func cssSnippets(for host: String?) -> [String] {
        var result = globalCSS
        guard let host = host?.lowercased() else { return result }
        for (domain, snippets) in domainCSS where host == domain || host.hasSuffix("." + domain) {
            result.append(contentsOf: snippets)
        }
        return result
    }

    public func jsSnippets(for host: String?) -> [String] {
        var result = globalJS
        guard let host = host?.lowercased() else { return result }
        for (domain, snippets) in domainJS where host == domain || host.hasSuffix("." + domain) {
            result.append(contentsOf: snippets)
        }
        return result
    }
}

// MARK: - Config File Store Events

public enum ConfigWatchEvent: Sendable {
    case configChanged
    case townDataChanged
    case presetsChanged
    case injectionsChanged
    case customSVGsChanged
}

// MARK: - Live Config File Store (~/.config/darc/)

public final class ConfigFileStore: @unchecked Sendable {
    public let rootURL: URL
    public let configFileURL: URL
    public let townFileURL: URL
    public let sessionFileURL: URL
    public let presetsDirectoryURL: URL
    public let stylesDirectoryURL: URL
    public let scriptsDirectoryURL: URL
    public let svgDirectoryURL: URL

    private let ioQueue = DispatchQueue(label: "dev.darc.config-store", qos: .utility)
    private let stateLock = NSLock()
    private var watchers: [DispatchSourceFileSystemObject] = []
    private var pendingDebounce: DispatchWorkItem?
    private var lastWriteTimestamp: Date = .distantPast

    private func recordWriteTimestamp() {
        stateLock.lock()
        lastWriteTimestamp = Date()
        stateLock.unlock()
    }

    private func shouldIgnoreRecentSelfWrite() -> Bool {
        stateLock.lock()
        let recent = Date().timeIntervalSince(lastWriteTimestamp) < 0.3
        stateLock.unlock()
        return recent
    }

    public init(rootURL: URL? = nil) {
        let base = rootURL ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config", isDirectory: true)
            .appendingPathComponent("darc", isDirectory: true)
        self.rootURL = base
        self.configFileURL = base.appendingPathComponent("config.json")
        self.townFileURL = base.appendingPathComponent("town.json")
        self.sessionFileURL = base.appendingPathComponent("session.json")
        self.presetsDirectoryURL = base.appendingPathComponent("presets", isDirectory: true)
        self.stylesDirectoryURL = base.appendingPathComponent("styles", isDirectory: true)
        self.scriptsDirectoryURL = base.appendingPathComponent("scripts", isDirectory: true)
        self.svgDirectoryURL = base
            .appendingPathComponent("assets", isDirectory: true)
            .appendingPathComponent("svg", isDirectory: true)
    }

    /// Creates ~/.config/darc/ layout and seeds defaults + bundled presets/SVGs if missing.
    public func ensureSeeded(bundledPresetsURL: URL?, bundledSVGsURL: URL?) {
        let fm = FileManager.default
        let dirs = [rootURL, presetsDirectoryURL, stylesDirectoryURL, scriptsDirectoryURL, svgDirectoryURL]
        for dir in dirs {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        if !fm.fileExists(atPath: configFileURL.path) {
            saveConfig(DarcConfig())
        }
        if !fm.fileExists(atPath: townFileURL.path) {
            saveTownData(TownPersistedData())
        }

        copyMissingFiles(from: bundledPresetsURL, to: presetsDirectoryURL, matchingExtension: "json")
        copyMissingFiles(from: bundledSVGsURL, to: svgDirectoryURL, matchingExtension: "svg")

        let sampleCSS = stylesDirectoryURL.appendingPathComponent("README.css")
        if !fm.fileExists(atPath: sampleCSS.path) {
            let note = "/* Drop global.css or domain.com.css here to hot-inject custom styles into pages. */\n"
            try? note.write(to: sampleCSS, atomically: true, encoding: .utf8)
        }
        let sampleJS = scriptsDirectoryURL.appendingPathComponent("README.js")
        if !fm.fileExists(atPath: sampleJS.path) {
            let note = "// Drop global.js or domain.com.js here to hot-inject user scripts into pages.\n"
            try? note.write(to: sampleJS, atomically: true, encoding: .utf8)
        }
    }

    // MARK: Load & Atomic Save

    public func loadConfig() -> DarcConfig {
        loadConfigWithMigrationStatus().config
    }

    public func loadConfigWithMigrationStatus() -> (config: DarcConfig, migratedFromV1: Bool) {
        guard let data = try? Data(contentsOf: configFileURL) else {
            return (DarcConfig(), false)
        }
        let decoder = JSONDecoder()
        guard var decoded = try? decoder.decode(DarcConfig.self, from: data) else {
            return (DarcConfig(), false)
        }
        if decoded.schemaVersion < 2 {
            decoded.chrome.sidebarAutoHide = true
            if decoded.chrome.sidebarWidthExpanded == 224 {
                decoded.chrome.sidebarWidthExpanded = 240
            }
            if decoded.chrome.cornerRadius == 16 {
                decoded.chrome.cornerRadius = 18
            }
            if decoded.chrome.sidebarFontFamily.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                decoded.chrome.sidebarFontFamily = "Avenir Next"
            }
            decoded.schemaVersion = 2
            saveConfig(decoded)
            return (decoded, true)
        }
        return (decoded, false)
    }

    public func saveConfig(_ config: DarcConfig) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(config) else { return }
        writeAtomic(data, to: configFileURL, restrictivePermissions: false)
    }

    public func loadTownData() -> TownPersistedData {
        guard let data = try? Data(contentsOf: townFileURL) else {
            return TownPersistedData()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(TownPersistedData.self, from: data)) ?? TownPersistedData()
    }

    public func saveTownData(_ dataModel: TownPersistedData) {
        var copy = dataModel
        copy.updatedAt = Date()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(copy) else { return }
        writeAtomic(data, to: townFileURL, restrictivePermissions: true)
    }

    public func loadSession() -> SessionSnapshot? {
        guard let data = try? Data(contentsOf: sessionFileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(SessionSnapshot.self, from: data)
    }

    public func saveSession(_ snapshot: SessionSnapshot) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }
        writeAtomic(data, to: sessionFileURL, restrictivePermissions: true)
    }

    public func loadPresets(bundledPresetsURL: URL?) -> [ThemePresetDocument] {
        var byID: [String: ThemePresetDocument] = [:]
        let decoder = JSONDecoder()

        for directory in [bundledPresetsURL, presetsDirectoryURL].compactMap({ $0 }) {
            guard let entries = try? FileManager.default.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil
            ) else { continue }

            for fileURL in entries where fileURL.pathExtension.lowercased() == "json" {
                guard let data = try? Data(contentsOf: fileURL),
                      let preset = try? decoder.decode(ThemePresetDocument.self, from: data)
                else { continue }
                // User files in ~/.config/darc/presets/ override bundled presets with matching id.
                byID[preset.id] = preset
            }
        }

        let order = ["obsidian-dusk", "warm-paper-blueprint", "midnight-blueprint", "moss-monolith"]
        return byID.values.sorted { lhs, rhs in
            let lIdx = order.firstIndex(of: lhs.id) ?? Int.max
            let rIdx = order.firstIndex(of: rhs.id) ?? Int.max
            if lIdx != rIdx { return lIdx < rIdx }
            return lhs.name < rhs.name
        }
    }

    public func loadInjections() -> DropInInjectionBundle {
        let (globalCSS, domainCSS) = scanInjectionFolder(stylesDirectoryURL, fileExtension: "css")
        let (globalJS, domainJS) = scanInjectionFolder(scriptsDirectoryURL, fileExtension: "js")
        return DropInInjectionBundle(
            globalCSS: globalCSS,
            domainCSS: domainCSS,
            globalJS: globalJS,
            domainJS: domainJS
        )
    }

    public func loadCustomSVGs() -> [String: ParsedSVGDocument] {
        var documents: [String: ParsedSVGDocument] = [:]
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: svgDirectoryURL,
            includingPropertiesForKeys: nil
        ) else { return documents }

        for url in entries where url.pathExtension.lowercased() == "svg" {
            let key = url.deletingPathExtension().lastPathComponent.lowercased()
            if let doc = try? SVGPathLoader.load(from: url) {
                documents[key] = doc
            }
        }
        return documents
    }

    // MARK: Inode-Safe Directory Watcher (Hot Reload Without Recompile)

    public func startWatching(onEvent: @escaping @Sendable ([ConfigWatchEvent]) -> Void) {
        stopWatching()
        let targets: [(URL, ConfigWatchEvent)] = [
            (rootURL, .configChanged),
            (presetsDirectoryURL, .presetsChanged),
            (stylesDirectoryURL, .injectionsChanged),
            (scriptsDirectoryURL, .injectionsChanged),
            (svgDirectoryURL, .customSVGsChanged)
        ]

        for (dirURL, eventKind) in targets {
            let fd = open(dirURL.path, O_EVTONLY)
            guard fd >= 0 else { continue }
            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd,
                eventMask: [.write, .rename, .delete, .extend],
                queue: ioQueue
            )
            source.setEventHandler { [weak self] in
                guard let self else { return }
                // Ignore self-triggered writes within 300ms to prevent reload loops.
                if self.shouldIgnoreRecentSelfWrite() {
                    return
                }
                self.pendingDebounce?.cancel()
                let work = DispatchWorkItem {
                    let events: [ConfigWatchEvent] = eventKind == .configChanged
                        ? [.configChanged, .townDataChanged]
                        : [eventKind]
                    onEvent(events)
                }
                self.pendingDebounce = work
                self.ioQueue.asyncAfter(deadline: .now() + 0.18, execute: work)
            }
            source.setCancelHandler {
                close(fd)
            }
            source.resume()
            watchers.append(source)
        }
    }

    public func stopWatching() {
        pendingDebounce?.cancel()
        pendingDebounce = nil
        for source in watchers {
            source.cancel()
        }
        watchers.removeAll()
    }

    deinit {
        stopWatching()
    }

    // MARK: Private Helpers

    private func writeAtomic(_ data: Data, to url: URL, restrictivePermissions: Bool) {
        recordWriteTimestamp()
        do {
            try data.write(to: url, options: .atomic)
            if restrictivePermissions {
                try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            }
        } catch {
            // Silently fail on read-only paths; state remains in memory.
        }
    }

    private func copyMissingFiles(from sourceDir: URL?, to destinationDir: URL, matchingExtension ext: String) {
        guard let sourceDir,
              let entries = try? FileManager.default.contentsOfDirectory(
                at: sourceDir,
                includingPropertiesForKeys: nil
              )
        else { return }

        let fm = FileManager.default
        for src in entries where src.pathExtension.lowercased() == ext {
            let dst = destinationDir.appendingPathComponent(src.lastPathComponent)
            if !fm.fileExists(atPath: dst.path) {
                try? fm.copyItem(at: src, to: dst)
            }
        }
    }

    private func scanInjectionFolder(_ directory: URL, fileExtension: String) -> ([String], [String: [String]]) {
        var globals: [String] = []
        var byDomain: [String: [String]] = [:]
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        ) else { return (globals, byDomain) }

        for url in entries where url.pathExtension.lowercased() == fileExtension {
            let stem = url.deletingPathExtension().lastPathComponent.lowercased()
            if stem == "readme" { continue }
            guard let content = try? String(contentsOf: url, encoding: .utf8),
                  !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { continue }
            if stem == "global" {
                globals.append(content)
            } else {
                byDomain[stem, default: []].append(content)
            }
        }
        return (globals, byDomain)
    }
}
