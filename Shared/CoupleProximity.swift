import CoreLocation
import Foundation

/// How close the couple is, derived from both last-known locations and how fresh they are.
/// Shared by every distance surface (home-screen and lock-screen widgets) so they agree.
nonisolated struct CoupleProximity: Equatable {
    enum Status: Equatable {
        /// At least one partner has never shared a location.
        case unavailable
        /// Both fresh and within `togetherRadius`.
        case together
        /// Within `togetherRadius`, but a location is too old to claim "together".
        case nearbyUnconfirmed
        /// Apart by this many meters (possibly with stale data; see `age`).
        case apart(CLLocationDistance)
    }

    /// Couples closer than this count as together; covers GPS / Wi-Fi jitter on both phones.
    static let togetherRadius: CLLocationDistance = 100
    /// "Together" needs both locations newer than this; locations only upload while the app is open.
    static let togetherFreshness: TimeInterval = 12 * 60 * 60
    /// Locations older than this show an "Updated …" age label.
    static let ageLabelThreshold: TimeInterval = 60 * 60

    let status: Status
    /// Age of the older of the two locations at `date`; nil when unknown.
    let age: TimeInterval?

    /// - Parameters:
    ///   - myUpdatedAt: nil for installs that never recorded it; then only the partner's age counts.
    init(
        my: CLLocationCoordinate2D?,
        partner: CLLocationCoordinate2D?,
        myUpdatedAt: Date?,
        partnerUpdatedAt: Date?,
        at date: Date
    ) {
        guard let my, let partner else {
            status = .unavailable
            age = nil
            return
        }
        let oldest = [myUpdatedAt, partnerUpdatedAt].compactMap { $0 }.min()
        age = oldest.map { max(0, date.timeIntervalSince($0)) }

        let meters = CLLocation(latitude: my.latitude, longitude: my.longitude)
            .distance(from: CLLocation(latitude: partner.latitude, longitude: partner.longitude))
        guard meters < Self.togetherRadius else {
            status = .apart(meters)
            return
        }
        let isFresh = partnerUpdatedAt != nil && (age ?? .infinity) < Self.togetherFreshness
        status = isFresh ? .together : .nearbyUnconfirmed
    }

    var isTogether: Bool { status == .together }

    /// Meters apart, when both locations are known.
    var meters: CLLocationDistance? {
        switch status {
        case .unavailable, .nearbyUnconfirmed: nil
        case .together: 0
        case .apart(let meters): meters
        }
    }

    /// Distance in the user's unit: "12 km", "0.4 mi", or "-- km" when it can't be trusted.
    func distanceText(isKilometers: Bool) -> String {
        let unit = isKilometers ? "km" : "mi"
        guard case .apart(let meters) = status else { return "-- \(unit)" }
        let value = meters / (isKilometers ? 1000 : 1609.344)
        let formatted = value < 1 ? String(format: "%.1f", value) : "\(Int(value))"
        return "\(formatted) \(unit)"
    }

    /// "3h ago" / "2d ago" once the older location passes `ageLabelThreshold`; nil while fresh or together.
    var ageText: String? {
        guard !isTogether, let age, age >= Self.ageLabelThreshold else { return nil }
        let hours = Int(age / 3600)
        return hours < 24 ? "\(hours)h ago" : "\(hours / 24)d ago"
    }

    /// Future dates at which `ageText` or the together/unconfirmed state can change.
    static func changeDates(after now: Date, oldestUpdate: Date?) -> [Date] {
        guard let oldestUpdate else { return [] }
        let hourly = (1..<24).map { oldestUpdate.addingTimeInterval(Double($0) * 3600) }
        let daily = (1...7).map { oldestUpdate.addingTimeInterval(Double($0) * 86_400) }
        return (hourly + daily).filter { $0 > now }
    }
}
