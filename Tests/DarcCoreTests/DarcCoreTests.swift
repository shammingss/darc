// DarcCoreTests.swift
// Swift Testing suite validating Darc's pure-Swift camera math, parsers, presets,
// content-blocker allowlist compiler, and SVG geometry loader.

import CoreGraphics
import Foundation
import Testing
@testable import DarcCore

@Suite("DarcCore — Camera, Parsers, Presets & Loaders")
struct DarcCoreTests {

    @Test("Isometric projection round-trips world <-> screen accurately")
    func isometricRoundTrip() {
        let projection = IsometricProjection()
        let camera = TownCameraState(offset: CGPoint(x: 42, y: -18), zoom: 1.25)
        let viewport = CGSize(width: 1440, height: 900)
        let original = TownWorldPoint(u: 2.1, v: -1.4, z: 0)

        let screen = projection.worldToScreen(original, camera: camera, viewportSize: viewport)
        let recovered = projection.screenToWorld(screen, camera: camera, viewportSize: viewport)

        #expect(abs(recovered.u - original.u) < 1e-6)
        #expect(abs(recovered.v - original.v) < 1e-6)
    }

    @Test("TownCameraEngine clamps zoom within 0.65x–1.80x and rests at 0 FPS idle")
    @MainActor
    func cameraClampingAndIdle() {
        let engine = TownCameraEngine()
        engine.stepZoom(byMultiplier: 10.0)
        #expect(engine.camera.zoom <= 1.80 + 1e-5)

        engine.stepZoom(byMultiplier: 0.01)
        #expect(engine.camera.zoom >= 0.65 - 1e-5)

        engine.resetCamera()
        #expect(engine.redrawController.isAnimating == false)
    }

    @Test("PantryQuickAddParser handles natural language days, tags, and recurrence")
    func pantryQuickAdd() {
        let milk = PantryQuickAddParser.parse("oat milk 3d #fridge")
        #expect(milk?.name == "oat milk")
        #expect(milk?.daysRemaining == 3)
        #expect(milk?.categoryLabel == "Fridge")

        let trial = PantryQuickAddParser.parse("adobe trial 12d #sub")
        #expect(trial?.name == "adobe trial")
        #expect(trial?.daysRemaining == 12)
        #expect(trial?.categoryLabel == "Digital")

        let filter = PantryQuickAddParser.parse("water filter every 60d")
        #expect(filter?.name == "water filter")
        #expect(filter?.daysRemaining == 60)
        #expect(filter?.recurrenceDays == 60)

        let weeks = PantryQuickAddParser.parse("coffee beans 2w")
        #expect(weeks?.daysRemaining == 14)
    }

    @Test("CommandBarParser routes captures, town jumps, commands, URLs, and Google search")
    func commandBarParsing() {
        let engine = SearchEngineConfig()

        if case .addExpiry(_, let parsed) = CommandBarParser.parse("+exp spinach 2d #fridge", searchEngine: engine) {
            #expect(parsed?.name == "spinach")
            #expect(parsed?.daysRemaining == 2)
        } else {
            Issue.record("Expected .addExpiry intent")
        }

        if case .addFocus(let title) = CommandBarParser.parse("+todo ship Darc v1", searchEngine: engine) {
            #expect(title == "ship Darc v1")
        } else {
            Issue.record("Expected .addFocus intent")
        }

        if case .jumpDistrict(let district) = CommandBarParser.parse("@pantry", searchEngine: engine) {
            #expect(district == .pantryVault)
        } else {
            Issue.record("Expected .jumpDistrict(.pantryVault)")
        }

        if case .runCommand(let action) = CommandBarParser.parse(">sleep", searchEngine: engine) {
            #expect(action == .sleepAllTabs)
        } else {
            Issue.record("Expected .runCommand(.sleepAllTabs)")
        }

        if case .navigateURL(let url) = CommandBarParser.parse("developer.apple.com", searchEngine: engine) {
            #expect(url.absoluteString == "https://developer.apple.com")
        } else {
            Issue.record("Expected .navigateURL")
        }

        if case .searchGoogle(let query, let url) = CommandBarParser.parse("low ram macos browser", searchEngine: engine) {
            #expect(query == "low ram macos browser")
            #expect(url.host?.contains("google.com") == true)
        } else {
            Issue.record("Expected .searchGoogle default intent")
        }
    }

    @Test("PeekConfig honors shortcut-only vs auto-peek and Shift inversion")
    func peekTriggerRules() {
        let url = URL(string: "https://example.com/article")!

        let shortcutCfg = PeekConfig(mode: .shortcutOnly)
        #expect(shortcutCfg.shouldOpenInPeek(url: url, isNewWindow: true, shiftHeld: false) == false)
        #expect(shortcutCfg.shouldOpenInPeek(url: url, isNewWindow: true, shiftHeld: true) == true)

        let autoCfg = PeekConfig(mode: .autoPeek)
        #expect(autoCfg.shouldOpenInPeek(url: url, isNewWindow: true, shiftHeld: false) == true)
        #expect(autoCfg.shouldOpenInPeek(url: url, isNewWindow: true, shiftHeld: true) == false)
    }

    @Test("ContentBlockerRuleBuilder appends ignore-previous-rules for allowlisted domains")
    func contentBlockerAllowlist() throws {
        let base = #"[{"trigger":{"url-filter":"doubleclick\\.net"},"action":{"type":"block"}}]"#
        let merged = ContentBlockerRuleBuilder.buildRulesJSON(baseRulesJSON: base, allowlistDomains: ["Example.com"])
        let data = try #require(merged.data(using: .utf8))
        let arr = try #require(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        #expect(arr.count == 2)
        let action = arr[1]["action"] as? [String: String]
        #expect(action?["type"] == "ignore-previous-rules")
    }

    @Test("SVGPathLoader parses viewBox, path, and polygon geometry cleanly")
    func svgParsing() {
        let svg = """
        <svg viewBox="0 0 320 320" xmlns="http://www.w3.org/2000/svg">
          <g id="tower">
            <polygon points="100,100 160,70 220,100 160,130" fill="#252B3B" stroke="#364057" stroke-width="1"/>
            <path d="M120 140 L160 120 L200 140 Z" stroke="#7BA4FF" fill="none"/>
          </g>
        </svg>
        """
        let doc = SVGPathLoader.parse(xml: svg)
        #expect(doc.viewBox.width == 320)
        #expect(doc.shapes.count == 2)
        #expect(doc.shapes[0].fillHex == "#252B3B")
        #expect(doc.shapes[1].strokeHex == "#7BA4FF")
    }

    @Test("RGBAColorComponents parses 6-digit and 8-digit hex strings")
    func hexParsing() {
        let solid = RGBAColorComponents.parse(hex: "#F5A623")
        #expect(abs(solid.red - 245.0 / 255.0) < 0.001)
        #expect(abs(solid.alpha - 1.0) < 0.001)

        let translucent = RGBAColorComponents.parse(hex: "#161B26D9")
        #expect(abs(translucent.alpha - 217.0 / 255.0) < 0.005)
    }
}
