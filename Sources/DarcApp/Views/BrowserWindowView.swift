// BrowserWindowView.swift
// DarcApp — Root window layout with full-bleed Little Town / WebView main stage,
// zero-reflow floating SidebarView overlay (GPU-composited offset), AppKit NSTrackingArea
// edge-reveal + ~220ms exit-grace auto-hide, linked OAuth popup sheet, Split View,
// Find-in-Page bar, Peek Overlay, Command Bar, Studio HUD, and toasts.

import AppKit
import DarcCore
import SwiftUI
import WebKit

public struct BrowserWindowView: View {
    @Bindable public var store: BrowserStore
    @State private var sidebarHovered: Bool = false
    @State private var edgeHovered: Bool = false
    @State private var hideSidebarTask: Task<Void, Never>?
    @State private var sidebarGlobalFrame: CGRect = .zero
    @State private var splitDragStartRatio: Double?

    private var palette: TownThemePalette { store.townStore.palette }
    private var sidebarWidth: CGFloat {
        CGFloat(max(200, min(300, store.config.chrome.sidebarWidthExpanded)))
    }
    private var isLeftSidebar: Bool {
        store.config.chrome.sidebarPosition == .left
    }
    private var hasBlockingPopoverOrOverlay: Bool {
        store.showArchivePopover || store.showDownloadsPopover || store.isCommandBarVisible
    }
    private var isSidebarPresented: Bool {
        guard store.isSidebarVisible else { return false }
        if !store.config.chrome.sidebarAutoHide {
            return true
        }
        return sidebarHovered || edgeHovered || hasBlockingPopoverOrOverlay
    }

    public init(store: BrowserStore) {
        self.store = store
    }

    public var body: some View {
        ZStack(alignment: isLeftSidebar ? .leading : .trailing) {
            // 1. Full-bleed main stage — NEVER pushed sideways when the sidebar opens.
            mainStage
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette.canvasGround)

            // 2. Subtle edge-reveal hint & 10pt AppKit NSTrackingArea hover strip (pass-through clicks).
            if store.isSidebarVisible && store.config.chrome.sidebarAutoHide {
                HStack(spacing: 0) {
                    if !isLeftSidebar { Spacer(minLength: 0) }
                    ZStack(alignment: isLeftSidebar ? .leading : .trailing) {
                        AppKitHoverTrackerView(
                            passThroughHits: true,
                            onEnter: {
                                edgeHovered = true
                                cancelScheduledHide()
                            },
                            onExit: {
                                edgeHovered = false
                                scheduleHideIfNeeded()
                            }
                        )
                        if !isSidebarPresented {
                            Capsule()
                                .fill(Color.primary.opacity(0.28))
                                .frame(width: 3, height: 72)
                                .padding(isLeftSidebar ? .leading : .trailing, 3)
                                .allowsHitTesting(false)
                                .transition(.opacity)
                        }
                    }
                    .frame(width: 10)
                    .frame(maxHeight: .infinity)
                    if isLeftSidebar { Spacer(minLength: 0) }
                }
                .ignoresSafeArea()
            }

            // 3. Floating inset Sidebar overlay animated smoothly via GPU-composited offset(x:).
            if store.isSidebarVisible {
                let hiddenOffset = isLeftSidebar ? -(sidebarWidth + 24) : (sidebarWidth + 24)

                SidebarView(store: store)
                    .padding(10)
                    .background(
                        AppKitHoverTrackerView(
                            passThroughHits: true,
                            onEnter: {
                                sidebarHovered = true
                                cancelScheduledHide()
                            },
                            onExit: {
                                sidebarHovered = false
                                scheduleHideIfNeeded()
                            }
                        )
                    )
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .global)
                    } action: { newFrame in
                        sidebarGlobalFrame = newFrame
                    }
                    .offset(x: isSidebarPresented ? 0 : hiddenOffset)
                    .opacity(isSidebarPresented ? 1 : 0)
                    .allowsHitTesting(isSidebarPresented)
                    .animation(.spring(response: 0.24, dampingFraction: 0.88), value: isSidebarPresented)
            }

            // 4. Little Arc-Style Peek Overlay
            if let peekWebView = store.peekWebView {
                PeekOverlayView(store: store, webView: peekWebView)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }

            // 5. Linked OAuth / Sign-In Popup Sheet (preserves window.opener for Google / YouTube)
            if let popupWebView = store.popupWebView {
                PopupWebViewSheet(store: store, webView: popupWebView)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }

            // 6. Universal Floating Command Bar (⌘K / ⌘L)
            if store.isCommandBarVisible {
                CommandBarView(store: store)
                    .transition(.opacity)
            }

            // 7. Theme & Chrome Studio HUD (⌘⇧S)
            if store.isStudioVisible {
                HStack {
                    Spacer()
                    ThemeChromeStudioView(store: store)
                        .padding(18)
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            // 8. Quiet bottom status toast
            if let toast = store.lastToastMessage {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(palette.glassPill, in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.glassRim, lineWidth: 1))
                        .padding(.bottom, 22)
                }
                .frame(maxWidth: .infinity)
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
        .onChange(of: store.config.chrome.sidebarAutoHide) { _, autoHide in
            if autoHide {
                reconcileHoverStateWithPointer()
            } else {
                cancelScheduledHide()
            }
        }
        .onChange(of: store.showArchivePopover) { _, open in
            if !open { reconcileHoverStateWithPointer() }
        }
        .onChange(of: store.showDownloadsPopover) { _, open in
            if !open { reconcileHoverStateWithPointer() }
        }
        .onChange(of: store.isCommandBarVisible) { _, open in
            if !open { reconcileHoverStateWithPointer() }
        }
    }

    // MARK: Auto-Hide Grace Timer Helpers

    private func cancelScheduledHide() {
        hideSidebarTask?.cancel()
        hideSidebarTask = nil
    }

    private func scheduleHideIfNeeded() {
        guard store.config.chrome.sidebarAutoHide else { return }
        cancelScheduledHide()
        hideSidebarTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled else { return }
            if hasBlockingPopoverOrOverlay || !store.config.chrome.sidebarAutoHide {
                return
            }
            if !isPointerInsideSidebarFrame() {
                sidebarHovered = false
                edgeHovered = false
            }
        }
    }

    private func reconcileHoverStateWithPointer() {
        guard store.config.chrome.sidebarAutoHide else { return }
        if !isPointerInsideSidebarFrame() {
            sidebarHovered = false
            edgeHovered = false
            scheduleHideIfNeeded()
        }
    }

    private func isPointerInsideSidebarFrame() -> Bool {
        guard let window = NSApp.keyWindow,
              let contentView = window.contentView else {
            return false
        }
        let loc = window.mouseLocationOutsideOfEventStream
        let globalPoint = CGPoint(x: loc.x, y: contentView.bounds.height - loc.y)
        let sidebarContains = sidebarGlobalFrame != .zero && sidebarGlobalFrame.insetBy(dx: -4, dy: -4).contains(globalPoint)
        let edgeContains: Bool = isLeftSidebar ? (globalPoint.x <= 10) : (globalPoint.x >= contentView.bounds.width - 10)
        return sidebarContains || edgeContains
    }

    // MARK: Main Stage

    private var mainStage: some View {
        VStack(spacing: 0) {
            if store.isFindBarVisible && !store.isTownHomepageActive {
                findInPageBar
            }

            GeometryReader { proxy in
                HStack(spacing: 0) {
                    primaryPane
                        .frame(
                            width: store.splitTabID != nil
                                ? max(280, proxy.size.width * CGFloat(store.splitRatio))
                                : proxy.size.width
                        )

                    if let splitID = store.splitTabID, let splitWebView = store.liveWebViews[splitID] {
                        splitDivider(totalWidth: proxy.size.width)
                        ZStack(alignment: .topTrailing) {
                            WebViewHost(webView: splitWebView, tabID: splitID, isPeek: false, browserStore: store)
                            Button {
                                store.closeSplitView()
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)
                                    .padding(6)
                                    .background(palette.glassPill, in: Circle())
                            }
                            .buttonStyle(.plain)
                            .padding(10)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var primaryPane: some View {
        if store.isTownHomepageActive {
            TownSurfaceContainer(
                isActiveTab: true,
                store: store.townStore,
                onSearchOrNavigate: { input in
                    store.executeCommandBarInput(input)
                },
                onSwitchWorkspace: { rawID in
                    if let uuid = UUID(uuidString: rawID) {
                        store.switchWorkspace(uuid)
                    }
                }
            )
        } else if let tabID = store.activeTabID, let webView = store.liveWebViews[tabID] {
            WebViewHost(webView: webView, tabID: tabID, isPeek: false, browserStore: store)
        } else {
            TownSurfaceContainer(
                isActiveTab: true,
                store: store.townStore,
                onSearchOrNavigate: { input in
                    store.executeCommandBarInput(input)
                },
                onSwitchWorkspace: { rawID in
                    if let uuid = UUID(uuidString: rawID) {
                        store.switchWorkspace(uuid)
                    }
                }
            )
        }
    }

    private func splitDivider(totalWidth: CGFloat) -> some View {
        Rectangle()
            .fill(palette.borderHairline)
            .frame(width: 4)
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let base = splitDragStartRatio ?? store.splitRatio
                        if splitDragStartRatio == nil {
                            splitDragStartRatio = base
                        }
                        let delta = Double(value.translation.width / max(1, totalWidth))
                        store.splitRatio = max(0.28, min(0.72, base + delta))
                    }
                    .onEnded { _ in
                        splitDragStartRatio = nil
                    }
            )
    }

    private var findInPageBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundStyle(palette.textMuted)
            TextField("Find in page…", text: $store.findQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(palette.textPrimary)
                .onSubmit { store.executeFindInPage(backwards: false) }
            Button("Prev") { store.executeFindInPage(backwards: true) }
                .buttonStyle(.plain)
                .font(.system(size: 11))
            Button("Next") { store.executeFindInPage(backwards: false) }
                .buttonStyle(.plain)
                .font(.system(size: 11))
            Button {
                store.isFindBarVisible = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(palette.groundPad)
        .overlay(alignment: .bottom) {
            Rectangle().fill(palette.borderHairline).frame(height: 1)
        }
    }
}

// MARK: - AppKit NSTrackingArea Hover Tracker

private struct AppKitHoverTrackerView: NSViewRepresentable {
    let passThroughHits: Bool
    let onEnter: @MainActor () -> Void
    let onExit: @MainActor () -> Void

    func makeNSView(context: Context) -> HoverTrackingNSView {
        let view = HoverTrackingNSView()
        view.passThroughHits = passThroughHits
        view.onEnter = onEnter
        view.onExit = onExit
        return view
    }

    func updateNSView(_ nsView: HoverTrackingNSView, context: Context) {
        nsView.passThroughHits = passThroughHits
        nsView.onEnter = onEnter
        nsView.onExit = onExit
    }

    final class HoverTrackingNSView: NSView {
        var passThroughHits: Bool = true
        var onEnter: (@MainActor () -> Void)?
        var onExit: (@MainActor () -> Void)?
        private var trackingArea: NSTrackingArea?

        override func hitTest(_ point: NSPoint) -> NSView? {
            passThroughHits ? nil : super.hitTest(point)
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let existing = trackingArea {
                removeTrackingArea(existing)
            }
            let area = NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                owner: self,
                userInfo: nil
            )
            addTrackingArea(area)
            trackingArea = area
        }

        override func mouseEntered(with event: NSEvent) {
            super.mouseEntered(with: event)
            MainActor.assumeIsolated {
                onEnter?()
            }
        }

        override func mouseExited(with event: NSEvent) {
            super.mouseExited(with: event)
            MainActor.assumeIsolated {
                onExit?()
            }
        }
    }
}

// MARK: - Linked OAuth / Sign-In Popup Sheet

private struct PopupWebViewSheet: View {
    @Bindable var store: BrowserStore
    let webView: WKWebView
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var palette: TownThemePalette { store.townStore.palette }

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture {
                    store.dismissPopupWebView()
                }

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.healthy)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(store.popupTitle)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                        if let host = store.popupURL?.host, !host.isEmpty {
                            Text(host)
                                .font(.system(size: 10.5))
                                .foregroundStyle(palette.textMuted)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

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

                    Button {
                        store.dismissPopupWebView()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                            .frame(width: 24, height: 24)
                            .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Close popup window")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(palette.groundPad)

                Divider().overlay(palette.borderHairline)

                WebViewHost(webView: webView, tabID: nil, isPeek: false, isPopup: true, browserStore: store)
            }
            .frame(maxWidth: 520, maxHeight: 660)
            .background(
                reduceTransparency ? palette.glassDrawerOpaque : palette.glassDrawer,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(palette.glassRim, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.48), radius: 34, y: 16)
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onKeyPress(.escape) {
            store.dismissPopupWebView()
            return .handled
        }
    }
}
