import SwiftUI
import WidgetKit

// Widget views shared by the widget extension and in-app previews.

// MARK: - Partner Note

struct DrawingWidgetView: View {
    var entry: SimpleEntry

    var body: some View {
        ZStack {
            if entry.noteImage == nil {
                VStack(spacing: 8) {
                    Image(systemName: "scribble.variable")
                        .font(.largeTitle)
                    Text("Waiting for note...")
                        .font(ForeverFont.caption())
                }
                .foregroundColor(.white.opacity(0.5))
            }
        }
        // Tapping the note widget opens the shared drawing board.
        .widgetURL(URL(string: "forever://drawingboard"))
        // The composite is a pre-flattened square (background + strokes); fill the widget edge-to-edge.
        .widgetContainerBackground {
            if let image = entry.noteImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.black
            }
        }
    }
}

// MARK: - Partner Message (Lock Screen)

struct LockScreenMessageWidgetView: View {
    var entry: SimpleEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let message = cleanedMessage {
                Text(cleanedName ?? "Partner")
                    .font(ForeverFont.caption(.caption2))
                    .lineLimit(1)
                Text(message)
                    .font(ForeverFont.bold(.headline))
                    .lineLimit(2)
            } else {
                Text(cleanedName ?? "Partner")
                    .font(ForeverFont.caption(.caption2))
                    .lineLimit(1)
                Text("No message yet")
                    .font(ForeverFont.bold(.headline))
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetContainerBackground { Color.clear }
    }

    private var cleanedName: String? {
        let value = entry.partnerName.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private var cleanedMessage: String? {
        let value = entry.partnerMessage?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (value?.isEmpty == false) ? value : nil
    }
}

// MARK: - Connected Distance (Lock Screen)

struct DistanceLockScreenWidgetView: View {
    var entry: SimpleEntry

    var distanceText: String { entry.lockScreenDistanceText }

    // Calculate dynamic spacing based on distance.
    // 5000+ miles = max spacing. 0 miles = min spacing (touching the heart).
    var dynamicSpacing: CGFloat {
        guard entry.hasDistanceData else { return 20 }
        if entry.isTogether { return 2.0 }

        let maxDistance: Double = 5000.0
        let maxSpacing: CGFloat = 25.0
        let minSpacing: CGFloat = 2.0
        let percentage = min(max(entry.distance / maxDistance, 0.0), 1.0)
        return minSpacing + (maxSpacing - minSpacing) * CGFloat(percentage)
    }

    var body: some View {
        VStack(spacing: 6) {
            if entry.isTogether {
                Text(SimpleEntry.togetherMessage)
                    .font(ForeverFont.header(size: 12, relativeTo: .caption))
            } else {
                HStack(spacing: 4) {
                    Text(entry.partnerLocationAge?.uppercased() ?? "DISTANCE")
                        .font(ForeverFont.bold(size: 10, relativeTo: .caption2))
                        .foregroundStyle(.secondary)
                    Text(distanceText)
                        .font(ForeverFont.header(size: 12, relativeTo: .caption))
                }
            }

            // Bottom Row: Initials dynamically moving closer to the heart
            HStack(spacing: dynamicSpacing) {
                ForeverMonogramBubble(
                    name: entry.myName,
                    size: 26,
                    style: .glassDark
                )

                // Dashed line and Heart
                HStack(spacing: 2) {
                    Rectangle()
                        .fill(.secondary.opacity(0.5))
                        .frame(width: dynamicSpacing > 5 ? dynamicSpacing - 5 : 0, height: 1)

                    Image(systemName: "heart.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)

                    Rectangle()
                        .fill(.secondary.opacity(0.5))
                        .frame(width: dynamicSpacing > 5 ? dynamicSpacing - 5 : 0, height: 1)
                }

                ForeverMonogramBubble(
                    name: entry.partnerName,
                    size: 26,
                    style: .glassDark
                )
            }
        }
        .widgetContainerBackground { Color.clear }
    }
}

// MARK: - Days Together

struct DaysTogetherWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: SimpleEntry
    /// Overrides widget family when set (required for in-app previews; `widgetFamily` env is read-only in the app).
    var layoutFamily: WidgetFamily? = nil

    private var effectiveFamily: WidgetFamily {
        layoutFamily ?? family
    }

    var body: some View {
        Group {
            switch effectiveFamily {
            case .accessoryCircular:
                accessoryCircularView
            default:
                systemSmallView
            }
        }
        .widgetContainerBackground {
            if effectiveFamily == .accessoryCircular {
                Color.clear
            } else {
                ZStack {
                    Color.black.opacity(0.32)
                    Color(red: 0.16, green: 0.13, blue: 0.18).opacity(0.58)
                }
            }
        }
    }

    private var daysTogether: Int? {
        guard let anniversary = entry.anniversaryDate else { return nil }
        return AnniversaryCalendar.daysTogether(since: anniversary, now: entry.date)
    }

    private var dayText: String {
        if let daysTogether {
            return "\(daysTogether)"
        }
        return "--"
    }

    private var accessoryCircularView: some View {
        ZStack {
            Circle().fill(Color.clear)
            VStack(spacing: 0) {
                Image(systemName: "heart.fill")
                    .font(.caption2)
                Text(dayText)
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
                    name: entry.myName,
                    image: entry.myAvatarImage,
                    size: 54,
                    style: .glassDark
                )

                ForeverMonogramBubble(
                    name: entry.partnerName,
                    image: entry.partnerAvatarImage,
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
                Text(dayText)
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
