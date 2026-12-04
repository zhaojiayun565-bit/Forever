//
//  ScreenshotContentViews.swift
//  Forever
//
//  Content views for each App Store screenshot, using real UI with sample data.
//

#if DEBUG

import MapKit
import SwiftUI
import WidgetKit

// MARK: - Screenshot Root View

struct ScreenshotRootView: View {
    let screen: ScreenshotScreen
    @State private var screenshotState = ScreenshotAppState()
    
    var body: some View {
        Group {
            switch screen {
            case .us:
                ScreenshotUsView()
            case .widgets:
                ScreenshotWidgetsView()
            case .distance:
                ScreenshotDistanceView()
            case .map:
                ScreenshotMapView()
            case .drawing:
                ScreenshotDrawingView()
            case .message:
                ScreenshotMessageView()
            case .question:
                ScreenshotQuestionView()
            case .pairing:
                ScreenshotPairingView()
            }
        }
        .environment(screenshotState)
    }
}

// MARK: - Screen 1: Us Tab

struct ScreenshotUsView: View {
    @Environment(ScreenshotAppState.self) private var state
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Days Together Hero Card
                    ScreenshotDaysTogetherHeroCard()
                    
                    // Daily Question Card (revealed state)
                    DailyQuestionCard(
                        questionText: ScreenshotSampleData.dailyQuestionText,
                        partnerName: ScreenshotSampleData.ethanName,
                        revealState: .revealed,
                        myAnswer: ScreenshotSampleData.mayaAnswer,
                        partnerAnswer: ScreenshotSampleData.ethanAnswer,
                        streakCount: ScreenshotSampleData.questionStreakCount,
                        onAnswerTapped: {}
                    )
                    
                    // Lock Screen Message card (from HomeDashboardView)
                    BubblyCard {
                        VStack(alignment: .leading, spacing: 16) {
                            Label("Lock Screen Message", systemImage: "lock.iphone")
                                .font(ForeverFont.header(.headline))

                            HStack {
                                TextField("Thinking of you...", text: .constant("Miss you today"))
                                    .font(ForeverFont.body(.body))
                                    .padding(14)
                                    .background(Color(UIColor.tertiarySystemGroupedBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                                Image(systemName: "paperplane.fill")
                                    .font(.title3)
                                    .foregroundStyle(.white)
                                    .padding(14)
                                    .background(Color.pink)
                                    .clipShape(Circle())
                            }
                        }
                    }
                    
                    // Cherished Texts link
                    HStack(spacing: 16) {
                        Image(systemName: "heart.text.square.fill")
                            .font(.title2)
                            .foregroundStyle(.pink)
                            .frame(width: 44, height: 44)
                            .background(.pink.opacity(0.15), in: Circle())
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Cherished Texts")
                                .font(ForeverFont.header(.headline))
                                .foregroundStyle(.primary)
                            Text("Our favorite saved messages")
                                .font(ForeverFont.subheader(.subheadline))
                                .foregroundStyle(.secondary)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(20)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
                    
                    // Drawing Board link
                    HStack(spacing: 16) {
                        Image(systemName: "scribble.variable")
                            .font(.title2)
                            .foregroundStyle(.purple)
                            .frame(width: 44, height: 44)
                            .background(.purple.opacity(0.15), in: Circle())

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Drawing Board")
                                .font(ForeverFont.header(.headline))
                                .foregroundStyle(.primary)
                            Text("Doodle together on a shared lock screen")
                                .font(ForeverFont.subheader(.subheadline))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(20)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
                }
                .padding(20)
            }
            .background(Color(UIColor.systemGroupedBackground))
            .navigationTitle("Us")
        }
    }
}

/// Screenshot-specific hero card using sample data
struct ScreenshotDaysTogetherHeroCard: View {
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 20) {
                // Maya monogram
                ForeverMonogramBubble(
                    name: ScreenshotSampleData.mayaName,
                    size: 60,
                    style: .glassLight
                )
                // Ethan monogram
                ForeverMonogramBubble(
                    name: ScreenshotSampleData.ethanName,
                    size: 60,
                    style: .glassLight
                )
            }
            .overlay {
                Image(systemName: "heart.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.pink)
            }
            
            VStack(spacing: -2) {
                Text("\(ScreenshotSampleData.daysTogether)")
                    .font(ForeverFont.header(size: 44, relativeTo: .largeTitle))
                    .foregroundStyle(.primary)
                
                Text("Days Together")
                    .font(ForeverFont.subheader(.subheadline))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Screen 2: All Widgets Preview

struct ScreenshotWidgetsView: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Deep purple/blue wallpaper gradient
                LinearGradient(
                    colors: [
                        Color(red: 0.12, green: 0.06, blue: 0.22),
                        Color(red: 0.06, green: 0.03, blue: 0.12)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Status bar area
                    Spacer().frame(height: 60)
                    
                    // Home Screen section
                    VStack(spacing: 20) {
                        // Top row: Distance (medium) spanning full width
                        ScreenshotDistanceWidgetPreview(family: .systemMedium)
                            .frame(width: 358, height: 170)
                            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        
                        // Second row: Days Together + Partner Note
                        HStack(spacing: 16) {
                            ScreenshotDaysTogetherWidgetPreview(family: .systemSmall)
                                .frame(width: 170, height: 170)
                                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                            
                            ScreenshotDrawingWidgetPreview()
                                .frame(width: 170, height: 170)
                                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 20)
                    
                    Spacer()
                    
                    // Lock Screen section at bottom
                    VStack(spacing: 16) {
                        // Lock screen time display
                        VStack(spacing: 2) {
                            Text("9:41")
                                .font(.system(size: 72, weight: .light, design: .rounded))
                                .foregroundStyle(.white)
                            Text("Friday, December 4")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                        
                        // Lock screen widgets row
                        HStack(spacing: 12) {
                            ScreenshotLockScreenMessageWidgetPreview()
                                .frame(width: 170, height: 58)
                                .background(.ultraThinMaterial.opacity(0.8), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            
                            ScreenshotDistanceLockScreenWidgetPreview()
                                .frame(width: 170, height: 58)
                                .background(.ultraThinMaterial.opacity(0.8), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                    .padding(.bottom, 120)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Screen 3: Distance Widget Focus

struct ScreenshotDistanceView: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Dark teal/blue gradient wallpaper
                LinearGradient(
                    colors: [
                        Color(red: 0.08, green: 0.14, blue: 0.18),
                        Color(red: 0.04, green: 0.06, blue: 0.10)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    Spacer().frame(height: 80)
                    
                    // Large distance widget prominently displayed
                    ScreenshotDistanceWidgetPreview(family: .systemMedium)
                        .frame(width: 358, height: 170)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
                    
                    Spacer().frame(height: 50)
                    
                    // Distance highlight text
                    VStack(spacing: 8) {
                        Text("3,360 km")
                            .font(.system(size: 64, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("apart right now")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    
                    Spacer()
                    
                    // Lock Screen section
                    VStack(spacing: 20) {
                        // Lock screen time
                        VStack(spacing: 2) {
                            Text("9:41")
                                .font(.system(size: 72, weight: .light, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        
                        // Connected Distance lock screen widget
                        ScreenshotDistanceLockScreenWidgetPreview()
                            .frame(width: 180, height: 58)
                            .background(.ultraThinMaterial.opacity(0.8), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .padding(.bottom, 100)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Screen 4: Map with Memories

struct ScreenshotMapView: View {
    // Center on Canada to show Toronto (east), Vancouver (west), and Banff (middle)
    // Latitude: ~49 for Vancouver/Banff, ~44 for Toronto - center around 47
    // Longitude: -79 for Toronto, -123 for Vancouver, -115 for Banff - center around -100
    @State private var position: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 49.0, longitude: -100.0),
            span: MKCoordinateSpan(latitudeDelta: 15, longitudeDelta: 50)
        )
    )
    
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Map(position: $position) {
                // Memory pins - all 3 Canadian locations
                ForEach(ScreenshotSampleData.sampleMemories()) { memory in
                    Annotation("", coordinate: memory.coordinate) {
                        ScreenshotMapPin(note: memory.note)
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic))
            .ignoresSafeArea()
            
            // FAB button
            MemoryMapFABButton(accent: .pink) {}
                .padding(.trailing, 24)
                .padding(.bottom, 100)
        }
    }
}

struct ScreenshotMapPin: View {
    let note: String?
    
    var body: some View {
        HStack(spacing: 8) {
            // Circular pin with heart
            ZStack {
                Circle()
                    .fill(Color.pink)
                    .frame(width: 44, height: 44)
                
                Image(systemName: "heart.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.white)
            }
            .overlay(Circle().stroke(Color.white, lineWidth: 3))
            .shadow(color: .black.opacity(0.3), radius: 6, x: 0, y: 3)
            
            if let note, !note.isEmpty {
                Text(note)
                    .font(ForeverFont.bold(.caption))
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.15), radius: 4, x: 0, y: 2)
                    .frame(maxWidth: 140, alignment: .leading)
            }
        }
    }
}

// MARK: - Screen 5: Drawing Board + Widget

struct ScreenshotDrawingView: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Lock screen style gradient
                LinearGradient(
                    colors: [Color(red: 0.10, green: 0.10, blue: 0.18), .black],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                
                VStack(spacing: 32) {
                    // Lock screen clock
                    VStack(spacing: 4) {
                        Text(Date(), format: .dateTime.weekday(.wide).month(.wide).day())
                            .font(ForeverFont.subheader(size: 21, relativeTo: .headline))
                        Text("9:41")
                            .font(ForeverFont.header(size: 88, relativeTo: .largeTitle))
                    }
                    .foregroundStyle(.white)
                    .padding(.top, 60)
                    
                    // The doodle area
                    ScreenshotDoodleCanvas()
                        .frame(height: 300)
                        .padding(.horizontal, 24)
                    
                    Spacer()
                    
                    // Partner Note widget showing the doodle
                    VStack(spacing: 8) {
                        Text("Partner's Home Screen")
                            .font(ForeverFont.subheader(.caption))
                            .foregroundStyle(.white.opacity(0.6))
                        
                        ScreenshotDrawingWidgetPreview()
                            .frame(width: 170, height: 170)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }
                    
                    Spacer()
                        .frame(height: 80)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct ScreenshotDoodleCanvas: View {
    var body: some View {
        Canvas { context, size in
            // Draw a larger, clearer heart
            let heartCenterX = size.width * 0.3
            let heartCenterY = size.height * 0.45
            let heartSize: CGFloat = 80
            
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
            
            context.stroke(heartPath, with: .color(.pink), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            
            // Draw "miss u" as clear handwritten-style text using SwiftUI Text
            let textX = size.width * 0.55
            let textY = size.height * 0.42
            
            context.draw(
                Text("miss u")
                    .font(.system(size: 32, weight: .medium, design: .rounded))
                    .foregroundStyle(.white),
                at: CGPoint(x: textX, y: textY)
            )
        }
    }
}

// MARK: - Screen 6: Lock Screen Message

struct ScreenshotMessageView: View {
    @State private var lockScreenMessage = ""
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Days Together Hero Card
                    ScreenshotDaysTogetherHeroCard()
                    
                    // Lock Screen Message card
                    BubblyCard {
                        VStack(alignment: .leading, spacing: 16) {
                            Label("Lock Screen Message", systemImage: "lock.iphone")
                                .font(ForeverFont.header(.headline))
                            
                            HStack {
                                TextField("Thinking of you...", text: .constant(ScreenshotSampleData.lockScreenMessage))
                                    .font(ForeverFont.body(.body))
                                    .padding(14)
                                    .background(Color(UIColor.tertiarySystemGroupedBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                
                                Image(systemName: "paperplane.fill")
                                    .font(.title3)
                                    .foregroundStyle(.white)
                                    .padding(14)
                                    .background(Color.pink)
                                    .clipShape(Circle())
                            }
                        }
                    }
                    
                    // Lock screen widget preview
                    VStack(spacing: 12) {
                        Text("Partner's Lock Screen")
                            .font(ForeverFont.subheader(.caption))
                            .foregroundStyle(.secondary)
                        
                        ScreenshotLockScreenMessageWidgetPreview()
                            .frame(width: 180, height: 60)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(20)
            }
            .background(Color(UIColor.systemGroupedBackground))
            .navigationTitle("Us")
        }
    }
}

// MARK: - Screen 7: Daily Question (Revealed)

struct ScreenshotQuestionView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text("\(ScreenshotSampleData.questionStreakCount) day streak")
                        .font(ForeverFont.subheader(.subheadline))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    // The Daily Spark category card
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("The Daily Spark")
                                .font(ForeverFont.header(.headline))
                                .foregroundStyle(.primary)
                            
                            Text("A new question every day to keep you connected")
                                .font(ForeverFont.subheader(.subheadline))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                            
                            Text("23/30 revealed")
                                .font(ForeverFont.caption())
                                .foregroundStyle(QuestionsTheme.accent)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
                    .padding(20)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
                    
                    // Revealed daily question
                    DailyQuestionCard(
                        questionText: ScreenshotSampleData.dailyQuestionText,
                        partnerName: ScreenshotSampleData.ethanName,
                        revealState: .revealed,
                        myAnswer: ScreenshotSampleData.mayaAnswer,
                        partnerAnswer: ScreenshotSampleData.ethanAnswer,
                        streakCount: ScreenshotSampleData.questionStreakCount,
                        onAnswerTapped: {}
                    )
                    
                    // Additional category cards to fill the screen
                    ScreenshotCategoryCard(
                        title: "Getting to Know You",
                        description: "Light questions to learn more about each other",
                        progress: "12/15 revealed"
                    )
                    
                    ScreenshotCategoryCard(
                        title: "Dreams & Goals",
                        description: "Share your hopes for the future together",
                        progress: "8/20 revealed"
                    )
                }
                .padding(20)
            }
            .background(Color(UIColor.systemGroupedBackground))
            .navigationTitle("Topics")
        }
    }
}

struct ScreenshotCategoryCard: View {
    let title: String
    let description: String
    let progress: String
    
    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(ForeverFont.header(.headline))
                    .foregroundStyle(.primary)
                
                Text(description)
                    .font(ForeverFont.subheader(.subheadline))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                
                Text(progress)
                    .font(ForeverFont.caption())
                    .foregroundStyle(QuestionsTheme.accent)
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
    }
}

// MARK: - Screen 8: Pairing View

struct ScreenshotPairingView: View {
    var body: some View {
        VStack(spacing: 0) {
            Text("Connect with your other half")
                .font(ForeverFont.header(size: 28, relativeTo: .title))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .padding(.top, 44)
                .padding(.bottom, 24)
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 20) {
                    // Share my code section
                    VStack(spacing: 16) {
                        HStack(spacing: 12) {
                            Image(systemName: "square.on.square")
                                .font(.system(size: 22, weight: .medium))
                                .foregroundStyle(.pink)
                            
                            Text(ScreenshotSampleData.pairingCode)
                                .font(ForeverFont.header(size: 36, relativeTo: .largeTitle))
                                .tracking(2)
                                .foregroundStyle(.primary)
                        }
                        
                        Text("Share code with partner")
                            .font(ForeverFont.cta(.headline))
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.primary)
                            .foregroundStyle(Color(.systemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .padding(24)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    
                    // OR divider
                    HStack(spacing: 16) {
                        Rectangle()
                            .fill(Color.secondary.opacity(0.2))
                            .frame(height: 1)
                        Text("OR")
                            .font(ForeverFont.subheader(size: 14, relativeTo: .caption))
                            .foregroundStyle(.secondary)
                        Rectangle()
                            .fill(Color.secondary.opacity(0.2))
                            .frame(height: 1)
                    }
                    .padding(.horizontal, 24)
                    
                    // Enter partner's code section
                    VStack(spacing: 16) {
                        Text("Enter your partner's code")
                            .font(ForeverFont.header(size: 18, relativeTo: .headline))
                        
                        TextField("Enter the code", text: .constant(""))
                            .font(ForeverFont.body(.headline))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(.tertiarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
                            )
                        
                        Text("Link phones")
                            .font(ForeverFont.cta(.headline))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.secondary.opacity(0.2))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .padding(24)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
        .background(Color(.systemBackground).ignoresSafeArea())
    }
}

#endif
