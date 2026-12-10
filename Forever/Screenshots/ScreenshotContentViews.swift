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
    @State private var appState = ScreenshotSampleData.makeAppState()
    @State private var widgetAssets = ScreenshotWidgetAssets()

    var body: some View {
        Group {
            switch screen {
            case .us:
                ScreenshotUsView()
            case .widgets:
                ScreenshotWidgetsOverviewView()
            case .distance:
                ScreenshotHomeScreenView()
            case .map:
                ScreenshotMapView()
            case .drawing:
                LockscreenDrawingBoardView()
            case .message:
                ScreenshotMessageView()
            case .question:
                ScreenshotQuestionView()
            case .pairing:
                ScreenshotPairingView()
            case .lockScreen:
                ScreenshotLockScreenView(showsDaysTogether: false)
            case .lockScreenCircular:
                ScreenshotLockScreenView(showsDaysTogether: true)
            case .lockMessage, .lockDistance, .lockDays, .noteSmall, .noteLarge:
                ScreenshotSingleWidgetView(screen: screen)
            case .deepDive:
                ScreenshotDeepDiveView()
            }
        }
        .environment(screenshotState)
        .environment(appState)
        .environment(widgetAssets)
        .task { await widgetAssets.load() }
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

// MARK: - Home Screen (light wallpaper)

/// Home Screen grid: medium Distance; small Distance + Days Together; small Partner Note.
struct ScreenshotHomeScreenView: View {
    @Environment(ScreenshotWidgetAssets.self) private var assets

    var body: some View {
        ZStack(alignment: .top) {
            ScreenshotLightWallpaper()
            if assets.isReady {
                VStack(alignment: .leading, spacing: ScreenshotWidgetMetrics.gridSpacing) {
                    ScreenshotHomeWidget(family: .systemMedium) {
                        DistanceWidgetView(entry: assets.entry(family: .systemMedium), layoutFamily: .systemMedium)
                    }
                    HStack(spacing: ScreenshotWidgetMetrics.gridSpacing) {
                        ScreenshotHomeWidget(family: .systemSmall) {
                            DistanceWidgetView(entry: assets.entry(), layoutFamily: .systemSmall)
                        }
                        ScreenshotHomeWidget(family: .systemSmall) {
                            DaysTogetherWidgetView(entry: assets.entry(), layoutFamily: .systemSmall)
                        }
                    }
                    ScreenshotHomeWidget(family: .systemSmall) {
                        DrawingWidgetView(entry: assets.entry())
                    }
                }
                .padding(.top, 74)
            }
        }
    }
}

// MARK: - Widgets overview (light wallpaper)

/// Home Screen widgets above Lock Screen accessory widgets, all real widget views.
struct ScreenshotWidgetsOverviewView: View {
    @Environment(ScreenshotWidgetAssets.self) private var assets

    var body: some View {
        ZStack(alignment: .top) {
            ScreenshotLightWallpaper()
            if assets.isReady {
                VStack(spacing: 0) {
                    VStack(spacing: ScreenshotWidgetMetrics.gridSpacing) {
                        ScreenshotHomeWidget(family: .systemMedium) {
                            DistanceWidgetView(entry: assets.entry(family: .systemMedium), layoutFamily: .systemMedium)
                        }
                        HStack(spacing: ScreenshotWidgetMetrics.gridSpacing) {
                            ScreenshotHomeWidget(family: .systemSmall) {
                                DaysTogetherWidgetView(entry: assets.entry(), layoutFamily: .systemSmall)
                            }
                            ScreenshotHomeWidget(family: .systemSmall) {
                                DrawingWidgetView(entry: assets.entry())
                            }
                        }
                    }
                    .padding(.top, 74)

                    Spacer()

                    VStack(spacing: 18) {
                        ScreenshotLockScreenClock()
                        ScreenshotLockWidgetRow(assets: assets, showsDaysTogether: false)
                    }
                    .padding(.bottom, 110)
                }
            }
        }
    }
}

// MARK: - Lock Screen (light wallpaper)

/// System-style Lock Screen time and date, tinted for the light wallpaper.
struct ScreenshotLockScreenClock: View {
    var body: some View {
        VStack(spacing: 0) {
            Text(ScreenshotSampleData.clockDate, format: .dateTime.weekday(.wide).month(.wide).day())
                .font(.system(size: 22, weight: .semibold))
            Text("9:41")
                .font(.system(size: 104, weight: .semibold))
        }
        .foregroundStyle(ScreenshotLockScreenStyle.tint)
    }
}

/// The accessory widget row under the clock: Partner Message plus Connected Distance or Days Together.
struct ScreenshotLockWidgetRow: View {
    let assets: ScreenshotWidgetAssets
    let showsDaysTogether: Bool

    var body: some View {
        let entry = assets.entry(partnerMessage: ScreenshotSampleData.partnerLockMessage)
        HStack(spacing: 14) {
            ScreenshotLockWidget(family: .accessoryRectangular) {
                LockScreenMessageWidgetView(entry: entry)
            }
            if showsDaysTogether {
                ScreenshotLockWidget(family: .accessoryCircular) {
                    DaysTogetherWidgetView(entry: entry, layoutFamily: .accessoryCircular)
                }
            } else {
                ScreenshotLockWidget(family: .accessoryRectangular) {
                    DistanceLockScreenWidgetView(entry: entry)
                }
            }
        }
    }
}

struct ScreenshotLockScreenView: View {
    @Environment(ScreenshotWidgetAssets.self) private var assets
    let showsDaysTogether: Bool

    var body: some View {
        ZStack(alignment: .top) {
            ScreenshotLightWallpaper()
            VStack(spacing: 14) {
                ScreenshotLockScreenClock()
                ScreenshotLockWidgetRow(assets: assets, showsDaysTogether: showsDaysTogether)
            }
            .padding(.top, 62)
        }
    }
}

// MARK: - Single widget (light wallpaper)

/// One widget family centered on the wallpaper, for enlarging individually.
struct ScreenshotSingleWidgetView: View {
    @Environment(ScreenshotWidgetAssets.self) private var assets
    let screen: ScreenshotScreen

    var body: some View {
        ZStack {
            ScreenshotLightWallpaper()
            if assets.isReady {
                widget
            }
        }
    }

    @ViewBuilder
    private var widget: some View {
        let lockEntry = assets.entry(partnerMessage: ScreenshotSampleData.partnerLockMessage)
        switch screen {
        case .lockMessage:
            ScreenshotLockWidget(family: .accessoryRectangular) {
                LockScreenMessageWidgetView(entry: lockEntry)
            }
        case .lockDistance:
            ScreenshotLockWidget(family: .accessoryRectangular) {
                DistanceLockScreenWidgetView(entry: lockEntry)
            }
        case .lockDays:
            ScreenshotLockWidget(family: .accessoryCircular) {
                DaysTogetherWidgetView(entry: lockEntry, layoutFamily: .accessoryCircular)
            }
        case .noteLarge:
            ScreenshotHomeWidget(family: .systemLarge) {
                DrawingWidgetView(entry: assets.entry())
            }
        default:
            ScreenshotHomeWidget(family: .systemSmall) {
                DrawingWidgetView(entry: assets.entry())
            }
        }
    }
}

// MARK: - Map with photo memories

/// Mirrors `MapDashboardView` (same map style, real `MemoryMapPinLabel` pins and FAB, real tab bar)
/// with a fixed camera so all four photo pins and labels are clear of controls.
struct ScreenshotMapView: View {
    @Environment(ScreenshotAppState.self) private var state

    @State private var position: MapCameraPosition = .camera(
        MapCamera(
            centerCoordinate: CLLocationCoordinate2D(
                latitude: ScreenshotLaunchArgument.double("-mapLat") ?? 43.6795,
                longitude: ScreenshotLaunchArgument.double("-mapLon") ?? -79.3503
            ),
            distance: ScreenshotLaunchArgument.double("-mapDistance") ?? 60000,
            heading: ScreenshotLaunchArgument.double("-mapHeading") ?? 45,
            pitch: 0
        )
    )

    var body: some View {
        TabView(selection: .constant(AppTab.map)) {
            Color.clear
                .tag(AppTab.home)
                .tabItem { Label("Us", systemImage: "heart.fill") }

            mapTab
                .tag(AppTab.map)
                .tabItem { Label("Map", systemImage: "map.fill") }

            Color.clear
                .tag(AppTab.questions)
                .tabItem {
                    Label {
                        Text("Topics")
                    } icon: {
                        Image(uiImage: tabBarIcon(named: "bubble.left.and.bubble.right.fill", pointSize: 18, scale: .medium))
                    }
                }

            Color.clear
                .tag(AppTab.me)
                .tabItem { Label("Me", systemImage: "person.circle.fill") }
        }
        .tint(.pink)
    }

    private var mapTab: some View {
        ZStack(alignment: .bottomTrailing) {
            Map(position: $position) {
                ForEach(state.memories) { memory in
                    Annotation("", coordinate: memory.coordinate) {
                        MemoryMapPinLabel(imageURL: memory.imageUrls.first, note: memory.note)
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic))
            .modifier(ScreenshotCompassVisibility(hidden: ProcessInfo.processInfo.arguments.contains("-hideCompass")))
            .ignoresSafeArea(edges: .top)

            MemoryMapFABButton(accent: .pink) {}
                .padding(.trailing, 24)
                .padding(.bottom, 24)
        }
    }
}

/// Optionally removes MapKit's default controls (the compass shown on a rotated map).
private struct ScreenshotCompassVisibility: ViewModifier {
    let hidden: Bool

    func body(content: Content) -> some View {
        if hidden {
            content.mapControls {}
        } else {
            content
        }
    }
}

// MARK: - Deep Dive question (revealed)

/// The real `QuestionAnswerView`, pushed from a "Deep Dive" stack with both answers revealed.
struct ScreenshotDeepDiveView: View {
    @State private var viewModel: CategoryQuestionsViewModel = {
        let viewModel = CategoryQuestionsViewModel(category: ScreenshotSampleData.deepDiveCategory())
        viewModel.seedForScreenshots(
            coupleId: ScreenshotSampleData.coupleId,
            currentUserId: ScreenshotSampleData.mayaId,
            questions: [ScreenshotSampleData.deepDiveQuestion()],
            answers: [ScreenshotSampleData.deepDiveAnswer()]
        )
        return viewModel
    }()
    @State private var path: [Question] = [ScreenshotSampleData.deepDiveQuestion()]

    var body: some View {
        NavigationStack(path: $path) {
            Color(UIColor.systemGroupedBackground)
                .navigationTitle(ScreenshotSampleData.deepDiveCategory().title)
                .navigationDestination(for: Question.self) { question in
                    QuestionAnswerView(
                        question: question,
                        partnerName: ScreenshotSampleData.ethanName,
                        userId: ScreenshotSampleData.mayaId,
                        viewModel: viewModel
                    )
                }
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
                        
                        ScreenshotLockWidget(family: .accessoryRectangular, tint: .primary) {
                            LockScreenMessageWidgetView(entry: ScreenshotSampleData.sampleWidgetEntry())
                        }
                        .padding(.horizontal, 12)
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
                    
                    // The Daily Spark category card (real category)
                    ScreenshotCategoryCard(
                        title: "The Daily Spark",
                        description: "Light and fun questions to keep the connection strong every day.",
                        progress: "23/365 revealed",
                        iconName: "sparkles"
                    )
                    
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
                    
                    // Real categories from the app
                    ScreenshotCategoryCard(
                        title: "Deep Dive",
                        description: "Explore your relationship, values, and dreams together.",
                        progress: "4/10 revealed",
                        iconName: "heart.text.square"
                    )
                    
                    ScreenshotCategoryCard(
                        title: "Would You Rather",
                        description: "Quick, fun, and sometimes ridiculous choices.",
                        progress: "7/10 revealed",
                        iconName: "arrow.left.arrow.right"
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
    var iconName: String? = nil
    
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
