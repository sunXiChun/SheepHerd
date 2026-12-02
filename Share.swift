// 放羊 · 社交分享：「游戏画面 + 我的产业 + 一句人生感悟」复合图文
// 平台：X · Facebook · Instagram · Threads · Reddit · LinkedIn · Bluesky · Pinterest · 微信
// 能带文字的平台直接把文字填进发帖页，分享图在剪贴板里 ⌘V 贴上；不能带文字的平台把文字复制好、图片在访达里拖进去
import Cocoa

enum SharePlatform: Int, CaseIterable {
    case wechat = 0, x, facebook, instagram, threads, reddit, linkedin, bluesky, pinterest

    var icon: String { ["💬", "𝕏", "📘", "📸", "🧵", "👽", "💼", "🦋", "📌"][rawValue] }
    var name: String {
        switch self {
        case .wechat: return lz("微信")
        case .x: return "X"
        case .facebook: return "Facebook"
        case .instagram: return "Instagram"
        case .threads: return "Threads"
        case .reddit: return "Reddit"
        case .linkedin: return "LinkedIn"
        case .bluesky: return "Bluesky"
        case .pinterest: return "Pinterest"
        }
    }
    var label: String { icon + " " + name }
    /// 发帖页能直接带上文字
    var prefill: Bool { [.x, .threads, .reddit, .linkedin, .bluesky].contains(self) }
    /// 网页上贴图不一定灵，顺手在访达里把图片选出来
    var revealFile: Bool { [.reddit, .linkedin, .facebook, .instagram, .pinterest].contains(self) }
    /// 文字长度上限（X 里中日韩文字算两个字）
    var limit: Int { [2000, 280, 2000, 2000, 500, 2000, 2000, 300, 500][rawValue] }
    var cjkDouble: Bool { self == .x }

    static var ordered: [SharePlatform] {
        Lang.current == .zh ? [.wechat, .x, .facebook, .instagram, .threads, .reddit, .linkedin, .bluesky, .pinterest]
            : [.x, .facebook, .instagram, .threads, .reddit, .linkedin, .bluesky, .pinterest, .wechat]
    }

    static func enc(_ s: String) -> String {
        let ok = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        return s.addingPercentEncoding(withAllowedCharacters: ok) ?? ""
    }

    func url(text: String, title: String) -> URL? {
        let q = SharePlatform.enc(text)
        switch self {
        case .x: return URL(string: "https://x.com/intent/tweet?text=" + q)
        case .threads: return URL(string: "https://www.threads.net/intent/post?text=" + q)
        case .bluesky: return URL(string: "https://bsky.app/intent/compose?text=" + q)
        case .reddit: return URL(string: "https://www.reddit.com/submit?type=TEXT&title=" + SharePlatform.enc(title) + "&text=" + q)
        case .linkedin: return URL(string: "https://www.linkedin.com/feed/?shareActive=true&text=" + q)
        case .facebook: return URL(string: "https://www.facebook.com/")
        case .instagram: return URL(string: "https://www.instagram.com/")
        case .pinterest: return URL(string: "https://www.pinterest.com/pin-creation-tool/")
        case .wechat: return nil
        }
    }
}

enum Share {
    static let tags = lz("#放羊 #财务自由")
    static let wechatID = "com.tencent.xinWeChat"
    static let size = NSSize(width: 1080, height: 1350)      // 4:5，Instagram / Facebook / X 都合适
    static let saveTag = 100, copyTag = 101, moreTag = 102
}

struct ShareBiz {
    let icon: String
    let name: String
    let level: String
    let income: String
}

fileprivate func shText(_ s: String, _ r: NSRect, _ f: NSFont, _ c: NSColor, _ align: NSTextAlignment = .center,
                        wrap: Bool = false, vcenter: Bool = false) {
    let ps = NSMutableParagraphStyle()
    ps.alignment = align
    ps.lineBreakMode = wrap ? .byWordWrapping : .byTruncatingTail
    if wrap { ps.lineSpacing = 4 }
    let a = NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: c, .paragraphStyle: ps])
    var rr = r
    if vcenter {
        let b = a.boundingRect(with: NSSize(width: r.width, height: 2000), options: [.usesLineFragmentOrigin, .usesFontLeading])
        let h = min(r.height, ceil(b.height) + 2)
        rr = NSRect(x: r.minX, y: r.midY - h / 2, width: r.width, height: h)
    }
    a.draw(in: rr)
}

/// 分享菜单：所有平台 + 保存 / 复制文字 / 系统分享
func makeShareMenu(target: AnyObject, action: Selector) -> NSMenu {
    let m = NSMenu()
    m.autoenablesItems = false
    func item(_ title: String, _ tag: Int) {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: "")
        it.target = target
        it.tag = tag
        m.addItem(it)
    }
    for p in SharePlatform.ordered { item(p.label, p.rawValue) }
    m.addItem(.separator())
    item(lz("🖼 保存分享图"), Share.saveTag)
    item(lz("📋 复制分享文字"), Share.copyTag)
    item(lz("⋯ 更多分享方式（隔空投送、信息…）"), Share.moreTag)
    return m
}

extension Game {
    // MARK: 分享的内容
    var wechatInstalled: Bool { NSWorkspace.shared.urlForApplication(withBundleIdentifier: Share.wechatID) != nil }

    var shareInsight: String {
        let best = s.insights.last { $0.hasPrefix("🌟") } ?? s.insights.last ?? lz("人生是一连串的选择。")
        return lzX(best).replacingOccurrences(of: "🌟 ", with: "").replacingOccurrences(of: "🌟", with: "")
    }

    var shareHeadline: String {
        if s.retired, let l = s.lives.last { return lz("{0} 这一生的结局：{1}", l.icon, lzShow(l.title)) }
        if let d = Dreams.all.first(where: { $0.id == s.dreamDone }) { return lz("🌟 实现了人生梦想：{0}{1}", d.icon, d.name) }
        if s.fastTrack { return lz("🚀 跳出放羊圈，走上了快车道") }
        if mainChapter < MQ.chapters.count {
            let c = MQ.chapters[mainChapter]
            return lz("🎯 人生主线 · 第 {0} 章 {1}{2}", mainChapter + 1, c.icon, c.name)
        }
        return lz("🐑 在草原上认真生活")
    }

    var shareBizItems: [ShareBiz] {
        var a: [ShareBiz] = []
        for d in Biz.all where bizLevel(d.id) > 0 {
            let lv = bizLevel(d.id)
            let inc = bizIncome(d) * studyMult
            a.append(ShareBiz(icon: d.icon, name: d.name, level: Biz.stars(lv),
                              income: inc > 0 ? lz("+{0}/时", rateStr(inc)) : bizEffect(d, level: lv)))
        }
        if s.shares > 0 {
            a.append(ShareBiz(icon: "📈", name: lz("牧业股份"), level: lz("{0} 股", s.shares), income: lz("+{0}/时", rateStr(shareDividendPerHour))))
        }
        if propertyIncome > 0 {
            a.append(ShareBiz(icon: "🏠", name: lz("房车出租"), level: "", income: lz("+{0}/时", rateStr(propertyIncome))))
        }
        return a
    }

    var shareStatusLine: String {
        let pct = Int((freedom * 100).rounded(.down))
        if s.retired, let l = s.lives.last {
            return lz("我在《放羊》里过完了一生：{0}「{1}」，{2} 岁退休，净资产 {3}💰，扛过 {4} 场人生大劫。", l.icon, lzShow(l.title), l.age, fmt(l.wealth), s.catLog.count)
        }
        let free = s.fastTrack ? lz("已经走上🚀快车道") : lz("财务自由 {0}%", pct)
        var t = lz("我在《放羊》里 {0} 岁，Lv{1}「{2}」，净资产 {3}💰，{4}。", age, levelIndex + 1, level.name, fmt(wealth), free)
        if let d = Dreams.all.first(where: { $0.id == s.dreamDone }) { t += lz("实现了梦想：{0}。", d.name) }
        return t
    }

    var shareBizLine: String {
        let items = shareBizItems
        guard !items.isEmpty else { return lz("🏪 还没有产业，还在用时间换钱。") }
        let list = items.prefix(5).map { $0.icon + $0.name + ($0.level.hasPrefix("★") || $0.level.hasPrefix("☆") ? $0.level : "") }
        return lz("🏪 我的产业：") + list.joined(separator: " · ") + lz("，被动收入 +{0}/时。", rateStr(passivePerHour))
    }

    func shareLength(_ t: String, cjkDouble: Bool) -> Int {
        guard cjkDouble else { return t.count }
        return t.unicodeScalars.reduce(0) { n, u in n + ((0x2E80...0x9FFF).contains(Int(u.value)) || (0xF900...0xFFEF).contains(Int(u.value)) ? 2 : 1) }
    }

    /// 分享文字：放不下时先去掉产业那一行，再缩短感悟
    func shareText(for p: SharePlatform) -> String {
        let tags = Share.tags
        let ins = lz("💡「{0}」", shareInsight)
        var parts = [shareStatusLine, shareBizLine, ins, tags]
        if shareLength(parts.joined(separator: "\n"), cjkDouble: p.cjkDouble) > p.limit { parts = [shareStatusLine, ins, tags] }
        var text = parts.joined(separator: "\n")
        while shareLength(text, cjkDouble: p.cjkDouble) > p.limit, parts.count > 1 {
            var first = parts[0]
            guard first.count > 12 else { break }
            first = String(first.prefix(first.count - 6)) + "…"
            parts[0] = first
            text = parts.joined(separator: "\n")
        }
        return text
    }

    var shareTitle: String { shareHeadline + lz(" · 🐑《放羊》") }

    // MARK: 复合分享图
    func shareShot() -> (NSImage, NSRect)? {
        guard let im = onSnapshot?(), im.size.width > 10, im.size.height > 10 else { return nil }
        let w = im.size.width, h = im.size.height
        let maxAspect: CGFloat = 2.6
        guard w / h > maxAspect else { return (im, NSRect(x: 0, y: 0, width: w, height: h)) }
        // 太宽的全景只截羊群附近的一段
        let cw = h * maxAspect
        let mean = s.sheep.isEmpty ? 0.5 : s.sheep.reduce(0) { $0 + $1.x } / Double(s.sheep.count)
        let cx = min(max(CGFloat(mean) * w, cw / 2), w - cw / 2)
        return (im, NSRect(x: cx - cw / 2, y: 0, width: cw, height: h))
    }

    func renderShareCard() -> NSImage {
        let W = Share.size.width, H = Share.size.height
        let lv = levelIndex
        let shot = shareShot()
        let estate = Bundle.main.url(forResource: "estate_\(lv + 1)", withExtension: "jpg").flatMap { NSImage(contentsOf: $0) }
        let items = Array(shareBizItems.prefix(8))
        let insight = shareInsight, headline = shareHeadline
        let lifeN = s.lives.count + (s.retired ? 0 : 1)
        let sub = lz("第 {0} 世 · {1} 岁 · {2}{3} · Lv{4}「{5}」", lifeN, age, stage.icon, stage.name, lv + 1, level.name)
        let pct = Int((freedom * 100).rounded(.down))
        let stats: [(String, String)] = [
            (lz("💰 净资产"), fmt(wealth)),
            (s.fastTrack ? lz("🚀 快车道") : lz("🏝 财务自由"), "\(min(pct, 999))%"),
            ("❤️ / ⭐", "\(Int(s.happy.rounded())) / \(Int(s.rep.rounded()))"),
            (lz("⚡ 大劫"), lz("{0} 场", s.catLog.count)),
        ]
        let bizTitle = items.isEmpty ? lz("🏪 我的产业") : lz("🏪 我的产业 · 被动收入 +{0}/时", rateStr(passivePerHour))
        let noBiz = lz("还没有产业：每一枚金币都靠剪毛卖羊换来")
        return rasterize(Share.size) {
            let brown = rgb(0.35, 0.2, 0.05)
            plankBackground(NSRect(x: 0, y: 0, width: W, height: H))
            parchment(NSRect(x: 30, y: 30, width: W - 60, height: H - 60), radius: 28)
            shText(lz("🐑 放羊 · 我的草原人生"), NSRect(x: 60, y: H - 118, width: W - 120, height: 58), handFont(42), brown)
            shText(sub, NSRect(x: 60, y: H - 152, width: W - 120, height: 28), gameFont(19, .semibold), rgb(0.48, 0.32, 0.13))

            // ① 游戏画面
            let maxW: CGFloat = W - 120
            var shotR = NSRect(x: 60, y: H - 176 - 330, width: maxW, height: 330)
            if let sh = shot {
                let im = sh.0, src = sh.1
                let a = src.width / max(1, src.height)
                let h = min(430, maxW / a), w = min(maxW, h * a)
                shotR = NSRect(x: (W - w) / 2, y: H - 176 - h, width: w, height: h)
                let pp = wobblyPath(shotR, radius: 16, amp: 1.2, seed: 7)
                NSGraphicsContext.saveGraphicsState()
                pp.addClip()
                im.draw(in: shotR, from: src, operation: .sourceOver, fraction: 1)
                NSGraphicsContext.restoreGraphicsState()
                inkStroke(pp, inkBrown, 3.5)
            } else {
                let pp = wobblyPath(shotR, radius: 16, amp: 1.2, seed: 7)
                NSGraphicsContext.saveGraphicsState()
                pp.addClip()
                if let im = estate, im.size.width > 0 {
                    let k = max(shotR.width / im.size.width, shotR.height / im.size.height)
                    let w = im.size.width * k, h = im.size.height * k
                    im.draw(in: NSRect(x: shotR.midX - w / 2, y: shotR.midY - h / 2, width: w, height: h), from: .zero, operation: .sourceOver, fraction: 1)
                } else {
                    NSGradient(colors: [rgb(0.55, 0.78, 0.95), rgb(0.42, 0.7, 0.32)])?.draw(in: shotR, angle: -90)
                }
                NSGraphicsContext.restoreGraphicsState()
                inkStroke(pp, inkBrown, 3.5)
            }
            // 画面角上的印章：一句话标题
            let stamp = NSRect(x: shotR.minX + 18, y: shotR.minY - 26, width: min(shotR.width - 36, 640), height: 52)
            let sp = wobblyPath(stamp, radius: 12, amp: 0.8, seed: 13)
            NSGradient(colors: [rgb(0.47, 0.82, 0.34), rgb(0.24, 0.56, 0.16)])?.draw(in: sp, angle: -90)
            inkStroke(sp, rgb(0.1, 0.28, 0.06), 2.2)
            inkText(headline, center: NSPoint(x: stamp.midX, y: stamp.midY), font: handFont(25), color: .white, outline: rgb(0.1, 0.28, 0.06))

            // ② 产业
            let rows = items.isEmpty ? 0 : (items.count + 3) / 4
            let tileH: CGFloat = 96, gap: CGFloat = 12
            let panelH: CGFloat = rows == 0 ? 120 : 58 + CGFloat(rows) * tileH + CGFloat(rows - 1) * gap + 16
            let panelTop = stamp.minY - 18
            let panel = NSRect(x: 60, y: panelTop - panelH, width: W - 120, height: panelH)
            woodPanel(panel, radius: 16, dark: true, stitch: true, nails: false)
            shText(bizTitle, NSRect(x: panel.minX + 22, y: panel.maxY - 46, width: panel.width - 44, height: 32), handFont(24), gold, .left)
            if items.isEmpty {
                shText(noBiz, NSRect(x: panel.minX + 22, y: panel.minY + 22, width: panel.width - 44, height: 34), gameFont(19, .semibold),
                       NSColor(white: 1, alpha: 0.75), .left)
            } else {
                let cols: CGFloat = 4
                let tw = (panel.width - 44 - gap * (cols - 1)) / cols
                for (k, it) in items.enumerated() {
                    let c = CGFloat(k % 4), r = CGFloat(k / 4)
                    let tr = NSRect(x: panel.minX + 22 + c * (tw + gap), y: panel.maxY - 58 - (r + 1) * tileH - r * gap, width: tw, height: tileH)
                    woodPanel(tr, radius: 12, nails: false)
                    drawEmoji(it.icon, at: NSPoint(x: tr.minX + 32, y: tr.midY + 6), size: 36, flip: false)
                    shText(it.name, NSRect(x: tr.minX + 58, y: tr.maxY - 36, width: tr.width - 64, height: 26), gameFont(17, .heavy), .white, .left)
                    shText(it.level, NSRect(x: tr.minX + 58, y: tr.maxY - 60, width: tr.width - 64, height: 22), gameFont(15, .bold), gold, .left)
                    shText(it.income, NSRect(x: tr.minX + 12, y: tr.minY + 8, width: tr.width - 24, height: 24), gameMono(17, .heavy),
                           rgb(0.6, 1, 0.5), .right)
                }
            }

            // ③ 一句人生感悟
            let insR = NSRect(x: 60, y: 140, width: W - 120, height: 150)
            let ip = wobblyPath(insR, radius: 18, amp: 1, seed: 3)
            NSGradient(colors: [rgb(1, 0.92, 0.55), rgb(0.96, 0.7, 0.25)])?.draw(in: ip, angle: -90)
            inkStroke(ip, inkBrown, 2.5)
            shText(lz("💡 人生感悟"), NSRect(x: insR.minX + 24, y: insR.maxY - 40, width: 300, height: 28), gameFont(18, .heavy), rgb(0.45, 0.24, 0.03), .left)
            shText(lz("「{0}」", insight), NSRect(x: insR.minX + 30, y: insR.minY + 14, width: insR.width - 60, height: insR.height - 54), handFont(32),
                   rgb(0.3, 0.15, 0.02), .center, wrap: true, vcenter: true)

            // ④ 数据条（夹在产业和感悟中间）
            let statTop = panel.minY - 16, statBottom = insR.maxY + 16
            let sh = min(76, statTop - statBottom)
            if sh > 40 {
                let sw = (W - 120 - 3 * 12) / 4
                let sy = statBottom + (statTop - statBottom - sh) / 2
                for (k, st) in stats.enumerated() {
                    let r = NSRect(x: 60 + CGFloat(k) * (sw + 12), y: sy, width: sw, height: sh)
                    paperChip(r, seed: k * 7 + 1)
                    shText(st.0, NSRect(x: r.minX + 8, y: r.maxY - 30, width: r.width - 16, height: 22), gameFont(15, .bold), rgb(0.48, 0.32, 0.13))
                    shText(st.1, NSRect(x: r.minX + 8, y: r.minY + 8, width: r.width - 16, height: 32), gameMono(25, .heavy), brown)
                }
            }

            // 页脚
            shText(lz("在 Mac 桌面上放羊、经营人生的游戏 · {0}", Share.tags), NSRect(x: 160, y: 70, width: W - 320, height: 28), gameFont(18, .semibold),
                   rgb(0.48, 0.32, 0.13))
            drawSheepArt(ground: NSPoint(x: 112, y: 56), size: 70, faceRight: true, wool: 2, lamb: false, pose: 0)
            drawSheepArt(ground: NSPoint(x: W - 110, y: 56), size: 52, faceRight: false, wool: 1, lamb: true, pose: 2)
            return true
        }
    }

    // MARK: 生成图片 / 剪贴板
    @discardableResult
    func makeShareImage(copyImage: Bool = true) -> URL? {
        let im = renderShareCard()
        guard let rep = im.representations.compactMap({ $0 as? NSBitmapImageRep }).first,
              let png = rep.representation(using: .png, properties: [:]) else { return nil }
        if copyImage {
            let pb = NSPasteboard.general
            pb.declareTypes([.png, .tiff], owner: nil)
            pb.setData(png, forType: .png)
            if let tiff = im.tiffRepresentation { pb.setData(tiff, forType: .tiff) }
        }
        let df = DateFormatter()
        df.dateFormat = "yyyyMMdd-HHmmss"
        let name = "SheepHerd-\(age)-\(df.string(from: Date())).png"
        let fm = FileManager.default
        var dirs: [URL] = []
        if let p = fm.urls(for: .picturesDirectory, in: .userDomainMask).first { dirs.append(p.appendingPathComponent("SheepHerd", isDirectory: true)) }
        dirs.append(fm.temporaryDirectory)
        for d in dirs {
            do {
                try fm.createDirectory(at: d, withIntermediateDirectories: true)
                let u = d.appendingPathComponent(name)
                try png.write(to: u)
                return u
            } catch {
                continue
            }
        }
        return nil
    }

    func copyText(_ t: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(t, forType: .string)
    }

    func shareWhere(_ u: URL?) -> String {
        guard let u = u else { return "" }
        return u.path.contains("/Pictures/") ? lz("分享图也存到了「图片/SheepHerd」") : lz("分享图存在临时文件夹")
    }

    // MARK: 分享出去
    // X、Facebook 这些平台的网页分享链接只能带文字，没办法自动带上图片（要带图只能接它们的开发者接口、登录账号）。
    // 所以分享时在屏幕右上角浮出一张「分享图小卡」：按住它拖进发帖框就行；图片同时也在剪贴板里，⌘V 也可以。
    func share(_ p: SharePlatform, quiet: Bool = false) {
        guard !aiControl else { return }   // AI 托管时不打开浏览器、不弹分享
        let text = shareText(for: p)
        let ws = NSWorkspace.shared
        diary(lz("📤 分享到了 ") + p.name)
        sfx("Pop", 0.3)
        switch p {
        case .wechat:
            let u = makeShareImage()
            var msg: String
            if let app = ws.urlForApplication(withBundleIdentifier: Share.wechatID) {
                ws.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
                msg = lz("💬 微信打开了，分享图在剪贴板里\n选一个聊天按 ⌘V 发出去；想发朋友圈，先发给「文件传输助手」，再用手机发")
            } else {
                msg = lz("💬 没找到 Mac 版微信\n分享图已经存好，可以隔空投送到手机，用手机微信发朋友圈")
            }
            if let u = u { ShareDrag.show(u, platform: p.label, textCopied: false) }
            if !quiet { banner(msg + "\n" + shareWhere(u), 7) }
        default:
            if p.prefill {
                // 文字填进发帖页，图片放剪贴板 + 浮出小卡
                let u = makeShareImage()
                if let url = p.url(text: text, title: shareTitle) { ws.open(url) }
                if let u = u { ShareDrag.show(u, platform: p.label, textCopied: false) }
                if !quiet { banner(lz("{0} 发帖页打开了，文字已经填好\n把右上角的分享图拖进发帖框，或在发帖框里按 ⌘V", p.label), 7) }
            } else {
                // 文字放剪贴板，图片从小卡拖进去
                let u = makeShareImage(copyImage: false)
                copyText(text)
                if let url = p.url(text: text, title: shareTitle) { ws.open(url) }
                if let u = u { ShareDrag.show(u, platform: p.label, textCopied: true) }
                if !quiet { banner(lz("{0} 打开了：说明文字已复制（⌘V 粘贴）\n把右上角的分享图拖进发帖框", p.label), 8) }
            }
        }
    }

    func shareSave(quiet: Bool = false) {
        guard let u = makeShareImage() else {
            say(lz("分享图生成失败了"))
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([u])
        diary(lz("📤 保存了一张分享图"))
        if !quiet { banner(lz("🖼 分享图存好了，也复制到了剪贴板\n") + shareWhere(u), 5) }
        sfx("Pop", 0.3)
    }

    func shareCopyText() {
        copyText(shareText(for: .facebook))
        banner(lz("📋 分享文字已复制\n到任意平台按 ⌘V 粘贴"), 4)
        sfx("Pop", 0.3)
    }

    /// 系统分享菜单：隔空投送、信息、备忘录……
    func shareMore(from view: NSView, rect: NSRect) {
        let u = makeShareImage()
        let items: [Any] = u.map { [$0, shareText(for: .facebook)] } ?? [shareText(for: .facebook)]
        NSSharingServicePicker(items: items).show(relativeTo: rect, of: view, preferredEdge: .minY)
    }

    /// 菜单项的 tag → 分享动作
    func shareAction(_ tag: Int, view: NSView?, rect: NSRect) {
        switch tag {
        case Share.saveTag: shareSave()
        case Share.copyTag: shareCopyText()
        case Share.moreTag:
            if let v = view { shareMore(from: v, rect: rect) }
        default:
            if let p = SharePlatform(rawValue: tag) { share(p) }
        }
    }

    /// 牧场里的分享卡（退休、章节完成时弹出）
    func shareChoice() -> Choice {
        let o = SharePlatform.ordered
        let a = o[0], b = o[1]
        func hint(_ p: SharePlatform) -> String {
            if p == .wechat { return wechatInstalled ? lz("打开微信 · ⌘V 发出") : lz("存图后用手机发") }
            return p.prefill ? lz("文字已填好 · ⌘V 贴图") : lz("文字已复制 · 拖图片")
        }
        return Choice(icon: "📤", title: lzk("晒一晒我的草原人生"),
                      body: lz("做一张复合分享图：此刻的游戏画面、你的产业，再加上最珍贵的一句人生感悟。\n")
                          + lz("分享图存到「图片/SheepHerd」，文字也帮你写好了。"),
                      options: [
                        opt(a.label, hint(a), lz("📤 分享卡做好了"), "") { [weak self] in self?.share(a) },
                        opt(b.label, hint(b), lz("📤 分享卡做好了"), "") { [weak self] in self?.share(b) },
                        opt(lzk("📤 更多平台…"), "Facebook · Instagram · Threads…", lz("📤 选一个平台"), "") { [weak self] in
                            self?.onShareMenu?()
                        },
                      ])
    }
}

// MARK: - 分享图小卡：浮在所有窗口最前面，按住拖进发帖框
final class ShareDragView: NSView, NSDraggingSource {
    let url: URL
    let image: NSImage
    let platform: String
    let textCopied: Bool
    var onClose: (() -> Void)?
    private var downAt: NSPoint?
    private var dragging = false
    private var dropped = false
    private var imgRect = NSRect.zero
    private var closeRect = NSRect.zero
    private var hover = false
    private var tracking: NSTrackingArea?

    init(frame: NSRect, url: URL, image: NSImage, platform: String, textCopied: Bool) {
        self.url = url
        self.image = image
        self.platform = platform
        self.textCopied = textCopied
        super.init(frame: frame)
    }
    required init?(coder: NSCoder) { nil }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }
    override func mouseMoved(with event: NSEvent) {
        let h = imgRect.contains(convert(event.locationInWindow, from: nil))
        if h != hover { hover = h; needsDisplay = true }
        if h { NSCursor.openHand.set() } else { NSCursor.arrow.set() }
    }
    override func mouseExited(with event: NSEvent) { hover = false; needsDisplay = true; NSCursor.arrow.set() }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.imageInterpolation = .high
        let r = bounds.insetBy(dx: 8, dy: 8)
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow()
        sh.shadowBlurRadius = 8
        sh.shadowOffset = NSSize(width: 0, height: -3)
        sh.shadowColor = NSColor(white: 0, alpha: 0.4)
        sh.set()
        parchment(r, radius: 14)
        NSGraphicsContext.restoreGraphicsState()
        let brown = rgb(0.35, 0.2, 0.05)

        // 标题 + ✕
        hudText(lz("📤 分享到 {0}", platform), x: r.minX + 12, y: r.maxY - 27, maxW: r.width - 48, size: 13.5, color: brown) { handFont($0) }
        closeRect = NSRect(x: r.maxX - 30, y: r.maxY - 30, width: 22, height: 22)
        let cp = wobblyPath(closeRect, radius: 11, amp: 0.4, seed: 9)
        rgb(0.85, 0.55, 0.2).setFill()
        cp.fill()
        inkStroke(cp, inkBrown, 1.5)
        let xa: [NSAttributedString.Key: Any] = [.font: gameFont(12, .heavy), .foregroundColor: NSColor.white]
        let xs = ("✕" as NSString).size(withAttributes: xa)
        ("✕" as NSString).draw(at: NSPoint(x: closeRect.midX - xs.width / 2, y: closeRect.midY - xs.height / 2), withAttributes: xa)

        // 分享图
        let iw = r.width - 32
        let ih = iw * image.size.height / max(1, image.size.width)
        imgRect = NSRect(x: r.midX - iw / 2, y: r.minY + 62, width: iw, height: ih)
        let ip = NSBezierPath(roundedRect: imgRect, xRadius: 8, yRadius: 8)
        NSGraphicsContext.saveGraphicsState()
        ip.addClip()
        image.draw(in: imgRect, from: .zero, operation: .sourceOver, fraction: dragging ? 0.5 : 1)
        NSGraphicsContext.restoreGraphicsState()
        inkStroke(ip, hover ? rgb(0.9, 0.5, 0.1) : inkBrown, hover ? 3 : 1.6)

        // 说明
        let line1 = dropped ? lz("✅ 放进去了！可以发帖了") : lz("✋ 按住图片，拖进发帖框")
        let line2 = textCopied ? lz("说明文字已复制：在发帖框里按 ⌘V") : lz("或者点一下发帖框，按 ⌘V 粘贴")
        hudText(line1, x: r.minX + 14, y: r.minY + 34, maxW: r.width - 28, size: 12, color: brown) { gameFont($0, .heavy) }
        hudText(line2, x: r.minX + 14, y: r.minY + 14, maxW: r.width - 28, size: 10.5, color: rgb(0.45, 0.32, 0.18)) { gameFont($0, .semibold) }
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if closeRect.insetBy(dx: -4, dy: -4).contains(p) {
            onClose?()
            return
        }
        downAt = p
    }

    override func mouseDragged(with event: NSEvent) {
        guard !dragging, let d = downAt else { return }
        let p = convert(event.locationInWindow, from: nil)
        guard hypot(p.x - d.x, p.y - d.y) > 3 else { return }
        dragging = true
        needsDisplay = true
        let item = NSDraggingItem(pasteboardWriter: url as NSURL)
        let w = min(imgRect.width, 180), h = w * image.size.height / max(1, image.size.width)
        item.setDraggingFrame(NSRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), contents: image)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    override func mouseUp(with event: NSEvent) { downAt = nil }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? .copy : []
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        dragging = false
        downAt = nil
        if operation != [] {
            dropped = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in self?.onClose?() }
        }
        needsDisplay = true
    }
}

enum ShareDrag {
    static var panel: NSPanel?
    static var timer: Timer?

    static func close() {
        timer?.invalidate()
        timer = nil
        panel?.orderOut(nil)
        panel = nil
    }

    static func show(_ url: URL, platform: String, textCopied: Bool) {
        close()
        guard let im = NSImage(contentsOf: url), im.size.width > 0 else { return }
        let w: CGFloat = 260
        let h = 8 + 62 + (w - 16 - 32) * im.size.height / im.size.width + 40 + 8
        let scr = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let f = NSRect(x: scr.maxX - w - 16, y: scr.maxY - h - 16, width: w, height: h)
        let p = NSPanel(contentRect: f, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .floating
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let v = ShareDragView(frame: NSRect(origin: .zero, size: f.size), url: url, image: im, platform: platform, textCopied: textCopied)
        v.onClose = { ShareDrag.close() }
        p.contentView = v
        p.orderFrontRegardless()
        panel = p
        // 3 分钟后自动收起
        timer = Timer.scheduledTimer(withTimeInterval: 180, repeats: false) { _ in ShareDrag.close() }
    }
}

// MARK: - 财富庄园窗口：📤 分享按钮
extension WealthView {
    func drawShareButton(_ g: Game, _ r: NSRect) {
        shareBtnRect = r
        let face = inkButton(r, top: rgb(0.45, 0.72, 1), bottom: rgb(0.22, 0.45, 0.85), edge: rgb(0.1, 0.22, 0.5), seed: 61)
        inkText(lz("📤 分享"), center: NSPoint(x: face.midX, y: face.midY), font: handFont(14), color: .white, outline: rgb(0.1, 0.22, 0.5))
    }

    func showShareMenu() {
        game?.sfx("Tink", 0.2)
        let m = makeShareMenu(target: self, action: #selector(wvShare(_:)))
        m.popUp(positioning: nil, at: NSPoint(x: shareBtnRect.minX, y: shareBtnRect.minY - 4), in: self)
    }

    @objc func wvShare(_ sender: NSMenuItem) { game?.shareAction(sender.tag, view: self, rect: shareBtnRect) }
}
