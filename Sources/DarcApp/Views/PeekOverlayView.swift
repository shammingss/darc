// PeekOverlayView.swift
// DarcApp — Little Arc-style inset floating Peek overlay.
// Dismissing (Esc or backdrop tap) destroys the WKWebView immediately (~0 MB retained);
// Promoting (⌘O or button) reparents the exact live WKWebView into the Workspace with zero reload.

import DarcCore
import SwiftUI
import WebKit

public struct PeekOverlayView: View {
    @Bindable public var store: BrowserStore
    public let webView: WKWebView
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var palette: TownThemePalette { store.townStore.palette }

    public init(store: BrowserStore, webView: WKWebView) {
        self.store = store
        self.webView = webView
    }

    public var body: some View {
        GeometryReader { proxy in
            let maxW = CGFloat(store.config.peek.maxWidthPt)
            let sheetWidth = min(proxy.size.width * CGFloat(store.config.peek.widthRatio), maxW)
            let sheetHeight = proxy.size.height * CGFloat(store.config.peek.heightRatio)
            let cornerRadius = CGFloat(store.activePresetDoc.chrome.peekChrome.cornerRadius)

            ZStack {
                Color(darcHexString: store.activePresetDoc.chrome.peekChrome.backdropScrim, fallback: Color.black.opacity(0.6))
                    .ignoresSafeArea()
                    .onTapGesture {
                        store.dismissPeek()
                    }

                VStack(spacing: 0) {
                    headerBar
                    Divider().overlay(palette.borderHairline)
                    WebViewHost(webView: webView, tabID: nil, isPeek: true, browserStore: store)
                }
                .frame(width: max(360, sheetWidth), height: max(280, sheetHeight))
                .background(
                    reduceTransparency ? palette.glassDrawerOpaque : palette.glassDrawer,
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(palette.glassRim, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.5), radius: 36, y: 18)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onKeyPress(.escape) {
                store.dismissPeek()
                return .handled
            }
        }
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                Button { webView.goBack() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)

                Button { webView.goForward() } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(store.peekTitle)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                Text(store.peekURL?.absoluteString ?? "")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
            }

            Spacer()

            Text(store.config.peek.mode == .autoPeek ? "Auto-Peek" : "Shortcut Peek")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(palette.textMuted)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(palette.rowHover, in: Capsule())

            Button {
                store.promotePeekToWorkspace()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 11))
                    Text("Add to Workspace")
                        .font(.system(size: 11, weight: .semibold))
                    Text("⌘O")
                        .font(.system(size: 10, design: .monospaced))
                        .opacity(0.8)
                }
                .foregroundStyle(palette.textInverted)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(palette.calendarFocus, in: Capsule())
            }
            .buttonStyle(.plain)
            .help("Move live page to current workspace without reloading (⌘O)")

            Button {
                store.dismissPeek()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 24, height: 24)
                    .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Dismiss Peek & free RAM immediately (Esc)")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(darcHexString: store.activePresetDoc.chrome.peekChrome.headerBar, fallback: palette.groundPad))
    }
}
