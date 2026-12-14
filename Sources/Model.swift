import AppKit

struct RGBA: Codable, Equatable {
    var r, g, b, a: Double

    init(r: Double, g: Double, b: Double, a: Double) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }

    init(_ color: NSColor) {
        let c = color.usingColorSpace(.sRGB) ?? .black
        r = c.redComponent; g = c.greenComponent; b = c.blueComponent; a = c.alphaComponent
    }

    /// OKLCH(L 0~1, C, h 도)를 sRGB로 바꾼다. 범위를 벗어난 값은 0~1로 자른다
    static func oklch(_ L: Double, _ C: Double, _ h: Double) -> RGBA {
        let a = C * cos(h * .pi / 180), b = C * sin(h * .pi / 180)
        let l = pow(L + 0.3963377774 * a + 0.2158037573 * b, 3)
        let m = pow(L - 0.1055613458 * a - 0.0638541728 * b, 3)
        let s = pow(L - 0.0894841775 * a - 1.2914855480 * b, 3)
        func encode(_ x: Double) -> Double {
            let c = min(max(x, 0), 1)
            return c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055
        }
        return RGBA(r: encode(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
                    g: encode(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
                    b: encode(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
                    a: 1)
    }

    /// 배경·글자 색 프리셋: 밝기 0.8, 크로마 0.1, hue 0°부터 30°씩 12색, 그 뒤에 흰색과 검정색
    static let colorPresets: [RGBA] = stride(from: 0.0, to: 360, by: 30).map { oklch(0.8, 0.1, $0) }
        + [RGBA(r: 1, g: 1, b: 1, a: 1), RGBA(r: 0, g: 0, b: 0, a: 1)]

    var color: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: a) }
    var opaque: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }
}

struct Memo: Codable {
    var id = UUID()
    var text = ""
    var frame: CGRect
    var background: RGBA = {   // 새 메모는 4번째 프리셋(hue 90°)
        var c = RGBA.colorPresets[3]
        c.a = 0.92
        return c
    }()
    var textColor = RGBA(r: 0.12, g: 0.12, b: 0.12, a: 1)
    var fontName = ""          // 빈 문자열은 시스템 글꼴
    var fontSize: Double = 15
    var positionLocked = false   // 이동·크기 조절 막음
    var editLocked = false       // 글 수정 막음
    var bottomAligned = true     // 글이 메모보다 짧으면 아래쪽에 붙임. 끄면 위쪽

    var font: NSFont {
        (fontName.isEmpty ? nil : NSFont(name: fontName, size: fontSize)) ?? .systemFont(ofSize: fontSize)
    }
}

extension Memo {
    private enum LegacyKeys: String, CodingKey { case locked }

    // 없는 키는 기본값으로 채우고, 예전 "locked"는 두 고정 설정으로 옮긴다
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(frame: try c.decode(CGRect.self, forKey: .frame))
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? id
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? text
        background = try c.decodeIfPresent(RGBA.self, forKey: .background) ?? background
        textColor = try c.decodeIfPresent(RGBA.self, forKey: .textColor) ?? textColor
        fontName = try c.decodeIfPresent(String.self, forKey: .fontName) ?? fontName
        fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? fontSize
        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            .decodeIfPresent(Bool.self, forKey: .locked) ?? false
        positionLocked = try c.decodeIfPresent(Bool.self, forKey: .positionLocked) ?? legacy
        editLocked = try c.decodeIfPresent(Bool.self, forKey: .editLocked) ?? legacy
        bottomAligned = try c.decodeIfPresent(Bool.self, forKey: .bottomAligned) ?? true
    }
}

/// 휴지통에 들어간 메모와 삭제한 때
struct TrashedMemo: Codable {
    var memo: Memo
    var deletedAt: Date
}

/// Application Support/MacktopMemo 안의 JSON 파일 하나에 목록을 저장한다
@MainActor
final class JSONStore<Item: Codable> {
    private let url: URL
    private var pending: DispatchWorkItem?
    var provider: () -> [Item] = { [] }

    init(fileName: String) {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MacktopMemo")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent(fileName)
    }

    func load() -> [Item] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        if let items = try? JSONDecoder().decode([Item].self, from: data) { return items }
        // 읽지 못한 파일은 덮어쓰지 않도록 옆으로 옮겨 둔다
        let name = url.deletingPathExtension().lastPathComponent
        let backup = url.deletingLastPathComponent()
            .appendingPathComponent("\(name)-unreadable-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: url, to: backup)
        return []
    }

    func scheduleSave() {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.saveNow() }
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    func saveNow() {
        pending?.cancel()
        pending = nil
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(provider()) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
