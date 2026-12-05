//
//  ScreenshotWidgetPreviews.swift
//  Forever
//
//  Hosts the real widget views (Shared/) at 6.9" iPhone sizes for screenshot mode.
//

#if DEBUG

import Observation
import SwiftUI
import WidgetKit

// MARK: - Metrics

/// Widget and Lock Screen metrics on the 6.9" iPhone (440 × 956 pt).
enum ScreenshotWidgetMetrics {
    static let small = CGSize(width: 170, height: 170)
    static let medium = CGSize(width: 364, height: 170)
    static let large = CGSize(width: 364, height: 382)
    static let accessoryRectangular = CGSize(width: 172, height: 76)
    static let accessoryCircular = CGSize(width: 76, height: 76)
    static let gridSpacing: CGFloat = 24
    static let cornerRadius: CGFloat = 23
    /// Default system content margin for Home Screen widgets on iPhone.
    static let contentMargin: CGFloat = 16

    /// Point size for a widget family.
    static func size(for family: WidgetFamily) -> CGSize {
        switch family {
        case .systemMedium: medium
        case .systemLarge: large
        case .accessoryRectangular: accessoryRectangular
        case .accessoryCircular: accessoryCircular
        default: small
        }
    }
}

// MARK: - Hosts

/// A real Home Screen widget view at its system size, content margins, and corner radius.
struct ScreenshotHomeWidget<Content: View>: View {
    let family: WidgetFamily
    @ViewBuilder var content: Content

    var body: some View {
        let size = ScreenshotWidgetMetrics.size(for: family)
        content
            .environment(\.widgetPreviewContentMargins, EdgeInsets(
                top: ScreenshotWidgetMetrics.contentMargin,
                leading: ScreenshotWidgetMetrics.contentMargin,
                bottom: ScreenshotWidgetMetrics.contentMargin,
                trailing: ScreenshotWidgetMetrics.contentMargin
            ))
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: ScreenshotWidgetMetrics.cornerRadius, style: .continuous))
    }
}

/// A real Lock Screen accessory widget view, emulating the system's vibrant rendering:
/// the view's luminance becomes the opacity of a single Lock Screen tint.
struct ScreenshotLockWidget<Content: View>: View {
    let family: WidgetFamily
    var tint: Color = ScreenshotLockScreenStyle.tint
    @ViewBuilder var content: Content

    var body: some View {
        let size = ScreenshotWidgetMetrics.size(for: family)
        tint
            .frame(width: size.width, height: size.height)
            .mask {
                // Over opaque black, luminance maps cleanly: black → clear, white → fully tinted.
                ZStack {
                    Color.black
                    content
                        .foregroundStyle(.white)
                        .environment(\.colorScheme, .dark)
                }
                .frame(width: size.width, height: size.height)
                .compositingGroup()
                .luminanceToAlpha()
            }
    }
}

/// Lock Screen colors used on the light blush wallpaper.
enum ScreenshotLockScreenStyle {
    static let tint = Color(red: 0.42, green: 0.16, blue: 0.27)
}

// MARK: - Assets

/// Produces widget inputs the same way the app and widget Provider do: MKMapSnapshotter
/// maps for Distance and `BoardSnapshotRenderer` for the Partner Note composite.
@MainActor
@Observable
final class ScreenshotWidgetAssets {
    var mediumMap: UIImage?
    var smallMap: UIImage?
    var noteImage: UIImage?

    var isReady: Bool { mediumMap != nil && smallMap != nil && noteImage != nil }

    /// Renders all assets once.
    func load() async {
        guard !isReady else { return }
        let me = ScreenshotSampleData.mayaCoordinate
        let partner = ScreenshotSampleData.ethanCoordinate
        async let medium = try? DistanceMapSnapshot.make(myCoord: me, partnerCoord: partner, size: ScreenshotWidgetMetrics.medium)
        async let small = try? DistanceMapSnapshot.make(myCoord: me, partnerCoord: partner, size: ScreenshotWidgetMetrics.small)
        let boardSize = ScreenshotSampleData.boardSize
        let strokes = ScreenshotDrawing.strokes(authorId: ScreenshotSampleData.mayaId, boardSize: boardSize)
        let noteData = await BoardSnapshotRenderer.widgetSquare(strokes: strokes, wallpaper: nil, boardSize: boardSize)
        noteImage = noteData.flatMap(UIImage.init(data:))
        mediumMap = await medium
        smallMap = await small
    }

    /// Sample entry carrying the rendered assets.
    func entry(family: WidgetFamily = .systemSmall, partnerMessage: String = ScreenshotSampleData.lockScreenMessage) -> SimpleEntry {
        ScreenshotSampleData.sampleWidgetEntry(
            partnerMessage: partnerMessage,
            noteImage: noteImage,
            mapSnapshot: family == .systemMedium ? mediumMap : smallMap
        )
    }
}

// MARK: - Wallpaper

/// The generated light blush wallpaper (#FFE3EC → #FFF6F8), with an identical gradient fallback.
struct ScreenshotLightWallpaper: View {
    var body: some View {
        Group {
            if let image = ScreenshotSampleData.lightWallpaper() {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 1.0, green: 0xE3 / 255, blue: 0xEC / 255),
                        Color(red: 1.0, green: 0xF6 / 255, blue: 0xF8 / 255)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .ignoresSafeArea()
    }
}

#endif
