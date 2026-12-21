# Darc — Low-RAM, Highly Customizable macOS 26 Tahoe Browser

**Darc** is a native **macOS 26 Tahoe (26.6.2+)** browser built in pure Swift (`AppKit` + `SwiftUI` + `WebKit`, **zero third-party dependencies**). It pairs an Arc/Zen-style sidebar-first experience and a **Moveable Little Town** homepage (`~5–15 MB` active, `~1–2 MB` backgrounded, `0 FPS` idle) with live-editable customization stored in `~/.config/darc/`.

## Key Features

- **Moveable Little Town Homepage** (SwiftUI `Canvas`, event-driven `0 FPS` idle, toggleable to **Minimal Text** via `⌘⇧T`):
  - **Clocktower Plaza** — Calendar & free-block summary via native macOS `EventKit`
  - **Pantry & Vault** — Expiry & renewal tracker (`oat milk 3d #fridge`, `adobe trial 12d #sub`, `water filter every 60d`) with live lantern colors
  - **Town Hall** — Strict Top 3 daily priorities lighting up facade bays live
  - **Post Office** — Quick Capture Inbox
  - **Greenhouse** — Daily anchor habits blooming geometric flora
  - **Central Station** — Darc Workspaces & Google Search
- **Smart Balanced RAM Engine**:
  - Auto-hibernates idle tabs (default `5 min` or `> 6` live tabs) using `WKWebView.interactionState`, exempting audio-playing and pinned tabs
  - Offline native `WKContentRuleList` ad & tracker blocker with domain allowlists
  - Live sidebar `phys_footprint` RAM badge + one-click **Sleep All** (`⌘⇧H`)
  - Auto-Archive stale unpinned tabs to `0 MB` JSON metadata
- **Peek (Little Arc-Style Overlay)**:
  - Toggle between **Shortcut-only (`⇧+Click`)** and **Auto-Peek** in **Theme & Chrome Studio**
  - `Esc` dismisses Peek and destroys its `WKWebView` immediately (`~0 MB` retained)
  - `⌘O` moves the exact live `WKWebView` into the active Workspace with **zero reload**
- **Workspaces & Split View**:
  - Shared cookies by default for minimal RAM, with per-workspace `WKWebsiteDataStore(forIdentifier:)` isolation toggle and Private tabs (`nonPersistent()`)
  - Collapsible tab folders and resizable side-by-side Split View (`⌘\`)
- **Zero-Rebuild Live Customization (`~/.config/darc/`)**:
  - Theme & Chrome Studio (`⌘⇧S`) live-synced with `config.json` (plus `presets/*.json`, `styles/*.css`, `scripts/*.js`, `assets/svg/*.svg`, and `town.json`)

---

## Build & Run on macOS 26 Tahoe (26.6.2+)

### Option 1 — One-Command App Bundle
```bash
./scripts/build-app.sh --open
```
This compiles a release binary, assembles `dist/Darc.app` with bundled presets/SVGs/content-blocker rules, ad-hoc signs it, and launches it.

### Option 2 — Open in Xcode
```bash
open Package.swift
```
Select the **Darc** scheme and run on **My Mac**.

### Run Core Unit Tests
```bash
swift test
```

---

## Live Customization Without Rebuilding

On first launch, Darc seeds `~/.config/darc/` and watches it with an inode-safe `DispatchSource` watcher. Edit any file below and Darc reloads it **immediately with zero recompile**:

| Path | What You Can Edit Live |
| :--- | :--- |
| `~/.config/darc/config.json` | Active preset, Google/custom search template & bangs, sidebar side/width/auto-hide, Peek mode, hibernation cap/timeout, district toggles, keybindings |
| `~/.config/darc/town.json` | Pantry expiry items, Top 3 priorities, inbox notes, habits (`0600` permissions) |
| `~/.config/darc/presets/*.json` | Built-in (`obsidian-dusk`, `warm-paper-blueprint`, `midnight-blueprint`, `moss-monolith`) or your own custom theme presets |
| `~/.config/darc/styles/*.css` | `global.css` or `example.com.css` injected into pages via `WKUserContentController` |
| `~/.config/darc/scripts/*.js` | `global.js` or `example.com.js` user scripts |
| `~/.config/darc/assets/svg/*.svg` | Drop custom Figma-exported SVGs here and set `customSVGFilename` under `town.districts.<id>` in `config.json` |

---

## Essential Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘K` / `⌘L` / `⌘T` | Floating Command Bar (Google Search, URL, `+exp`, `+todo`, `+note`, `@pantry`, `>sleep`) |
| `1`–`6` / `⌘⌥1`–`⌘⌥6` | Glide to Town district (`0` resets camera) |
| `⌘O` | Promote Peek overlay to active Workspace (zero reload) |
| `Esc` | Dismiss Peek (frees RAM) / close overlay or inspector |
| `⌘⇧S` | Open Theme & Chrome Studio |
| `⌘⇧T` | Toggle Ambient Town ↔ Minimal Text |
| `⌘⇧H` | Sleep all background tabs |
| `⌘\` | Toggle Split View |
| `⌘F` | Find in Page |
| `⌘⌥I` | Enable/inspect WebKit Web Inspector |
| `⌘=` / `⌘-` / `⌘0` | Page zoom in / out / reset |
