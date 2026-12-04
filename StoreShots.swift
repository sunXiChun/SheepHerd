// 放羊 · App Store 截图生成器（开发者自用，不在游戏界面里）
// 截取游戏真实的画面（牧场 + 财富庄园各页），配上标题，合成 5 张 2880×1800 的上架截图
// 用法：在工程目录运行 bash store_shots.sh（默认中、英、法三种语言各一套）
// 存到：图片/SheepHerd/AppStore/<语言>/（可以用 OUT=目录 改）
import Cocoa

/// 截图脚本启动游戏时带 --store-shots；上架版不认这个参数
enum StoreShotsCLI {
    #if DEBUG
    static let on = ProcessInfo.processInfo.arguments.contains("--store-shots")
    #else
    static let on = false
    #endif
}

#if DEBUG

enum StoreShots {
    static let W = 2880, H = 1800

    /// (财富庄园第几页, 标题, 副标题)；第一张带牧场
    static var scenes: [(Int, String, String)] {
        [
            (0, lz("在 Mac 桌面上放一群羊"), lz("一小时就是一年：从 18 岁的放羊娃，到 60 岁退休")),
            (3, lz("12 种产业，跟着经济起起落落"), lz("奶茶铺最稳，直播带货大起大落：怎么搭配，你说了算")),
            (7, lz("梦想要等现金流撑得住"), lz("先过衰退压力测试，再花钱去环游世界、建学校、上海岛")),
            (1, lz("真实的账单，真实的财务自由"), lz("被动收入超过开销，就跳出了放羊圈")),
            (8, lz("每个选择，都留下一句人生感悟"), lz("40 张抉择卡、6 场人生大劫、8 种结局")),
        ]
    }

    /// 画一张不透明的 2880×1800 图（App Store 不收带透明通道的截图）
    static func canvas(_ draw: (NSRect) -> Void) -> Data? {
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let ns = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ns
        ns.imageInterpolation = .high
        draw(NSRect(x: 0, y: 0, width: W, height: H))
        NSGraphicsContext.restoreGraphicsState()
        guard let img = ctx.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])
    }

    static func background(_ r: NSRect) {
        NSGradient(colors: [rgb(0.33, 0.58, 0.9), rgb(0.6, 0.8, 0.97), rgb(1, 0.9, 0.72)])?.draw(in: r, angle: -90)
        // 远处的小山
        rgb(0.55, 0.78, 0.45, 0.55).setFill()
        NSBezierPath(ovalIn: NSRect(x: -400, y: -520, width: 2200, height: 820)).fill()
        rgb(0.45, 0.7, 0.36, 0.6).setFill()
        NSBezierPath(ovalIn: NSRect(x: 1200, y: -600, width: 2300, height: 860)).fill()
    }

    static func captions(_ title: String, _ sub: String, top: CGFloat) {
        let sh = NSShadow()
        sh.shadowBlurRadius = 14
        sh.shadowOffset = NSSize(width: 0, height: -4)
        sh.shadowColor = NSColor(white: 0, alpha: 0.35)
        NSGraphicsContext.saveGraphicsState()
        sh.set()
        let (t, tf, tw) = hudFit(title, 2600, size: 132, minScale: 0.6) { handFont($0) }
        (t as NSString).draw(at: NSPoint(x: (CGFloat(W) - tw) / 2, y: top - 150), withAttributes: [.font: tf, .foregroundColor: NSColor.white])
        let (s, sf, sw) = hudFit(sub, 2600, size: 58, minScale: 0.65) { gameFont($0, .bold) }
        (s as NSString).draw(at: NSPoint(x: (CGFloat(W) - sw) / 2, y: top - 240), withAttributes: [.font: sf, .foregroundColor: NSColor(white: 1, alpha: 0.95)])
        NSGraphicsContext.restoreGraphicsState()
    }

    /// 把一张窗口截图画成 Mac 窗口的样子：圆角、阴影、红黄绿三个按钮
    static func window(_ im: NSImage, fit box: NSRect, lights: Bool = true, radius: CGFloat = 26) -> NSRect {
        let a = im.size.width / max(1, im.size.height)
        var w = box.width, h = w / a
        if h > box.height { h = box.height; w = h * a }
        let r = NSRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h)
        let p = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow()
        sh.shadowBlurRadius = 50
        sh.shadowOffset = NSSize(width: 0, height: -18)
        sh.shadowColor = NSColor(white: 0, alpha: 0.45)
        sh.set()
        NSColor.black.setFill()
        p.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGraphicsContext.saveGraphicsState()
        p.addClip()
        im.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        if lights {
            let k = w / 980
            for (i, c) in [rgb(1, 0.37, 0.34), rgb(1, 0.74, 0.18), rgb(0.16, 0.79, 0.25)].enumerated() {
                let d = 12 * k
                c.setFill()
                NSBezierPath(ovalIn: NSRect(x: r.minX + 20 * k + CGFloat(i) * 20 * k, y: r.maxY - 20 * k - d / 2, width: d, height: d)).fill()
            }
        }
        return r
    }
}

extension AppDelegate {
    func viewImage(_ v: NSView) -> NSImage? {
        guard v.bounds.width > 10, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return nil }
        v.cacheDisplay(in: v.bounds, to: rep)
        let im = NSImage(size: v.bounds.size)
        im.addRepresentation(rep)
        return im
    }

    /// 截图脚本调用：生成完就退出（不存档，玩家进度不受影响）
    func runStoreShotsCLI() {
        let args = ProcessInfo.processInfo.arguments
        var out: URL?
        if let i = args.firstIndex(of: "--out"), i + 1 < args.count {
            out = URL(fileURLWithPath: (args[i + 1] as NSString).expandingTildeInPath, isDirectory: true)
        }
        let saved = makeStoreShots(to: out)
        for u in saved { print("📸 " + u.path) }
        if saved.isEmpty { FileHandle.standardError.write("截图失败：牧场还没准备好\n".data(using: .utf8)!) }
        fflush(stdout)
        exit(saved.isEmpty ? 1 : 0)
    }

    @discardableResult
    func makeStoreShots(to outDir: URL? = nil) -> [URL] {
        // 截图里不要有提示框
        g.bannerBorn = .distantPast
        g.bubbleUntil = .distantPast
        if pastureHidden { showPastureAgain() }
        guard let pasture = snapshotPasture() else { return [] }
        let fm = FileManager.default
        guard let base = outDir ?? fm.urls(for: .picturesDirectory, in: .userDomainMask).first?
                .appendingPathComponent("SheepHerd/AppStore", isDirectory: true) else { return [] }
        let dir = base.appendingPathComponent(Lang.current.rawValue, isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)

        var saved: [URL] = []
        for (k, sc) in StoreShots.scenes.enumerated() {
            showWealth(tab: sc.0)
            g.bannerBorn = .distantPast
            g.bubbleUntil = .distantPast
            guard let wv = wealthView, let win = viewImage(wv) else { continue }
            let data = StoreShots.canvas { r in
                StoreShots.background(r)
                StoreShots.captions(sc.1, sc.2, top: r.maxY - 70)
                if k == 0 {
                    // 第一张：财富庄园窗口在上，牧场铺在下面，像真的桌面
                    let pa = pasture.size.width / max(1, pasture.size.height)
                    var pw = r.width - 120, ph = pw / pa
                    if ph > 560 { ph = 560; pw = ph * pa }
                    let pr = NSRect(x: r.midX - pw / 2, y: 40, width: pw, height: ph)
                    pasture.draw(in: pr, from: .zero, operation: .sourceOver, fraction: 1)
                    _ = StoreShots.window(win, fit: NSRect(x: 300, y: pr.maxY + 50, width: r.width - 600, height: r.maxY - 360 - (pr.maxY + 50)))
                } else {
                    _ = StoreShots.window(win, fit: NSRect(x: 160, y: 70, width: r.width - 320, height: r.maxY - 360 - 70))
                }
            }
            let u = dir.appendingPathComponent(String(format: "%02d.png", k + 1))
            if let d = data, (try? d.write(to: u)) != nil { saved.append(u) }
        }
        wealthWindow?.orderOut(nil)
        g.closeWealth()
        return saved
    }
}
#endif
