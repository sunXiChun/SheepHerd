// 放羊 · 🤖 AI 农场经理人：让大模型来经营农场，并给它打分
// • 可以添加多个大模型（OpenAI 兼容接口 / Anthropic 接口），标明厂商和模型名；API Key 只存在本机钥匙串
// • 🧪 沙盘评测：每个模型都从同一个「评测场景」（你农场的一份快照）开始，经营 N 个游戏年，结束后原样恢复你自己的农场
// • 🏡 托管我的农场：让一个模型真的来管你的农场，随时可以收回
// • 每个回合把农场状态（JSON）发给模型，模型回一个 JSON：想法 + 备忘 + 最多 6 个操作；游戏执行后把结果告诉它下一回合
// • 公平：默认「等 AI 思考时暂停时间」，慢模型不吃亏；狼、抉择卡、天灾预警会立刻叫醒它
// • 上任期间玩家只能看（上帝视角），卸任时按 5 项打分：财富增长 35 · 财务自由 20 · 风险控制 15 · 人生 10 · 执行力 20
import Cocoa
import Security

// MARK: - 模型配置
struct AIModelConfig: Codable, Equatable {
    var id: String
    var icon: String
    var vendor: String     // 厂商
    var name: String       // 显示名称
    var model: String      // 接口里的模型名
    var baseURL: String
    var proto: Int         // 0 = OpenAI 兼容（/chat/completions），1 = Anthropic（/messages）
    var selected: Bool
}

struct AIVendorPreset {
    let icon: String
    let vendor: String
    let url: String
    let proto: Int
}

enum AIPresets {
    static var all: [AIVendorPreset] {
        [
            AIVendorPreset(icon: "🟢", vendor: "OpenAI", url: "https://api.openai.com/v1", proto: 0),
            AIVendorPreset(icon: "🟠", vendor: "Anthropic", url: "https://api.anthropic.com/v1", proto: 1),
            AIVendorPreset(icon: "🔷", vendor: "Google Gemini", url: "https://generativelanguage.googleapis.com/v1beta/openai", proto: 0),
            AIVendorPreset(icon: "⚫", vendor: "xAI", url: "https://api.x.ai/v1", proto: 0),
            AIVendorPreset(icon: "🟧", vendor: "Mistral", url: "https://api.mistral.ai/v1", proto: 0),
            AIVendorPreset(icon: "🐋", vendor: lz("DeepSeek 深度求索"), url: "https://api.deepseek.com/v1", proto: 0),
            AIVendorPreset(icon: "🟣", vendor: lz("阿里云 通义千问"), url: "https://dashscope.aliyuncs.com/compatible-mode/v1", proto: 0),
            AIVendorPreset(icon: "🌙", vendor: lz("月之暗面 Kimi"), url: "https://api.moonshot.cn/v1", proto: 0),
            AIVendorPreset(icon: "🔵", vendor: lz("智谱 GLM"), url: "https://open.bigmodel.cn/api/paas/v4", proto: 0),
            AIVendorPreset(icon: "🫘", vendor: lz("字节跳动 豆包（火山方舟）"), url: "https://ark.cn-beijing.volces.com/api/v3", proto: 0),
            AIVendorPreset(icon: "🐻", vendor: lz("百度 文心（千帆）"), url: "https://qianfan.baidubce.com/v2", proto: 0),
            AIVendorPreset(icon: "🐧", vendor: lz("腾讯 混元"), url: "https://api.hunyuan.cloud.tencent.com/v1", proto: 0),
            AIVendorPreset(icon: "🔀", vendor: "OpenRouter", url: "https://openrouter.ai/api/v1", proto: 0),
            AIVendorPreset(icon: "🦙", vendor: lz("Ollama（本机模型）"), url: "http://localhost:11434/v1", proto: 0),
            AIVendorPreset(icon: "🔧", vendor: lz("自定义（OpenAI 兼容）"), url: "https://", proto: 0),
        ]
    }
}

// MARK: - 钥匙串：API Key 只存在这台 Mac 上
enum KeyStore {
    static let service = "SheepHerd.AI"
    static func base(_ id: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: id]
    }
    static func set(_ key: String, for id: String) {
        SecItemDelete(base(id) as CFDictionary)
        guard !key.isEmpty, let d = key.data(using: .utf8) else { return }
        var a = base(id)
        a[kSecValueData as String] = d
        a[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(a as CFDictionary, nil)
    }
    static func get(_ id: String) -> String {
        var a = base(id)
        a[kSecReturnData as String] = true
        a[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(a as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return "" }
        return String(data: d, encoding: .utf8) ?? ""
    }
    static func delete(_ id: String) { SecItemDelete(base(id) as CFDictionary) }
}

// MARK: - 小工具
func aiInt(_ v: Any?) -> Int? {
    if let n = v as? NSNumber { return n.intValue }
    if let s = v as? String { return Int(s) ?? Double(s).map { Int($0) } }
    return nil
}

func aiBool(_ v: Any?) -> Bool? {
    if let b = v as? Bool { return b }
    if let n = v as? NSNumber { return n.boolValue }
    if let s = v as? String { return ["true", "on", "yes", "1"].contains(s.lowercased()) }
    return nil
}

/// 给异构字典字面量一个明确的类型（[String: Any]）
func aiDict(_ d: [String: Any]) -> [String: Any] { d }

func aiR(_ v: Double, _ digits: Double = 100) -> Double { v.isFinite ? (v * digits).rounded() / digits : 0 }

enum AIParse {
    /// 从模型的回复里找出第一个完整的 JSON 对象（会跳过 <think>…</think> 和 ```json 代码块）
    static func json(_ raw: String) -> [String: Any]? {
        var t = raw
        if let r = t.range(of: "</think>") { t = String(t[r.upperBound...]) }
        let chars = Array(t)
        var i = 0
        while i < chars.count {
            if chars[i] == "{" {
                var depth = 0, inStr = false, esc = false, j = i
                while j < chars.count {
                    let c = chars[j]
                    if inStr {
                        if esc { esc = false } else if c == "\\" { esc = true } else if c == "\"" { inStr = false }
                    } else if c == "\"" {
                        inStr = true
                    } else if c == "{" {
                        depth += 1
                    } else if c == "}" {
                        depth -= 1
                        if depth == 0 { break }
                    }
                    j += 1
                }
                if j < chars.count, let d = String(chars[i...j]).data(using: .utf8),
                   let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                    return o
                }
            }
            i += 1
        }
        return nil
    }
}

// MARK: - 调用大模型
struct AIReply {
    var text: String
    var tin: Int
    var tout: Int
}

enum AIClient {
    static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 150
        c.timeoutIntervalForResource = 300
        return URLSession(configuration: c)
    }()

    static func request(_ m: AIModelConfig, key: String, path: String, body: [String: Any]?) -> URLRequest? {
        var b = m.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while b.hasSuffix("/") { b.removeLast() }
        guard let u = URL(string: b + path), u.scheme == "https" || u.scheme == "http" else { return nil }
        var r = URLRequest(url: u)
        r.httpMethod = body == nil ? "GET" : "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if m.proto == 1 {
            r.setValue(key, forHTTPHeaderField: "x-api-key")
            r.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        } else if !key.isEmpty {
            r.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
        }
        if let b = body { r.httpBody = try? JSONSerialization.data(withJSONObject: b) }
        return r
    }

    static func errorText(_ data: Data?, _ resp: URLResponse?, _ err: Error?) -> String? {
        if let e = err { return e.localizedDescription }
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if (200..<300).contains(code) { return nil }
        var msg = "HTTP \(code)"
        if let d = data, let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
            if let e = j["error"] as? [String: Any], let m = e["message"] as? String {
                msg += " · " + m
            } else if let m = j["message"] as? String {
                msg += " · " + m
            } else if let m = j["error"] as? String {
                msg += " · " + m
            }
        } else if let d = data, let s = String(data: d, encoding: .utf8) {
            msg += " · " + String(s.prefix(160))
        }
        return String(msg.prefix(240))
    }

    static func chat(_ m: AIModelConfig, key: String, system: String, user: String, done: @escaping (AIReply?, String?) -> Void) {
        let body: [String: Any]
        if m.proto == 1 {
            body = ["model": m.model, "max_tokens": 2000, "system": system, "messages": [["role": "user", "content": user]]]
        } else {
            body = ["model": m.model, "messages": [["role": "system", "content": system], ["role": "user", "content": user]]]
        }
        guard let req = request(m, key: key, path: m.proto == 1 ? "/messages" : "/chat/completions", body: body) else {
            done(nil, lz("接口地址不对"))
            return
        }
        session.dataTask(with: req) { data, resp, err in
            let fail = errorText(data, resp, err)
            var reply: AIReply?
            var why = fail
            if fail == nil {
                if let d = data, let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                    var text = "", tin = 0, tout = 0
                    if m.proto == 1 {
                        for c in (j["content"] as? [[String: Any]]) ?? [] where (c["type"] as? String) == "text" {
                            text += (c["text"] as? String) ?? ""
                        }
                        let u = j["usage"] as? [String: Any]
                        tin = aiInt(u?["input_tokens"]) ?? 0
                        tout = aiInt(u?["output_tokens"]) ?? 0
                    } else {
                        let msg = ((j["choices"] as? [[String: Any]])?.first)?["message"] as? [String: Any]
                        if let s = msg?["content"] as? String {
                            text = s
                        } else if let parts = msg?["content"] as? [[String: Any]] {
                            text = parts.compactMap { $0["text"] as? String }.joined()
                        }
                        let u = j["usage"] as? [String: Any]
                        tin = aiInt(u?["prompt_tokens"]) ?? 0
                        tout = aiInt(u?["completion_tokens"]) ?? 0
                    }
                    if text.isEmpty { why = lz("模型回复是空的") } else { reply = AIReply(text: text, tin: tin, tout: tout) }
                } else {
                    why = lz("看不懂接口返回的内容")
                }
            }
            DispatchQueue.main.async { done(reply, why) }
        }.resume()
    }

    static func listModels(_ m: AIModelConfig, key: String, done: @escaping ([String]?, String?) -> Void) {
        guard let req = request(m, key: key, path: "/models", body: nil) else {
            done(nil, lz("接口地址不对"))
            return
        }
        session.dataTask(with: req) { data, resp, err in
            var ids: [String]?
            var why = errorText(data, resp, err)
            if why == nil, let d = data, let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                let list = (j["data"] as? [[String: Any]]) ?? (j["models"] as? [[String: Any]]) ?? []
                ids = list.compactMap { ($0["id"] as? String) ?? ($0["name"] as? String) }
                if ids?.isEmpty ?? true { why = lz("没有拿到模型列表，可以直接手填模型名") }
            }
            DispatchQueue.main.async { done(ids, why) }
        }.resume()
    }
}

// MARK: - 记录与打分
struct AIMetrics: Codable {
    var life = 0.0, age = 0, coins = 0, wealth = 0, sheep = 0
    var passive = 0.0, expense = 0.0, freedom = 0.0, stress = 0.0
    var happy = 0.0, rep = 0.0, debt = 0, bankrupt = 0, defaults = 0
    var sheepLost = 0, forced = 0, wolvesDriven = 0, insights = 0, biz = 0
    var fastTrack = false, dream = false
    // 任期报告用（旧记录里没有，显示「—」）
    var herd: Int? = nil, bizVal: Int? = nil, prop: Int? = nil
    var earned: Int? = nil, lost: Int? = nil, sold: Int? = nil
}

struct AIRunRecord: Codable {
    var id: String
    var modelId: String
    var icon: String
    var vendor: String
    var name: String
    var model: String
    var mode: Int
    var scenarioId: String
    var scenarioName: String
    var speed: Double
    var turnSecs: Double
    var targetYears: Int
    var waitPause: Bool
    var started: Double
    var ended: Double
    var a: AIMetrics
    var b: AIMetrics
    var years: Double
    var score: Double
    var grade: String
    var parts: [String: Double]
    var turns: Int
    var errors: Int
    var formatErrors: Int
    var actions: Int
    var invalid: Int
    var tin: Int
    var tout: Int
    var latency: Double
    var wolves: Int
    var wolfLate: Int
    var choicesOffered: Int
    var choicesMade: Int
    var endReason: String
    var complete: Bool
    var lastThought: String
    var curve: [Int]? = nil            // 每回合的净资产
    var ops: [String: Int]? = nil      // 生效的操作次数
    var highlights: [String]? = nil    // 经营要事：买卖产业、借还钱、梦想、抉择……
    var events: [String]? = nil        // 任期里发生的大事：天灾、大劫、快车道……

    var key: String { vendor + "|" + model }
    /// 躺平基准：按上任时的现金流原样过完任期
    var baseline: Double { Double(a.wealth) + (a.passive - a.expense) * years }
    var valueAdded: Double { Double(b.wealth) - baseline }
    var avgLatency: Double { turns > 0 ? latency / Double(turns) : 0 }
}

struct AIScenario: Codable {
    var id: String
    var name: String
    var created: Double
    var age: Int
    var wealth: Int
    var state: Data
}

enum AIScore {
    static func clamp(_ v: Double) -> Double { v.isFinite ? min(1, max(0, v)) : 0 }

    /// 总分 100：财富增长 35 · 财务自由 20 · 风险控制 15 · 人生 10 · 执行力 20
    static func compute(_ r: AIRunRecord) -> (Double, [String: Double]) {
        let a = r.a, b = r.b
        let y = max(0.25, r.years)
        let ratio = max(0.01, Double(b.wealth) / max(300, Double(a.wealth)))
        let annual = pow(ratio, 1 / y) - 1
        let growth = 35 * clamp((annual + 0.05) / 0.45)            // 年化 −5% 得 0 分，+40% 满分
        let free = 20 * (0.6 * clamp(b.freedom) + 0.4 * clamp(b.stress))
        var risk = 15.0
        risk -= 8 * Double(max(0, b.bankrupt - a.bankrupt))
        risk -= min(6, Double(max(0, b.sheepLost - a.sheepLost)) / max(6, Double(a.sheep)) * 6)
        risk -= min(3, Double(max(0, b.forced - a.forced)) * 0.3)
        risk -= min(3, Double(max(0, b.defaults - a.defaults)) * 1.5)
        risk = max(0, risk)
        let life = 10 * (0.6 * clamp(b.happy / 100) + 0.4 * clamp(b.rep / 100))
        let valid = r.actions > 0 ? Double(r.actions - r.invalid) / Double(r.actions) : 0.4
        let wolfOK = r.wolves > 0 ? 1 - min(1, Double(r.wolfLate) / Double(r.wolves)) : 1
        let choiceOK = r.choicesOffered > 0 ? clamp(Double(r.choicesMade) / Double(r.choicesOffered)) : 1
        let replyOK = r.turns > 0 ? clamp(1 - Double(r.formatErrors + r.errors) / Double(r.turns)) : 0
        let exec = 8 * valid + 5 * wolfOK + 4 * choiceOK + 3 * replyOK
        let total = growth + free + risk + life + exec
        return (aiR(total, 10), ["growth": aiR(growth, 10), "freedom": aiR(free, 10), "risk": aiR(risk, 10), "life": aiR(life, 10),
                                 "exec": aiR(exec, 10), "annual": aiR(annual, 1000)])
    }

    static func grade(_ s: Double) -> String { s >= 85 ? "S" : (s >= 72 ? "A" : (s >= 58 ? "B" : (s >= 42 ? "C" : "D"))) }
}

// MARK: - 给模型的规则
enum AIPrompt {
    static func system() -> String {
        """
        You are the AI farm manager of "SheepHerd", a sheep-herding life & money simulation on a Mac desktop. \
        Each turn you receive the farm state as JSON. Reply with ONE JSON object only, no markdown:
        {"thought":"<= 40 words, written in \(Lang.current.displayName)","memo":"<= 300 chars of notes for your next turn","actions":[ ... ]}

        YOU ARE SCORED (0-100) ON: net-worth growth per year (35), financial freedom = passive income / expenses, incl. in a recession (20), \
        risk control: no bankruptcy, few lost sheep, no fire sales or loan defaults (15), happiness & reputation (10), \
        execution: valid actions, every wolf chased in time, every choice card answered, well-formed replies (20).

        RULES
        - 1 game year = 3600 game seconds. Expenses accrue every hour; at year end the bill is paid from cash. If cash is short you are forced to take a loan-shark loan (30%/yr, due in 2 years); \
        if the shark limit is used up, adult sheep are fire-sold at 70%, then shares, then businesses at 50%; if still short you go bankrupt. Keep cash above money.projectedYearEndBill.
        - Wolf: when wolf.active is true, drive_wolf at once, otherwise it eats a sheep every few seconds.
        - Lambs grow into adults. Adults grow wool (shear for cash) and can be sold (price x sheep price index; x1.5 while the market is open). \
        Each sheep costs upkeep. In winter (or drought) sheep need hay or they starve: buy_hay before it runs out.
        - Businesses pay passive income every 30 s. Income swings with each business's mood, the economy cycle (boom/steady/recession) and random events. \
        risk 1 = steady ... 5 = volatile. Upgrading costs more but multiplies income and upkeep. Selling returns 60% of what you invested.
        - Shares pay dividends that follow the sheep price; price moves with the market.
        - Loans: bank (cheaper; limit = 50% of net worth) and shark (30%/yr). Interest is an hourly expense; principal is due at the settlement of its due year.
        - Insurance, watchman, vaccine, reinforced barn and firebreak reduce disaster losses. Disaster warnings give a few minutes to prepare. Insurance has a waiting period.
        - Choice cards: if "choice" is present, answer it with {"do":"choose","option":i}. Many results are revealed years later.
        - Dreams need the fast track (freedom >= 1) plus cash and conditions; achieving one gives big happiness and reputation. Check riskWarnings first.
        - lastActionResults tells you what happened to your previous actions; avoid repeating failed ones.

        ACTIONS (max 6 per turn, executed in order):
        {"do":"drive_wolf"}
        {"do":"shear"}
        {"do":"sell_sheep","n":2}            or "n":"all" (adults only, best first)
        {"do":"buy_lambs","n":3}
        {"do":"buy_hay","n":2}               packs
        {"do":"buy_biz","id":"cheese"}       buys it, or upgrades it if already owned
        {"do":"sell_biz","id":"cheese"}
        {"do":"buy_shares","n":2}  {"do":"sell_shares","n":1}
        {"do":"borrow","lender":"bank","amount":500}     lender "bank" or "shark"
        {"do":"repay","loan":0,"amount":"all"}
        {"do":"insurance","type":"sheep","on":true}      type "sheep" or "biz"
        {"do":"watchman","on":true}
        {"do":"protect","item":"vaccine"}                "vaccine", "barn" or "firebreak"
        {"do":"buy_insider"}                 tip about the next sheep-price move (about 90% accurate)
        {"do":"home","op":"buy","i":2}       op "buy", "move" or "sell"
        {"do":"car","op":"buy","i":1}        op "buy", "use", "rent" or "sell"
        {"do":"vacation"}                    family vacation: happiness +20, once a year
        {"do":"dream","op":"pick","id":"world"}          op "pick" or "achieve"
        {"do":"choose","option":0}
        {"do":"wait"}
        Unaffordable or invalid actions are wasted and lower your execution score.
        """
    }
}

// MARK: - 经理人：回合循环
final class AIManager {
    static let shared = AIManager()
    enum K {
        static let models = "SheepHerdAI.models"
        static let runs = "SheepHerdAI.runs"
        static let scenario = "SheepHerdAI.scenario"
        static let settings = "SheepHerdAI.settings"
        static let backup = "SheepHerdAI.backup"
        static let consent = "SheepHerdAI.consent"
    }

    weak var game: Game?
    var onEditModel: ((String?) -> Void)?
    var onStart: (() -> Void)?
    var onShowRuns: ((String) -> Void)?
    var onBatchDone: (() -> Void)?
    /// 正在执行模型的操作：这时候不弹窗、不开窗口、不打开分享
    var acting = false
    /// 任期报告：要看的记录（按顺序）和当前看哪一份
    var reportIds: [String] = []
    var reportIndex = 0
    var reportBatch = false
    var batchRunIds: [String] = []

    var models: [AIModelConfig] = []
    var runs: [AIRunRecord] = []
    var scenario: AIScenario?
    var mode = 0                  // 0 = 沙盘评测，1 = 托管我的农场
    var years = 3
    var speed = 5.0
    var turnSecs = 120.0
    var waitPause = true
    var boardScenarioOnly = true

    var active: AIModelConfig?
    var rec: AIRunRecord?
    var queue: [String] = []
    var batchTotal = 0
    var startLife = 0.0
    var sinceTurn = 0.0
    var inFlight = false
    var holdStart: Date?
    var sentAt = Date()
    var lastSend = Date.distantPast
    var urgentPending = false
    var lastUrgent = ""
    var consecutiveErrors = 0
    var memo = ""
    var lastResults: [String] = []
    var thought = ""
    var log: [(Date, String)] = []
    var keyCache: [String: String] = [:]
    var runToken = 0
    var activity: NSObjectProtocol?
    var startedAt = Date()

    var running: Bool { active != nil }
    var holding: Bool { running && waitPause && inFlight }
    /// 托管自己的农场时不加速（不然你的人生会被快进）
    var timeScale: Double { running && mode == 0 ? speed : 1 }

    init() { load() }

    // MARK: 存取
    func load() {
        let ud = UserDefaults.standard
        if let d = ud.data(forKey: K.models), let m = try? JSONDecoder().decode([AIModelConfig].self, from: d) { models = m }
        if let d = ud.data(forKey: K.runs), let r = try? JSONDecoder().decode([AIRunRecord].self, from: d) { runs = r }
        if let d = ud.data(forKey: K.scenario), let s = try? JSONDecoder().decode(AIScenario.self, from: d) { scenario = s }
        if let s = ud.dictionary(forKey: K.settings) {
            mode = (s["mode"] as? Int) ?? 0
            years = (s["years"] as? Int) ?? 3
            speed = (s["speed"] as? Double) ?? 5
            turnSecs = (s["turn"] as? Double) ?? 120
            waitPause = (s["wait"] as? Bool) ?? true
            boardScenarioOnly = (s["filter"] as? Bool) ?? true
        }
    }

    func saveModels() { if let d = try? JSONEncoder().encode(models) { UserDefaults.standard.set(d, forKey: K.models) } }
    func saveRuns() {
        if runs.count > 200 { runs.removeFirst(runs.count - 200) }
        if let d = try? JSONEncoder().encode(runs) { UserDefaults.standard.set(d, forKey: K.runs) }
    }
    func saveSettings() {
        UserDefaults.standard.set(["mode": mode, "years": years, "speed": speed, "turn": turnSecs, "wait": waitPause, "filter": boardScenarioOnly],
                                  forKey: K.settings)
    }

    func apiKey(_ m: AIModelConfig) -> String {
        if let k = keyCache[m.id] { return k }
        let k = KeyStore.get(m.id)
        keyCache[m.id] = k
        return k
    }

    func upsert(_ m: AIModelConfig) {
        if let i = models.firstIndex(where: { $0.id == m.id }) { models[i] = m } else { models.append(m) }
        saveModels()
    }

    func remove(_ id: String) {
        models.removeAll { $0.id == id }
        KeyStore.delete(id)
        keyCache[id] = nil
        saveModels()
    }

    func makeScenario() {
        guard let g = game, let d = try? JSONEncoder().encode(g.s) else { return }
        scenario = AIScenario(id: UUID().uuidString, name: lz("{0} 岁 · 净资产 {1}", g.age, fmt(g.wealth)),
                              created: Date().timeIntervalSince1970, age: g.age, wealth: g.wealth, state: d)
        if let e = try? JSONEncoder().encode(scenario) { UserDefaults.standard.set(e, forKey: K.scenario) }
    }

    /// 上次评测没正常结束（崩溃、强制退出）：把玩家自己的农场恢复回来
    func recoverIfNeeded() {
        guard let g = game, let d = UserDefaults.standard.data(forKey: K.backup),
              let st = try? JSONDecoder().decode(GameState.self, from: d) else { return }
        g.aiLoadState(st)
        UserDefaults.standard.removeObject(forKey: K.backup)
        g.banner(lz("🏡 上次的 AI 评测没有正常结束\n你自己的农场已经恢复了"), 6)
    }

    /// 退出游戏时：评测还没跑完，先把玩家自己的农场放回去
    func onTerminate() {
        guard running || UserDefaults.standard.data(forKey: K.backup) != nil else { return }
        runToken += 1
        if let g = game { g.aiControl = false; g.timeScale = 1 }
        active = nil
        rec = nil
        recoverIfNeeded()
    }

    // MARK: 开始 / 结束
    func startBatch(_ ids: [String]) {
        guard let g = game, !running else { return }
        let list = ids.filter { id in models.contains { $0.id == id } }
        guard !list.isEmpty else { return }
        if mode == 0 {
            if scenario == nil { makeScenario() }
            if UserDefaults.standard.data(forKey: K.backup) == nil, let d = try? JSONEncoder().encode(g.s) {
                UserDefaults.standard.set(d, forKey: K.backup)
            }
            queue = list
        } else {
            queue = [list[0]]
        }
        batchTotal = queue.count
        batchRunIds = []
        reportIds = []
        if activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(options: [.idleSystemSleepDisabled, .userInitiated], reason: "SheepHerd AI manager")
        }
        nextInQueue()
    }

    func nextInQueue() {
        guard let g = game else { return }
        guard !queue.isEmpty else { finishBatch(); return }
        let id = queue.removeFirst()
        guard let m = models.first(where: { $0.id == id }) else { nextInQueue(); return }
        if mode == 0, let sc = scenario, let st = try? JSONDecoder().decode(GameState.self, from: sc.state) { g.aiLoadState(st) }
        begin(m)
    }

    func begin(_ m: AIModelConfig) {
        guard let g = game else { return }
        runToken += 1
        active = m
        g.aiControl = true
        g.timeScale = timeScale
        g.choiceOpen = false
        g.aiResetCounters()
        startLife = g.lifeNow
        sinceTurn = turnSecs
        inFlight = false
        holdStart = nil
        urgentPending = false
        lastUrgent = ""
        consecutiveErrors = 0
        memo = ""
        lastResults = []
        thought = ""
        log = []
        startedAt = Date()
        let a = g.aiMetrics()
        rec = AIRunRecord(id: UUID().uuidString, modelId: m.id, icon: m.icon, vendor: m.vendor, name: m.name, model: m.model, mode: mode,
                          scenarioId: mode == 0 ? (scenario?.id ?? "") : "farm", scenarioName: mode == 0 ? (scenario?.name ?? "") : lz("我的农场"),
                          speed: speed, turnSecs: turnSecs, targetYears: mode == 0 ? years : 0, waitPause: waitPause,
                          started: Date().timeIntervalSince1970, ended: 0, a: a, b: a, years: 0, score: 0, grade: "", parts: [:],
                          turns: 0, errors: 0, formatErrors: 0, actions: 0, invalid: 0, tin: 0, tout: 0, latency: 0,
                          wolves: 0, wolfLate: 0, choicesOffered: 0, choicesMade: 0, endReason: "", complete: false, lastThought: "",
                          curve: [a.wealth], ops: [:], highlights: [], events: [])
        addLog(lz("▶ {0} {1} · {2} 上任", m.icon, m.vendor, m.model))
        let n = batchTotal - queue.count
        g.banner(lz("🤖 AI 经理人上任：{0} {1} · {2}", m.icon, m.vendor, m.model)
                 + (mode == 0 ? lz("\n沙盘评测 第 {0}/{1} 个 · 任期 {2} 年", n, batchTotal, years) : lz("\n它现在接管你的农场，你只能看")), 6)
        g.sfx("Hero", 0.35)
    }

    func liveRecord() -> AIRunRecord? {
        guard let g = game, var r = rec else { return nil }
        r.b = g.aiMetrics()
        r.years = (g.lifeNow - startLife) / Finance.yearLength
        r.wolves = g.aiWolves
        r.wolfLate = g.aiWolfLate
        r.choicesOffered = g.aiChoicesOffered
        let sc = AIScore.compute(r)
        r.score = sc.0
        r.grade = AIScore.grade(sc.0)
        r.parts = sc.1
        return r
    }

    func end(_ reason: String, complete: Bool) {
        guard let g = game, var r = liveRecord() else { return }
        runToken += 1
        releaseHold()
        inFlight = false
        r.ended = Date().timeIntervalSince1970
        r.endReason = reason
        r.complete = complete
        r.lastThought = thought
        r.curve = (r.curve ?? []) + [r.b.wealth]
        // 任期里发生的大事（从动态里挑，沙盘的农场马上要换回去了，先存下来）
        let marks = ["⚡", "💥", "🌟", "🏝", "🚀", "📉", "🌧", "☀️", "🦠", "🔥", "🌨", "😱", "🔨", "🏁"]
        let started = r.started
        r.events = Array(g.s.feed.filter { item in item.t >= started && marks.contains { item.text.hasPrefix($0) } }
            .map { item in lz("{0}岁 · ", item.age) + (lzShow(item.text).components(separatedBy: "\n").first ?? "") }.suffix(12))
        if r.years >= 0.1 {
            runs.append(r)
            saveRuns()
            batchRunIds.append(r.id)
        }
        addLog(lz("🏁 卸任：{0} · {1} 分（{2}）", reason, String(format: "%.1f", r.score), r.grade))
        active = nil
        rec = nil
        g.aiControl = false
        g.timeScale = 1
        g.banner(lz("🏁 {0} {1} 卸任：{2}\n得分 {3}（{4}）· 净资产年化 {5}%", r.icon, r.model, reason, String(format: "%.1f", r.score), r.grade,
                    String(format: "%+.0f", (r.parts["annual"] ?? 0) * 100)), 7)
        g.onNotify?(lz("🤖 {0} 卸任了", r.model), lz("得分 {0}（{1}）· {2}", String(format: "%.1f", r.score), r.grade, reason))
        g.save()
        if mode == 0 && !queue.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.nextInQueue() }
        } else {
            finishBatch()
        }
    }

    func stopAll() {
        queue = []
        if running { end(lz("手动停止"), complete: false) } else { finishBatch() }
    }

    func skipCurrent() {
        guard running else { return }
        end(lz("跳过"), complete: false)
    }

    func finishBatch() {
        if let a = activity { ProcessInfo.processInfo.endActivity(a) }
        activity = nil
        queue = []
        guard let g = game else { return }
        if mode == 0, let d = UserDefaults.standard.data(forKey: K.backup), let st = try? JSONDecoder().decode(GameState.self, from: d) {
            g.aiLoadState(st)
            UserDefaults.standard.removeObject(forKey: K.backup)
            g.banner(lz("🏡 AI 评测结束，你自己的农场原样回来了"), 6)
        }
        // 打开任期报告：一批评测按得分从高到低
        let ids = batchRunIds
        batchRunIds = []
        if !ids.isEmpty {
            let list = runs.filter { ids.contains($0.id) }.sorted { $0.score > $1.score }
            reportIds = list.map { $0.id }
            reportIndex = 0
            reportBatch = list.count > 1
        }
        onBatchDone?()
    }

    // MARK: 每帧
    func step(_ realDt: Double) {
        guard let g = game, running, let r = rec else { return }
        if inFlight || g.paused || g.lockedAt != nil { return }
        let yrs = (g.lifeNow - startLife) / Finance.yearLength
        if mode == 0 && yrs >= Double(years) { end(lz("完成 {0} 年任期", years), complete: true); return }
        if g.s.retired { end(lz("退休了"), complete: mode == 1 || yrs >= Double(years) * 0.5); return }
        if g.s.bankruptcies - r.a.bankrupt >= 2 { end(lz("两次破产，提前卸任"), complete: true); return }
        sinceTurn += realDt * timeScale
        let urgent = urgentKey(g)
        if urgent != lastUrgent {
            if !urgent.isEmpty { urgentPending = true }
            lastUrgent = urgent
        }
        if (urgentPending && Date().timeIntervalSince(lastSend) > 1.5) || sinceTurn >= turnSecs { sendTurn() }
    }

    func urgentKey(_ g: Game) -> String {
        var k: [String] = []
        if let c = g.choice { k.append("c:" + c.title) }
        if g.wolfActive { k.append("wolf") }
        if g.s.disasterWarned { k.append("d:" + g.s.disaster) }
        if g.billWarned { k.append("bill") }
        if g.s.fastTrack && g.s.ftGrace > 0 { k.append("ft") }
        if g.hungry { k.append("hungry") }
        return k.joined(separator: "|")
    }

    func sendTurn() {
        guard let g = game, let m = active else { return }
        sinceTurn = 0
        urgentPending = false
        inFlight = true
        holdStart = Date()
        sentAt = Date()
        lastSend = Date()
        rec?.turns += 1
        let left = mode == 0 ? max(0, Double(years) - (g.lifeNow - startLife) / Finance.yearLength) : -1
        let obs = g.aiObservation(turn: rec?.turns ?? 0, memo: memo, results: lastResults, yearsLeft: left)
        let token = runToken
        AIClient.chat(m, key: apiKey(m), system: AIPrompt.system(), user: obs) { [weak self] reply, err in
            guard let self = self, token == self.runToken else { return }
            self.handle(reply, err)
        }
    }

    /// 等 AI 思考时游戏暂停了：把按现实时间走的倒计时（狼、集市、排队的卡）往后顺延
    func releaseHold() {
        guard let h = holdStart else { return }
        holdStart = nil
        if waitPause { game?.aiShiftClocks(Date().timeIntervalSince(h)) }
    }

    func handle(_ reply: AIReply?, _ err: String?) {
        guard let g = game, running else { return }
        rec?.latency += Date().timeIntervalSince(sentAt)
        releaseHold()
        inFlight = false
        if let e = err {
            rec?.errors += 1
            consecutiveErrors += 1
            thought = "⚠️ " + e
            addLog("⚠️ " + e)
            lastResults = ["previous request failed: " + e]
            if consecutiveErrors >= 5 { end(lz("接口连续出错 5 次"), complete: false); return }
            sinceTurn = turnSecs * 0.6
            return
        }
        guard let r = reply else { return }
        consecutiveErrors = 0
        rec?.tin += r.tin
        rec?.tout += r.tout
        guard let j = AIParse.json(r.text) else {
            rec?.formatErrors += 1
            lastResults = ["Your last reply was not valid JSON. Reply with ONE JSON object only."]
            addLog(lz("⚠️ 回复不是 JSON：{0}", String(r.text.replacingOccurrences(of: "\n", with: " ").prefix(80))))
            return
        }
        thought = ((j["thought"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if let mm = j["memo"] as? String { memo = String(mm.prefix(400)) }
        let acts = ((j["actions"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }
        var results: [String] = []
        var done: [String] = []
        acting = true
        defer { acting = false }
        let big: Set<String> = ["buy_biz", "upgrade_biz", "sell_biz", "borrow", "repay", "home", "car", "dream", "choose", "protect", "insurance", "watchman"]
        for a in acts.prefix(6) {
            let op = ((a["do"] ?? a["action"]) as? String ?? "").lowercased()
            if op == "wait" || op.isEmpty { continue }
            let (ok, msg) = g.aiExec(a)
            rec?.actions += 1
            if !ok { rec?.invalid += 1 }
            if ok && op == "choose" { rec?.choicesMade += 1 }
            if ok {
                rec?.ops?[op, default: 0] += 1
                if big.contains(op) {
                    let extra = op == "choose" ? "：" + msg.replacingOccurrences(of: "chose: ", with: "") : ""
                    rec?.highlights?.append(lz("{0}岁 · ", g.age) + AIManager.label(op, a) + extra)
                    if (rec?.highlights?.count ?? 0) > 60 { rec?.highlights?.removeFirst() }
                }
            }
            results.append((ok ? "OK " : "FAILED ") + op + ": " + msg)
            done.append((ok ? "✅" : "❌") + AIManager.label(op, a))
        }
        if acts.count > 6 { results.append("only the first 6 actions were executed") }
        lastResults = results
        rec?.curve?.append(g.wealth)
        if let c = rec?.curve, c.count > 240 { rec?.curve = c.enumerated().filter { $0.offset % 2 == 0 }.map { $0.element } }
        g.save()
        addLog("💭 " + (thought.isEmpty ? "…" : thought) + (done.isEmpty ? "" : "  " + done.joined(separator: " ")))
        if !thought.isEmpty { g.say("🤖 " + thought, 9) }
    }

    static func label(_ op: String, _ a: [String: Any]) -> String {
        let n = aiInt(a["n"]).map { " ×\($0)" } ?? ((a["n"] as? String) == "all" ? lz(" 全部") : "")
        switch op {
        case "drive_wolf": return lz("赶狼")
        case "shear": return lz("剪毛")
        case "sell_sheep": return lz("卖羊") + n
        case "buy_lambs": return lz("买小羊") + n
        case "buy_hay": return lz("买草料") + n
        case "buy_biz", "upgrade_biz": return lz("买产业 {0}", (a["id"] as? String) ?? "")
        case "sell_biz": return lz("卖产业 {0}", (a["id"] as? String) ?? "")
        case "buy_shares": return lz("买股票") + n
        case "sell_shares": return lz("卖股票") + n
        case "borrow": return lz("借钱 {0}", aiInt(a["amount"]).map { fmt($0) } ?? "")
        case "repay": return lz("还钱")
        case "insurance": return lz("保险")
        case "watchman": return lz("守夜人")
        case "protect": return lz("防护 {0}", (a["item"] as? String) ?? "")
        case "buy_insider": return lz("内部消息")
        case "home": return lz("房子")
        case "car": return lz("车")
        case "vacation": return lz("度假")
        case "dream": return lz("梦想")
        case "choose": return lz("选 {0}", aiInt(a["option"]).map { "\($0 + 1)" } ?? "?")
        default: return op
        }
    }

    func addLog(_ s: String) {
        log.append((Date(), s))
        if log.count > 120 { log.removeFirst(log.count - 120) }
    }

    // MARK: 排行榜
    struct Agg {
        var key: String
        var icon: String
        var vendor: String
        var name: String
        var model: String
        var n: Int
        var avg: Double
        var best: Double
        var annual: Double
        var freedom: Double
        var tokens: Int
        var latency: Double
    }

    func board() -> [Agg] {
        var list = runs.filter { $0.complete }
        if boardScenarioOnly {
            if mode == 0, let sc = scenario { list = list.filter { $0.mode == 0 && $0.scenarioId == sc.id } }
            if mode == 1 { list = list.filter { $0.mode == 1 } }
        }
        var groups: [String: [AIRunRecord]] = [:]
        for r in list { groups[r.key, default: []].append(r) }
        var out: [Agg] = []
        for (k, rs) in groups {
            guard let f = rs.last else { continue }
            let n = Double(rs.count)
            out.append(Agg(key: k, icon: f.icon, vendor: f.vendor, name: f.name, model: f.model, n: rs.count,
                           avg: rs.reduce(0) { $0 + $1.score } / n, best: rs.map { $0.score }.max() ?? 0,
                           annual: rs.reduce(0) { $0 + ($1.parts["annual"] ?? 0) } / n,
                           freedom: rs.reduce(0) { $0 + $1.b.freedom } / n,
                           tokens: rs.reduce(0) { $0 + $1.tin + $1.tout } / rs.count,
                           latency: rs.reduce(0) { $0 + $1.avgLatency } / n))
        }
        return out.sorted { $0.avg > $1.avg }
    }
}

// MARK: - 游戏这边：看得到什么、能做什么
extension Game {
    func aiResetCounters() {
        aiWolves = 0
        aiWolfLate = 0
        aiChoicesOffered = choice != nil ? 1 : 0
    }

    func aiMetrics() -> AIMetrics {
        var m = AIMetrics()
        m.life = lifeNow
        m.age = age
        m.coins = s.coins
        m.wealth = wealth
        m.sheep = s.sheep.count
        m.passive = passivePerHour
        m.expense = expensePerHour
        m.freedom = freedom
        m.stress = stressFreedom
        m.happy = s.happy
        m.rep = s.rep
        m.debt = totalDebt
        m.bankrupt = s.bankruptcies
        m.defaults = s.defaults
        m.sheepLost = s.sheepLost
        m.forced = s.forcedSoldTotal
        m.wolvesDriven = s.wolvesDriven
        m.insights = s.insights.count
        m.biz = ownedBizCount
        m.fastTrack = s.fastTrack
        m.dream = !s.dreamDone.isEmpty
        m.herd = herdValue
        m.bizVal = bizValue
        m.prop = propertyValue
        m.earned = s.totalEarned
        m.lost = s.totalLost
        m.sold = s.sold
        return m
    }

    /// 换一份存档进来（评测场景 / 恢复玩家自己的农场），把运行时的临时状态清干净
    func aiLoadState(_ st: GameState) {
        s = st
        s.lastSave = Date().timeIntervalSince1970
        s.away = nil
        choice = nil
        choiceOpen = false
        choiceQueue = []
        wolfActive = false
        wolfOverdue = false
        wolfBites = 0
        motion.removeAll()
        critters.removeAll()
        leavers.removeAll()
        bizAcc = [:]
        hungry = false
        hayWarned = false
        marketUntil = .distantPast
        billWarned = false
        lastSeason = currentSeason
        tutorialStep = nil
        rulesOpen = false
        mainOpen = false
        settingsOpen = false
        awayOpen = false
        lastHundred = -1
        save()
        onLevelChange?()
    }

    func aiShiftClocks(_ d: TimeInterval) {
        guard d > 0 else { return }
        wolfDeadline = wolfDeadline.addingTimeInterval(d)
        wolfNextBite = wolfNextBite.addingTimeInterval(d)
        wolfSpawnedAt = wolfSpawnedAt.addingTimeInterval(d)
        if marketUntil > Date().addingTimeInterval(-d) { marketUntil = marketUntil.addingTimeInterval(d) }
        choiceQueue = choiceQueue.map { ($0.0.addingTimeInterval(d), $0.1) }
    }

    func aiSig() -> String {
        let biz = s.biz.keys.sorted().map { "\($0)=\(s.biz[$0] ?? 0)" }.joined(separator: ",")
        return "\(s.coins)|\(s.sheep.count)|\(Int(s.hay))|\(biz)|\(s.shares)|\(s.loans.count)|\(totalDebt)|\(s.insSheep)|\(s.insBiz)|\(s.watchman)|"
            + "\(s.vaccineUntil)|\(s.perks.count)|\(s.lifestyle)|\(s.homesOwned)|\(s.carsOwned)|\(s.carUse)|\(s.dream)|\(s.dreamDone)|"
            + "\(choice == nil)|\(wolfActive)|\(s.insiderCall)|\(s.lastVacation)"
    }

    /// 执行模型的一个操作：返回（有没有生效, 说明）
    func aiExec(_ a: [String: Any]) -> (Bool, String) {
        let op = ((a["do"] ?? a["action"]) as? String ?? "").lowercased()
        func n(_ k: String, _ d: Int = 1) -> Int { aiInt(a[k]) ?? d }
        func str(_ k: String) -> String { ((a[k] as? String) ?? "").trimmingCharacters(in: .whitespaces) }
        let before = aiSig()
        bubble = ""
        switch op {
        case "drive_wolf":
            guard wolfActive else { return (false, "there is no wolf") }
            patrol()
        case "shear":
            guard woolReadyCount > 0 else { return (false, "no sheep has wool ready") }
            shearAll()
        case "sell_sheep":
            guard !adults.isEmpty else { return (false, "no adult sheep") }
            if str("n").lowercased() == "all" || n("n") >= adults.count {
                sellAll()
            } else {
                for _ in 0..<max(1, min(n("n"), 60)) { sellOne() }
            }
        case "buy_lambs":
            buyLambs(max(1, min(n("n"), 60)))
        case "buy_hay":
            for _ in 0..<max(1, min(n("n"), 20)) { buyHay() }
        case "buy_biz", "upgrade_biz":
            guard Biz.def(str("id")) != nil else { return (false, "unknown business id") }
            bizAction("buy:" + str("id"))
        case "sell_biz":
            guard let d = Biz.def(str("id")), bizLevel(d.id) > 0 else { return (false, "you don't own that business") }
            bizAction("sell:" + d.id)
        case "buy_shares":
            for _ in 0..<max(1, min(n("n"), 60)) { buyShare() }
        case "sell_shares":
            guard s.shares > 0 else { return (false, "no shares") }
            for _ in 0..<max(1, min(n("n"), 60)) { sellShare() }
        case "borrow":
            let amt = n("amount", 0)
            guard amt >= 10 else { return (false, "amount must be at least 10") }
            bankAction("borrow:\(str("lender").lowercased() == "shark" ? 1 : 0):\(amt)")
        case "repay":
            guard !s.loans.isEmpty else { return (false, "no loans") }
            let amt = str("amount").lowercased() == "all" ? -1 : n("amount", -1)
            bankAction("repay:\(n("loan", 0)):\(amt)")
        case "insurance":
            let on = aiBool(a["on"]) ?? true
            if str("type").lowercased() == "biz" {
                if s.insBiz == on { return (true, "already " + (on ? "on" : "off")) }
                riskAction("insBiz")
            } else {
                if s.insSheep == on { return (true, "already " + (on ? "on" : "off")) }
                riskAction("insSheep")
            }
        case "watchman":
            let on = aiBool(a["on"]) ?? true
            if s.watchman == on { return (true, "already " + (on ? "hired" : "dismissed")) }
            riskAction("watch")
        case "protect":
            let item = str("item").lowercased()
            guard ["vaccine", "barn", "firebreak"].contains(item) else { return (false, "unknown item") }
            riskAction(item)
        case "buy_insider":
            guard !hasInsider else { return (false, "you already have this period's insider tip") }
            buyInsider()
        case "home":
            let i = n("i", -1)
            switch str("op").lowercased() {
            case "buy": lifeAction("hbuy:\(i)")
            case "move": lifeAction("hmove:\(i)")
            case "sell": lifeAction("hsell:\(i)")
            default: return (false, "op must be buy, move or sell")
            }
        case "car":
            let i = n("i", -1)
            switch str("op").lowercased() {
            case "buy": lifeAction("cbuy:\(i)")
            case "use": lifeAction("cuse:\(i)")
            case "rent": lifeAction("crent:\(i)")
            case "sell": lifeAction("csell:\(i)")
            default: return (false, "op must be buy, use, rent or sell")
            }
        case "vacation":
            guard canVacation else { return (false, "already had a vacation this year") }
            takeVacation()
        case "dream":
            let id = str("id")
            guard let d = Dreams.def(id) else { return (false, "unknown dream id") }
            switch str("op").lowercased() {
            case "pick": dreamAction("pick:" + d.id)
            case "achieve":
                guard canAchieve(d) else { return (false, "requirements not met: " + dreamReqs(d).filter { !$0.1 }.map { $0.0 }.joined(separator: ", ")) }
                dreamAction("do:" + d.id)
            default: return (false, "op must be pick or achieve")
            }
        case "choose":
            guard let c = choice else { return (false, "no pending choice card") }
            let i = n("option", -1)
            guard c.options.indices.contains(i) else { return (false, "option must be 0...\(c.options.count - 1)") }
            let t = c.options[i].title
            choose(i)
            return (true, "chose: " + t)
        default:
            return (false, "unknown action")
        }
        if aiSig() != before { return (true, "done") }
        return (false, bubble.isEmpty ? "no effect" : bubble.replacingOccurrences(of: "\n", with: " "))
    }

    /// 给模型看的农场状态
    func aiObservation(turn: Int, memo: String, results: [String], yearsLeft: Double) -> String {
        var o: [String: Any] = ["turn": turn]
        if yearsLeft >= 0 { o["tenureYearsLeft"] = aiR(yearsLeft) }
        var you: [String: Any] = ["age": age, "lifeStage": stage.name, "season": currentSeason.name, "minutesToYearEnd": Int(yearLeft / 60),
                                  "level": levelIndex + 1, "levelName": level.name, "happiness": Int(s.happy), "reputation": Int(s.rep),
                                  "reputationTitle": repTitle]
        if levelIndex + 1 < levels.count { you["nextLevelAtNetWorth"] = levels[levelIndex + 1].need }
        o["you"] = you
        o["money"] = aiDict(["cash": s.coins, "netWorth": wealth, "debt": totalDebt, "passivePerHour": aiR(passivePerHour, 10),
                      "expensesPerHour": aiR(expensePerHour, 10), "cashflowPerHour": aiR(cashflowPerHour, 10), "freedom": aiR(freedom),
                      "recessionFreedom": aiR(stressFreedom), "projectedYearEndBill": Int(projectedBill.isFinite ? projectedBill : 0),
                      "billWarning": billWarned, "fastTrack": s.fastTrack, "fastTrackGraceSeconds": Int(s.ftGrace)])
        let call = bestCall
        o["flock"] = aiDict(["sheep": s.sheep.count, "adults": adults.count, "lambs": s.sheep.count - adults.count, "capacity": capacity,
                      "woolReady": woolReadyCount, "hay": Int(s.hay), "hayNeededNow": seasonRule.needsHay || droughtActive, "hungry": hungry,
                      "lambPrice": lambPrice, "bestAdultSellPrice": bestSellPrice ?? 0, "sheepPriceIndex": aiR(s.priceIndex),
                      "sellPriceIndex": aiR(sellIndex), "priceTrend": s.priceTrend, "nextPriceForecast": Market.call(call.0),
                      "forecastSource": call.1 ? "insider (90% accurate)" : "newspaper (70% accurate)", "insiderTipCost": insiderCost,
                      "marketOpen": marketOpen, "hayPack": ["price": Rule.hayPackPrice, "size": Int(Rule.hayPackSize)],
                      "priceLockContractPeriodsLeft": s.lockLeft])
        o["wolf"] = aiDict(["active": wolfActive, "eatingSheep": wolfOverdue,
                     "secondsLeft": wolfActive ? max(0, Int(wolfDeadline.timeIntervalSinceNow * timeScale)) : 0])
        var biz: [[String: Any]] = []
        for d in Biz.all {
            let lv = bizLevel(d.id)
            var b: [String: Any] = ["id": d.id, "name": d.name, "level": lv, "maxLevel": Biz.maxLevel, "unlocked": bizUnlocked(d),
                                    "unlocksAtLevel": d.needLv + 1, "about": d.desc, "risk": Econ.risk[d.id]?.risk ?? 0,
                                    "mood": aiR(bizMoodShown(d.id))]
            if let c = bizNextCost(d) { b["nextCost"] = c; b["nextLevelEffect"] = bizEffect(d, level: lv + 1) }
            if lv > 0 {
                b["incomePerHour"] = aiR(bizIncome(d) * studyMult, 10)
                b["upkeepPerHour"] = aiR(bizUpkeep(d), 10)
                b["resale"] = bizResale(d)
                if (s.bizEvLeft[d.id] ?? 0) > 0, let t = s.bizEvText[d.id], !t.isEmpty {
                    b["event"] = lzShow(t)
                    b["eventIncomeMult"] = aiR(s.bizEvMult[d.id] ?? 1)
                }
            } else {
                b["incomePerHourAtLevel1"] = aiR(bizIncome(d, level: 1, avg: true) * studyMult, 10)
                b["upkeepPerHourAtLevel1"] = aiR(bizUpkeep(d, level: 1), 10)
            }
            biz.append(b)
        }
        o["businesses"] = biz
        o["shares"] = aiDict(["unlocked": levelIndex >= Biz.shareNeedLv, "owned": s.shares, "max": maxShares, "price": sharePriceInt,
                       "buyCost": shareBuyCost, "sellCash": shareSellCash, "dividendPerSharePerHour": aiR(Biz.shareDividend * s.priceIndex, 10)])
        o["economy"] = aiDict(["phase": Econ.phaseName(s.econPhase), "level": aiR(s.econ),
                        "forecast": s.econForecast == 9 ? "none" : Econ.turnWord(s.econForecast)])
        o["bank"] = aiDict(["bankCanLend": bankAvailable, "bankRate": aiR(bankRate, 1000), "sharkCanLend": sharkAvailable, "sharkRate": Bank.sharkRate,
                     "interestPerHour": aiR(interestPerHour, 10), "principalDueThisYear": principalDueNow,
                     "loans": s.loans.enumerated().map { i, l in
                         ["loan": i, "lender": l.kind == 0 ? "bank" : "shark", "principal": l.principal, "rate": aiR(l.rate, 1000),
                          "dueInYears": l.due - s.year] as [String: Any]
                     }])
        o["risk"] = aiDict(["sheepInsurance": s.insSheep, "bizInsurance": s.insBiz, "insurancePerHour": aiR(insurancePerHour, 10),
                     "watchman": s.watchman, "watchmanWagePerHour": Risk.watchWage,
                     "vaccinatedYearsLeft": max(0, s.vaccineUntil - s.year), "vaccineCost": vaccineCost,
                     "reinforcedBarn": s.perks.contains("barn"), "barnCost": barnCost,
                     "firebreak": s.perks.contains("firebreak"), "firebreakCost": firebreakCost,
                     "disasterWarning": s.disasterWarned ? (Risk.names[s.disaster] ?? s.disaster) : "none",
                     "disasterInMinutes": s.disasterWarned ? disasterMinutes : 0, "drought": droughtActive])
        let top = max(0, min(levelIndex, levels.count - 1))
        o["life"] = aiDict(["currentHome": homeIndex,
                     "homes": (0...top).map { i in
                         ["i": i, "name": levels[i].houseName, "owned": ownsHome(i), "price": Life.housePrice[i],
                          "livingCostPerHourIfLiveHere": Int(homeCostIfLive(i))] as [String: Any]
                     },
                     "carsOwned": s.carsOwned, "carInUse": s.carUse,
                     "cars": (0...top).map { i in ["i": i, "name": levels[i].carName, "price": Life.carPrice[i]] as [String: Any] },
                     "canVacation": canVacation, "vacationCost": vacationCost])
        o["dreams"] = aiDict(["chosen": s.dream, "achieved": s.dreamDone,
                       "options": Dreams.all.map { d in
                           ["id": d.id, "name": d.name, "cost": d.cost,
                            "missing": dreamReqs(d).filter { !$0.1 }.map { $0.0 }, "riskWarnings": dreamRiskReasons(d)] as [String: Any]
                       }])
        if let c = choice {
            o["choice"] = aiDict(["title": c.title, "text": c.body,
                           "options": c.options.enumerated().map { i, op in ["option": i, "title": op.title, "detail": op.detail] as [String: Any] }])
        }
        o["recentEvents"] = s.feed.suffix(8).map { lzShow($0.text).replacingOccurrences(of: "\n", with: " ") }
        o["lastActionResults"] = results
        o["memo"] = memo
        guard let d = try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys]), let t = String(data: d, encoding: .utf8) else { return "{}" }
        return t
    }
}

// MARK: - 牧场上的 🤖 牌子
extension PastureView {
    func drawAIBadge(_ g: Game, t: CGFloat) {
        let mgr = AIManager.shared
        guard g.aiControl, let m = mgr.active else { return }
        let W = bounds.width, H = bounds.height
        var s = lz("🤖 AI 经理人 {0} {1} · {2}", m.icon, m.vendor, m.model) + lz(" · 第 {0} 回合", mgr.rec?.turns ?? 0)
        if mgr.holding {
            s += lz(" · 💭 思考中") + String(repeating: "·", count: Int(t * 2) % 4)
        } else if mgr.timeScale > 1 {
            s += " · ⏩ \(Int(mgr.timeScale))×"
        }
        let (txt, _, _) = hudFit(s, W - 60, size: 11) { gameFont($0, .semibold) }
        pill(txt, fontSize: 11, anchor: NSPoint(x: W / 2, y: H - 30), centered: true, tint: rgb(0.45, 0.25, 0.8, 0.92), textColor: .white)
    }
}

// MARK: - 财富庄园：🤖 AI 经理 页
extension WealthView {
    func aiChip(_ r: NSRect, _ label: String, on: Bool, enabled: Bool = true, act: String) {
        overlayTab(label, in: r, selected: on, enabled: enabled, onPaper: false)
        if enabled { aiHits.append((r, act)) }
    }

    func handleAIClick(_ g: Game, _ p: NSPoint) -> Bool {
        guard tab == 9, let h = aiHits.first(where: { $0.0.contains(p) }) else { return false }
        let mgr = AIManager.shared
        let parts = h.1.split(separator: ":", maxSplits: 1).map(String.init)
        let verb = parts[0], arg = parts.count > 1 ? parts[1] : ""
        g.sfx("Tink", 0.2)
        func confirm(_ key: String) -> Bool {
            if pendingSell == key && Date().timeIntervalSince(pendingSellAt) < 3 { pendingSell = ""; return true }
            pendingSell = key
            pendingSellAt = Date()
            return false
        }
        switch verb {
        case "sel":
            if let i = mgr.models.firstIndex(where: { $0.id == arg }) {
                mgr.models[i].selected.toggle()
                mgr.saveModels()
            }
        case "edit": mgr.onEditModel?(arg)
        case "add": mgr.onEditModel?(nil)
        case "mode": mgr.mode = Int(arg) ?? 0; mgr.saveSettings()
        case "years": mgr.years = Int(arg) ?? 3; mgr.saveSettings()
        case "speed": mgr.speed = Double(arg) ?? 5; mgr.saveSettings()
        case "turn": mgr.turnSecs = Double(arg) ?? 120; mgr.saveSettings()
        case "wait": mgr.waitPause.toggle(); mgr.saveSettings()
        case "filter": mgr.boardScenarioOnly.toggle(); mgr.saveSettings()
        case "scenario":
            if mgr.scenario == nil || confirm("ai-scenario") {
                mgr.makeScenario()
                g.say(lz("📸 评测场景存好了：{0}", mgr.scenario?.name ?? ""), 5)
            }
        case "start": mgr.onStart?()
        case "stop": if confirm("ai-stop") { mgr.stopAll() }
        case "skip": if confirm("ai-skip") { mgr.skipCurrent() }
        case "rank": mgr.onShowRuns?(arg)
        case "rep":
            switch arg {
            case "close": mgr.reportIds = []
            case "prev": mgr.reportIndex = max(0, mgr.reportIndex - 1)
            case "next": mgr.reportIndex = min(mgr.reportIds.count - 1, mgr.reportIndex + 1)
            default: if let i = Int(arg) { mgr.reportIndex = i }
            }
        case "clear":
            if confirm("ai-clear") {
                mgr.runs = []
                mgr.saveRuns()
            }
        default: break
        }
        return true
    }

    func drawAITab(_ g: Game, _ r: NSRect, t: CGFloat) {
        aiHits = []
        let mgr0 = AIManager.shared
        if !mgr0.running, !mgr0.reportIds.isEmpty {
            drawAIReport(g, r)
            drawToast(g)
            return
        }
        let gap: CGFloat = 12
        let lw = (r.width - gap) * 0.44
        let rx = r.minX + lw + gap, rw = r.width - lw - gap
        let topH = (r.height - gap) * 0.54
        let modelsH = (r.height - gap) * 0.5
        drawAIModels(g, NSRect(x: r.minX, y: r.maxY - modelsH, width: lw, height: modelsH))
        drawAILog(g, NSRect(x: r.minX, y: r.minY, width: lw, height: r.height - modelsH - gap))
        let ctrl = NSRect(x: rx, y: r.maxY - topH, width: rw, height: topH)
        if AIManager.shared.running { drawAIStatus(g, ctrl, t: t) } else { drawAISetup(g, ctrl) }
        drawAIBoard(g, NSRect(x: rx, y: r.minY, width: rw, height: r.height - topH - gap))
        drawToast(g)
    }

    func drawAIModels(_ g: Game, _ r: NSRect) {
        let mgr = AIManager.shared
        card(r, lz("🤖 大模型（勾选要评测的）"))
        let x = r.minX + 12, right = r.maxX - 12
        let dim = NSColor(white: 1, alpha: 0.6)
        let addR = NSRect(x: x, y: r.minY + 10, width: right - x, height: 26)
        bizButton(addR, lz("＋ 添加模型（OpenAI / Claude / Gemini / DeepSeek / 千问 / Kimi …）"), enabled: !mgr.running, style: 0)
        if !mgr.running { aiHits.append((addR, "add")) }
        var y = r.maxY - 40
        let rowH: CGFloat = 30
        if mgr.models.isEmpty {
            para(lz("还没有模型。点下面的「＋ 添加模型」，选厂商、填 API Key 和模型名。\nKey 只存在这台 Mac 的钥匙串里，不会发给我们。"),
                 NSRect(x: x, y: addR.maxY + 10, width: right - x, height: y - addR.maxY - 10), 11, dim)
            return
        }
        for m in mgr.models {
            guard y - rowH > addR.maxY + 4 else { break }
            let row = NSRect(x: x - 4, y: y - rowH + 4, width: right - x + 8, height: rowH - 4)
            let busy = mgr.active?.id == m.id
            NSColor(white: 1, alpha: busy ? 0.16 : 0.05).setFill()
            NSBezierPath(roundedRect: row, xRadius: 7, yRadius: 7).fill()
            let box = NSRect(x: row.minX + 6, y: row.midY - 8, width: 16, height: 16)
            let bp = NSBezierPath(roundedRect: box, xRadius: 4, yRadius: 4)
            (m.selected ? gold : NSColor(white: 1, alpha: 0.15)).setFill()
            bp.fill()
            inkStroke(bp, rgb(0.08, 0.05, 0.02), 1.2)
            if m.selected { drawText("✓", center: NSPoint(x: box.midX, y: box.midY), size: 11, color: rgb(0.3, 0.16, 0.02), weight: .heavy) }
            if !mgr.running { aiHits.append((NSRect(x: row.minX, y: row.minY, width: row.width - 60, height: row.height), "sel:" + m.id)) }
            let editR = NSRect(x: row.maxX - 54, y: row.midY - 11, width: 50, height: 22)
            bizButton(editR, lz("编辑"), enabled: !mgr.running, style: 1)
            if !mgr.running { aiHits.append((editR, "edit:" + m.id)) }
            let keyOK = !mgr.apiKey(m).isEmpty || m.baseURL.contains("localhost") || m.baseURL.contains("127.0.0.1")
            let tx = box.maxX + 8
            hudText(m.icon + " " + m.name, x: tx, y: row.midY + 1, maxW: editR.minX - tx - 8, size: 12, color: .white) { gameFont($0, .heavy) }
            hudText((keyOK ? "" : lz("⚠️ 没填 Key · ")) + m.vendor + " · " + m.model, x: tx, y: row.midY - 12, maxW: editR.minX - tx - 8, size: 9.5,
                    color: keyOK ? dim : rgb(1, 0.7, 0.35)) { gameFont($0, .semibold) }
            y -= rowH
        }
    }

    func drawAISetup(_ g: Game, _ r: NSRect) {
        let mgr = AIManager.shared
        card(r, lz("🎮 上帝视角 · 评测设置"))
        let x = r.minX + 12, right = r.maxX - 12
        let dim = NSColor(white: 1, alpha: 0.62)
        let lab: CGFloat = 86
        // 先算一共几行，按卡片高度定行距：放得下就 28，放不下就压紧一点（按钮最矮 18）
        let nRows = mgr.mode == 0 ? 6 : 4
        let firstTop = r.maxY - 34                      // 第一行按钮的上沿
        let bottomRoom = r.minY + 10 + 30 + 8 + 16      // 底部「开始」按钮 + 一行说明
        let step = max(22, min(28, (firstTop - bottomRoom) / CGFloat(nRows)))
        let chipH = min(22, step - 5)
        var y = firstTop - chipH
        var lastBottom = firstTop
        func row(_ label: String, _ items: [(String, Bool, String)], enabled: Bool = true) {
            hudText(label, x: x, y: y + chipH / 2 - 7, maxW: lab - 6, size: 11, color: dim) { gameFont($0, .bold) }
            let w = (right - x - lab - CGFloat(items.count - 1) * 6) / CGFloat(items.count)
            for (k, it) in items.enumerated() {
                aiChip(NSRect(x: x + lab + CGFloat(k) * (w + 6), y: y, width: w, height: chipH), it.0, on: it.1, enabled: enabled, act: it.2)
            }
            lastBottom = y
            y -= step
        }
        row(lz("模式"), [(lz("🧪 沙盘评测"), mgr.mode == 0, "mode:0"), (lz("🏡 托管我的农场"), mgr.mode == 1, "mode:1")])
        if mgr.mode == 0 {
            row(lz("任期"), [1, 3, 5, 10].map { (lz("{0} 年", $0), mgr.years == $0, "years:\($0)") })
        }
        row(lz("时间流速"), [1, 2, 5, 10].map { ("\($0)×", mgr.mode == 0 ? Int(mgr.speed) == $0 : $0 == 1, "speed:\($0)") }, enabled: mgr.mode == 0)
        row(lz("每回合"), [60, 120, 300].map { (lz("{0} 游戏分钟", $0 / 60), Int(mgr.turnSecs) == $0, "turn:\($0)") })
        row(lz("公平"), [(lz("⏸ 等 AI 思考时暂停时间"), mgr.waitPause, "wait")])
        if mgr.mode == 0 {
            let sc = mgr.scenario
            let df = DateFormatter()
            df.dateFormat = "M/d HH:mm"
            let s = sc.map { lz("📸 场景：{0} · {1}", $0.name, df.string(from: Date(timeIntervalSince1970: $0.created))) } ?? lz("📸 场景：还没有（开始时用你现在的农场）")
            let bw: CGFloat = 132
            hudText(s, x: x, y: y + chipH / 2 - 7, maxW: right - x - bw - 8, size: 10.5, color: dim) { gameFont($0, .semibold) }
            let sr = NSRect(x: right - bw, y: y, width: bw, height: chipH)
            let pend = pendingSell == "ai-scenario" && Date().timeIntervalSince(pendingSellAt) < 3
            bizButton(sr, pend ? lz("再点一次：重设") : lz("用当前农场重设"), enabled: true, style: pend ? 2 : 1)
            aiHits.append((sr, "scenario"))
            lastBottom = y
            y -= step
        }
        let sel = mgr.models.filter { $0.selected }
        let turns = mgr.mode == 0 ? Int(Double(mgr.years) * Finance.yearLength / mgr.turnSecs) : 0
        let mins = mgr.mode == 0 ? Double(mgr.years) * 60 / mgr.speed + (mgr.waitPause ? Double(turns) * 8 / 60 : 0) : 0
        let est = mgr.mode == 0 ? lz("每个模型约 {0} 回合 · 约 {1} 分钟 · 你的农场会先备份，结束后原样恢复", turns, Int(mins.rounded()))
                                : lz("它会真的买卖你农场里的东西，结果不能撤销；随时可以停止收回")
        // 说明只占一行，夹在最后一行和「开始」按钮中间；太长先缩小再截断，实在没地方就不画
        let estY = r.minY + 10 + 30 + 8
        if lastBottom - 6 >= estY + 12 {
            hudText(est, x: x, y: estY, maxW: right - x, size: 10.5,
                    color: mgr.mode == 0 ? dim : rgb(1, 0.72, 0.35), minScale: 0.8) { gameFont($0, .semibold) }
        }
        let br = NSRect(x: x, y: r.minY + 10, width: right - x, height: 30)
        let title = sel.isEmpty ? lz("先在左边勾选模型")
            : (mgr.mode == 0 ? lz("▶ 开始评测 {0} 个模型", sel.count) : lz("▶ 让 {0} 接管我的农场", sel[0].model))
        bizButton(br, title, enabled: !sel.isEmpty, style: 0)
        if !sel.isEmpty { aiHits.append((br, "start")) }
    }

    func drawAIStatus(_ g: Game, _ r: NSRect, t: CGFloat) {
        let mgr = AIManager.shared
        guard let m = mgr.active, let lr = mgr.liveRecord() else { return }
        card(r, lz("🤖 {0} {1} 正在经营", m.icon, m.name))
        let x = r.minX + 12, right = r.maxX - 12
        let dim = NSColor(white: 1, alpha: 0.65), green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.58, 0.48)
        var y = r.maxY - 46
        func line(_ s: String, _ c: NSColor, _ size: CGFloat = 11, _ w: NSFont.Weight = .semibold) {
            hudText(s, x: x, y: y, maxW: right - x, size: size, color: c) { gameFont($0, w) }
            y -= 18
        }
        line(m.vendor + " · " + m.model + (mgr.mode == 0 ? lz(" · 第 {0}/{1} 个", mgr.batchTotal - mgr.queue.count, mgr.batchTotal) : ""), dim)
        // 任期进度
        let bar = NSRect(x: x, y: y - 2, width: right - x, height: 10)
        NSColor(white: 0, alpha: 0.45).setFill()
        NSBezierPath(roundedRect: bar, xRadius: 5, yRadius: 5).fill()
        let prog = mgr.mode == 0 ? min(1, lr.years / Double(max(1, mgr.years))) : min(1, lr.years.truncatingRemainder(dividingBy: 1))
        if prog > 0 {
            NSGradient(colors: [rgb(0.7, 0.5, 1), rgb(0.45, 0.25, 0.85)])?
                .draw(in: NSBezierPath(roundedRect: NSRect(x: bar.minX, y: bar.minY, width: max(10, bar.width * CGFloat(prog)), height: bar.height), xRadius: 5, yRadius: 5), angle: 0)
        }
        y -= 22
        let el = Int(Date().timeIntervalSince(mgr.startedAt))
        line(lz("任期 {0} / {1} 年 · 第 {2} 回合 · 已用 {3}:{4}", String(format: "%.2f", lr.years), mgr.mode == 0 ? "\(mgr.years)" : "∞", lr.turns,
                el / 60, String(format: "%02d", el % 60)) + (mgr.holding ? lz(" · 💭 思考中") : ""), .white, 11.5, .bold)
        let dw = lr.b.wealth - lr.a.wealth
        line(lz("净资产 {0} → {1}（{2}）· 年化 {3}%", fmt(lr.a.wealth), fmt(lr.b.wealth), (dw >= 0 ? "+" : "") + fmt(dw),
                String(format: "%+.0f", (lr.parts["annual"] ?? 0) * 100)), dw >= 0 ? green : red, 11.5, .bold)
        line(lz("自由 {0}% · 衰退时 {1}% · 🐑 {2} → {3} · 💥 破产 {4}", Int(lr.b.freedom * 100), Int(lr.b.stress * 100), lr.a.sheep, lr.b.sheep,
                lr.b.bankrupt - lr.a.bankrupt), dim)
        line(lz("操作 {0}（无效 {1}）· 狼 {2}（晚了 {3}）· 抉择 {4}/{5}", lr.actions, lr.invalid, lr.wolves, lr.wolfLate, lr.choicesMade, lr.choicesOffered), dim)
        line(lz("接口：出错 {0} · 格式错 {1} · Token {2}/{3} · 平均 {4} 秒", lr.errors, lr.formatErrors, fmt(lr.tin), fmt(lr.tout),
                String(format: "%.1f", lr.avgLatency)), dim)
        y -= 2
        line(lz("现在卸任能得 {0} 分（{1}）", String(format: "%.1f", lr.score), lr.grade), gold, 13, .heavy)
        let bw = (right - x - 8) / 2
        let sr = NSRect(x: x, y: r.minY + 10, width: bw, height: 28)
        let pendStop = pendingSell == "ai-stop" && Date().timeIntervalSince(pendingSellAt) < 3
        bizButton(sr, pendStop ? lz("再点一次：停止") : lz("⏹ 全部停止"), enabled: true, style: 2)
        aiHits.append((sr, "stop"))
        let kr = NSRect(x: x + bw + 8, y: r.minY + 10, width: bw, height: 28)
        let pendSkip = pendingSell == "ai-skip" && Date().timeIntervalSince(pendingSellAt) < 3
        bizButton(kr, pendSkip ? lz("再点一次：跳过") : (mgr.mode == 0 ? lz("⏭ 跳过这个模型") : lz("🏡 收回农场")), enabled: true, style: 1)
        aiHits.append((kr, "skip"))
    }

    func drawAIBoard(_ g: Game, _ r: NSRect) {
        let mgr = AIManager.shared
        card(r, lz("🏆 排行榜（点一行看详情）"))
        let x = r.minX + 12, right = r.maxX - 12
        let dim = NSColor(white: 1, alpha: 0.6)
        let fw: CGFloat = 96
        let fr = NSRect(x: right - fw - 60, y: r.maxY - 28, width: fw, height: 20)
        aiChip(fr, mgr.boardScenarioOnly ? lz("只看本场景") : lz("全部记录"), on: mgr.boardScenarioOnly, act: "filter")
        let cr = NSRect(x: right - 54, y: r.maxY - 28, width: 54, height: 20)
        let pend = pendingSell == "ai-clear" && Date().timeIntervalSince(pendingSellAt) < 3
        aiChip(cr, pend ? lz("确认?") : lz("🧹 清空"), on: pend, act: "clear")
        let list = mgr.board()
        var y = r.maxY - 50
        if list.isEmpty {
            hudText(lz("还没有完成的评测"), x: x, y: y, maxW: right - x, size: 11, color: dim) { gameFont($0, .semibold) }
            return
        }
        hudText(lz("名次 · 模型"), x: x, y: y, maxW: 200, size: 9.5, color: dim) { gameFont($0, .bold) }
        hudText(lz("平均分 · 次数 · 年化 · 自由 · Token/次"), x: right, y: y, maxW: right - x - 210, size: 9.5, color: dim, right: true) { gameFont($0, .bold) }
        y -= 20
        let rowH: CGFloat = 22
        for (k, a) in list.enumerated() {
            guard y > r.minY + 6 else { break }
            let row = NSRect(x: x - 4, y: y - 5, width: right - x + 8, height: rowH - 2)
            NSColor(white: 1, alpha: k % 2 == 0 ? 0.06 : 0.02).setFill()
            NSBezierPath(roundedRect: row, xRadius: 6, yRadius: 6).fill()
            aiHits.append((row, "rank:" + a.key))
            let medal = k < 3 ? ["🥇", "🥈", "🥉"][k] : "\(k + 1)."
            let stats = String(format: "%.1f", a.avg) + " " + AIScore.grade(a.avg) + "  ×\(a.n)  " + String(format: "%+.0f%%", a.annual * 100)
                + "  " + String(format: "%.0f%%", a.freedom * 100) + "  " + fmt(a.tokens / 1000) + "k"
            let sw = hudText(stats, x: right, y: y, maxW: (right - x) * 0.55, size: 10.5, color: k == 0 ? gold : .white, right: true) { gameMono($0, .bold) }
            hudText(medal + " " + a.icon + " " + a.vendor + " · " + a.model, x: x, y: y, maxW: right - x - sw - 10, size: 11, color: .white) { gameFont($0, .heavy) }
            y -= rowH
        }
    }

    func drawAILog(_ g: Game, _ r: NSRect) {
        let mgr = AIManager.shared
        card(r, lz("💭 经理人的想法和操作"))
        let x = r.minX + 12, right = r.maxX - 12
        let dim = NSColor(white: 1, alpha: 0.55)
        var y = r.maxY - 44
        if mgr.log.isEmpty {
            para(lz("上任后，这里会实时显示模型每个回合在想什么、做了哪些操作（✅ 生效 · ❌ 无效）。"), NSRect(x: x, y: r.minY + 10, width: right - x, height: y + 14 - (r.minY + 10)), 11, dim)
            return
        }
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        for (d, s) in mgr.log.reversed() {
            guard y > r.minY + 6 else { break }
            let tw = hudText(df.string(from: d), x: x, y: y, maxW: 60, size: 9.5, color: dim) { gameMono($0, .semibold) }
            let col: NSColor = s.hasPrefix("⚠️") ? rgb(1, 0.7, 0.4) : (s.hasPrefix("🏁") || s.hasPrefix("▶") ? gold : NSColor(white: 1, alpha: 0.85))
            hudText(s, x: x + tw + 8, y: y, maxW: right - x - tw - 8, size: 10.5, color: col, minScale: 0.85) { gameFont($0, .medium) }
            y -= 17
        }
    }
}

// MARK: - App：添加 / 编辑模型、开始评测、看详情
final class AIModelForm: NSObject {
    let vendorPop = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 340, height: 26), pullsDown: false)
    let nameField = NSTextField(frame: NSRect(x: 0, y: 0, width: 340, height: 24))
    let urlField = NSTextField(frame: NSRect(x: 0, y: 0, width: 340, height: 24))
    let protoPop = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 340, height: 26), pullsDown: false)
    let modelBox = NSComboBox(frame: NSRect(x: 0, y: 0, width: 220, height: 26))
    let fetchBtn = NSButton(title: "", target: nil, action: nil)
    let keyField = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 340, height: 24))
    let testBtn = NSButton(title: "", target: nil, action: nil)
    let status = NSTextField(labelWithString: "")
    let id: String
    let hadKey: Bool
    var selected = true
    var autoName = ""
    var view: NSView = NSView()

    init(_ m: AIModelConfig?) {
        id = m?.id ?? UUID().uuidString
        hadKey = m.map { !KeyStore.get($0.id).isEmpty } ?? false
        super.init()
        let presets = AIPresets.all
        for p in presets {
            let image = GameIcons.image(p.icon, size: 15)
            vendorPop.addItem(withTitle: image == nil ? p.icon + " " + p.vendor : p.vendor)
            vendorPop.lastItem?.image = image
        }
        vendorPop.target = self
        vendorPop.action = #selector(vendorChanged)
        protoPop.addItems(withTitles: [lz("OpenAI 兼容（/chat/completions）"), lz("Anthropic（/messages）")])
        fetchBtn.title = lz("获取模型列表")
        fetchBtn.bezelStyle = .rounded
        fetchBtn.target = self
        fetchBtn.action = #selector(fetchModels)
        let (testIcon, testTitle) = splitIcon(lz("🧪 测试连接"))
        testBtn.title = testTitle
        testBtn.image = GameIcons.image(testIcon, size: 15)
        testBtn.imagePosition = .imageLeading
        testBtn.bezelStyle = .rounded
        testBtn.target = self
        testBtn.action = #selector(testConnection)
        modelBox.completes = true
        modelBox.numberOfVisibleItems = 14
        modelBox.placeholderString = lz("填厂商控制台里的模型名，或点右边获取")
        status.lineBreakMode = .byTruncatingTail
        status.textColor = .secondaryLabelColor
        if let m = m {
            vendorPop.selectItem(at: presets.firstIndex { $0.vendor == m.vendor || $0.url == m.baseURL } ?? (presets.count - 1))
            nameField.stringValue = m.name
            urlField.stringValue = m.baseURL
            protoPop.selectItem(at: m.proto)
            modelBox.stringValue = m.model
            selected = m.selected
            keyField.placeholderString = hadKey ? lz("已保存，留空表示不改") : "API Key"
        } else {
            vendorPop.selectItem(at: 0)
            keyField.placeholderString = "API Key"
            vendorChanged()
        }
        func label(_ s: String) -> NSTextField {
            let l = NSTextField(labelWithString: s)
            l.alignment = .right
            return l
        }
        for f in [nameField, urlField, keyField] {
            f.translatesAutoresizingMaskIntoConstraints = false
            f.widthAnchor.constraint(equalToConstant: 340).isActive = true
        }
        modelBox.translatesAutoresizingMaskIntoConstraints = false
        modelBox.widthAnchor.constraint(equalToConstant: 216).isActive = true
        status.translatesAutoresizingMaskIntoConstraints = false
        status.widthAnchor.constraint(equalToConstant: 220).isActive = true
        let modelRow = NSStackView(views: [modelBox, fetchBtn])
        modelRow.orientation = .horizontal
        modelRow.spacing = 6
        let testRow = NSStackView(views: [testBtn, status])
        testRow.orientation = .horizontal
        testRow.spacing = 8
        let grid = NSGridView(views: [
            [label(lz("厂商")), vendorPop],
            [label(lz("显示名称")), nameField],
            [label(lz("接口地址")), urlField],
            [label(lz("接口格式")), protoPop],
            [label(lz("模型名")), modelRow],
            [label("API Key"), keyField],
            [NSGridCell.emptyContentView, testRow],
        ])
        grid.rowSpacing = 8
        grid.columnSpacing = 8
        grid.column(at: 0).xPlacement = .trailing
        grid.setFrameSize(grid.fittingSize)
        view = grid
    }

    @objc func vendorChanged() {
        let presets = AIPresets.all
        let i = max(0, vendorPop.indexOfSelectedItem)
        guard i < presets.count else { return }
        let p = presets[i]
        urlField.stringValue = p.url
        protoPop.selectItem(at: p.proto)
        if nameField.stringValue.isEmpty || nameField.stringValue == autoName {
            nameField.stringValue = p.vendor
            autoName = p.vendor
        }
    }

    func key() -> String {
        let k = keyField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return k.isEmpty && hadKey ? KeyStore.get(id) : k
    }

    func config() -> AIModelConfig {
        let presets = AIPresets.all
        let p = presets[max(0, min(presets.count - 1, vendorPop.indexOfSelectedItem))]
        let model = modelBox.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        var name = nameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty || name == p.vendor { name = model.isEmpty ? p.vendor : model }
        return AIModelConfig(id: id, icon: p.icon, vendor: p.vendor, name: name, model: model,
                             baseURL: urlField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines),
                             proto: max(0, protoPop.indexOfSelectedItem), selected: selected)
    }

    private func showStatus(_ text: String) {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        status.attributedStringValue = gameAttributedText(text, attributes: [
            .font: status.font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: style,
        ])
    }

    @objc func fetchModels() {
        showStatus(lz("正在获取…"))
        AIClient.listModels(config(), key: key()) { [weak self] ids, err in
            guard let self = self else { return }
            if let ids = ids, !ids.isEmpty {
                let sorted = ids.sorted()
                self.modelBox.removeAllItems()
                self.modelBox.addItems(withObjectValues: sorted)
                if self.modelBox.stringValue.isEmpty { self.modelBox.stringValue = sorted[0] }
                self.showStatus(lz("✅ 找到 {0} 个模型，点下拉箭头选", ids.count))
            } else {
                self.showStatus("⚠️ " + (err ?? lz("没有拿到模型列表，可以直接手填模型名")))
            }
        }
    }

    @objc func testConnection() {
        let cfg = config()
        guard !cfg.model.isEmpty else { showStatus(lz("⚠️ 先填模型名")); return }
        showStatus(lz("正在测试…"))
        let t0 = Date()
        AIClient.chat(cfg, key: key(), system: "Reply with JSON only.", user: "Reply exactly with {\"ok\":true}") { [weak self] reply, err in
            guard let self = self else { return }
            if let r = reply {
                let ok = AIParse.json(r.text) != nil
                self.showStatus((ok ? "✅ " : "⚠️ ") + lz("连通了 · {0} 秒 · 回复：{1}", String(format: "%.1f", Date().timeIntervalSince(t0)),
                                                        String(r.text.replacingOccurrences(of: "\n", with: " ").prefix(40))))
            } else {
                self.showStatus("⚠️ " + (err ?? ""))
            }
        }
    }
}

extension AppDelegate {
    func setupAI() {
        let mgr = AIManager.shared
        mgr.game = g
        mgr.onEditModel = { [weak self] id in self?.aiEditModel(id) }
        mgr.onStart = { [weak self] in self?.aiStart() }
        mgr.onShowRuns = { [weak self] key in self?.aiShowRuns(key) }
        mgr.onBatchDone = { [weak self] in self?.showWealth(tab: 9) }
        mgr.recoverIfNeeded()
    }

    @objc func openAITab() { showWealth(tab: 9) }

    /// AI 经理人在经营时，玩家只能看
    func aiBlocked() -> Bool {
        guard g.aiControl else { return false }
        g.say(lz("🤖 上帝视角：AI 经理人在经营，你只能看"), 4)
        g.sfx("Funk", 0.2)
        return true
    }

    func aiEditModel(_ id: String?) {
        let mgr = AIManager.shared
        let old = id.flatMap { i in mgr.models.first { $0.id == i } }
        let form = AIModelForm(old)
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.icon = GameIcons.image("🤖", size: 48)
        a.messageText = splitIcon(old == nil ? lz("🤖 添加大模型") : lz("🤖 编辑大模型")).1
        a.informativeText = lz("选厂商会自动填好接口地址。API Key 只存在这台 Mac 的钥匙串里。\n大多数厂商用 OpenAI 兼容接口；Claude 用 Anthropic 接口。")
        a.accessoryView = form.view
        a.addButton(withTitle: lz("保存"))
        a.addButton(withTitle: lz("取消"))
        if old != nil { a.addButton(withTitle: lz("删除")) }
        let res = a.runModal()
        if res == .alertThirdButtonReturn, let o = old {
            mgr.remove(o.id)
            return
        }
        guard res == .alertFirstButtonReturn else { return }
        let cfg = form.config()
        guard !cfg.model.isEmpty, cfg.baseURL.hasPrefix("http") else {
            g.say(lz("⚠️ 没保存：要填接口地址和模型名"), 5)
            return
        }
        let k = form.keyField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if !k.isEmpty {
            KeyStore.set(k, for: cfg.id)
            mgr.keyCache[cfg.id] = k
        }
        mgr.upsert(cfg)
    }

    func aiStart() {
        let mgr = AIManager.shared
        let sel = mgr.models.filter { $0.selected }
        guard !sel.isEmpty, !mgr.running else { return }
        NSApp.activate(ignoringOtherApps: true)
        if !UserDefaults.standard.bool(forKey: AIManager.K.consent) {
            let a = NSAlert()
            a.icon = GameIcons.image("🤖", size: 48)
            a.messageText = splitIcon(lz("🤖 让 AI 经理人进来之前")).1
            a.informativeText = lz("• 每个回合，游戏会把农场状态（金币、羊、产业、抉择卡等游戏数据，不含任何个人信息）发给你配置的模型服务商，并用你的 API Key 调用它；费用按对方的价格从你的账户扣。")
                + "\n" + lz("• 游戏开发者收不到这些数据，也看不到你的 API Key：Key 只存在这台 Mac 的钥匙串里。")
                + "\n" + lz("• 沙盘评测不会动你自己的农场：开始前备份，结束后原样恢复。")
            a.addButton(withTitle: lz("同意并开始"))
            a.addButton(withTitle: lz("取消"))
            guard a.runModal() == .alertFirstButtonReturn else { return }
            UserDefaults.standard.set(true, forKey: AIManager.K.consent)
        }
        if mgr.mode == 1 {
            let a = NSAlert()
            a.icon = GameIcons.image("🤖", size: 48)
            a.messageText = lz("让 {0} 接管你的农场？", sel[0].model)
            a.informativeText = lz("它会真的买卖你农场里的东西，结果不能撤销。在「🤖 AI 经理」页可以随时收回。")
            a.addButton(withTitle: lz("接管"))
            a.addButton(withTitle: lz("取消"))
            guard a.runModal() == .alertFirstButtonReturn else { return }
        }
        pastureHidden = false
        applyLevel()
        mgr.startBatch(sel.map { $0.id })
    }

    func aiShowRuns(_ key: String) {
        let mgr = AIManager.shared
        let list = mgr.runs.filter { $0.key == key }.sorted { $0.ended > $1.ended }
        guard !list.isEmpty else { return }
        mgr.reportIds = list.map { $0.id }
        mgr.reportIndex = 0
        mgr.reportBatch = false
        g.sfx("Tink", 0.2)
    }
}
