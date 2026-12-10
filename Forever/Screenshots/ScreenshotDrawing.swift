//
//  ScreenshotDrawing.swift
//  Forever
//
//  Sample drawing-board strokes for screenshot mode: a hand-drawn pink heart around a
//  handwritten "miss u", stored exactly like real strokes (width-normalized points).
//

#if DEBUG

import CoreGraphics
import Foundation

enum ScreenshotDrawing {
    static let heartColorHex = "#FF2D55"
    static let inkColorHex = "#FFFFFF"
    /// Matches `LockscreenDrawingBoardView.penWidth` (6pt) on a 440pt-wide board.
    static let penWidthPoints: CGFloat = 6

    /// Strokes for a board of `boardSize`; coordinates are normalized by board width.
    static func strokes(authorId: UUID, boardSize: CGSize) -> [DrawStroke] {
        let width = Double(penWidthPoints / boardSize.width)
        return strokePaths(boardAspect: boardSize.height / boardSize.width).map { path in
            DrawStroke(id: UUID(), authorId: authorId, colorHex: path.colorHex, width: width, points: path.points)
        }
    }

    struct StrokePath {
        let colorHex: String
        let points: [CGPoint]
    }

    /// Heart + lettering polylines, centered on the board's middle square (the widget crop).
    static func strokePaths(boardAspect: CGFloat) -> [StrokePath] {
        let centerY = boardAspect / 2
        var rng = SeededRandom(seed: 7)
        var paths = [StrokePath(colorHex: heartColorHex, points: heartPoints(centerY: centerY, rng: &rng))]
        paths += letteringPaths(centerY: centerY, rng: &rng).map { StrokePath(colorHex: inkColorHex, points: $0) }
        return paths
    }

    // MARK: - Heart

    /// Parametric heart with gentle wobble, a slight tilt, and an overshooting, unclosed finish.
    private static func heartPoints(centerY: CGFloat, rng: inout SeededRandom) -> [CGPoint] {
        let scale: CGFloat = 0.0262
        let tilt: CGFloat = -0.05
        let start: CGFloat = -0.10
        let end: CGFloat = 2 * .pi + 0.16
        let samples = 220
        return (0...samples).map { i in
            let t = start + (end - start) * CGFloat(i) / CGFloat(samples)
            var x = 16 * pow(sin(t), 3)
            var y = -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))
            let wobble = 1 + 0.018 * sin(3 * t + 0.7) + 0.010 * sin(7 * t + 1.3)
            // The finishing stroke drifts outward so the ends overlap instead of meeting.
            let drift = max(0, t - 2 * .pi + 0.5) * 0.9
            x *= wobble
            y = (y - 2.5) * wobble - drift
            let rx = x * cos(tilt) - y * sin(tilt)
            let ry = x * sin(tilt) + y * cos(tilt)
            return CGPoint(
                x: 0.5 + rx * scale + rng.jitter(0.0008),
                y: centerY - 0.01 + ry * scale + rng.jitter(0.0008)
            )
        }
    }

    // MARK: - Lettering

    /// Cursive "miss u": key points in x-height units (baseline y = 0, x-height y = -1).
    private static let letterStrokes: [[CGPoint]] = [
        // "miss" in one connected stroke
        points([
            (0.00, -0.04), (0.06, -0.70), (0.12, -0.98), (0.17, -0.72), (0.19, -0.30), (0.19, 0.02),
            (0.25, -0.50), (0.33, -0.90), (0.42, -1.00), (0.50, -0.85), (0.52, -0.45), (0.52, 0.02),
            (0.58, -0.50), (0.66, -0.90), (0.75, -1.00), (0.83, -0.85), (0.85, -0.45), (0.85, -0.06), (0.92, 0.02),
            (0.99, -0.35), (1.05, -0.80), (1.08, -0.97), (1.08, -0.60), (1.09, -0.12), (1.15, 0.02), (1.22, -0.10),
            (1.30, -0.55), (1.38, -1.00), (1.39, -0.84), (1.47, -0.58), (1.52, -0.28), (1.46, -0.02), (1.35, 0.01), (1.31, -0.10),
            (1.42, -0.04), (1.55, -0.30),
            (1.66, -0.55), (1.74, -1.00), (1.75, -0.84), (1.83, -0.58), (1.88, -0.28), (1.82, -0.02), (1.71, 0.01), (1.67, -0.10),
            (1.79, -0.03), (1.91, -0.16)
        ]),
        // dot on the i
        points([(1.10, -1.32), (1.14, -1.36)]),
        // "u"
        points([
            (2.21, -0.80), (2.28, -0.97), (2.30, -0.60), (2.31, -0.20), (2.39, 0.02), (2.51, -0.06),
            (2.60, -0.50), (2.64, -0.98), (2.64, -0.60), (2.65, -0.12), (2.71, 0.02), (2.79, -0.12)
        ])
    ]

    private static func points(_ pairs: [(CGFloat, CGFloat)]) -> [CGPoint] {
        pairs.map { CGPoint(x: $0.0, y: $0.1) }
    }

    private static func letteringPaths(centerY: CGFloat, rng: inout SeededRandom) -> [[CGPoint]] {
        let unit: CGFloat = 0.172
        let slant: CGFloat = 0.12
        let allPoints = letterStrokes.flatMap { $0 }
        let minX = allPoints.map { $0.x - $0.y * slant }.min() ?? 0
        let maxX = allPoints.map { $0.x - $0.y * slant }.max() ?? 0
        let originX = 0.5 - (maxX + minX) / 2 * unit
        let baselineY = centerY + 0.5 * unit - 0.012

        return letterStrokes.map { keys in
            let slanted = keys.map { CGPoint(x: $0.x - $0.y * slant, y: $0.y) }
            let smooth = keys.count > 2 ? catmullRom(slanted, samplesPerSegment: 10) : slanted
            return smooth.map { p in
                CGPoint(
                    x: originX + p.x * unit + rng.jitter(0.0006),
                    y: baselineY + p.y * unit + rng.jitter(0.0006)
                )
            }
        }
    }

    /// Uniform Catmull-Rom spline through `points`.
    private static func catmullRom(_ points: [CGPoint], samplesPerSegment: Int) -> [CGPoint] {
        guard points.count > 1 else { return points }
        var result: [CGPoint] = []
        for i in 0..<(points.count - 1) {
            let p0 = points[max(i - 1, 0)]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = points[min(i + 2, points.count - 1)]
            for s in 0..<samplesPerSegment {
                let t = CGFloat(s) / CGFloat(samplesPerSegment)
                let t2 = t * t
                let t3 = t2 * t
                let x = 0.5 * ((2 * p1.x) + (-p0.x + p2.x) * t + (2 * p0.x - 5 * p1.x + 4 * p2.x - p3.x) * t2 + (-p0.x + 3 * p1.x - 3 * p2.x + p3.x) * t3)
                let y = 0.5 * ((2 * p1.y) + (-p0.y + p2.y) * t + (2 * p0.y - 5 * p1.y + 4 * p2.y - p3.y) * t2 + (-p0.y + 3 * p1.y - 3 * p2.y + p3.y) * t3)
                result.append(CGPoint(x: x, y: y))
            }
        }
        result.append(points[points.count - 1])
        return result
    }
}

/// Deterministic LCG so the sample drawing is identical on every capture.
struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// Uniform value in `-amount...amount`.
    mutating func jitter(_ amount: CGFloat) -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        let unit = CGFloat(state >> 11) / CGFloat(1 << 53)
        return (unit * 2 - 1) * amount
    }
}

#endif
