// WebViewHost.swift
// DarcApp — NSViewRepresentable hosting a live WKWebView (with clean zero-reload reparenting
// when promoting from Peek overlay into a workspace tab), Peek link interception, and downloads.

import AppKit
import DarcCore
import SwiftUI
@preconcurrency import WebKit

public struct WebViewHost: NSViewRepresentable {
    public let webView: WKWebView
    public let tabID: UUID?
    public let isPeek: Bool
    public let isPopup: Bool
    public let browserStore: BrowserStore

    public init(webView: WKWebView, tabID: UUID?, isPeek: Bool = false, isPopup: Bool = false, browserStore: BrowserStore) {
        self.webView = webView
        self.tabID = tabID
        self.isPeek = isPeek
        self.isPopup = isPopup
        self.browserStore = browserStore
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(tabID: tabID, isPeek: isPeek, isPopup: isPopup, browserStore: browserStore)
    }

    public func makeNSView(context: Context) -> WebViewContainerNSView {
        let container = WebViewContainerNSView()
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        container.attach(webView: webView)
        return container
    }

    public func updateNSView(_ nsView: WebViewContainerNSView, context: Context) {
        if context.coordinator.tabID != tabID {
            context.coordinator.tabID = tabID
        }
        if context.coordinator.isPeek != isPeek {
            context.coordinator.isPeek = isPeek
        }
        if context.coordinator.isPopup != isPopup {
            context.coordinator.isPopup = isPopup
        }
        if webView.navigationDelegate !== context.coordinator {
            webView.navigationDelegate = context.coordinator
        }
        if webView.uiDelegate !== context.coordinator {
            webView.uiDelegate = context.coordinator
        }
        nsView.attach(webView: webView)
    }

    public final class WebViewContainerNSView: NSView {
        private weak var hostedWebView: WKWebView?

        func attach(webView: WKWebView) {
            if hostedWebView === webView, webView.superview === self {
                return
            }
            hostedWebView?.removeFromSuperview()
            webView.removeFromSuperview()
            webView.translatesAutoresizingMaskIntoConstraints = false
            addSubview(webView)
            NSLayoutConstraint.activate([
                webView.topAnchor.constraint(equalTo: topAnchor),
                webView.bottomAnchor.constraint(equalTo: bottomAnchor),
                webView.leadingAnchor.constraint(equalTo: leadingAnchor),
                webView.trailingAnchor.constraint(equalTo: trailingAnchor)
            ])
            hostedWebView = webView
        }
    }

    @MainActor
    public final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
        var tabID: UUID?
        var isPeek: Bool
        var isPopup: Bool
        weak var browserStore: BrowserStore?
        private var downloadFilenames: [ObjectIdentifier: (String, URL)] = [:]

        init(tabID: UUID?, isPeek: Bool, isPopup: Bool, browserStore: BrowserStore) {
            self.tabID = tabID
            self.isPeek = isPeek
            self.isPopup = isPopup
            self.browserStore = browserStore
        }

        private func syncMetadata(for webView: WKWebView, finished: Bool) {
            guard let store = browserStore else { return }
            if isPopup {
                store.popupURL = webView.url
                if let title = webView.title, !title.isEmpty {
                    store.popupTitle = title
                }
            } else if isPeek {
                if finished {
                    store.peekIsLoading = false
                }
                store.peekURL = webView.url
                if let title = webView.title, !title.isEmpty {
                    store.peekTitle = title
                }
            } else if let tabID {
                store.updateTabMetadata(tabID: tabID, title: webView.title, url: webView.url)
            }
            if !isPopup && !isPeek {
                store.syncActiveWebViewNavigationState()
            }
        }

        public func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            guard let store = browserStore else { return }
            if isPeek {
                store.peekIsLoading = true
            } else if !isPopup && tabID == store.activeTabID {
                store.activeIsLoading = true
            }
        }

        public func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            syncMetadata(for: webView, finished: false)
        }

        public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            syncMetadata(for: webView, finished: true)
        }

        public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            syncMetadata(for: webView, finished: true)
        }

        public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            syncMetadata(for: webView, finished: true)
        }

        public func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            preferences: WKWebpagePreferences,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy, WKWebpagePreferences) -> Void
        ) {
            // Ensure full interactive desktop rendering and JS on every navigation (including Google Search).
            preferences.preferredContentMode = .desktop
            preferences.allowsContentJavaScript = true

            guard let url = navigationAction.request.url, let store = browserStore else {
                decisionHandler(.allow, preferences)
                return
            }

            let shiftHeld = navigationAction.modifierFlags.contains(.shift)
            let isLinkClick = (navigationAction.navigationType == .linkActivated)
            let isNewWindow = (navigationAction.targetFrame == nil)

            if isLinkClick && !isPeek && !isPopup && store.config.peek.shouldOpenInPeek(url: url, isNewWindow: isNewWindow, shiftHeld: shiftHeld) {
                store.openInPeek(url: url)
                decisionHandler(.cancel, preferences)
                return
            }

            if navigationAction.shouldPerformDownload {
                decisionHandler(.download, preferences)
                return
            }

            decisionHandler(.allow, preferences)
        }

        private func isAuthOrPopupRequest(_ navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> Bool {
            if windowFeatures.width != nil || windowFeatures.height != nil {
                return true
            }
            if navigationAction.navigationType != .linkActivated {
                return true
            }
            guard let url = navigationAction.request.url else {
                return true
            }
            if url.scheme?.lowercased() == "about" {
                return true
            }
            let host = url.host?.lowercased() ?? ""
            let path = url.path.lowercased()
            let authTokens = ["accounts.google.com", "appleid.apple.com", "oauth", "signin", "login", "auth"]
            if authTokens.contains(where: { host.contains($0) || path.contains("/\($0)") }) {
                return true
            }
            return false
        }

        public func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard let store = browserStore else {
                return nil
            }
            if isAuthOrPopupRequest(navigationAction, windowFeatures: windowFeatures) {
                return store.openPopupWebView(configuration: configuration, initialURL: navigationAction.request.url)
            }
            guard let url = navigationAction.request.url else {
                return nil
            }
            let shiftHeld = navigationAction.modifierFlags.contains(.shift)
            if store.config.peek.shouldOpenInPeek(url: url, isNewWindow: true, shiftHeld: shiftHeld) {
                store.openInPeek(url: url)
            } else {
                store.openURLInNewTab(url, activate: true)
            }
            return nil
        }

        public func webViewDidClose(_ webView: WKWebView) {
            guard let store = browserStore else { return }
            if isPopup || store.popupWebView === webView {
                store.dismissPopupWebView()
            } else if isPeek || store.peekWebView === webView {
                store.dismissPeek()
            }
        }

        public func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
            download.delegate = self
        }

        public func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            download.delegate = self
        }

        public func download(
            _ download: WKDownload,
            decideDestinationUsing response: URLResponse,
            suggestedFilename: String,
            completionHandler: @escaping @MainActor (URL?) -> Void
        ) {
            let downloadsDir = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            let destination = downloadsDir.appendingPathComponent(suggestedFilename)
            let sourceURL = response.url ?? URL(string: "https://www.google.com")!
            downloadFilenames[ObjectIdentifier(download)] = (suggestedFilename, sourceURL)
            completionHandler(destination)
        }

        public func downloadDidFinish(_ download: WKDownload) {
            let key = ObjectIdentifier(download)
            if let (name, src) = downloadFilenames.removeValue(forKey: key) {
                browserStore?.registerDownload(filename: name, sourceURL: src, destinationURL: nil)
            }
        }
    }
}
