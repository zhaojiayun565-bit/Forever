//
//  ScreenshotMode.swift
//  Forever
//
//  DEBUG-only screenshot mode for App Store asset generation.
//  Boots the app into specific screens with fictional sample data.
//  Makes no network writes, requires no sign-in, touches no RevenueCat.
//

#if DEBUG

import CoreLocation
import Foundation
import SwiftUI

// MARK: - Launch Arguments

/// Launch argument to enable screenshot mode: -screenshotMode <screenName>
/// Screen names: us, map, pairing, drawing, widgets, distance, message, question
enum ScreenshotLaunchArgument {
    static let screenshotMode = "-screenshotMode"
    
    static func screenName() -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: screenshotMode), idx + 1 < args.count else {
            return nil
        }
        return args[idx + 1]
    }
    
    static var isScreenshotMode: Bool {
        ProcessInfo.processInfo.arguments.contains(screenshotMode)
    }
}

// MARK: - Fictional Sample Data

/// Maya Chen and Ethan Brooks - our fictional couple for screenshots
enum ScreenshotSampleData {
    // MARK: Profile Data
    static let mayaId = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    static let ethanId = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    static let coupleId = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
    
    static let mayaName = "Maya"
    static let ethanName = "Ethan"
    
    static let daysTogether = 847
    static let distanceKm = 3360.0
    static let distanceLabel = "3,360 km"
    
    static let pairingCode = "482 917"
    
    // Maya is in Toronto, Ethan is in Vancouver
    static let mayaCoordinate = CLLocationCoordinate2D(latitude: 43.6532, longitude: -79.3832)
    static let ethanCoordinate = CLLocationCoordinate2D(latitude: 49.2827, longitude: -123.1207)
    
    // Memory map pins
    // Toronto area pins - clustered for portrait map display
    static let highParkCoordinate = CLLocationCoordinate2D(latitude: 43.6465, longitude: -79.4637)
    static let torontoIslandCoordinate = CLLocationCoordinate2D(latitude: 43.6205, longitude: -79.3782)
    static let niagaraFallsCoordinate = CLLocationCoordinate2D(latitude: 43.0896, longitude: -79.0849)
    static let scarboroughBluffsCoordinate = CLLocationCoordinate2D(latitude: 43.7114, longitude: -79.2314)
    
    static let highParkNote = "First date"
    static let torontoIslandNote = "Picnic on the island"
    static let niagaraFallsNote = "Day trip"
    static let scarboroughBluffsNote = "Sunset walk"
    
    // Lock screen message (short to avoid clipping in widget bubble)
    static let lockScreenMessage = "Miss you!"
    
    // Daily question
    static let dailyQuestionText = "What's one thing you'd want us to do together this month?"
    static let mayaAnswer = "Visit your city and explore your favorite coffee shops"
    static let ethanAnswer = "Have a cozy movie marathon over video call"
    static let questionStreakCount = 23
    
    // Anniversary date (847 days ago)
    static var anniversaryDate: Date {
        Calendar.current.date(byAdding: .day, value: -daysTogether, to: Date()) ?? Date()
    }
    
    // MARK: Widget Entry
    
    static func sampleWidgetEntry() -> SimpleEntry {
        SimpleEntry(
            date: Date(),
            distance: distanceKm / 1.609344, // Store in miles, display converts
            noteImage: nil, // Will be set when we render the doodle
            distanceUnit: "km",
            myName: mayaName,
            partnerName: ethanName,
            myMessage: "Miss you",
            partnerMessage: lockScreenMessage,
            myAvatarImage: nil,
            partnerAvatarImage: nil,
            anniversaryDate: anniversaryDate,
            myCoordinate: mayaCoordinate,
            partnerCoordinate: ethanCoordinate,
            mapSnapshot: nil,
            partnerLocationUpdatedAt: Date()
        )
    }
    
    // MARK: Sample Profile
    
    static func mayaProfile() -> Profile {
        Profile(
            id: mayaId,
            pairingCode: pairingCode.replacingOccurrences(of: " ", with: ""),
            latitude: mayaCoordinate.latitude,
            longitude: mayaCoordinate.longitude,
            batteryLevel: 85,
            latestNoteUrl: nil,
            displayName: mayaName,
            partnerNickname: ethanName,
            avatarUrl: nil,
            latestMessage: "Miss you",
            anniversaryDate: anniversaryDate,
            deviceToken: nil,
            isPremium: true,
            premiumExpiresAt: Date().addingTimeInterval(365 * 24 * 60 * 60),
            createdAt: anniversaryDate
        )
    }
    
    static func ethanProfile() -> Profile {
        Profile(
            id: ethanId,
            pairingCode: nil,
            latitude: ethanCoordinate.latitude,
            longitude: ethanCoordinate.longitude,
            batteryLevel: 72,
            latestNoteUrl: nil,
            displayName: ethanName,
            partnerNickname: nil,
            avatarUrl: nil,
            latestMessage: lockScreenMessage,
            anniversaryDate: anniversaryDate,
            deviceToken: nil,
            isPremium: true,
            premiumExpiresAt: Date().addingTimeInterval(365 * 24 * 60 * 60),
            createdAt: anniversaryDate
        )
    }
    
    static func sampleCouple() -> Couple {
        Couple(
            id: coupleId,
            user1Id: mayaId,
            user2Id: ethanId,
            boardWallpaperUrl: nil,
            questionsStreakCount: questionStreakCount,
            createdAt: anniversaryDate
        )
    }
    
    static func sampleMemories() -> [CoupleMemory] {
        [
            CoupleMemory(
                id: UUID(),
                coupleId: coupleId,
                creatorId: mayaId,
                imageUrls: [],
                latitude: highParkCoordinate.latitude,
                longitude: highParkCoordinate.longitude,
                createdAt: Date().addingTimeInterval(-60 * 60 * 24 * 30),
                note: highParkNote
            ),
            CoupleMemory(
                id: UUID(),
                coupleId: coupleId,
                creatorId: ethanId,
                imageUrls: [],
                latitude: torontoIslandCoordinate.latitude,
                longitude: torontoIslandCoordinate.longitude,
                createdAt: Date().addingTimeInterval(-60 * 60 * 24 * 180),
                note: torontoIslandNote
            ),
            CoupleMemory(
                id: UUID(),
                coupleId: coupleId,
                creatorId: mayaId,
                imageUrls: [],
                latitude: niagaraFallsCoordinate.latitude,
                longitude: niagaraFallsCoordinate.longitude,
                createdAt: Date().addingTimeInterval(-60 * 60 * 24 * 90),
                note: niagaraFallsNote
            ),
            CoupleMemory(
                id: UUID(),
                coupleId: coupleId,
                creatorId: ethanId,
                imageUrls: [],
                latitude: scarboroughBluffsCoordinate.latitude,
                longitude: scarboroughBluffsCoordinate.longitude,
                createdAt: Date().addingTimeInterval(-60 * 60 * 24 * 60),
                note: scarboroughBluffsNote
            )
        ]
    }
}

// MARK: - Screenshot App State

/// A minimal AppStateManager replacement for screenshots that uses in-memory data only.
@MainActor
@Observable
final class ScreenshotAppState {
    var currentUser: Profile?
    var currentCouple: Couple?
    var partnerProfile: Profile?
    var memories: [CoupleMemory] = []
    var myAvatarImage: UIImage?
    var isLoading = false
    
    var partnerDisplayName: String {
        partnerProfile?.displayName ?? "Partner"
    }
    
    init() {
        currentUser = ScreenshotSampleData.mayaProfile()
        currentCouple = ScreenshotSampleData.sampleCouple()
        partnerProfile = ScreenshotSampleData.ethanProfile()
        memories = ScreenshotSampleData.sampleMemories()
    }
}

// MARK: - Screenshot Screens Enum

enum ScreenshotScreen: String, CaseIterable {
    case us = "us"
    case widgets = "widgets"
    case distance = "distance"
    case map = "map"
    case drawing = "drawing"
    case message = "message"
    case question = "question"
    case pairing = "pairing"
    
    var frameNumber: Int {
        switch self {
        case .us: return 1
        case .widgets: return 2
        case .distance: return 3
        case .map: return 4
        case .drawing: return 5
        case .message: return 6
        case .question: return 7
        case .pairing: return 8
        }
    }
    
    var headline: String {
        switch self {
        case .us: return "Every day counts"
        case .widgets: return "Five widgets, always close"
        case .distance: return "How far apart are you?"
        case .map: return "Pin the moments that matter"
        case .drawing: return "Leave a note on their Home Screen"
        case .message: return "A love note at a glance"
        case .question: return "One question, two answers"
        case .pairing: return "Connect with a six-digit code"
        }
    }
    
    var subhead: String {
        switch self {
        case .us: return "See your days together at a glance"
        case .widgets: return "Home Screen and Lock Screen"
        case .distance: return "Right on the Home or Lock Screen"
        case .map: return "Photos, notes, and places you share"
        case .drawing: return "Draw together in real time"
        case .message: return "Short messages on the Lock Screen"
        case .question: return "Reveal them together"
        case .pairing: return "Share it, then link your phones"
        }
    }
    
    var outputFileName: String {
        let number = String(format: "%02d", frameNumber)
        switch self {
        case .us: return "\(number)-every-day-counts"
        case .widgets: return "\(number)-widgets"
        case .distance: return "\(number)-distance"
        case .map: return "\(number)-map"
        case .drawing: return "\(number)-drawing"
        case .message: return "\(number)-message"
        case .question: return "\(number)-question"
        case .pairing: return "\(number)-pairing"
        }
    }
}

#endif
