// WebKitCoordinator.swift
// DarcApp — Manages WKWebsiteDataStore isolation, native WKContentRuleList compilation,
// drop-in CSS/JS WKUserScript injection, and WKWebView configuration factory.

import DarcCore
import Foundation
@preconcurrency import WebKit

@MainActor
public final class WebKitCoordinator {
    /// Safari 26 identity tokens so Google & modern web apps serve the full interactive desktop experience
    /// instead of legacy minimal fallback HTML.
    public static let safariUserAgentSuffix = "Version/26.0 Safari/605.1.15"
    public static let safariDesktopUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"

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

    /// Flushes stale disk/memory HTTP caches (e.g. legacy minimal Google HTML cached before v0.2)
    /// without removing cookies, local storage, or active sign-in sessions.
    public func clearHTTPCaches() {
        let types: Set<String> = [
            WKWebsiteDataTypeDiskCache,
            WKWebsiteDataTypeMemoryCache
        ]
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: .distantPast) {}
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
        config.applicationNameForUserAgent = Self.safariUserAgentSuffix
        config.preferences.isElementFullscreenEnabled = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.defaultWebpagePreferences.preferredContentMode = .desktop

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
        webView.customUserAgent = Self.safariDesktopUserAgent
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsMagnification = true
        webView.isInspectable = true
        return webView
    }

    /// Creates a linked popup WKWebView using the exact configuration passed by WebKit's
    /// `createWebViewWith` delegate so `window.opener` OAuth flows (Google/YouTube sign-in) work cleanly.
    public func makePopupWebView(configuration: WKWebViewConfiguration) -> WKWebView {
        configuration.applicationNameForUserAgent = Self.safariUserAgentSuffix
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences.preferredContentMode = .desktop
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.customUserAgent = Self.safariDesktopUserAgent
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
