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
    public let browserStore: BrowserStore

    public init(webView: WKWebView, tabID: UUID?, isPeek: Bool = false, browserStore: BrowserStore) {
        self.webView = webView
        self.tabID = tabID
        self.isPeek = isPeek
        self.browserStore = browserStore
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(tabID: tabID, isPeek: isPeek, browserStore: browserStore)
    }

    public func makeNSView(context: Context) -> WebViewContainerNSView {
        let container = WebViewContainerNSView()
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        container.attach(webView: webView)
        return container
    }

    public func updateNSView(_ nsView: WebViewContainerNSView, context: Context) {
        context.coordinator.tabID = tabID
        context.coordinator.isPeek = isPeek
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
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
        weak var browserStore: BrowserStore?
        private var downloadFilenames: [ObjectIdentifier: (String, URL)] = [:]

        init(tabID: UUID?, isPeek: Bool, browserStore: BrowserStore) {
            self.tabID = tabID
            self.isPeek = isPeek
            self.browserStore = browserStore
        }

        public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard let store = browserStore else { return }
            if isPeek {
                store.peekIsLoading = false
                store.peekURL = webView.url
                if let title = webView.title, !title.isEmpty {
                    store.peekTitle = title
                }
            } else if let tabID {
                store.updateTabMetadata(tabID: tabID, title: webView.title, url: webView.url)
            }
        }

        public func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url, let store = browserStore else {
                decisionHandler(.allow)
                return
            }

            let shiftHeld = navigationAction.modifierFlags.contains(.shift)
            let isLinkClick = (navigationAction.navigationType == .linkActivated)
            let isNewWindow = (navigationAction.targetFrame == nil)

            if isLinkClick && !isPeek && store.config.peek.shouldOpenInPeek(url: url, isNewWindow: isNewWindow, shiftHeld: shiftHeld) {
                store.openInPeek(url: url)
                decisionHandler(.cancel)
                return
            }

            if navigationAction.shouldPerformDownload {
                decisionHandler(.download)
                return
            }

            decisionHandler(.allow)
        }

        public func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard let url = navigationAction.request.url, let store = browserStore else {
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
