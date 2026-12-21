// BrowserWindowView.swift
// DarcApp — Root window layout combining Sidebar, Little Town / WebView main stage,
// draggable Split View, Find-in-Page bar, Peek Overlay, Command Bar, Studio HUD, and toasts.

import DarcCore
import SwiftUI

public struct BrowserWindowView: View {
    @Bindable public var store: BrowserStore
    @State private var sidebarHovered: Bool = false
    @State private var splitDragStartRatio: Double?

    private var palette: TownThemePalette { store.townStore.palette }

    public init(store: BrowserStore) {
        self.store = store
    }

    private var shouldShowSidebar: Bool {
        if !store.isSidebarVisible { return false }
        if store.config.chrome.sidebarAutoHide {
            return sidebarHovered
        }
        return true
    }

    public var body: some View {
        ZStack {
            HStack(spacing: 0) {
                if store.config.chrome.sidebarPosition == .left, shouldShowSidebar {
                    SidebarView(store: store)
                }

                mainStage
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if store.config.chrome.sidebarPosition == .right, shouldShowSidebar {
                    SidebarView(store: store)
                }
            }
            .background(palette.canvasGround)

            // Hover strip to reveal auto-hidden sidebar
            if store.config.chrome.sidebarAutoHide && !sidebarHovered {
                HStack {
                    if store.config.chrome.sidebarPosition == .right { Spacer() }
                    Color.clear
                        .frame(width: 14)
                        .contentShape(Rectangle())
                        .onHover { hovering in
                            if hovering {
                                withAnimation(.easeOut(duration: 0.16)) { sidebarHovered = true }
                            }
                        }
                    if store.config.chrome.sidebarPosition == .left { Spacer() }
                }
            }

            // Little Arc-Style Peek Overlay
            if let peekWebView = store.peekWebView {
                PeekOverlayView(store: store, webView: peekWebView)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }

            // Universal Floating Command Bar (⌘K / ⌘L)
            if store.isCommandBarVisible {
                CommandBarView(store: store)
                    .transition(.opacity)
            }

            // Theme & Chrome Studio HUD (⌘⇧S)
            if store.isStudioVisible {
                HStack {
                    Spacer()
                    ThemeChromeStudioView(store: store)
                        .padding(18)
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            // Quiet bottom status toast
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
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
        .onHover { inside in
            if !inside && store.config.chrome.sidebarAutoHide {
                sidebarHovered = false
            }
        }
    }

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
