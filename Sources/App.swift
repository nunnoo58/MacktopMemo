import AppKit
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = JSONStore<Memo>(fileName: "memos.json")
    private let trashStore = JSONStore<TrashedMemo>(fileName: "trash.json")
    private var controllers: [MemoController] = []
    /// 휴지통. 최근에 지운 메모가 앞에 온다
    private(set) var trash: [TrashedMemo] = []
    static let trashDays = 7
    private lazy var settings = SettingsWindowController(app: self)

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMainMenu()
        store.provider = { [unowned self] in controllers.map(\.memo) }
        trashStore.provider = { [unowned self] in trash }
        trash = trashStore.load()
        purgeTrash()
        for memo in store.load() { add(memo) }
        if controllers.isEmpty { newMemo(near: nil) }

        // 글꼴 선택 창은 포커스가 다른 곳으로 가면 닫는다
        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification,
                                               object: NSFontPanel.shared, queue: .main) { _ in
            MainActor.assumeIsolated { NSFontPanel.shared.close() }
        }

        // 처음 실행할 때 한 번만 로그인 항목에 등록한다. 이후는 설정 창에서 끄고 켠다
        let key = "loginItemConfigured"
        if !UserDefaults.standard.bool(forKey: key) {
            try? SMAppService.mainApp.register()
            UserDefaults.standard.set(true, forKey: key)
        }
    }

    // 실행 중에 앱을 다시 열면: 메모가 없으면 새 메모, 있으면 설정 창
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if controllers.isEmpty { newMemo(near: nil) } else { settings.show() }
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.saveNow()
        trashStore.saveNow()
    }

    @discardableResult
    private func add(_ memo: Memo) -> MemoController {
        var memo = memo
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(memo.frame) }),
           let screen = NSScreen.main ?? NSScreen.screens.first {
            let vf = screen.visibleFrame
            memo.frame.origin = NSPoint(x: vf.midX - memo.frame.width / 2, y: vf.midY - memo.frame.height / 2)
        }
        let c = MemoController(memo: memo, app: self)
        controllers.append(c)
        c.window.orderFront(nil)
        return c
    }

    func newMemo(near ref: MemoController?) {
        let size = NSSize(width: 240, height: 200)
        let origin: NSPoint
        if let r = ref?.window.frame {
            origin = NSPoint(x: r.minX + 28, y: r.maxY - 28 - size.height)
        } else {
            let vf = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
            origin = NSPoint(x: vf.midX - size.width / 2, y: vf.midY - size.height / 2)
        }
        add(Memo(frame: NSRect(origin: origin, size: size))).focusText()
        store.scheduleSave()
    }

    func remove(_ c: MemoController) {
        // 공유 패널이 닫힌 메모를 가리키지 않게 한다
        NSFontManager.shared.target = nil
        NSFontPanel.shared.orderOut(nil)
        c.window.close()
        controllers.removeAll { $0 === c }
        trash.insert(TrashedMemo(memo: c.memo, deletedAt: Date()), at: 0)
        store.scheduleSave()
        trashStore.scheduleSave()
    }

    /// 휴지통의 메모를 원래 자리에 되살린다
    func restore(_ id: UUID) {
        guard let i = trash.firstIndex(where: { $0.memo.id == id }) else { return }
        add(trash.remove(at: i).memo).focusText()
        store.scheduleSave()
        trashStore.scheduleSave()
    }

    func emptyTrash() {
        trash.removeAll()
        trashStore.scheduleSave()
    }

    /// 보관 기간이 지난 메모를 영구 삭제한다
    func purgeTrash() {
        let count = trash.count
        trash.removeAll { daysLeft($0) <= 0 }
        if trash.count != count { trashStore.scheduleSave() }
    }

    /// 영구 삭제까지 남은 날 수(올림)
    func daysLeft(_ t: TrashedMemo) -> Int {
        let left = t.deletedAt.addingTimeInterval(Double(Self.trashDays) * 86400).timeIntervalSinceNow
        return Int((left / 86400).rounded(.up))
    }

    @objc func showSettings(_ sender: Any?) { settings.show() }
    @objc private func newMemoFromMenu(_ sender: Any?) { newMemo(near: nil) }

    private func makeMainMenu() -> NSMenu {
        let main = NSMenu()

        func submenu(_ title: String, _ items: [NSMenuItem]) {
            let m = NSMenu(title: title)
            items.forEach(m.addItem)
            let holder = NSMenuItem()
            holder.submenu = m
            main.addItem(holder)
        }
        func item(_ title: String, _ action: Selector, _ key: String,
                  _ mods: NSEvent.ModifierFlags = .command, target: AnyObject? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
            i.keyEquivalentModifierMask = mods
            i.target = target
            return i
        }

        submenu("MacktopMemo", [
            item("설정…", #selector(showSettings(_:)), ",", target: self),
            .separator(),
            item("MacktopMemo 종료", #selector(NSApplication.terminate(_:)), "q"),
        ])
        submenu("파일", [
            item("새 메모", #selector(newMemoFromMenu(_:)), "n", target: self),
        ])
        submenu("편집", [
            item("실행 취소", Selector(("undo:")), "z"),
            item("실행 복귀", Selector(("redo:")), "z", [.command, .shift]),
            .separator(),
            item("잘라내기", #selector(NSText.cut(_:)), "x"),
            item("복사", #selector(NSText.copy(_:)), "c"),
            item("붙여넣기", #selector(NSText.paste(_:)), "v"),
            item("모두 선택", #selector(NSText.selectAll(_:)), "a"),
        ])
        return main
    }
}

@MainActor
final class SettingsWindowController: NSObject {
    private let window: NSWindow
    private let loginCheck: NSButton
    private let approvalNote: NSTextField
    private let approvalButton: NSButton
    private var centered = false

    init(app: AppDelegate) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 170),
                          styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "MacktopMemo 설정"
        window.isReleasedWhenClosed = false

        loginCheck = NSButton(checkboxWithTitle: "로그인 시 자동 실행", target: nil, action: nil)
        loginCheck.frame = NSRect(x: 20, y: 126, width: 320, height: 22)

        approvalNote = NSTextField(labelWithString: "시스템 설정의 로그인 항목에서 허용해야 켜집니다.")
        approvalNote.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        approvalNote.textColor = .secondaryLabelColor
        approvalNote.frame = NSRect(x: 40, y: 104, width: 300, height: 16)

        approvalButton = NSButton(title: "로그인 항목 열기", target: nil, action: nil)
        approvalButton.controlSize = .small
        approvalButton.frame = NSRect(x: 36, y: 76, width: 130, height: 24)

        let credit = NSTextField(labelWithString: "만든 사람: nunnoo58")
        credit.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        credit.textColor = .secondaryLabelColor
        credit.frame = NSRect(x: 20, y: 40, width: 320, height: 16)

        // 누르면 브라우저로 여는 깃허브 주소
        let github = NSTextField(labelWithString: "")
        github.attributedStringValue = NSAttributedString(string: "github.com/nunnoo58", attributes: [
            .link: URL(string: "https://github.com/nunnoo58")!,
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
        ])
        github.isSelectable = true
        github.allowsEditingTextAttributes = true
        github.frame = NSRect(x: 20, y: 20, width: 320, height: 16)

        super.init()

        loginCheck.target = self
        loginCheck.action = #selector(toggleLogin)
        approvalButton.target = self
        approvalButton.action = #selector(openLoginItems)

        let content = window.contentView!
        [loginCheck, approvalNote, approvalButton, credit, github].forEach(content.addSubview)
    }

    func show() {
        refresh()
        if !centered { window.center(); centered = true }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func refresh() {
        let status = SMAppService.mainApp.status
        loginCheck.state = (status == .enabled || status == .requiresApproval) ? .on : .off
        approvalNote.isHidden = status != .requiresApproval
        approvalButton.isHidden = status != .requiresApproval
    }

    @objc private func toggleLogin() {
        do {
            if loginCheck.state == .on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            let alert = NSAlert(error: error)
            alert.beginSheetModal(for: window)
        }
        refresh()
    }

    @objc private func openLoginItems() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
