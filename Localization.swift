// 放羊 · 多语言：中文 / English / Français
// 所有界面文字都写成 lz("中文模板 {0}", 参数)：中文直接用模板，英文、法文从 i18n_en.json / i18n_fr.json 查表
// 切换语言会保存并重启游戏（所有文字在启动时按新语言重新生成）
// 存进存档的日记、记录：新的一律三种语言各存一份（lzMulti）；旧的显示时现场翻译（lzShow）
import Cocoa

enum Lang: String, CaseIterable {
    case zh, en, fr

    static let key = "SheepHerdLang"
    static let menuTitle = "🌐 语言 · Language · Langue"

    static let current: Lang = {
        if let s = UserDefaults.standard.string(forKey: key), let l = Lang(rawValue: s) { return l }
        let pref = (Locale.preferredLanguages.first ?? "zh").lowercased()
        if pref.hasPrefix("zh") { return .zh }
        if pref.hasPrefix("fr") { return .fr }
        return .en
    }()

    var displayName: String {
        switch self {
        case .zh: return "中文"
        case .en: return "English"
        case .fr: return "Français"
        }
    }

    /// 给这个应用单独设置的系统语言（和「系统设置 → 通用 → 语言与地区 → 应用」里给单个应用选语言是同一个设置）
    /// 影响：应用名（Dock、访达、通知里显示的名字）、系统弹窗的按钮、系统分享菜单
    var appleCode: String { self == .zh ? "zh-Hans" : rawValue }

    static func syncAppleLanguages(_ l: Lang) {
        let want = [l.appleCode]
        if (UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?["AppleLanguages"] as? [String]) != want {
            UserDefaults.standard.set(want, forKey: "AppleLanguages")
        }
    }

    /// 启动时：玩家在游戏里选过语言，就让系统也按这个语言对待本应用；没选过就跟着 Mac 系统语言
    static func syncOnLaunch() {
        if StoreShotsCLI.on { return }   // 截图脚本临时指定的语言，不写进玩家的设置
        if UserDefaults.standard.string(forKey: key) != nil { syncAppleLanguages(current) }
    }

    var restartNote: String {
        switch self {
        case .zh: return "切换语言会保存进度并重启游戏"
        case .en: return "Switching language saves your game and restarts it"
        case .fr: return "Changer de langue sauvegarde la partie et relance le jeu"
        }
    }
}

enum I18N {
    static func load(_ l: Lang) -> [String: String] {
        guard l != .zh,
              let url = Bundle.main.url(forResource: "i18n_\(l.rawValue)", withExtension: "json"),
              let d = try? Data(contentsOf: url),
              let t = try? JSONSerialization.jsonObject(with: d) as? [String: String] else { return [:] }
        return t
    }
    /// 中文模板 → 英文 / 法文
    static let en = load(.en)
    static let fr = load(.fr)
    static func tableFor(_ l: Lang) -> [String: String] { l == .en ? en : (l == .fr ? fr : [:]) }
    /// 中文模板 → 当前语言
    static var table: [String: String] { tableFor(Lang.current) }

    /// 译文 → 中文模板（只收没有参数的句子）
    static func makeReverse(_ t: [String: String]) -> [String: String] {
        var r: [String: String] = [:]
        for (k, v) in t where !k.contains("{0}") { r[v] = k }
        return r
    }
    static let revEn = makeReverse(en)
    static let revFr = makeReverse(fr)
    static var reverse: [String: String] { Lang.current == .en ? revEn : (Lang.current == .fr ? revFr : [:]) }

    /// 抉择卡选项：译文 → 填好参数的中文（用来判断选项对幸福、声望的影响）
    static var kept: [String: String] = [:]

    /// 正在按哪种语言生成文字（存记录时三种语言各生成一份）；nil = 当前语言
    static var renderLang: Lang?

    static func fill(_ t: String, _ vals: [String]) -> String {
        var out = t
        for i in stride(from: vals.count - 1, through: 0, by: -1) {
            out = out.replacingOccurrences(of: "{\(i)}", with: vals[i])
        }
        return out
    }

    /// 参数里已经是当前语言的固定名字（地名、灾害名、称号……），换成目标语言
    static func retarget(_ v: String, to l: Lang) -> String {
        let zh: String
        if Lang.current == .zh { zh = v } else if let k = reverse[v] { zh = k } else { return v }
        if l == .zh { return zh }
        return tableFor(l)[zh] ?? v
    }

    static func hasCJK(_ s: String) -> Bool {
        s.unicodeScalars.contains { (0x3400...0x9FFF).contains($0.value) || (0xFF01...0xFF5E).contains($0.value) || (0x3000...0x303F).contains($0.value) }
    }
}

/// 界面文字：中文模板 + 参数
func lz(_ t: String, _ args: Any...) -> String {
    let lang = I18N.renderLang ?? Lang.current
    let src = lang == .zh ? t : (I18N.tableFor(lang)[t] ?? t)
    if args.isEmpty { return src }
    var vals = args.map { String(describing: $0) }
    if let rl = I18N.renderLang, rl != Lang.current { vals = vals.map { I18N.retarget($0, to: rl) } }
    return I18N.fill(src, vals)
}

/// 和 lz 一样，但会记住译文对应的中文（抉择卡选项用）
func lzk(_ t: String, _ args: Any...) -> String {
    let lang = I18N.renderLang ?? Lang.current
    var vals = args.map { String(describing: $0) }
    if let rl = I18N.renderLang, rl != Lang.current { vals = vals.map { I18N.retarget($0, to: rl) } }
    let out = I18N.fill(lang == .zh ? t : (I18N.tableFor(lang)[t] ?? t), vals)
    if lang != .zh && I18N.renderLang == nil {
        if I18N.kept.count > 3000 { I18N.kept.removeAll() }
        I18N.kept[out] = I18N.fill(t, vals)
    }
    return out
}

/// 存档里的中文（感悟）按当前语言显示
func lzX(_ s: String) -> String { I18N.table[s] ?? s }

/// 当前语言的句子 → 中文（存档用）
func lzRaw(_ s: String) -> String { I18N.kept[s] ?? I18N.reverse[s] ?? s }

/// 一个已经算好的固定名字，在「三种语言各生成一份」时换成正在生成的语言
func lzv(_ s: String) -> String {
    guard let rl = I18N.renderLang, rl != Lang.current else { return s }
    return I18N.retarget(s, to: rl)
}

/// 要存进存档的一句话：中文、英文、法文各生成一份，以后切换语言也能正确显示
func lzMulti(_ f: () -> String) -> String {
    let saved = I18N.renderLang
    var out: [String] = []
    for l in Lang.allCases {
        I18N.renderLang = l
        out.append(f())
    }
    I18N.renderLang = saved
    return "\u{1}" + out.joined(separator: "\u{1F}")
}

/// 显示存档里的一句话：新格式直接取当前语言那一份；旧记录（只存了一种语言）现场翻译
func lzShow(_ s: String) -> String {
    if s.hasPrefix("\u{1}") {
        let parts = s.dropFirst().components(separatedBy: "\u{1F}")
        let i = Lang.allCases.firstIndex(of: Lang.current) ?? 0
        let v = i < parts.count ? parts[i] : (parts.first ?? "")
        if Lang.current != .zh && I18N.hasCJK(v) { return OldText.shared.translate(v) }
        return v
    }
    return OldText.shared.translate(s)
}

/// 旧记录翻译器：把整句拆成已知的句型（模板），逐段翻成当前语言；认不出的部分原样保留
final class OldText {
    static let shared = OldText()

    struct Tpl {
        let re: NSRegularExpression
        let key: String        // 中文模板
        let order: [Int]       // 第几个括号对应 {几}
        let lit: Int           // 模板里固定文字的长度
        let score: Double      // 越大越优先：固定文字越多、占位符越少越好
        let first: String      // 第一段固定文字
    }
    struct Index {
        var byFirst: [String: [Tpl]] = [:]   // 以固定文字开头：按第一个字归类
        var lead: [Tpl] = []                 // 以 {0} 开头
    }

    private var cache: [String: String] = [:]
    private var indexes: [Lang: Index] = [:]
    private static let boundary = Set(" ：:，,·（(；;、\n「“«".map { String($0) })

    func translate(_ s: String) -> String {
        if let c = cache[s] { return c }
        let r = run(s, depth: 0)
        if cache.count > 4000 { cache.removeAll() }
        cache[s] = r
        return r
    }

    private func target(_ zhKey: String) -> String {
        Lang.current == .zh ? zhKey : (I18N.table[zhKey] ?? zhKey)
    }

    /// 整句正好是一条已知文字
    private func exact(_ s: String) -> String? {
        if I18N.en[s] != nil || I18N.fr[s] != nil { return target(s) }
        if let k = I18N.revEn[s] ?? I18N.revFr[s] { return target(k) }
        return nil
    }

    private func run(_ s: String, depth: Int) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty || depth > 3 { return s }
        if let e = exact(s) { return e }
        if t != s, let e = exact(t) { return s.replacingOccurrences(of: t, with: e) }
        if Double(t.replacingOccurrences(of: ",", with: "")) != nil { return s }
        let src: Lang
        if I18N.hasCJK(s) {
            if Lang.current == .zh { return s }
            src = .zh
        } else {
            if Lang.current == .en { return s }
            src = .en
        }
        return tokenize(s, src: src, depth: depth)
    }

    private func index(_ src: Lang) -> Index {
        if let ix = indexes[src] { return ix }
        var ix = Index()
        let keys = Set(I18N.en.keys).union(I18N.fr.keys)
        let ph = try! NSRegularExpression(pattern: "\\{(\\d+)\\}")
        for key in keys {
            let tpl = src == .zh ? key : (I18N.en[key] ?? "")
            if tpl.isEmpty { continue }
            let ns = tpl as NSString
            let ms = ph.matches(in: tpl, range: NSRange(location: 0, length: ns.length))
            var pattern = ""
            var order: [Int] = []
            var lits: [String] = []
            var cur = 0
            for (k, m) in ms.enumerated() {
                let lit = ns.substring(with: NSRange(location: cur, length: m.range.location - cur))
                lits.append(lit)
                pattern += NSRegularExpression.escapedPattern(for: lit)
                let isFirst = k == 0 && m.range.location == 0
                let isLast = m.range.location + m.range.length == ns.length
                pattern += isFirst ? "(\\S{1,16}?)" : (isLast ? "(.+)" : "(.+?)")
                order.append(Int(ns.substring(with: m.range(at: 1))) ?? k)
                cur = m.range.location + m.range.length
            }
            let tail = ns.substring(from: cur)
            lits.append(tail)
            pattern += NSRegularExpression.escapedPattern(for: tail)
            let litText = lits.joined()
            let litLen = litText.trimmingCharacters(in: .whitespacesAndNewlines).count
            // 固定文字太少的「万能句型」（比如 {0} {1}（{2}）：{3}）容易误配，不要
            if litLen < (src == .zh ? max(2, ms.count + 1) : max(4, ms.count * 2)) { continue }
            guard let re = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { continue }
            let firstLit = lits.first { !$0.isEmpty } ?? ""
            let tp = Tpl(re: re, key: key, order: order, lit: litLen, score: Double(litLen) - 1.5 * Double(ms.count), first: firstLit)
            if ms.first?.range.location == 0 {
                ix.lead.append(tp)
            } else if let c = firstLit.first {
                ix.byFirst[String(c), default: []].append(tp)
            }
        }
        indexes[src] = ix
        return ix
    }

    private func tokenize(_ s: String, src: Lang, depth: Int) -> String {
        let ix = index(src)
        let ns = s as NSString
        let len = ns.length
        var out = ""
        var pos = 0
        var atBoundary = true
        var prevLetter = false
        while pos < len {
            let cr = ns.rangeOfComposedCharacterSequence(at: pos)
            let chs = ns.substring(with: cr)
            var best: (NSTextCheckingResult, Tpl)?
            func consider(_ tp: Tpl) {
                // 不在词头的位置只认长一点的句型，免得把一个词拆成中英混杂
                if !atBoundary && tp.lit < 4 { return }
                guard let m = tp.re.firstMatch(in: s, options: [.anchored], range: NSRange(location: pos, length: len - pos)),
                      m.range.length > 0 else { return }
                if let b = best {
                    if tp.score < b.1.score || (tp.score == b.1.score && m.range.length <= b.0.range.length) { return }
                }
                best = (m, tp)
            }
            let isLetter = chs.unicodeScalars.first.map { CharacterSet.letters.contains($0) && $0.value < 0x2E80 } ?? false
            if !(src == .en && prevLetter && isLetter) {
                for tp in ix.byFirst[chs] ?? [] { consider(tp) }
            }
            if atBoundary {
                let rest = NSRange(location: pos, length: len - pos)
                for tp in ix.lead where tp.first.isEmpty || ns.range(of: tp.first, options: [], range: rest).location != NSNotFound {
                    consider(tp)
                }
            }
            if let b = best {
                let m = b.0, tp = b.1
                var args = [String](repeating: "", count: max(tp.order.count, (tp.order.max() ?? -1) + 1))
                for (k, idx) in tp.order.enumerated() where k + 1 < m.numberOfRanges {
                    let r = m.range(at: k + 1)
                    let cap = r.location == NSNotFound ? "" : ns.substring(with: r)
                    if idx < args.count { args[idx] = run(cap, depth: depth + 1) }
                }
                var piece = I18N.fill(target(tp.key), args)
                pos = m.range.location + m.range.length
                // 英文、法文的冒号后面要空一格
                if Lang.current != .zh, piece.hasSuffix(":"), pos < len,
                   let nx = ns.substring(with: ns.rangeOfComposedCharacterSequence(at: pos)).unicodeScalars.first,
                   !CharacterSet.whitespacesAndNewlines.contains(nx) {
                    piece += " "
                }
                out += piece
                atBoundary = true
                prevLetter = false
                continue
            }
            out += chs
            pos = cr.location + cr.length
            atBoundary = OldText.boundary.contains(chs)
            prevLetter = isLetter
        }
        return Lang.current == .zh ? out : OldText.westernPunct(out)
    }

    /// 翻译后剩下的中文标点换成英文、法文标点
    static func westernPunct(_ s: String) -> String {
        let fr = Lang.current == .fr
        var o = s
        let map: [(String, String)] = [("（", " ("), ("）", ") "), ("：", fr ? " : " : ": "), ("，", ", "), ("；", fr ? " ; " : "; "),
                                       ("、", ", "), ("。", ". "), ("！", fr ? " ! " : "! "), ("？", fr ? " ? " : "? "),
                                       ("「", fr ? "« " : "“"), ("」", fr ? " »" : "”")]
        for (a, b) in map { o = o.replacingOccurrences(of: a, with: b) }
        while o.contains("  ") { o = o.replacingOccurrences(of: "  ", with: " ") }
        for (a, b) in [("( ", "("), (" )", ")"), (") .", ")."), (") ,", "),"), (") :", "):")] where !(fr && a == ") :") {
            o = o.replacingOccurrences(of: a, with: b)
        }
        return o.trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - 切换语言
extension AppDelegate {
    func addLanguageMenu(_ menu: NSMenu) {
        let parent = NSMenuItem(title: Lang.menuTitle, action: nil, keyEquivalent: "")
        let sub = NSMenu()
        sub.autoenablesItems = false
        for (i, l) in Lang.allCases.enumerated() {
            let it = NSMenuItem(title: l.displayName, action: #selector(chooseLanguage(_:)), keyEquivalent: "")
            it.target = self
            it.tag = i
            it.state = l == Lang.current ? .on : .off
            sub.addItem(it)
        }
        sub.addItem(.separator())
        let note = NSMenuItem(title: Lang.current.restartNote, action: nil, keyEquivalent: "")
        note.isEnabled = false
        sub.addItem(note)
        parent.submenu = sub
        menu.addItem(parent)
    }

    @objc func chooseLanguage(_ sender: NSMenuItem) {
        guard Lang.allCases.indices.contains(sender.tag) else { return }
        let l = Lang.allCases[sender.tag]
        guard l != Lang.current else { return }
        g.save()
        UserDefaults.standard.set(l.rawValue, forKey: Lang.key)
        Lang.syncAppleLanguages(l)
        UserDefaults.standard.synchronize()
        // 用系统接口重新打开自己（沙盒里可以用），新的一份起来后旧的退出
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: cfg) { _, err in
            DispatchQueue.main.async {
                if err != nil {
                    let a = NSAlert()
                    a.messageText = Lang.current.restartNote
                    a.runModal()
                }
                NSApp.terminate(nil)
            }
        }
    }
}
