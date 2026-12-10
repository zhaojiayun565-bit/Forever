import SwiftUI
import UIKit

/// Small unread dot on one system tab bar item's icon. `.badge` has a fixed, heavier size, so this
/// draws a plain dot over the item's icon in an overlay on the real tab bar: it hides with the bar
/// and sits outside the item views, whose tint and vibrancy would otherwise recolour it.
/// Place as a zero-size background of the `TabView`.
struct TabBarItemDot: UIViewRepresentable {
    /// Position of the item in the tab bar. Its title is read from the bar, so no localized string is needed.
    let itemIndex: Int
    let isVisible: Bool
    /// Changing this re-checks the attachment (e.g. on tab switches, which rebuild iOS 26 tab buttons).
    var refreshToken: AnyHashable = 0
    var diameter: CGFloat = 8
    var color: UIColor = .systemPink
    var newActivityValue = "New activity"

    func makeUIView(context: Context) -> TabBarDotProbeView {
        TabBarDotProbeView()
    }

    func updateUIView(_ view: TabBarDotProbeView, context: Context) {
        view.configuration = .init(
            itemIndex: itemIndex,
            isVisible: isVisible,
            refreshToken: refreshToken,
            diameter: diameter,
            color: color,
            newActivityValue: newActivityValue
        )
    }
}

/// Invisible view that finds the window's tab bar and points its dot overlay at every copy of the
/// item's icon (iOS 26+ draws separate selected and unselected copies; iOS 17/18 has one).
final class TabBarDotProbeView: UIView {
    struct Configuration: Equatable {
        var itemIndex = 0
        var isVisible = false
        var refreshToken: AnyHashable = 0
        var diameter: CGFloat = 8
        var color: UIColor = .systemPink
        var newActivityValue = ""
    }

    var configuration = Configuration() {
        didSet { scheduleApply() }
    }

    private weak var overlay: TabBarDotOverlayView?
    private weak var markedItem: UITabBarItem?
    private let markedButtons = NSHashTable<UIView>.weakObjects()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        scheduleApply()
    }

    /// Applies on the next run loop (item views exist by then) and again once a tab-switch
    /// animation has settled, since iOS 26 rebuilds the selected copy during it.
    private func scheduleApply() {
        DispatchQueue.main.async { [weak self] in self?.apply() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in self?.apply() }
    }

    /// Re-targets the dot overlay and the item's VoiceOver value from scratch; safe to call repeatedly.
    private func apply() {
        guard let window, let tabBar = Self.tabBar(in: window) else {
            overlay?.anchors = []
            setAccessibilityValue(nil, item: nil, buttons: [])
            return
        }
        let items = tabBar.items ?? []
        let item = items.indices.contains(configuration.itemIndex) ? items[configuration.itemIndex] : nil
        let buttons = Self.itemButtons(
            in: tabBar,
            index: configuration.itemIndex,
            itemCount: items.count,
            title: item?.title
        )
        setAccessibilityValue(configuration.isVisible ? configuration.newActivityValue : nil, item: item, buttons: buttons)

        let overlay = TabBarDotOverlayView.attached(to: tabBar)
        if self.overlay !== overlay { self.overlay?.anchors = [] }
        self.overlay = overlay
        overlay.diameter = configuration.diameter
        overlay.color = configuration.color
        overlay.anchors = configuration.isVisible
            ? buttons.map { button in
                Self.iconView(in: button).map { .init(view: $0, isIcon: true) } ?? .init(view: button, isIcon: false)
            }
            : []
    }

    /// Sets the value on the bar item (what the system tab bar reports to VoiceOver) and on the
    /// item views that are themselves accessibility elements (classic `UITabBar` buttons).
    private func setAccessibilityValue(_ value: String?, item: UITabBarItem?, buttons: [UIView]) {
        if markedItem !== item { markedItem?.accessibilityValue = nil }
        item?.accessibilityValue = value
        markedItem = item

        for button in markedButtons.allObjects where !buttons.contains(button) {
            button.accessibilityValue = nil
        }
        markedButtons.removeAllObjects()
        for button in buttons where button.isAccessibilityElement {
            button.accessibilityValue = value
            markedButtons.add(button)
        }
    }

    // MARK: - Lookup

    /// The tab bar of the window's tab bar controller, else the first `UITabBar` in the window.
    private static func tabBar(in window: UIWindow) -> UITabBar? {
        if let controller = tabBarController(from: window.rootViewController) {
            return controller.tabBar
        }
        return allDescendants(of: window).lazy.compactMap { $0 as? UITabBar }.first
    }

    private static func tabBarController(from controller: UIViewController?) -> UITabBarController? {
        guard let controller else { return nil }
        if let tabBarController = controller as? UITabBarController { return tabBarController }
        for child in controller.children {
            if let match = tabBarController(from: child) { return match }
        }
        return nil
    }

    /// Every on-screen copy of the item's button.
    /// 1. By title label: the title comes from the bar's own `UITabBarItem`, so it matches any language.
    ///    Finds the single classic button and both iOS 26+ copies (selected and unselected).
    /// 2. By position: in each container holding one button per item, the `index`-th from the leading edge.
    private static func itemButtons(in tabBar: UITabBar, index: Int, itemCount: Int, title: String?) -> [UIView] {
        let descendants = allDescendants(of: tabBar)

        if let title, !title.isEmpty {
            let byTitle = descendants
                .compactMap { ($0 as? UILabel)?.text == title ? buttonAncestor(of: $0, in: tabBar) : nil }
            if !byTitle.isEmpty { return unique(byTitle) }
        }

        guard itemCount > 0 else { return [] }
        let isRightToLeft = tabBar.effectiveUserInterfaceLayoutDirection == .rightToLeft
        let buttonLike = descendants.filter { iconView(in: $0) != nil && $0.subviews.contains { $0 is UILabel } }
        let rows = Dictionary(grouping: buttonLike) { view in view.superview.map { ObjectIdentifier($0) } }
        return rows.values
            .filter { $0.count == itemCount }
            .compactMap { row -> UIView? in
                let ordered = row.sorted { isRightToLeft ? $0.frame.minX > $1.frame.minX : $0.frame.minX < $1.frame.minX }
                return ordered.indices.contains(index) ? ordered[index] : nil
            }
    }

    /// Nearest ancestor of a title label that also holds the item's icon.
    private static func buttonAncestor(of label: UIView, in tabBar: UITabBar) -> UIView? {
        var candidate = label.superview
        while let view = candidate, view !== tabBar {
            if iconView(in: view) != nil { return view }
            candidate = view.superview
        }
        return nil
    }

    /// The item's glyph: its largest visible image view.
    private static func iconView(in item: UIView) -> UIImageView? {
        allDescendants(of: item)
            .compactMap { $0 as? UIImageView }
            .filter { !$0.isHidden && $0.image != nil }
            .max { $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height }
    }

    private static func unique(_ views: [UIView]) -> [UIView] {
        var seen = Set<ObjectIdentifier>()
        return views.filter { seen.insert(ObjectIdentifier($0)).inserted }
    }

    private static func allDescendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + allDescendants(of: $0) }
    }
}

/// Transparent top-most layer of the tab bar holding the dots. Being a direct child of the bar keeps
/// the dots out of the item views' tint, template rendering, and vibrancy, so they stay solid in
/// every selection state and appearance. Dots follow their icons on every layout pass.
final class TabBarDotOverlayView: UIView {
    struct Anchor {
        weak var view: UIView?
        /// False when the button has no icon; the dot then sits near the button's top center.
        let isIcon: Bool
    }

    var anchors: [Anchor] = [] {
        didSet { setNeedsLayout(); layoutIfNeeded() }
    }
    var diameter: CGFloat = 8
    var color: UIColor = .systemPink
    private var dots: [UIView] = []

    /// The bar's overlay, created on first use and kept above the bar's own content.
    static func attached(to tabBar: UITabBar) -> TabBarDotOverlayView {
        let overlay = tabBar.subviews.lazy.compactMap { $0 as? TabBarDotOverlayView }.first ?? {
            let overlay = TabBarDotOverlayView(frame: tabBar.bounds)
            overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            tabBar.addSubview(overlay)
            return overlay
        }()
        tabBar.bringSubviewToFront(overlay)
        return overlay
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// One dot per on-screen icon position; copies stacked at the same spot (iOS 26 selected and
    /// unselected) share a dot.
    override func layoutSubviews() {
        super.layoutSubviews()
        var centers: [CGPoint] = []
        for anchor in anchors {
            guard let view = anchor.view, view.window === window, !Self.isHiddenInHierarchy(view) else { continue }
            let frame = view.convert(view.bounds, to: self)
            guard frame.intersects(bounds) else { continue }
            let center = anchor.isIcon
                ? CGPoint(x: frame.maxX - 1, y: frame.minY + 1)
                : CGPoint(x: frame.midX + 14, y: frame.minY + 6)
            if !centers.contains(where: { hypot($0.x - center.x, $0.y - center.y) < 4 }) {
                centers.append(center)
            }
        }

        while dots.count < centers.count { dots.append(makeDot()) }
        while dots.count > centers.count { dots.removeLast().removeFromSuperview() }
        for (dot, center) in zip(dots, centers) {
            dot.backgroundColor = color
            dot.layer.cornerRadius = diameter / 2
            dot.frame = CGRect(x: center.x - diameter / 2, y: center.y - diameter / 2, width: diameter, height: diameter)
        }
    }

    private func makeDot() -> UIView {
        let dot = UIView()
        dot.isUserInteractionEnabled = false
        dot.isAccessibilityElement = false
        addSubview(dot)
        return dot
    }

    /// True when the view or an ancestor is hidden or fully transparent.
    private static func isHiddenInHierarchy(_ view: UIView) -> Bool {
        var current: UIView? = view
        while let candidate = current {
            if candidate.isHidden || candidate.alpha < 0.01 { return true }
            current = candidate.superview
        }
        return false
    }
}
