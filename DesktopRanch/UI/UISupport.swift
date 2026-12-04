import AppKit
import GameCore

/// 浮动面板的暖色木纹配色。M1 用系统控件 + 暖色底，M4 再评估自绘皮肤（ARCHITECTURE 7.2）。
enum UIStyle {
    static let panelBackground = NSColor(srgbRed: 0.97, green: 0.93, blue: 0.85, alpha: 1)
    static let headerBackground = NSColor(srgbRed: 0.91, green: 0.84, blue: 0.71, alpha: 1)
    static let bodyBackground = NSColor(srgbRed: 0.98, green: 0.95, blue: 0.89, alpha: 1)
    static let panelBorder = NSColor(srgbRed: 0.55, green: 0.41, blue: 0.22, alpha: 0.45)
    static let separator = NSColor(calibratedWhite: 0, alpha: 0.12)
    static let primaryText = NSColor(srgbRed: 0.25, green: 0.18, blue: 0.09, alpha: 1)
    static let secondaryText = NSColor(srgbRed: 0.43, green: 0.33, blue: 0.19, alpha: 1)
    static let errorText = NSColor(srgbRed: 0.66, green: 0.15, blue: 0.10, alpha: 1)
    static let successText = NSColor(srgbRed: 0.17, green: 0.42, blue: 0.19, alpha: 1)
    static let rowBackground = NSColor(calibratedWhite: 1, alpha: 0.38)
    static let selectedRowBackground = NSColor(srgbRed: 0.86, green: 0.66, blue: 0.36, alpha: 0.75)
}

/// 浮动面板内容控制器的共同基类：只持会话、暴露 `refresh()`，
/// 这样 FloatingPanelController 可以在状态变化时统一刷新当前面板。
class PanelContentViewController: NSViewController {
    let session: GameSession

    init(session: GameSession) {
        self.session = session
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// 状态变化或面板展示时调用；子类重写为自己刷新界面。
    func refresh() {}
}

/// 翻转坐标系容器：滚动内容不足一屏时贴顶显示，而不是被 NSClipView 沉到底部
final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// 牧场/商店面板用的动物头像：直接加载各物种图集的 idle_0 imageset（asset catalog 支持 NSImage(named:)）。
enum AnimalAvatar {
    static func image(speciesID: String, isAdult: Bool) -> NSImage? {
        NSImage(named: "\(speciesID)_\(isAdult ? "adult" : "baby")_idle_0")
    }
}

enum UIBuild {
    static func label(_ text: String = "",
                      font: NSFont = .systemFont(ofSize: 11),
                      color: NSColor = UIStyle.primaryText,
                      alignment: NSTextAlignment = .left) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = font
        label.textColor = color
        label.alignment = alignment
        label.lineBreakMode = .byTruncatingTail
        return label
    }

    static func verticalStack(spacing: CGFloat = 6) -> NSStackView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = spacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }

    /// 竖直滚动的页面容器：document 自己决定高度，宽度跟随滚动视口。
    static func scrollPage(document: NSView) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.borderType = .noBorder
        document.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = document
        NSLayoutConstraint.activate([
            document.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            document.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor, constant: -2),
            document.heightAnchor.constraint(greaterThanOrEqualTo: scroll.contentView.heightAnchor),
        ])
        return scroll
    }
}

/// 带闭包回调的按钮：面板里大量“点了做什么”都由所属控制器决定。
/// `acceptsFirstMouse` 让面板还没拿到键盘焦点时第一次点击也能直接生效。
final class ActionButton: NSButton {
    var handler: (() -> Void)?

    convenience init(title: String, handler: (() -> Void)? = nil) {
        self.init(title: title, target: nil, action: nil)
        self.handler = handler
        target = self
        action = #selector(fire)
        bezelStyle = .rounded
        controlSize = .small
        font = .systemFont(ofSize: 11)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    @objc private func fire() {
        handler?()
    }
}

enum UIFmt {
    private static let grouped: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    private static let oneDecimal: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 1
        return formatter
    }()

    static func coins(_ value: Int) -> String {
        grouped.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func amount(_ value: Double) -> String {
        if value.rounded() == value {
            return "\(Int(value))"
        }
        return oneDecimal.string(from: NSNumber(value: value)) ?? String(format: "%.1f", value)
    }

    /// 生长时长（配置里的 10 分钟 / 1.5 小时这类展示）。
    static func growthDuration(_ seconds: Double) -> String {
        let minutes = seconds / 60
        if minutes >= 60 {
            return "\(amount(minutes / 60)) 小时"
        }
        if minutes >= 1 {
            return "\(Int(minutes.rounded())) 分钟"
        }
        return "\(Int(seconds.rounded())) 秒"
    }

    /// 离线时长（欢迎回来用）：保留最大一级 + 次一级，避免“8543 分钟”。
    static func awayDuration(_ seconds: Double) -> String {
        let total = max(0, seconds)
        guard total >= 60 else { return "不到 1 分钟" }
        let minutes = Int(total / 60)
        guard minutes >= 60 else { return "\(minutes) 分钟" }
        let hours = minutes / 60
        let remainMinutes = minutes % 60
        guard hours >= 24 else {
            return remainMinutes == 0 ? "\(hours) 小时" : "\(hours) 小时 \(remainMinutes) 分钟"
        }
        let days = hours / 24
        let remainHours = hours % 24
        return remainHours == 0 ? "\(days) 天" : "\(days) 天 \(remainHours) 小时"
    }

    /// 倒计时（抚摸加成剩余、成长剩余）。
    static func countdown(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.up)))
        let minutes = total / 60
        let secs = total % 60
        if minutes >= 60 {
            let hours = minutes / 60
            let remain = minutes % 60
            return remain == 0 ? "\(hours) 小时" : "\(hours) 小时 \(remain) 分"
        }
        if minutes == 0 {
            return "\(secs) 秒"
        }
        return "\(minutes) 分 \(secs) 秒"
    }

    static func quality(_ quality: Quality, config: GameConfig) -> String {
        guard let tier = config.tier(for: quality) else {
            return String(repeating: "★", count: quality.stars)
        }
        return "\(tier.name) \(String(repeating: "★", count: tier.stars))"
    }

    static func speciesName(_ speciesID: String, config: GameConfig) -> String {
        config.animal(id: speciesID)?.name ?? speciesID
    }

    static func itemEffect(_ item: GameConfig.Item) -> String {
        switch item.kind {
        case .food:
            return item.fullness.map { "饱腹 +\(amount($0))" } ?? "食物"
        case .medicine:
            return item.health.map { "健康 +\(amount($0))" } ?? "药品"
        }
    }
}

extension NSTextField {
    func showStatus(_ text: String, isError: Bool) {
        stringValue = text
        textColor = isError ? UIStyle.errorText : UIStyle.successText
    }
}
