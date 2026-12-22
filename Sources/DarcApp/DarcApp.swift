// DarcApp.swift
// Darc — Native macOS 26 Tahoe (26.6.2+) low-RAM, highly customizable browser entry point.

import AppKit
import DarcCore
import SwiftUI

final class DarcAppDelegate: NSObject, NSApplicationDelegate {
    var onTerminate: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        onTerminate?()
    }
}

@main
struct DarcApp: App {
    @NSApplicationDelegateAdaptor(DarcAppDelegate.self) private var appDelegate
    @State private var store = BrowserStore()

    var body: some Scene {
        WindowGroup("Darc") {
            BrowserWindowView(store: store)
                .frame(minWidth: 900, minHeight: 600)
                .onAppear {
                    appDelegate.onTerminate = {
                        MainActor.assumeIsolated {
                            store.persistSession()
                            store.persistTownData()
                            store.persistConfig()
                        }
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1360, height: 860)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Command Bar / New Tab") {
                    store.isCommandBarVisible = true
                }
                .keyboardShortcut("t", modifiers: .command)

                Button("Open Location / Search Google") {
                    store.isCommandBarVisible = true
                }
                .keyboardShortcut("l", modifiers: .command)

                Button("Universal Command Bar") {
                    store.isCommandBarVisible = true
                }
                .keyboardShortcut("k", modifiers: .command)

                Divider()

                Button("Promote Peek to Workspace") {
                    store.promotePeekToWorkspace()
                }
                .keyboardShortcut("o", modifiers: .command)
                .disabled(store.peekWebView == nil)

                Button("Close Tab") {
                    if store.peekWebView != nil {
                        store.dismissPeek()
                    } else if let activeID = store.activeTabID, !store.isTownHomepageActive {
                        store.closeTab(activeID)
                    }
                }
                .keyboardShortcut("w", modifiers: .command)
            }

            CommandMenu("Darc") {
                Button("Little Town Homepage") {
                    store.showTownHomepage()
                }

                Button("Theme & Chrome Studio…") {
                    store.isStudioVisible.toggle()
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])

                Button("Toggle Ambient Town / Minimal Text") {
                    store.toggleTownDisplayMode()
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Button("Toggle Sidebar") {
                    store.isSidebarVisible.toggle()
                }
                .keyboardShortcut("s", modifiers: [.command, .control])

                Button(store.config.chrome.sidebarAutoHide ? "Pin Sidebar Open" : "Auto-Hide Sidebar") {
                    store.updateConfig { $0.chrome.sidebarAutoHide.toggle() }
                }
                .keyboardShortcut("s", modifiers: [.command, .option])

                Button("Toggle Split View") {
                    if store.splitTabID != nil {
                        store.closeSplitView()
                    } else if let candidate = store.activeWorkspaceTabs.first(where: { $0.id != store.activeTabID }) {
                        store.openTabInSplitView(candidate.id)
                    }
                }
                .keyboardShortcut("\\", modifiers: .command)

                Divider()

                Button("Back") {
                    store.goBackActiveWebView()
                }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(!store.activeCanGoBack)

                Button("Forward") {
                    store.goForwardActiveWebView()
                }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(!store.activeCanGoForward)

                Button(store.activeIsLoading ? "Stop Loading" : "Reload Page") {
                    store.reloadOrStopActiveWebView()
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(store.isTownHomepageActive && store.peekWebView == nil)

                Divider()

                Button("Sleep All Background Tabs") {
                    store.sleepAllBackgroundTabs()
                }
                .keyboardShortcut("h", modifiers: [.command, .shift])

                Button("Find in Page…") {
                    store.isFindBarVisible.toggle()
                }
                .keyboardShortcut("f", modifiers: .command)

                Divider()

                Button("Zoom In") { store.adjustPageZoom(delta: 0.1) }
                    .keyboardShortcut("=", modifiers: .command)
                Button("Zoom Out") { store.adjustPageZoom(delta: -0.1) }
                    .keyboardShortcut("-", modifiers: .command)
                Button("Actual Size") { store.adjustPageZoom(delta: nil) }
                    .keyboardShortcut("0", modifiers: .command)

                Button("Web Inspector") { store.openWebInspector() }
                    .keyboardShortcut("i", modifiers: [.command, .option])

                Divider()

                Button("Open ~/.config/darc/") {
                    store.revealConfigFolder()
                }
            }
        }
    }
}
