// 放羊 · 应用信息、隐私政策、技术支持（App Store 审核 5.1.1：应用内必须能看到隐私政策）
// 网址、邮箱由 build.sh 从 appstore.conf 写进 Info.plist，代码里不写死
import Cocoa

enum AppInfo {
    static func plist(_ k: String) -> String { (Bundle.main.object(forInfoDictionaryKey: k) as? String) ?? "" }

    static var name: String { lz("放羊") }
    static var version: String { plist("CFBundleShortVersionString") }
    static var build: String { plist("CFBundleVersion") }
    static var copyright: String { plist("NSHumanReadableCopyright") }

    static func https(_ k: String) -> URL? {
        guard let u = URL(string: plist(k)), u.scheme == "https", u.host != nil else { return nil }
        return u
    }
    static var privacyURL: URL? { https("SHPrivacyPolicyURL") }
    static var supportURL: URL? { https("SHSupportURL") }
    static var supportEmail: String { plist("SHSupportEmail") }

    /// 应用内的隐私说明（离线也能看）：和网页版隐私政策内容一致
    static var privacySummary: String {
        lz("《放羊》不收集、不上传任何个人信息：")
            + "\n\n" + lz("• 没有账号、没有广告、没有统计分析；平时不联网。")
            + "\n" + lz("• 游戏存档只保存在这台 Mac 上（应用自己的沙盒文件夹里），删除应用即可一起删除。")
            + "\n" + lz("• 分享图只在你点「分享」时生成，保存到「图片/SheepHerd」并放进剪贴板；发不发、发到哪里由你决定。")
            + "\n" + lz("• 分享到 X、Facebook 等平台时，只是用浏览器打开对方的发帖页面，我们不会读取你的账号。")
            + "\n" + lz("• 通知只用来提醒狼来了、年终结算等游戏事件，可以在系统设置里随时关掉。")
            + "\n" + lz("• 🤖 AI 经理人（可选）：只有你自己添加模型并开始评测后，游戏才会把农场的游戏数据发给你选的模型服务商（用你自己的 API Key）。Key 只存在这台 Mac 的钥匙串里，开发者收不到这些数据。")
    }
}

extension AppDelegate {
    @objc func showPrivacy() {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = lz("🔒 隐私政策")
        a.informativeText = AppInfo.privacySummary
        a.addButton(withTitle: lz("好"))
        if AppInfo.privacyURL != nil { a.addButton(withTitle: lz("查看完整版")) }
        if a.runModal() == .alertSecondButtonReturn, let u = AppInfo.privacyURL {
            NSWorkspace.shared.open(u)
        }
    }

    @objc func showSupport() {
        if let u = AppInfo.supportURL {
            NSWorkspace.shared.open(u)
            return
        }
        let mail = AppInfo.supportEmail
        if !mail.isEmpty, let u = URL(string: "mailto:" + mail + "?subject=" + SharePlatform.enc(lz("《放羊》反馈") + " " + AppInfo.version)) {
            NSWorkspace.shared.open(u)
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = lz("💬 技术支持")
        a.informativeText = lz("遇到问题或有建议，欢迎通过 App Store 页面上的「开发者网站」联系我们。")
        a.runModal()
    }

    @objc func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = "🐑 " + AppInfo.name + " SheepHerd"
        a.informativeText = lz("版本 {0}（{1}）", AppInfo.version, AppInfo.build)
            + (AppInfo.copyright.isEmpty ? "" : "\n" + AppInfo.copyright)
            + "\n\n" + lz("一款在 Mac 桌面上放羊、经营人生的游戏。")
        a.addButton(withTitle: lz("好"))
        a.addButton(withTitle: lz("隐私政策"))
        if a.runModal() == .alertSecondButtonReturn { showPrivacy() }
    }
}
