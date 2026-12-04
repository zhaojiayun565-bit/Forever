//
//  ScreenshotWidgetPreviews.swift
//  Forever
//
//  Widget preview views using the real CoupleWidget SwiftUI code with sample entries.
//

#if DEBUG

import MapKit
import SwiftUI
@preconcurrency import WidgetKit

// MARK: - Distance Widget Preview (Home Screen)

struct ScreenshotDistanceWidgetPreview: View {
    let family: WidgetFamily
    @State private var mapSnapshot: UIImage?
    
    var body: some View {
        Group {
            if let snapshot = mapSnapshot {
                DistanceWidgetView(
                    entry: entryWithSnapshot(snapshot),
                    layoutFamily: family
                )
            } else {
                DistanceWidgetView(
                    entry: ScreenshotSampleData.sampleWidgetEntry(),
                    layoutFamily: family
                )
                .task {
                    await generateMapSnapshot()
                }
            }
        }
    }
    
    private func entryWithSnapshot(_ snapshot: UIImage) -> SimpleEntry {
        var entry = ScreenshotSampleData.sampleWidgetEntry()
        return SimpleEntry(
            date: entry.date,
            distance: entry.distance,
            noteImage: entry.noteImage,
            distanceUnit: entry.distanceUnit,
            myName: entry.myName,
            partnerName: entry.partnerName,
            myMessage: entry.myMessage,
            partnerMessage: entry.partnerMessage,
            myAvatarImage: entry.myAvatarImage,
            partnerAvatarImage: entry.partnerAvatarImage,
            anniversaryDate: entry.anniversaryDate,
            myCoordinate: entry.myCoordinate,
            partnerCoordinate: entry.partnerCoordinate,
            mapSnapshot: snapshot,
            partnerLocationUpdatedAt: entry.partnerLocationUpdatedAt
        )
    }
    
    @MainActor
    private func generateMapSnapshot() async {
        let myCoord = ScreenshotSampleData.mayaCoordinate
        let partnerCoord = ScreenshotSampleData.ethanCoordinate
        
        let size: CGSize
        switch family {
        case .systemMedium:
            size = CGSize(width: 360, height: 170)
        default:
            size = CGSize(width: 170, height: 170)
        }
        
        do {
            let snapshot = try await makeMapSnapshot(
                myCoord: myCoord,
                partnerCoord: partnerCoord,
                size: size
            )
            self.mapSnapshot = snapshot
        } catch {
            print("Map snapshot error: \(error)")
        }
    }
    
    private func makeMapSnapshot(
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

// MARK: - Days Together Widget Preview

struct ScreenshotDaysTogetherWidgetPreview: View {
    let family: WidgetFamily
    
    private var daysTogether: Int {
        ScreenshotSampleData.daysTogether
    }
    
    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                accessoryCircularView
            default:
                systemSmallView
            }
        }
        .background {
            if family == .accessoryCircular {
                Color.clear
            } else {
                ZStack {
                    Color.black.opacity(0.32)
                    Color(red: 0.16, green: 0.13, blue: 0.18).opacity(0.58)
                }
            }
        }
    }
    
    private var accessoryCircularView: some View {
        ZStack {
            Circle().fill(Color.clear)
            VStack(spacing: 0) {
                Image(systemName: "heart.fill")
                    .font(.caption2)
                Text("\(daysTogether)")
                    .font(ForeverFont.header(size: 18, relativeTo: .headline))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
        }
    }
    
    private var systemSmallView: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                ForeverMonogramBubble(
                    name: ScreenshotSampleData.mayaName,
                    size: 54,
                    style: .glassDark
                )
                
                ForeverMonogramBubble(
                    name: ScreenshotSampleData.ethanName,
                    size: 54,
                    style: .glassDark
                )
            }
            .overlay {
                Image(systemName: "heart.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            
            VStack(spacing: -2) {
                Text("\(daysTogether)")
                    .font(ForeverFont.header(size: 30, relativeTo: .largeTitle))
                    .foregroundStyle(.white)
                
                Text("Days Together")
                    .font(ForeverFont.subheader(size: 13, relativeTo: .caption))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Drawing Widget Preview (Partner Note)

struct ScreenshotDrawingWidgetPreview: View {
    var body: some View {
        ZStack {
            // Dark background
            Color.black
            
            // Render the doodle matching the drawing screen
            Canvas { context, size in
                // Draw heart
                let heartCenterX = size.width * 0.32
                let heartCenterY = size.height * 0.48
                let heartSize: CGFloat = min(size.width, size.height) * 0.32
                
                let heartPath = Path { path in
                    path.move(to: CGPoint(x: heartCenterX, y: heartCenterY + heartSize * 0.35))
                    path.addCurve(
                        to: CGPoint(x: heartCenterX - heartSize * 0.5, y: heartCenterY - heartSize * 0.15),
                        control1: CGPoint(x: heartCenterX - heartSize * 0.1, y: heartCenterY + heartSize * 0.1),
                        control2: CGPoint(x: heartCenterX - heartSize * 0.5, y: heartCenterY + heartSize * 0.15)
                    )
                    path.addCurve(
                        to: CGPoint(x: heartCenterX, y: heartCenterY - heartSize * 0.1),
                        control1: CGPoint(x: heartCenterX - heartSize * 0.5, y: heartCenterY - heartSize * 0.4),
                        control2: CGPoint(x: heartCenterX - heartSize * 0.15, y: heartCenterY - heartSize * 0.35)
                    )
                    path.addCurve(
                        to: CGPoint(x: heartCenterX + heartSize * 0.5, y: heartCenterY - heartSize * 0.15),
                        control1: CGPoint(x: heartCenterX + heartSize * 0.15, y: heartCenterY - heartSize * 0.35),
                        control2: CGPoint(x: heartCenterX + heartSize * 0.5, y: heartCenterY - heartSize * 0.4)
                    )
                    path.addCurve(
                        to: CGPoint(x: heartCenterX, y: heartCenterY + heartSize * 0.35),
                        control1: CGPoint(x: heartCenterX + heartSize * 0.5, y: heartCenterY + heartSize * 0.15),
                        control2: CGPoint(x: heartCenterX + heartSize * 0.1, y: heartCenterY + heartSize * 0.1)
                    )
                }
                
                context.stroke(heartPath, with: .color(.pink), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                
                // Draw "miss u" text clearly
                let textX = size.width * 0.62
                let textY = size.height * 0.46
                
                context.draw(
                    Text("miss u")
                        .font(.system(size: 18, weight: .medium, design: .rounded))
                        .foregroundStyle(.white),
                    at: CGPoint(x: textX, y: textY)
                )
            }
        }
    }
}

// MARK: - Lock Screen Message Widget Preview

struct ScreenshotLockScreenMessageWidgetPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(ScreenshotSampleData.ethanName)
                .font(ForeverFont.caption(.caption2))
                .lineLimit(1)
            Text(ScreenshotSampleData.lockScreenMessage)
                .font(ForeverFont.bold(.headline))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
    }
}

// MARK: - Lock Screen Distance Widget Preview

struct ScreenshotDistanceLockScreenWidgetPreview: View {
    private var distanceText: String {
        ScreenshotSampleData.distanceLabel
    }
    
    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Text("DISTANCE")
                    .font(ForeverFont.bold(size: 10, relativeTo: .caption2))
                    .foregroundStyle(.secondary)
                Text(distanceText)
                    .font(ForeverFont.header(size: 12, relativeTo: .caption))
            }
            
            // Monograms with dynamic spacing
            HStack(spacing: 20) {
                ForeverMonogramBubble(
                    name: ScreenshotSampleData.mayaName,
                    size: 26,
                    style: .glassDark
                )
                
                HStack(spacing: 2) {
                    Rectangle()
                        .fill(.secondary.opacity(0.5))
                        .frame(width: 15, height: 1)
                    
                    Image(systemName: "heart.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    
                    Rectangle()
                        .fill(.secondary.opacity(0.5))
                        .frame(width: 15, height: 1)
                }
                
                ForeverMonogramBubble(
                    name: ScreenshotSampleData.ethanName,
                    size: 26,
                    style: .glassDark
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#endif
