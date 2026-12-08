import AppKit

final class MemoWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// 둥근 메모 바탕. 테두리 쪽(변 6pt, 모서리 12pt)을 끌면 크기가 바뀌고,
/// 나머지 글자 영역 바깥을 끌면 메모가 움직인다.
final class MemoBackgroundView: NSView {
    typealias Zone = NSCursor.FrameResizePosition

    weak var controller: MemoController?
    private let edge: CGFloat = 6
    private let corner: CGFloat = 12
    private var resizing: Zone?
    private var startMouse = NSPoint.zero
    private var startFrame = NSRect.zero

    private var locked: Bool { controller?.memo.positionLocked ?? true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { fatalError() }

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func zones() -> [(Zone, NSRect)] {
        let w = bounds.width, h = bounds.height, c = corner, e = edge
        return [
            (.bottomLeft, NSRect(x: 0, y: 0, width: c, height: c)),
            (.bottomRight, NSRect(x: w - c, y: 0, width: c, height: c)),
            (.topLeft, NSRect(x: 0, y: h - c, width: c, height: c)),
            (.topRight, NSRect(x: w - c, y: h - c, width: c, height: c)),
            (.left, NSRect(x: 0, y: c, width: e, height: h - 2 * c)),
            (.right, NSRect(x: w - e, y: c, width: e, height: h - 2 * c)),
            (.bottom, NSRect(x: c, y: 0, width: w - 2 * c, height: e)),
            (.top, NSRect(x: c, y: h - e, width: w - 2 * c, height: e)),
        ]
    }

    override func resetCursorRects() {
        guard !locked else { return }
        for (zone, rect) in zones() {
            addCursorRect(rect, cursor: .frameResize(position: zone, directions: .all))
        }
    }

    override func mouseDown(with event: NSEvent) {
        guard !locked, let w = window else { return }
        let p = convert(event.locationInWindow, from: nil)
        if let zone = zones().first(where: { $0.1.contains(p) })?.0 {
            resizing = zone
            startMouse = NSEvent.mouseLocation
            startFrame = w.frame
        } else {
            w.performDrag(with: event)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard !locked, let zone = resizing, let w = window else { return }
        let dx = NSEvent.mouseLocation.x - startMouse.x
        let dy = NSEvent.mouseLocation.y - startMouse.y
        let minW: CGFloat = 140, minH: CGFloat = 90
        var f = startFrame
        switch zone {
        case .left, .topLeft, .bottomLeft:
            f.size.width = max(minW, startFrame.width - dx)
            f.origin.x = startFrame.maxX - f.width
        case .right, .topRight, .bottomRight:
            f.size.width = max(minW, startFrame.width + dx)
        default: break
        }
        switch zone {
        case .bottom, .bottomLeft, .bottomRight:
            f.size.height = max(minH, startFrame.height - dy)
            f.origin.y = startFrame.maxY - f.height
        case .top, .topLeft, .topRight:
            f.size.height = max(minH, startFrame.height + dy)
        default: break
        }
        w.setFrame(f, display: true)
    }

    override func mouseUp(with event: NSEvent) { resizing = nil }

    override func menu(for event: NSEvent) -> NSMenu? { controller?.makeMenu() }
}

/// 배경 색 하위 메뉴 안의 색 견본 판. 동그란 견본을 한 줄에 7개씩 둔다.
final class SwatchGridView: NSView {
    var onPick: ((RGBA) -> Void)?
    var onHover: ((RGBA?) -> Void)?   // 마우스가 올라간 견본 색, 벗어나면 nil
    private var hovered: Int?
    private let colors: [RGBA]
    private var buttons: [SwatchButton] = []
    private static let columns = 7, row: CGFloat = 24, size: CGFloat = 16, gap: CGFloat = 8,
                       inset: CGFloat = 16, pad: CGFloat = 4

    init(colors: [RGBA], selected: Int?) {
        self.colors = colors
        let c = Self.columns, rows = (colors.count + c - 1) / c
        let width = 2 * Self.inset + CGFloat(c) * Self.size + CGFloat(c - 1) * Self.gap
        let height = 2 * Self.pad + CGFloat(rows) * Self.row
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: height))

        for (i, color) in colors.enumerated() {
            let b = SwatchButton(color: color.opaque, selected: i == selected)
            b.tag = i
            b.target = self
            b.action = #selector(picked(_:))
            let r = CGFloat(i / c), col = CGFloat(i % c)
            let rowBottom = height - Self.pad - Self.row * (r + 1)
            b.frame = NSRect(x: Self.inset + col * (Self.size + Self.gap),
                             y: rowBottom + (Self.row - Self.size) / 2, width: Self.size, height: Self.size)
            addSubview(b)
            buttons.append(b)
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let hit = buttons.first { $0.frame.contains(p) }?.tag
        guard hit != hovered else { return }
        hovered = hit
        onHover?(hit.map { colors[$0] })
    }

    override func mouseExited(with event: NSEvent) {
        hovered = nil
        onHover?(nil)
    }

    @objc private func picked(_ sender: NSButton) {
        onPick?(colors[sender.tag])
        // 하위 메뉴에서 골랐으므로 맨 위 메뉴까지 닫는다
        var menu = enclosingMenuItem?.menu
        while let parent = menu?.supermenu { menu = parent }
        menu?.cancelTracking()
    }
}

/// 켜고 끄는 메뉴 항목. 일반 항목과 같은 글꼴·높이·강조로 그리고, 켜져 있으면 ✓를 › 화살표 줄(오른쪽 끝)에 둔다.
/// 일반 항목은 그 자리에 글자를 둘 수 없어서 직접 그린다.
final class MenuToggleRow: NSView {
    private let title: String
    private let on: Bool
    private let action: () -> Void
    private static let font = NSFont.menuFont(ofSize: 0)

    init(title: String, on: Bool, action: @escaping () -> Void) {
        self.title = title
        self.on = on
        self.action = action
        let w = (title as NSString).size(withAttributes: [.font: Self.font]).width
        super.init(frame: NSRect(x: 0, y: 0, width: ceil(16 + w + 16), height: 24))
        autoresizingMask = [.width]
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        let highlighted = enclosingMenuItem?.isHighlighted ?? false
        if highlighted {
            NSColor.controlAccentColor.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 0), xRadius: 5, yRadius: 5).fill()
        }
        let attrs: [NSAttributedString.Key: Any] = [
            .font: Self.font,
            .foregroundColor: highlighted ? NSColor.selectedMenuItemTextColor : NSColor.labelColor,
        ]
        let size = (title as NSString).size(withAttributes: attrs)
        let y = ((bounds.height - size.height) / 2).rounded()
        (title as NSString).draw(at: NSPoint(x: 16, y: y), withAttributes: attrs)
        if on {
            let check = "✓" as NSString
            let cw = check.size(withAttributes: attrs).width
            check.draw(at: NSPoint(x: bounds.width - 20 - cw, y: y), withAttributes: attrs)
        }
    }

    override func mouseUp(with event: NSEvent) {
        var menu = enclosingMenuItem?.menu
        while let parent = menu?.supermenu { menu = parent }
        menu?.cancelTracking()
        action()
    }
}

final class SwatchButton: NSButton {
    private let color: NSColor
    private let selected: Bool

    init(color: NSColor, selected: Bool) {
        self.color = color
        self.selected = selected
        super.init(frame: .zero)
        isBordered = false
        title = ""
        setButtonType(.momentaryChange)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        // 선택된 색은 바깥 고리로 표시한다
        let fill = NSBezierPath(ovalIn: bounds.insetBy(dx: selected ? 3 : 1, dy: selected ? 3 : 1))
        color.setFill()
        fill.fill()
        NSColor.black.withAlphaComponent(0.2).setStroke()
        fill.lineWidth = 0.5
        fill.stroke()
        if selected {
            let ring = NSBezierPath(ovalIn: bounds.insetBy(dx: 0.75, dy: 0.75))
            ring.lineWidth = 1.5
            NSColor.labelColor.setStroke()
            ring.stroke()
        }
    }
}

final class MemoTextView: NSTextView {
    weak var controller: MemoController?

    // 텍스트 뷰에서 메뉴를 열면 macOS가 자동 완성 항목을 붙이므로 메모 바탕에서 연다
    override func menu(for event: NSEvent) -> NSMenu? { nil }
    override func rightMouseDown(with event: NSEvent) { controller?.showMenu(event) }
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { controller?.showMenu(event) } else { super.mouseDown(with: event) }
    }

    // 글꼴은 선택 영역이 아니라 메모 전체에 적용한다
    override func changeFont(_ sender: Any?) { controller?.changeFont(sender) }
    func validModesForFontPanel(_ fontPanel: NSFontPanel) -> NSFontPanel.ModeMask {
        [.face, .size, .collection]
    }

    // ⌘+ (⌘= 포함), ⌘- 로 메모 글자 크기를 바꾼다. 편집 방지 중에는 키만 받고 무시한다
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection([.command, .option, .control])
        if mods == .command, let c = controller {
            let locked = c.memo.editLocked
            switch event.charactersIgnoringModifiers {
            case "=", "+": if !locked { c.adjustFontSize(by: 1) }; return true
            case "-": if !locked { c.adjustFontSize(by: -1) }; return true
            default: break
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class MemoController: NSObject, NSWindowDelegate, NSTextViewDelegate, NSMenuDelegate {
    var memo: Memo
    let window: MemoWindow
    private weak var app: AppDelegate?
    private let background: MemoBackgroundView
    private let textView: MemoTextView
    private var bgLabel: NSTextField?
    private var textLabel: NSTextField?

    init(memo: Memo, app: AppDelegate) {
        self.memo = memo
        self.app = app
        let size = memo.frame.size
        window = MemoWindow(contentRect: memo.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        background = MemoBackgroundView(frame: NSRect(origin: .zero, size: size))

        let scroll = NSScrollView(frame: NSRect(x: 12, y: 12, width: size.width - 24, height: size.height - 34))
        scroll.autoresizingMask = [.width, .height]
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay

        let content = scroll.contentSize
        textView = MemoTextView(frame: NSRect(origin: .zero, size: content))
        textView.minSize = NSSize(width: 0, height: content.height)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: content.width, height: .greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainerInset = .zero
        textView.drawsBackground = false
        textView.isRichText = false
        textView.allowsUndo = true
        textView.usesFontPanel = false
        // 입력 중 뜨는 자동완성 목록과 회색 예측 글자를 끈다
        textView.isAutomaticTextCompletionEnabled = false
        textView.inlinePredictionType = .no
        textView.string = memo.text
        scroll.documentView = textView

        super.init()

        background.controller = self
        textView.controller = self
        textView.delegate = self
        background.addSubview(scroll)

        window.contentView = background
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false        // 창 그림자는 검은 외곽선을 함께 그린다
        window.ignoresMouseEvents = false   // 완전히 투명해도 클릭을 받는다
        window.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]

        applyStyle()
        applyLock()
    }

    private func save() { app?.store.scheduleSave() }

    private func applyStyle() {
        let font = memo.font
        background.layer?.backgroundColor = memo.background.color.cgColor
        // 테두리 진하기는 배경 불투명도를 따른다
        background.layer?.borderWidth = 1
        background.layer?.borderColor = NSColor.black.withAlphaComponent(0.5 * memo.background.a).cgColor
        textView.font = font
        textView.textColor = memo.textColor.color
        textView.insertionPointColor = memo.textColor.opaque
        // 바탕화면 파일 이름처럼 아래로 살짝 번지는 그림자. 진하기는 글자 불투명도를 따른다
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.6)
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.shadowBlurRadius = 3
        if let storage = textView.textStorage {
            storage.addAttribute(.shadow, value: shadow, range: NSRange(location: 0, length: storage.length))
        }
        textView.typingAttributes = [.font: font, .foregroundColor: memo.textColor.color, .shadow: shadow]
    }

    private func applyLock() {
        textView.isEditable = !memo.editLocked
        textView.isSelectable = true
        window.isMovable = !memo.positionLocked
        window.invalidateCursorRects(for: background)
    }

    func focusText() {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(textView)
    }

    // MARK: 우클릭 메뉴

    func showMenu(_ event: NSEvent) {
        NSMenu.popUpContextMenu(makeMenu(), with: event, for: background)
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.showsStateColumn = false   // 왼쪽 체크 칸 없음. 불투명도 바 위치가 이 기준을 따른다
        menu.delegate = self   // 닫힐 때 미리보기를 되돌린다

        func add(_ title: String, _ action: Selector, target: AnyObject? = nil, enabled: Bool = true) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = target ?? self
            item.isEnabled = enabled
            menu.addItem(item)
            return item
        }

        _ = add("새 메모", #selector(newMemo))
        menu.addItem(.separator())
        menu.addItem(backgroundPresetsItem())
        menu.addItem(textPresetsItem())
        menu.addItem(alphaSlidersItem())
        _ = add("글꼴…", #selector(pickFont))
        menu.addItem(.separator())
        menu.addItem(toggleItem("위치 고정", on: memo.positionLocked) { [weak self] in self?.togglePositionLock() })
        menu.addItem(toggleItem("편집 방지", on: memo.editLocked) { [weak self] in self?.toggleEditLock() })
        _ = add("메모 삭제", #selector(deleteMemo))
        menu.addItem(.separator())
        _ = add("설정…", #selector(AppDelegate.showSettings(_:)), target: app)
        _ = add("종료", #selector(NSApplication.terminate(_:)), target: NSApp)

        return menu
    }

    private func toggleItem(_ title: String, on: Bool, action: @escaping () -> Void) -> NSMenuItem {
        let item = NSMenuItem()
        item.view = MenuToggleRow(title: title, on: on, action: action)
        return item
    }

    /// 불투명도 이름 줄이 가장 길어질 때("…100%")의 글자 폭. 메뉴 폭의 하한이 된다
    private var sliderTextWidth: CGFloat {
        let font = NSFont.menuFont(ofSize: 0)
        return ["배경 불투명도", "글자 불투명도"].map {
            (percentText($0, 1) as NSString).size(withAttributes: [.font: font]).width
        }.max().map { ceil($0) } ?? 0
    }

    /// 배경 불투명도 바 아래에 글자 불투명도 바를 둔다.
    /// 처음 폭은 이름 줄이 잘리지 않을 만큼만 잡고, 메뉴가 더 넓으면 함께 늘어난다
    private func alphaSlidersItem() -> NSMenuItem {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 16 + sliderTextWidth + 16, height: 92))
        view.autoresizingMask = [.width]
        bgLabel = addSlider(to: view, y: 46, title: "배경 불투명도", alpha: memo.background.a,
                            minOpacity: 0, action: #selector(backgroundAlphaChanged(_:)))
        textLabel = addSlider(to: view, y: 0, title: "글자 불투명도", alpha: memo.textColor.a,
                              minOpacity: 0, action: #selector(textAlphaChanged(_:)))
        let item = NSMenuItem()
        item.view = view
        return item
    }

    private func addSlider(to view: NSView, y: CGFloat, title: String, alpha: Double,
                           minOpacity: Double, action: Selector) -> NSTextField {
        let label = NSTextField(labelWithString: percentText(title, alpha))
        label.font = .menuFont(ofSize: 0)
        // 이름 줄은 일반 메뉴 항목 한 줄(높이 24pt, 글자 시작 16pt)과 같게, 그 아래 22pt에 바를 둔다
        let h = label.fittingSize.height
        label.frame = NSRect(x: 14, y: y + 22 + (24 - h) / 2, width: view.bounds.width - 30, height: h)
        label.autoresizingMask = [.width]
        let slider = NSSlider(value: max(alpha * 100, minOpacity), minValue: minOpacity,
                              maxValue: 100, target: self, action: action)
        slider.isContinuous = true
        slider.controlSize = .small
        slider.frame = NSRect(x: 16, y: y + 1, width: view.bounds.width - 32, height: 20)    // 좌우 끝을 구분선(16pt~오른쪽 16pt)에 맞춤
        slider.autoresizingMask = [.width]
        view.addSubview(label)
        view.addSubview(slider)
        return label
    }

    private func percentText(_ title: String, _ alpha: Double) -> String {
        "\(title) \(Int((alpha * 100).rounded()))%"
    }

    @objc private func newMemo() { app?.newMemo(near: self) }

    @objc private func backgroundAlphaChanged(_ sender: NSSlider) {
        memo.background.a = sender.doubleValue / 100
        bgLabel?.stringValue = percentText("배경 불투명도", memo.background.a)
        applyStyle(); save()
    }

    @objc private func textAlphaChanged(_ sender: NSSlider) {
        memo.textColor.a = sender.doubleValue / 100
        textLabel?.stringValue = percentText("글자 불투명도", memo.textColor.a)
        applyStyle(); save()
    }

    /// 견본에 마우스를 올린 동안만 배경을 그 색으로 보여 준다. nil이면 저장된 색으로 되돌린다
    /// 견본에 마우스를 올린 동안만 그 색으로 보여 준다. nil이면 저장된 색으로 되돌린다
    private func previewBackground(_ color: RGBA?) {
        guard var c = color else { applyStyle(); return }
        c.a = memo.background.a
        background.layer?.backgroundColor = c.color.cgColor
    }

    private func previewText(_ color: RGBA?) {
        guard var c = color else { applyStyle(); return }
        c.a = memo.textColor.a
        textView.textColor = c.color
    }

    func menuDidClose(_ menu: NSMenu) { applyStyle() }

    private func backgroundPresetsItem() -> NSMenuItem {
        presetsItem("배경 색", current: memo.background, preview: { [weak self] in self?.previewBackground($0) }) {
            [weak self] color in
            guard let self else { return }
            var c = color
            c.a = memo.background.a
            memo.background = c
            applyStyle(); save()
        }
    }

    private func textPresetsItem() -> NSMenuItem {
        presetsItem("글자 색", current: memo.textColor, preview: { [weak self] in self?.previewText($0) }) {
            [weak self] color in
            guard let self else { return }
            var c = color
            c.a = memo.textColor.a
            memo.textColor = c
            applyStyle(); save()
        }
    }

    /// 하위 메뉴(드롭다운)를 열면 프리셋 색 견본 판이 나온다. 지금 색과 같은 견본에 고리를 그린다
    private func presetsItem(_ title: String, current: RGBA, preview: @escaping (RGBA?) -> Void,
                             pick: @escaping (RGBA) -> Void) -> NSMenuItem {
        let presets = RGBA.colorPresets
        let selected = presets.firstIndex {
            abs($0.r - current.r) < 0.01 && abs($0.g - current.g) < 0.01 && abs($0.b - current.b) < 0.01
        }
        let view = SwatchGridView(colors: presets, selected: selected)
        view.onHover = preview
        view.onPick = pick
        let grid = NSMenuItem()
        grid.view = view
        let submenu = NSMenu()
        submenu.delegate = self   // 하위 메뉴가 닫힐 때도 미리보기를 되돌린다
        submenu.addItem(grid)
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        return item
    }

    @objc private func pickFont() {
        let fm = NSFontManager.shared
        fm.target = self
        fm.setSelectedFont(memo.font, isMultiple: false)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(textView)
        fm.orderFrontFontPanel(self)
        NSFontPanel.shared.makeKey()   // 포커스를 줘야 벗어날 때 자동으로 닫힌다
    }

    @objc func changeFont(_ sender: Any?) {
        guard let fm = sender as? NSFontManager else { return }
        let font = fm.convert(memo.font)
        memo.fontName = font.fontName
        memo.fontSize = font.pointSize
        applyStyle(); save()
    }

    func adjustFontSize(by delta: Double) {
        memo.fontSize = min(max(memo.fontSize + delta, 8), 96)
        applyStyle(); save()
    }

    @objc private func togglePositionLock() {
        memo.positionLocked.toggle()
        applyLock(); save()
    }

    @objc private func toggleEditLock() {
        memo.editLocked.toggle()
        applyLock(); save()
    }

    @objc private func deleteMemo() {
        if !memo.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            NSApp.activate()
            let alert = NSAlert()
            alert.messageText = "이 메모를 삭제할까요?"
            alert.informativeText = "삭제한 메모는 되돌릴 수 없습니다."
            alert.addButton(withTitle: "삭제").hasDestructiveAction = true
            alert.addButton(withTitle: "취소")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        app?.remove(self)
    }

    // MARK: 저장

    func windowDidMove(_ notification: Notification) {
        memo.frame = window.frame; save()
    }

    func windowDidResize(_ notification: Notification) {
        memo.frame = window.frame; save()
    }

    func textDidChange(_ notification: Notification) {
        memo.text = textView.string; save()
    }
}
