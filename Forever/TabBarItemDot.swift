import SwiftUI
import UIKit

/// Small unread dot on one system tab bar item's icon. `.badge` has a fixed, heavier size, so this
/// pins a plain dot view to the item's icon: it moves, hides, and animates with the real tab bar.
/// Place as a zero-size background of the `TabView`.
struct TabBarItemDot: UIViewRepresentable {
    /// Position of the item in the tab bar. Its title is read from the bar, so no localized string is needed.
    let itemIndex: Int
    let isVisible: Bool
    /// Changing this re-checks the attachment (e.g. on tab switches, which rebuild iOS 26 tab buttons).
    var refreshToken: AnyHashable = 0
    var diameter: CGFloat = 8
    var color: UIColor = .systemRed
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

/// Invisible view that finds the window's tab bar and keeps dots on every copy of the item's button
/// (iOS 26+ draws separate selected and unselected copies; iOS 17/18 has one).
final class TabBarDotProbeView: UIView {
    struct Configuration: Equatable {
        var itemIndex = 0
        var isVisible = false
        var refreshToken: AnyHashable = 0
        var diameter: CGFloat = 8
        var color: UIColor = .systemRed
        var newActivityValue = ""
    }

    var configuration = Configuration() {
        didSet { scheduleApply() }
    }

    private var dots: [UIView] = []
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

    /// Rebuilds the dots and the item's VoiceOver value from scratch; safe to call repeatedly.
    private func apply() {
        dots.forEach { $0.removeFromSuperview() }
        dots.removeAll()

        guard let window, let tabBar = Self.tabBar(in: window) else {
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

        guard configuration.isVisible else { return }
        for button in buttons {
            let anchor: UIView = Self.iconView(in: button) ?? button
            let dot = makeDot(on: anchor, isIcon: anchor !== button)
            anchor.addSubview(dot)
            dots.append(dot)
        }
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

    /// An 8 pt dot centered on the icon's top-right corner; flexible margins keep it there as the icon resizes.
    private func makeDot(on anchor: UIView, isIcon: Bool) -> UIView {
        let size = configuration.diameter
        let dot = UIView()
        dot.isUserInteractionEnabled = false
        dot.isAccessibilityElement = false
        dot.backgroundColor = configuration.color
        dot.layer.cornerRadius = size / 2
        let bounds = anchor.bounds
        let center = isIcon
            ? CGPoint(x: bounds.maxX - 1, y: bounds.minY + 1)
            : CGPoint(x: bounds.midX + 14, y: bounds.minY + 6)
        dot.frame = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
        dot.autoresizingMask = isIcon
            ? [.flexibleLeftMargin, .flexibleBottomMargin]
            : [.flexibleLeftMargin, .flexibleRightMargin, .flexibleBottomMargin]
        anchor.clipsToBounds = false
        return dot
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
