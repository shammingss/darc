// SVGPathLoader.swift
// DarcCore — Lightweight Foundation XMLParser-based SVG geometry loader.
// Lets users drop Figma-exported architectural SVGs into ~/.config/darc/assets/svg/<district>.svg
// and render them directly in Darc's SwiftUI Canvas with zero recompile and zero dependencies.

import CoreGraphics
import Foundation

public struct VectorDrawCommand: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case moveTo(CGPoint)
        case lineTo(CGPoint)
        case quadCurveTo(control: CGPoint, end: CGPoint)
        case cubicCurveTo(c1: CGPoint, c2: CGPoint, end: CGPoint)
        case close
    }

    public let commands: [Kind]
    public let strokeHex: String?
    public let fillHex: String?
    public let strokeWidth: CGFloat
    public let opacity: CGFloat

    public init(
        commands: [Kind],
        strokeHex: String? = nil,
        fillHex: String? = nil,
        strokeWidth: CGFloat = 1.0,
        opacity: CGFloat = 1.0
    ) {
        self.commands = commands
        self.strokeHex = strokeHex
        self.fillHex = fillHex
        self.strokeWidth = strokeWidth
        self.opacity = opacity
    }
}

public struct ParsedSVGDocument: Sendable, Equatable {
    public let viewBox: CGRect
    public let shapes: [VectorDrawCommand]

    public init(viewBox: CGRect, shapes: [VectorDrawCommand]) {
        self.viewBox = viewBox
        self.shapes = shapes
    }
}

public enum SVGPathLoader {
    public static func load(from url: URL) throws -> ParsedSVGDocument {
        let data = try Data(contentsOf: url)
        return parse(data: data)
    }

    public static func parse(xml: String) -> ParsedSVGDocument {
        guard let data = xml.data(using: .utf8) else {
            return ParsedSVGDocument(viewBox: CGRect(x: 0, y: 0, width: 320, height: 320), shapes: [])
        }
        return parse(data: data)
    }

    public static func parse(data: Data) -> ParsedSVGDocument {
        let delegate = SVGXMLDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return ParsedSVGDocument(viewBox: delegate.viewBox, shapes: delegate.shapes)
    }

    /// Parses an SVG `d` attribute supporting M/m, L/l, H/h, V/v, Q/q, C/c, Z/z commands.
    public static func parsePathData(_ d: String) -> [VectorDrawCommand.Kind] {
        let tokens = tokenizePath(d)
        var result: [VectorDrawCommand.Kind] = []
        var idx = 0
        var activeCommand: Character = "M"
        var current = CGPoint.zero
        var subpathStart = CGPoint.zero

        func readNumber() -> CGFloat? {
            guard idx < tokens.count, let value = Double(tokens[idx]) else { return nil }
            idx += 1
            return CGFloat(value)
        }

        while idx < tokens.count {
            let tok = tokens[idx]
            if tok.count == 1, let ch = tok.first, ch.isLetter {
                activeCommand = ch
                idx += 1
                if ch == "Z" || ch == "z" {
                    result.append(.close)
                    current = subpathStart
                }
                continue
            }

            switch activeCommand {
            case "M", "m":
                guard let x = readNumber(), let y = readNumber() else { idx += 1; continue }
                let pt = activeCommand == "m" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                result.append(.moveTo(pt))
                current = pt
                subpathStart = pt
                activeCommand = (activeCommand == "m") ? "l" : "L"
            case "L", "l":
                guard let x = readNumber(), let y = readNumber() else { idx += 1; continue }
                let pt = activeCommand == "l" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                result.append(.lineTo(pt))
                current = pt
            case "H", "h":
                guard let x = readNumber() else { idx += 1; continue }
                let pt = CGPoint(x: activeCommand == "h" ? current.x + x : x, y: current.y)
                result.append(.lineTo(pt))
                current = pt
            case "V", "v":
                guard let y = readNumber() else { idx += 1; continue }
                let pt = CGPoint(x: current.x, y: activeCommand == "v" ? current.y + y : y)
                result.append(.lineTo(pt))
                current = pt
            case "Q", "q":
                guard let cx = readNumber(), let cy = readNumber(),
                      let ex = readNumber(), let ey = readNumber()
                else { idx += 1; continue }
                let rel = (activeCommand == "q")
                let c = rel ? CGPoint(x: current.x + cx, y: current.y + cy) : CGPoint(x: cx, y: cy)
                let e = rel ? CGPoint(x: current.x + ex, y: current.y + ey) : CGPoint(x: ex, y: ey)
                result.append(.quadCurveTo(control: c, end: e))
                current = e
            case "C", "c":
                guard let c1x = readNumber(), let c1y = readNumber(),
                      let c2x = readNumber(), let c2y = readNumber(),
                      let ex = readNumber(), let ey = readNumber()
                else { idx += 1; continue }
                let rel = (activeCommand == "c")
                let c1 = rel ? CGPoint(x: current.x + c1x, y: current.y + c1y) : CGPoint(x: c1x, y: c1y)
                let c2 = rel ? CGPoint(x: current.x + c2x, y: current.y + c2y) : CGPoint(x: c2x, y: c2y)
                let e = rel ? CGPoint(x: current.x + ex, y: current.y + ey) : CGPoint(x: ex, y: ey)
                result.append(.cubicCurveTo(c1: c1, c2: c2, end: e))
                current = e
            case "Z", "z":
                result.append(.close)
                current = subpathStart
                idx += 1
            default:
                idx += 1
            }
        }
        return result
    }

    private static func tokenizePath(_ input: String) -> [String] {
        var tokens: [String] = []
        var buffer = ""

        func flush() {
            if !buffer.isEmpty {
                tokens.append(buffer)
                buffer = ""
            }
        }

        let chars = Array(input)
        for i in 0..<chars.count {
            let ch = chars[i]
            if ch.isLetter && ch != "e" && ch != "E" {
                flush()
                tokens.append(String(ch))
            } else if ch == "," || ch.isWhitespace {
                flush()
            } else if ch == "-" && !buffer.isEmpty && !buffer.hasSuffix("e") && !buffer.hasSuffix("E") {
                flush()
                buffer.append(ch)
            } else {
                buffer.append(ch)
            }
        }
        flush()
        return tokens
    }

    fileprivate static func parsePointPairs(_ pointsString: String) -> [CGPoint] {
        let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ","))
        let numbers = pointsString.components(separatedBy: separators).compactMap { Double($0) }
        var pts: [CGPoint] = []
        var i = 0
        while i + 1 < numbers.count {
            pts.append(CGPoint(x: numbers[i], y: numbers[i + 1]))
            i += 2
        }
        return pts
    }
}

private final class SVGXMLDelegate: NSObject, XMLParserDelegate {
    struct StyleState {
        var stroke: String?
        var fill: String?
        var strokeWidth: CGFloat
        var opacity: CGFloat
    }

    var viewBox = CGRect(x: 0, y: 0, width: 320, height: 320)
    var shapes: [VectorDrawCommand] = []
    private var styleStack: [StyleState] = [StyleState(stroke: nil, fill: nil, strokeWidth: 1.0, opacity: 1.0)]

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        let parent = styleStack.last ?? StyleState(stroke: nil, fill: nil, strokeWidth: 1.0, opacity: 1.0)
        var current = parent
        if let stroke = attributeDict["stroke"] {
            current.stroke = (stroke == "none") ? nil : stroke
        }
        if let fill = attributeDict["fill"] {
            current.fill = (fill == "none") ? nil : fill
        }
        if let sw = attributeDict["stroke-width"], let value = Double(sw) {
            current.strokeWidth = CGFloat(value)
        }
        if let op = attributeDict["opacity"], let value = Double(op) {
            current.opacity = parent.opacity * CGFloat(value)
        }
        styleStack.append(current)

        switch elementName.lowercased() {
        case "svg":
            if let vb = attributeDict["viewBox"] {
                let parts = vb.split(whereSeparator: { $0.isWhitespace || $0 == "," }).compactMap { Double($0) }
                if parts.count == 4 {
                    viewBox = CGRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3])
                }
            } else if let w = attributeDict["width"].flatMap(Double.init),
                      let h = attributeDict["height"].flatMap(Double.init) {
                viewBox = CGRect(x: 0, y: 0, width: w, height: h)
            }

        case "path":
            if let d = attributeDict["d"] {
                let cmds = SVGPathLoader.parsePathData(d)
                if !cmds.isEmpty {
                    shapes.append(VectorDrawCommand(commands: cmds, strokeHex: current.stroke, fillHex: current.fill, strokeWidth: current.strokeWidth, opacity: current.opacity))
                }
            }

        case "polygon", "polyline":
            if let ptsStr = attributeDict["points"] {
                let pts = SVGPathLoader.parsePointPairs(ptsStr)
                if let first = pts.first {
                    var cmds: [VectorDrawCommand.Kind] = [.moveTo(first)]
                    for pt in pts.dropFirst() {
                        cmds.append(.lineTo(pt))
                    }
                    if elementName.lowercased() == "polygon" {
                        cmds.append(.close)
                    }
                    shapes.append(VectorDrawCommand(commands: cmds, strokeHex: current.stroke, fillHex: current.fill, strokeWidth: current.strokeWidth, opacity: current.opacity))
                }
            }

        case "rect":
            let x = CGFloat(attributeDict["x"].flatMap(Double.init) ?? 0)
            let y = CGFloat(attributeDict["y"].flatMap(Double.init) ?? 0)
            let w = CGFloat(attributeDict["width"].flatMap(Double.init) ?? 0)
            let h = CGFloat(attributeDict["height"].flatMap(Double.init) ?? 0)
            if w > 0 && h > 0 {
                let cmds: [VectorDrawCommand.Kind] = [
                    .moveTo(CGPoint(x: x, y: y)),
                    .lineTo(CGPoint(x: x + w, y: y)),
                    .lineTo(CGPoint(x: x + w, y: y + h)),
                    .lineTo(CGPoint(x: x, y: y + h)),
                    .close
                ]
                shapes.append(VectorDrawCommand(commands: cmds, strokeHex: current.stroke, fillHex: current.fill, strokeWidth: current.strokeWidth, opacity: current.opacity))
            }

        case "line":
            let x1 = CGFloat(attributeDict["x1"].flatMap(Double.init) ?? 0)
            let y1 = CGFloat(attributeDict["y1"].flatMap(Double.init) ?? 0)
            let x2 = CGFloat(attributeDict["x2"].flatMap(Double.init) ?? 0)
            let y2 = CGFloat(attributeDict["y2"].flatMap(Double.init) ?? 0)
            let cmds: [VectorDrawCommand.Kind] = [
                .moveTo(CGPoint(x: x1, y: y1)),
                .lineTo(CGPoint(x: x2, y: y2))
            ]
            shapes.append(VectorDrawCommand(commands: cmds, strokeHex: current.stroke, fillHex: current.fill, strokeWidth: current.strokeWidth, opacity: current.opacity))

        default:
            break
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        if styleStack.count > 1 {
            styleStack.removeLast()
        }
    }
}
