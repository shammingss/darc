// ThemeChromeStudioView.swift
// DarcApp — Floating 380pt macOS 26 Tahoe Theme & Chrome Studio HUD (⌘⇧S)
// Live-edits presets, sidebar/Peek chrome, Little Town layout/mode, Smart Balanced RAM policy,
// and provides direct access to ~/.config/darc/ (JSON, CSS, JS, custom Figma SVGs).

import DarcCore
import SwiftUI

public struct ThemeChromeStudioView: View {
    @Bindable public var store: BrowserStore
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var selectedTab: StudioTab = .presets
    @State private var allowlistDraft: String = ""

    private enum StudioTab: String, CaseIterable, Identifiable {
        case presets = "Presets"
        case chrome = "Chrome"
        case town = "Town"
        case ramAndFiles = "RAM & Files"
        var id: String { rawValue }
    }

    private var palette: TownThemePalette { store.townStore.palette }

    public init(store: BrowserStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Theme & Chrome Studio")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                    Text("Live-synced to ~/.config/darc/config.json")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(palette.textMuted)
                }
                Spacer()
                Button {
                    store.isStudioVisible = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                        .frame(width: 24, height: 24)
                        .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 4) {
                ForEach(StudioTab.allCases) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        Text(tab.rawValue)
                            .font(.system(size: 11, weight: selectedTab == tab ? .semibold : .medium))
                            .foregroundStyle(selectedTab == tab ? palette.textPrimary : palette.textMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                selectedTab == tab ? palette.rowHover : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(palette.groundPad, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            Divider().overlay(palette.borderHairline)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch selectedTab {
                    case .presets: presetsTab
                    case .chrome: chromeTab
                    case .town: townTab
                    case .ramAndFiles: ramAndFilesTab
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(16)
        .frame(width: 380)
        .frame(maxHeight: 580)
        .background(
            reduceTransparency ? palette.glassDrawerOpaque : palette.glassDrawer,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(palette.glassRim, lineWidth: 1))
        .shadow(color: .black.opacity(0.42), radius: 28, y: 14)
    }

    // MARK: Tab 1 — Presets

    private var presetsTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(store.availablePresets) { preset in
                let isSelected = (preset.id == store.activePresetDoc.id)
                Button {
                    store.selectPreset(id: preset.id)
                } label: {
                    HStack(spacing: 12) {
                        HStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Color(darcHexString: preset.town.ground.canvas))
                                .frame(width: 14, height: 28)
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Color(darcHexString: preset.town.buildingFaces.top))
                                .frame(width: 10, height: 28)
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Color(darcHexString: preset.town.lanterns.expiring))
                                .frame(width: 6, height: 28)
                        }
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(palette.borderControl, lineWidth: 1))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.name)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                            Text(preset.appearance.capitalized)
                                .font(.system(size: 11))
                                .foregroundStyle(palette.textMuted)
                        }

                        Spacer()
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(palette.calendarFocus)
                        }
                    }
                    .padding(10)
                    .background(isSelected ? palette.calendarFocusTint : palette.rowHover, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isSelected ? palette.calendarFocus : palette.borderHairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Tab 2 — Browser Chrome & Peek

    private var chromeTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Sidebar Side", selection: Binding(
                get: { store.config.chrome.sidebarPosition },
                set: { val in store.updateConfig { $0.chrome.sidebarPosition = val } }
            )) {
                Text("Left").tag(SidebarPosition.left)
                Text("Right").tag(SidebarPosition.right)
            }
            .pickerStyle(.segmented)

            sliderRow("Sidebar Width", value: Binding(
                get: { store.config.chrome.sidebarWidthExpanded },
                set: { val in store.updateConfig { $0.chrome.sidebarWidthExpanded = val } }
            ), range: 200...300, unit: "pt")

            sliderRow("Corner Radius", value: Binding(
                get: { store.config.chrome.cornerRadius },
                set: { val in store.updateConfig { $0.chrome.cornerRadius = val } }
            ), range: 8...24, unit: "px")

            Picker("Sidebar Font", selection: Binding(
                get: { store.config.chrome.sidebarFontFamily },
                set: { val in store.updateConfig { $0.chrome.sidebarFontFamily = val } }
            )) {
                Text("Avenir Next").tag("Avenir Next")
                Text("SF Pro").tag("SF Pro")
                Text("New York").tag("New York")
                Text("SF Pro Rounded").tag("SF Pro Rounded")
                Text("Optima").tag("Optima")
                Text("Charter").tag("Charter")
            }
            .pickerStyle(.menu)
            .font(.system(size: 12))

            Toggle("Show RAM Telemetry Badge", isOn: Binding(
                get: { store.config.chrome.showRamTelemetry },
                set: { val in store.updateConfig { $0.chrome.showRamTelemetry = val } }
            ))
            .font(.system(size: 12))

            Toggle("Auto-Hide Sidebar", isOn: Binding(
                get: { store.config.chrome.sidebarAutoHide },
                set: { val in store.updateConfig { $0.chrome.sidebarAutoHide = val } }
            ))
            .font(.system(size: 12))

            Toggle("Tint Chrome by Active Workspace", isOn: Binding(
                get: { store.config.chrome.workspaceTintEnabled },
                set: { val in store.updateConfig { $0.chrome.workspaceTintEnabled = val } }
            ))
            .font(.system(size: 12))

            Divider().overlay(palette.borderHairline)

            Text("PEEK OVERLAY (LITTLE ARC)")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(palette.textMuted)

            Picker("Peek Trigger", selection: Binding(
                get: { store.config.peek.mode },
                set: { val in store.updateConfig { $0.peek.mode = val } }
            )) {
                Text("Shortcut (⇧+Click)").tag(PeekTriggerMode.shortcutOnly)
                Text("Auto-Peek Links").tag(PeekTriggerMode.autoPeek)
            }
            .pickerStyle(.segmented)

            Text("Esc dismisses Peek and destroys its WKWebView (~0 MB). ⌘O moves it live into the workspace.")
                .font(.system(size: 11))
                .foregroundStyle(palette.textMuted)
        }
    }

    // MARK: Tab 3 — Little Town

    private var townTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Homepage Mode", selection: Binding(
                get: { store.config.town.displayMode },
                set: { val in store.updateConfig { $0.town.displayMode = val } }
            )) {
                Text("Ambient Town").tag(TownDisplayMode.ambientTown)
                Text("Minimal Text").tag(TownDisplayMode.minimalText)
            }
            .pickerStyle(.segmented)

            Toggle("Hide Glance Pills at Rest", isOn: Binding(
                get: { store.config.town.hideGlancePillsAtRest },
                set: { val in store.updateConfig { $0.town.hideGlancePillsAtRest = val } }
            ))
            .font(.system(size: 12))

            Toggle("Sync macOS EventKit Calendars", isOn: Binding(
                get: { store.config.town.enableEventKitSync },
                set: { val in store.updateConfig { $0.town.enableEventKitSync = val } }
            ))
            .font(.system(size: 12))

            Divider().overlay(palette.borderHairline)

            Text("DISTRICTS")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(palette.textMuted)

            ForEach(TownDistrictID.allCases) { district in
                Toggle(district.title, isOn: Binding(
                    get: { store.config.town.isDistrictEnabled(district.rawValue) },
                    set: { enabled in
                        store.updateConfig { cfg in
                            var layout = cfg.town.districts[district.rawValue] ?? DistrictLayoutConfig(enabled: enabled, x: 0, y: 0)
                            layout.enabled = enabled
                            cfg.town.districts[district.rawValue] = layout
                        }
                    }
                ))
                .font(.system(size: 12))
            }

            Text("Drop Figma SVGs into ~/.config/darc/assets/svg/ and set customSVGFilename in config.json to swap buildings with zero rebuild.")
                .font(.system(size: 11))
                .foregroundStyle(palette.textMuted)
        }
    }

    // MARK: Tab 4 — RAM & Files

    private var ramAndFilesTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            sliderRow("Idle Hibernation", value: Binding(
                get: { Double(store.config.memory.idleHibernationMinutes) },
                set: { val in store.updateConfig { $0.memory.idleHibernationMinutes = Int(val.rounded()) } }
            ), range: 1...60, unit: "min")

            sliderRow("Max Live Tabs", value: Binding(
                get: { Double(store.config.memory.maxLiveTabs) },
                set: { val in store.updateConfig { $0.memory.maxLiveTabs = Int(val.rounded()) } }
            ), range: 1...16, unit: "tabs")

            Toggle("Exempt Playing Audio Tabs", isOn: Binding(
                get: { store.config.memory.exemptAudioTabs },
                set: { val in store.updateConfig { $0.memory.exemptAudioTabs = val } }
            ))
            .font(.system(size: 12))

            Toggle("Exempt Pinned Tabs", isOn: Binding(
                get: { store.config.memory.exemptPinnedTabs },
                set: { val in store.updateConfig { $0.memory.exemptPinnedTabs = val } }
            ))
            .font(.system(size: 12))

            Toggle("Native Ad & Tracker Blocker", isOn: Binding(
                get: { store.config.memory.enableContentBlocker },
                set: { val in store.updateConfig { $0.memory.enableContentBlocker = val } }
            ))
            .font(.system(size: 12))

            HStack(spacing: 6) {
                TextField("Allowlist domain (e.g. site.com)", text: $allowlistDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                Button("Add") {
                    let domain = allowlistDraft.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    guard !domain.isEmpty else { return }
                    store.updateConfig { cfg in
                        if !cfg.memory.contentBlockerAllowlist.contains(domain) {
                            cfg.memory.contentBlockerAllowlist.append(domain)
                        }
                    }
                    allowlistDraft = ""
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
            }

            Divider().overlay(palette.borderHairline)

            Button {
                store.revealConfigFolder()
            } label: {
                HStack {
                    Image(systemName: "folder")
                    Text("Open ~/.config/darc/")
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10))
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .padding(10)
                .background(palette.rowHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(palette.borderControl, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Text("Edit config.json, town.json, presets/*.json, styles/*.css, scripts/*.js, or assets/svg/*.svg — Darc hot-reloads changes live.")
                .font(.system(size: 11))
                .foregroundStyle(palette.textMuted)
        }
    }

    private func sliderRow(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Text("\(Int(value.wrappedValue.rounded())) \(unit)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(palette.textSecondary)
            }
            Slider(value: value, in: range)
                .controlSize(.small)
        }
    }
}
