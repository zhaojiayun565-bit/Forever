import MapKit
import SwiftUI
import WidgetKit
import os

// MARK: - Provider & Entry (Shared by both widgets)
struct Provider: TimelineProvider {

    private static let fallbackPreviewAnniversaryDate = Calendar.current.date(
        byAdding: .day, value: -825, to: Date()
    ) ?? Date()

    /// Reads anniversary from App Group, falling back to a sample date for widget gallery previews.
    private static func previewAnniversaryDate(from defaults: UserDefaults?) -> Date {
        anniversaryDate(from: defaults) ?? fallbackPreviewAnniversaryDate
    }

    private static func anniversaryDate(from defaults: UserDefaults?) -> Date? {
        guard let timestamp = defaults?.object(forKey: WidgetDefaultsKey.anniversaryDate) as? Double else { return nil }
        return AnniversaryCalendar.localDate(fromStored: Date(timeIntervalSince1970: timestamp))
    }

    func placeholder(in context: Context) -> SimpleEntry {
        let defaults = AppGroup.defaults
        return SimpleEntry(
            date: Date(),
            distance: 1234.0,
            noteImage: nil,
            distanceUnit: "mi",
            myName: "Me",
            partnerName: "Partner",
            myMessage: "I miss you",
            partnerMessage: "Thinking of you",
            myAvatarImage: nil,
            partnerAvatarImage: nil,
            anniversaryDate: Self.previewAnniversaryDate(from: defaults),
            myCoordinate: nil,
            partnerCoordinate: nil,
            mapSnapshot: nil
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> ()) {
        let defaults = AppGroup.defaults
        let myCoord = CLLocationCoordinate2D(latitude: 37.3349, longitude: -122.0090)
        let partnerCoord = CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194)
        Task {
            let snapshot = try? await DistanceMapSnapshot.make(
                myCoord: myCoord,
                partnerCoord: partnerCoord,
                size: context.displaySize
            )
            completion(SimpleEntry(
                date: Date(),
                distance: 1234.0,
                noteImage: nil,
                distanceUnit: "mi",
                myName: "Me",
                partnerName: "Partner",
                myMessage: "I miss you",
                partnerMessage: "Thinking of you",
                myAvatarImage: nil,
                partnerAvatarImage: nil,
                anniversaryDate: Self.previewAnniversaryDate(from: defaults),
                myCoordinate: myCoord,
                partnerCoordinate: partnerCoord,
                mapSnapshot: snapshot
            ))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        Task {
            let defaults = AppGroup.defaults
            let distance = defaults?.double(forKey: WidgetDefaultsKey.partnerDistance) ?? 0.0
            let distanceUnit = defaults?.string(forKey: WidgetDefaultsKey.distanceUnit) ?? "mi"
            let myName = defaults?.string(forKey: WidgetDefaultsKey.myName) ?? "Me"
            let partnerName = defaults?.string(forKey: WidgetDefaultsKey.partnerName) ?? "P"
            let myMessage = defaults?.string(forKey: WidgetDefaultsKey.myMessage)
            let partnerMessage = defaults?.string(forKey: WidgetDefaultsKey.partnerMessage)
            let anniversaryDate = Self.anniversaryDate(from: defaults)
            let myCoordinate = Self.coordinate(
                in: defaults, latKey: WidgetDefaultsKey.myLatitude, lonKey: WidgetDefaultsKey.myLongitude
            )
            let partnerLocationUpdatedAt = (defaults?.object(forKey: WidgetDefaultsKey.partnerLocationUpdatedAt) as? Double)
                .map(Date.init(timeIntervalSince1970:))
            let partnerCoordinate = Self.coordinate(
                in: defaults, latKey: WidgetDefaultsKey.partnerLatitude, lonKey: WidgetDefaultsKey.partnerLongitude
            )

            var downloadedImage: UIImage? = nil
            if let urlString = defaults?.string(forKey: WidgetDefaultsKey.partnerNoteUrl),
               let url = URL(string: urlString) {
                do {
                    let (data, _) = try await URLSession.shared.data(from: url)
                    downloadedImage = UIImage(data: data)
                } catch {
                    Log.widget.error("Note image download failed: \(String(describing: error))")
                }
            }

            var mapSnapshot: UIImage? = nil
            if let myCoord = myCoordinate, let partnerCoord = partnerCoordinate {
                mapSnapshot = try? await DistanceMapSnapshot.make(
                    myCoord: myCoord,
                    partnerCoord: partnerCoord,
                    size: context.displaySize
                )
            }

            async let myAvatar = Self.loadAvatarImage(
                defaults: defaults,
                fileName: AppGroup.myAvatarFileName,
                urlKey: WidgetDefaultsKey.myAvatarUrl
            )
            async let partnerAvatar = Self.loadAvatarImage(
                defaults: defaults,
                fileName: AppGroup.partnerAvatarFileName,
                urlKey: WidgetDefaultsKey.partnerAvatarUrl
            )

            let now = Date()
            let entry = SimpleEntry(
                date: now,
                distance: distance,
                noteImage: downloadedImage,
                distanceUnit: distanceUnit,
                myName: myName,
                partnerName: partnerName,
                myMessage: myMessage,
                partnerMessage: partnerMessage,
                myAvatarImage: await myAvatar,
                partnerAvatarImage: await partnerAvatar,
                anniversaryDate: anniversaryDate,
                myCoordinate: myCoordinate,
                partnerCoordinate: partnerCoordinate,
                mapSnapshot: mapSnapshot,
                partnerLocationUpdatedAt: partnerLocationUpdatedAt
            )

            // Schedule entries at midnight boundaries so "Days Together" increments without app launch.
            let midnightEntries = Self.midnightRefreshDates(after: now, limit: 7)
                .map { date -> SimpleEntry in
                    var refreshed = entry
                    refreshed.date = date
                    return refreshed
                }

            // Extra entries for "Updated Xh ago" label accuracy on distance widgets.
            let ageEntries = SimpleEntry.ageLabelChangeDates(after: now, updatedAt: partnerLocationUpdatedAt)
                .map { date -> SimpleEntry in
                    var aged = entry
                    aged.date = date
                    return aged
                }

            // Merge and sort all scheduled entries, then use .atEnd so iOS refreshes after the last one.
            let allEntries = ([entry] + midnightEntries + ageEntries).sorted { $0.date < $1.date }
            completion(Timeline(entries: allEntries, policy: .atEnd))
        }
    }

    /// Reads a coordinate stored as two doubles in the App Group defaults.
    private static func coordinate(in defaults: UserDefaults?, latKey: String, lonKey: String) -> CLLocationCoordinate2D? {
        guard let lat = defaults?.object(forKey: latKey) as? Double,
              let lon = defaults?.object(forKey: lonKey) as? Double else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    /// Loads an avatar from the App Group cache, falling back to a remote URL.
    private static func loadAvatarImage(
        defaults: UserDefaults?,
        fileName: String,
        urlKey: String
    ) async -> UIImage? {
        if let container = AppGroup.containerURL {
            let fileURL = container.appendingPathComponent(fileName)
            if let data = try? Data(contentsOf: fileURL), let image = UIImage(data: data) {
                return image
            }
        }

        if let urlString = defaults?.string(forKey: urlKey),
           let url = URL(string: urlString),
           let (data, _) = try? await URLSession.shared.data(from: url),
           let image = UIImage(data: data) {
            return image
        }

        return nil
    }

    /// Returns dates at local midnight for the next `limit` days, so widgets can refresh at day boundaries.
    private static func midnightRefreshDates(after date: Date, limit: Int) -> [Date] {
        var calendar = Calendar.current
        calendar.timeZone = .current
        guard let startOfTomorrow = calendar.nextDate(
            after: date,
            matching: DateComponents(hour: 0, minute: 0, second: 0),
            matchingPolicy: .nextTime
        ) else { return [] }

        return (0..<limit).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: startOfTomorrow)
        }
    }
}

// MARK: - Widget Configurations
struct StatusWidget: Widget {
    let kind: String = "StatusWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            DistanceWidgetView(entry: entry)
        }
        .configurationDisplayName("Distance")
        .description("See how far apart you are. Updates when either of you opens Forever.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct DrawingWidget: Widget {
    let kind: String = "DrawingWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            DrawingWidgetView(entry: entry)
        }
        .configurationDisplayName("Partner Note")
        .description("See the latest drawing from your partner.")
        .supportedFamilies([.systemSmall, .systemLarge])
    }
}

struct LockScreenMessageWidget: Widget {
    let kind: String = "LockScreenMessageWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            LockScreenMessageWidgetView(entry: entry)
        }
        .configurationDisplayName("Partner Message")
        .description("Shows your partner's latest lock screen message.")
        .supportedFamilies([.accessoryRectangular])
    }
}

struct DistanceLockScreenWidget: Widget {
    let kind: String = "DistanceLockScreenWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            DistanceLockScreenWidgetView(entry: entry)
        }
        .configurationDisplayName("Connected Distance")
        .description("See how far away you are from each other.")
        .supportedFamilies([.accessoryRectangular])
    }
}

struct DaysTogetherWidget: Widget {
    let kind: String = "DaysTogetherWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            DaysTogetherWidgetView(entry: entry)
        }
        .configurationDisplayName("Days Together")
        .description("Tracks days since your anniversary date.")
        .supportedFamilies([.accessoryCircular, .systemSmall])
    }
}

// MARK: - The Widget Bundle (Registers both widgets)
@main
struct ForeverWidgets: WidgetBundle {
    var body: some Widget {
        StatusWidget()
        DrawingWidget()
        LockScreenMessageWidget()
        DistanceLockScreenWidget()
        DaysTogetherWidget()
    }
}
