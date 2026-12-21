// WebKitCoordinator.swift
// DarcApp — Manages WKWebsiteDataStore isolation, native WKContentRuleList compilation,
// drop-in CSS/JS WKUserScript injection, and WKWebView configuration factory.

import DarcCore
import Foundation
@preconcurrency import WebKit

@MainActor
public final class WebKitCoordinator {
    private var compiledRuleList: WKContentRuleList?
    private var compiledRuleKey: String = ""
    private var dataStoreCache: [UUID: WKWebsiteDataStore] = [:]
    private let ruleListIdentifier = "dev.darc.content-blocker"

    public init() {}

    public func resolveDataStore(for workspace: WorkspaceModel?, isPrivate: Bool) -> WKWebsiteDataStore {
        if isPrivate {
            return .nonPersistent()
        }
        guard let workspace, workspace.isolateCookies else {
            return .default()
        }
        if let cached = dataStoreCache[workspace.dataStoreUUID] {
            return cached
        }
        let store = WKWebsiteDataStore(forIdentifier: workspace.dataStoreUUID)
        dataStoreCache[workspace.dataStoreUUID] = store
        return store
    }

    public func compileContentBlocker(
        enabled: Bool,
        allowlist: [String],
        bundledRulesURL: URL?
    ) async -> WKContentRuleList? {
        guard enabled else {
            compiledRuleList = nil
            compiledRuleKey = "disabled"
            return nil
        }

        let cacheKey = allowlist.sorted().joined(separator: ",")
        if let existing = compiledRuleList, compiledRuleKey == cacheKey {
            return existing
        }

        let baseJSON: String
        if let bundledRulesURL, let loaded = try? String(contentsOf: bundledRulesURL, encoding: .utf8) {
            baseJSON = loaded
        } else {
            baseJSON = "[]"
        }
        let mergedJSON = ContentBlockerRuleBuilder.buildRulesJSON(
            baseRulesJSON: baseJSON,
            allowlistDomains: allowlist
        )

        let compiled: WKContentRuleList? = await withCheckedContinuation { continuation in
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: ruleListIdentifier,
                encodedContentRuleList: mergedJSON
            ) { list, _ in
                continuation.resume(returning: list)
            }
        }
        compiledRuleList = compiled
        compiledRuleKey = cacheKey
        return compiled
    }

    public func makeConfiguration(
        workspace: WorkspaceModel?,
        isPrivate: Bool,
        contentBlockerEnabled: Bool,
        injections: DropInInjectionBundle,
        targetHost: String?
    ) -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = resolveDataStore(for: workspace, isPrivate: isPrivate)
        config.preferences.isElementFullscreenEnabled = true

        let controller = WKUserContentController()
        if contentBlockerEnabled, let list = compiledRuleList {
            controller.add(list)
        }

        // Inject drop-in CSS snippets from ~/.config/darc/styles/
        for css in injections.cssSnippets(for: targetHost) {
            let escaped = escapeForTemplateLiteral(css)
            let js = """
            (function() {
              const s = document.createElement('style');
              s.setAttribute('data-darc-style', 'true');
              s.textContent = `\(escaped)`;
              (document.head || document.documentElement).appendChild(s);
            })();
            """
            let script = WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: false)
            controller.addUserScript(script)
        }

        // Inject drop-in JS snippets from ~/.config/darc/scripts/
        for jsSource in injections.jsSnippets(for: targetHost) {
            let script = WKUserScript(source: jsSource, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
            controller.addUserScript(script)
        }

        config.userContentController = controller
        return config
    }

    public func makeWebView(
        workspace: WorkspaceModel?,
        isPrivate: Bool,
        contentBlockerEnabled: Bool,
        injections: DropInInjectionBundle,
        targetHost: String?
    ) -> WKWebView {
        let config = makeConfiguration(
            workspace: workspace,
            isPrivate: isPrivate,
            contentBlockerEnabled: contentBlockerEnabled,
            injections: injections,
            targetHost: targetHost
        )
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsMagnification = true
        webView.isInspectable = true
        return webView
    }

    private func escapeForTemplateLiteral(_ input: String) -> String {
        input
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "`", with: "\\`")
            .replacingOccurrences(of: "${", with: "\\${")
    }
}
