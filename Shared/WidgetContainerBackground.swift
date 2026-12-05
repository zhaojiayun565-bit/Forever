import MapKit
import SwiftUI
import WidgetKit

// MARK: - Container background

extension EnvironmentValues {
    /// Content margins applied by in-app widget previews, standing in for the system's widget
    /// content margins (the background still fills the full widget, as in the extension).
    @Entry var widgetPreviewContentMargins: EdgeInsets = EdgeInsets()
}

/// Uses the widget container background in the extension and a standard background in the
/// main app, so the same widget views render identically in in-app previews.
private struct WidgetContainerBackgroundModifier<Background: View>: ViewModifier {
    @Environment(\.widgetPreviewContentMargins) private var previewMargins
    let background: () -> Background

    func body(content: Content) -> some View {
        if Bundle.main.bundleURL.pathExtension == "appex" {
            content.containerBackground(for: .widget) { background() }
        } else {
            // Like a widget, content is centered in the full frame and the background fills it.
            content
                .padding(previewMargins)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { background() }
        }
    }
}

extension View {
    /// Widget container background that also renders when the view is hosted in the app.
    func widgetContainerBackground<Background: View>(
        @ViewBuilder _ background: @escaping () -> Background
    ) -> some View {
        modifier(WidgetContainerBackgroundModifier(background: background))
    }
}

// MARK: - Distance map snapshot

enum DistanceMapSnapshot {
    /// Renders a static edge-to-edge map image framing both partners (widget-safe).
    static func make(
        myCoord: CLLocationCoordinate2D,
        partnerCoord: CLLocationCoordinate2D,
        size: CGSize
    ) async throws -> UIImage {
        let midpoint = CLLocationCoordinate2D(
            latitude: (myCoord.latitude + partnerCoord.latitude) / 2,
            longitude: (myCoord.longitude + partnerCoord.longitude) / 2
        )
        let latDelta = abs(myCoord.latitude - partnerCoord.latitude)
        let lonDelta = abs(myCoord.longitude - partnerCoord.longitude)
        let minSpan = 0.02
        let padding = 1.7

        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(
            center: midpoint,
            span: MKCoordinateSpan(
                latitudeDelta: max(latDelta * padding, minSpan),
                longitudeDelta: max(lonDelta * padding, minSpan)
            )
        )
        options.size = size

        let snapshotter = MKMapSnapshotter(options: options)
        let snapshot = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<MKMapSnapshotter.Snapshot, Error>) in
            snapshotter.start { result, error in
                if let result {
                    continuation.resume(returning: result)
                } else {
                    continuation.resume(throwing: error ?? URLError(.unknown))
                }
            }
        }

        return snapshot.image
    }
}
