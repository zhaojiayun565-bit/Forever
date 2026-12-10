import SwiftUI
import UIKit

/// Small unread dot on one system tab bar item's icon. `.badge` has a fixed, heavier size, so this
/// pins a plain dot view to the item's icon: it moves, hides, and animates with the real tab bar.
/// Place as a zero-size background of the `TabView`.
struct TabBarItemDot: UIViewRepresentable {
    /// Title of the tab item to mark (also its VoiceOver label).
    let itemTitle: String
    let isVisible: Bool
    /// Changing this re-checks the attachment (e.g. on tab switches).
    var refreshToken: AnyHashable = 0
    var diameter: CGFloat = 8
    var color: UIColor = .systemRed
    var newActivityValue = "New activity"

    func makeUIView(context: Context) -> TabBarDotProbeView {
        TabBarDotProbeView()
    }

    func updateUIView(_ view: TabBarDotProbeView, context: Context) {
        view.configuration = .init(
            itemTitle: itemTitle,
            isVisible: isVisible,
            diameter: diameter,
            color: color,
            newActivityValue: newActivityValue
        )
    }
}

/// Invisible view that finds the window's tab bar and keeps the dot attached to the item's icon.
final class TabBarDotProbeView: UIView {
    struct Configuration: Equatable {
        var itemTitle = ""
        var isVisible = false
        var diameter: CGFloat = 8
        var color: UIColor = .systemRed
        var newActivityValue = ""
    }

    var configuration = Configuration() {
        didSet { scheduleApply() }
    }

    private weak var dot: UIView?
    private weak var markedItem: UIView?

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

    /// Defers to the next run loop so the tab bar has built and laid out its item views.
    private func scheduleApply() {
        DispatchQueue.main.async { [weak self] in self?.apply() }
    }

    /// Attaches, updates, or removes the dot and the item's accessibility value.
    private func apply() {
        guard let window, let tabBar = Self.firstDescendant(of: window, where: { $0 is UITabBar }),
              let item = Self.firstDescendant(of: tabBar, where: {
                  $0.isAccessibilityElement && $0.accessibilityLabel == configuration.itemTitle
              })
        else {
            removeDot()
            return
        }

        if markedItem !== item { removeDot() }
        markedItem = item
        item.accessibilityValue = configuration.isVisible ? configuration.newActivityValue : nil

        guard configuration.isVisible else {
            removeDot()
            return
        }
        let anchor: UIView = Self.iconView(in: item) ?? item
        let dot = self.dot ?? makeDot()
        if dot.superview !== anchor {
            anchor.addSubview(dot)
        }
        style(dot, on: anchor, isIcon: anchor !== item)
    }

    private func makeDot() -> UIView {
        let dot = UIView()
        dot.isUserInteractionEnabled = false
        dot.isAccessibilityElement = false
        self.dot = dot
        return dot
    }

    /// Centers the dot on the icon's top-right corner; flexible margins keep it there as the icon resizes.
    private func style(_ dot: UIView, on anchor: UIView, isIcon: Bool) {
        let size = configuration.diameter
        dot.backgroundColor = configuration.color
        dot.layer.cornerRadius = size / 2
        let bounds = anchor.bounds
        let center = isIcon
            ? CGPoint(x: bounds.maxX - 1, y: bounds.minY + 1)
            : CGPoint(x: bounds.midX + 14, y: bounds.minY + 6)
        dot.frame = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
        dot.autoresizingMask = isIcon ? [.flexibleLeftMargin, .flexibleBottomMargin] : [.flexibleLeftMargin, .flexibleRightMargin, .flexibleBottomMargin]
        anchor.clipsToBounds = false
    }

    private func removeDot() {
        dot?.removeFromSuperview()
        if !configuration.isVisible { markedItem?.accessibilityValue = nil }
    }

    /// The item's glyph: its largest image view.
    private static func iconView(in item: UIView) -> UIImageView? {
        allDescendants(of: item)
            .compactMap { $0 as? UIImageView }
            .filter { !$0.isHidden && $0.image != nil }
            .max { $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height }
    }

    /// Depth-first, parents before children, so an item is found before its own label.
    private static func firstDescendant(of view: UIView, where predicate: (UIView) -> Bool) -> UIView? {
        for subview in view.subviews {
            if predicate(subview) { return subview }
            if let match = firstDescendant(of: subview, where: predicate) { return match }
        }
        return nil
    }

    private static func allDescendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + allDescendants(of: $0) }
    }
}
