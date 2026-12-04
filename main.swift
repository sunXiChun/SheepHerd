// 放羊 SheepHerd —— 屏幕底部的一片小草原，躲在所有窗口后面，工作之余点开看看
// 编译：bash build.sh    运行：open SheepHerd.app
import Cocoa
import UserNotifications

// MARK: - 游戏规则（想调节奏改这里）
enum Rule {
    static let adultAge: Double = 20 * 60        // 小羊长成大羊：20 分钟
    static let fattenCap: Double = 40            // 成年后每分钟 +1💰 身价，最多 +40
    static let baseSheepPrice = 60.0             // 刚成年大羊身价
    static let marketBonus = 1.5                 // 集市期间卖价倍数
    static let marketDuration: Double = 10 * 60
    static let wolfGrace: Double = 3 * 60        // 狼来了之后多久不管就会叼走一只羊
    static let offlineCap: Double = 8 * 3600     // 离线成长最多算 8 小时
    static let horizon = 0.78                    // 草原地平线高度（上面是天空）
    static let woolEvery: Double = 30 * 60       // 大羊长满一身毛：30 分钟
    static let woolPrice = 8                     // 一身羊毛卖 8💰
    static let hayPackSize = 20.0                // 一捆草料 20 份
    static let hayPackPrice = 15
    static let hayPerSheepSeconds: Double = 600  // 冬天每只羊 10 分钟吃 1 份草料
    static let wolfBiteEvery: Double = 40        // 超时后狼群每 40 秒拖走一只羊
    static let eagleGrabChance = 0.3             // 老鹰俯冲叼走小羊的概率
}

let gold = NSColor(calibratedRed: 1, green: 0.80, blue: 0.15, alpha: 1)
/// 等级：财富值达到门槛自动升级（只升不降），升级提高羊群上限、解锁房子和车
struct LevelInfo {
    let need: Int
    let name: String
    let cap: Int
    let house: String
    let houseName: String
    let car: String
    let carName: String
    let extra: String
}

let levels: [LevelInfo] = [
    LevelInfo(need: 0, name: lz("放羊娃"), cap: 8, house: "🛖", houseName: lz("草棚"), car: "🚲", carName: lz("自行车"), extra: "🐕"),
    LevelInfo(need: 400, name: lz("小羊倌"), cap: 12, house: "⛺", houseName: lz("蒙古包"), car: "🛵", carName: lz("小摩托"), extra: "🌻"),
    LevelInfo(need: 1200, name: lz("大羊倌"), cap: 18, house: "🏠", houseName: lz("砖瓦房"), car: "🚜", carName: lz("拖拉机"), extra: "🌳"),
    LevelInfo(need: 3000, name: lz("牧场主"), cap: 25, house: "🏡", houseName: lz("花园小院"), car: "🚗", carName: lz("小轿车"), extra: "⛲"),
    LevelInfo(need: 7000, name: lz("羊老板"), cap: 35, house: "🏘️", houseName: lz("整排别墅"), car: "🚙", carName: lz("越野车"), extra: "🎠"),
    LevelInfo(need: 14000, name: lz("草原大亨"), cap: 50, house: "🏛️", houseName: lz("豪宅"), car: "🏎️", carName: lz("超级跑车"), extra: "🌴"),
    LevelInfo(need: 26000, name: lz("羊王"), cap: 70, house: "🏰", houseName: lz("城堡"), car: "🚁", carName: lz("私人直升机"), extra: "🎡"),
    LevelInfo(need: 45000, name: lz("传说牧神"), cap: 100, house: "🏝️", houseName: lz("私人海岛"), car: "🛩️", carName: lz("私人飞机"), extra: "🛥️"),
]

// MARK: - 季节与昼夜
struct SeasonRule {
    var growth: Double            // 成长速度倍数
    var breedEvery: Double        // 繁殖间隔（秒）
    var lambPrice: Int
    var sellBonus: Double         // 卖价倍数
    var woolMult: Double          // 长毛速度倍数
    var wolfIntervalMult: Double  // 狼来的间隔倍数（越小越频繁）
    var wolfReward: Int
    var needsHay: Bool
    var wolfMaxBite: Int        // 狼一次最多吃几只
    var twinChance: Double      // 双胞胎概率
    var summary: String
}

enum Season: Int {
    case spring = 0, summer, autumn, winter
    var name: String { [lz("春"), lz("夏"), lz("秋"), lz("冬")][rawValue] }
    var icon: String { ["🌸", "🌿", "🍂", "❄️"][rawValue] }
    var arrival: String {
        [lz("🌸 春天来了，草原又绿了"), lz("🌿 夏天到了，晚上会有萤火虫"),
         lz("🍂 秋天到了，草原一片金黄"), lz("❄️ 冬天到了，草原下雪啦")][rawValue]
    }
    var rule: SeasonRule {
        switch self {
        case .spring:
            return SeasonRule(growth: 1.0, breedEvery: 30 * 60, lambPrice: 24, sellBonus: 1.0, woolMult: 1.0,
                              wolfIntervalMult: 1.0, wolfReward: 10, needsHay: false, wolfMaxBite: 3, twinChance: 0.3,
                              summary: lz("繁殖快一倍（30 分钟一窝）、30% 双胞胎，小羊打八折 24💰"))
        case .summer:
            return SeasonRule(growth: 1.3, breedEvery: 60 * 60, lambPrice: 30, sellBonus: 1.0, woolMult: 2.0,
                              wolfIntervalMult: 0.8, wolfReward: 12, needsHay: false, wolfMaxBite: 3, twinChance: 0,
                              summary: lz("羊长得快 30%，羊毛长得快一倍；狼来得更勤"))
        case .autumn:
            return SeasonRule(growth: 1.0, breedEvery: 60 * 60, lambPrice: 30, sellBonus: 1.2, woolMult: 1.0,
                              wolfIntervalMult: 1.0, wolfReward: 10, needsHay: false, wolfMaxBite: 3, twinChance: 0,
                              summary: lz("丰收季卖价 +20%；老鼠多，溜走偷 2💰"))
        case .winter:
            return SeasonRule(growth: 0.6, breedEvery: 120 * 60, lambPrice: 36, sellBonus: 1.0, woolMult: 0,
                              wolfIntervalMult: 0.8, wolfReward: 20, needsHay: true, wolfMaxBite: 4, twinChance: 0,
                              summary: lz("要买草料，长得慢、不长毛、两小时才生一窝；饿狼一次最多吃 4 只，赶狼奖励 20💰"))
        }
    }
    static func of(_ date: Date) -> Season {
        let m = Calendar.current.component(.month, from: date)
        if (3...5).contains(m) { return .spring }
        if (6...8).contains(m) { return .summer }
        if (9...11).contains(m) { return .autumn }
        return .winter
    }
}

enum DayCycle {
    static func ramp(_ x: Double, _ a: Double, _ b: Double) -> Double { max(0, min(1, (x - a) / (b - a))) }
    /// 夜色浓度：白天 0，深夜 1（约 5:00–7:00 天亮，17:30–19:30 天黑）
    static func night(_ h: Double) -> Double { 1 - ramp(h, 5.2, 7.0) + ramp(h, 17.6, 19.6) }
    /// 朝霞 / 晚霞强度
    static func glow(_ h: Double) -> Double { max(0, 1 - abs(h - 6.2) / 0.9) + max(0, 1 - abs(h - 18.1) / 1.0) }
    static func name(_ h: Double) -> String {
        if h < 5 || h >= 19.5 { return lz("夜晚") }
        if h < 7.5 { return lz("清晨") }
        if h < 17 { return lz("白天") }
        return lz("黄昏")
    }
    static func icon(_ h: Double) -> String {
        switch name(h) {
        case lz("夜晚"): return "🌙"
        case lz("清晨"): return "🌅"
        case lz("黄昏"): return "🌇"
        default: return "☀️"
        }
    }
    static func clock(_ h: Double) -> String {
        let total = Int(h * 60) % (24 * 60)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

// MARK: - 数据
struct Sheep: Codable {
    var id: Int
    var age: Double
    var x: Double     // 牧场内相对位置 0~1
    var y: Double
    var wool: Double = 0
    var isAdult: Bool { age >= Rule.adultAge }
    var progress: Double { min(1, age / Rule.adultAge) }
    var woolReady: Bool { wool >= 1 }
}

struct GameState: Codable {
    var coins: Int = 50
    var sheep: [Sheep] = []
    var nextId: Int = 1
    var lastSave: Double = Date().timeIntervalSince1970
    var watchInterval: Double = 25 * 60
    var marketInterval: Double = 60 * 60
    var watchElapsed: Double = 0
    var marketElapsed: Double = 0
    var breedElapsed: Double = 0
    var pinnedOnTop: Bool = false      // 默认躲在所有窗口后面
    var clickThrough: Bool = false
    var pasture: [Double]? = nil
    var totalEarned: Int = 0
    var fieldAlpha: Double = 1
    var hay: Double = 20
    var questsDone: [String] = []
    var titleLevel: Int = 0
    var tutorialDone: Bool = false
    var soundOn: Bool = true
    var wolfPopUp: Bool = true     // 狼来时牧场浮上来 10 秒
    var showDock: Bool = true      // Dock 里显示图标
    var areaChosen: Bool = false   // 圈过地了（第一次启动会引导圈地）
    var autoPauseIdle: Bool = true // 走开 10 分钟自动暂停
    var forcedLoans: Int = 0       // 年终被逼借高利贷的次数
    var feed: [FeedItem] = []      // 📮 动态
    var away: AwayRecord?          // 正在进行的离开记录
    var lastAway: AwayRecord?      // 上次离开的报告
    var hideTips: Int = 0          // 隐藏牧场时提示过几次怎么找回来
    var hideBadge: Bool = true     // 牧场藏起来时，屏幕右上角显示小羊图标
    var badgeSound: Bool = true    // 小图标闪的时候响一声
    var badgePos: [Double]? = nil  // 小图标拖过的位置
    var autoCollapse: Bool = true  // 被别的应用窗口挡住时，自动收成右上角小图标
    var rulesSeen: Bool? = nil
    // 生涯战绩 & 财富曲线
    var totalLost: Int = 0
    var sold: Int = 0
    var born: Int = 0
    var wolvesDriven: Int = 0
    var sheepLost: Int = 0
    var wealthHistory: [Int] = []
    // 第 1 轮：财务
    var lifestyle: Int = 0
    var year: Int = 0
    var yearElapsed: Double = 0
    var bill: [String: Double] = [:]
    var paid: [String: Int] = [:]
    var income: [String: Int] = [:]
    var ledger: [LedgerEntry] = []
    var forcedSoldTotal: Int = 0
    var diary: [String] = []
    var insights: [String] = []
    var financeIntro: Bool = false
    // 第 2 轮：行情
    var priceIndex: Double = 1
    var priceNext: Double = 1
    var priceTrend: Int = 0
    var trendLeft: Int = 0
    var priceTick: Double = 0
    var priceHistory: [Double] = []
    var news: String = ""
    var newsCall: Int = 0
    var newsRight: Int = 0
    var newsTotal: Int = 0
    var insiderCall: Int = 9
    var insiderMag: Double = 0
    var insiderRight: Int = 0
    var insiderTotal: Int = 0
    var lockIndex: Double = 1
    var lockLeft: Int = 0
    var lockQty: Int = 0
    var lockDiff: Int = 0
    var reviewKind: Int = 0
    var reviewIndex: Double = 1
    var reviewLeft: Int = 0
    var priceIntro: Bool = false
    // 第 3 轮：产业
    var biz: [String: Int] = [:]
    var bizSpent: [String: Int] = [:]
    // 产业景气 · 草原经济周期 · 产业大事件
    var bizMood: [String: Double] = [:]
    var bizEvMult: [String: Double] = [:]
    var bizEvLeft: [String: Double] = [:]
    var bizEvText: [String: String] = [:]
    var bizEventTimer: Double = 600
    var econ: Double = 1
    var econPhase: Int = 0
    var econNext: Int = 9
    var econLeft: Int = 12
    var econForecast: Int = 9
    var econHistory: [Double] = []
    /// 快车道告急倒计时（秒），0 = 没有
    var ftGrace: Double = 0
    /// 实现梦想时现金流不稳
    var dreamRisky: Bool = false
    var shares: Int = 0
    var shareCost: Int = 0
    var sharePrice: Double = 400
    var shareMood: Double = 1
    var shareHistory: [Double] = []
    var bizIntro: Bool = false
    var freedomMark: Int = 0
    var calendarSeasons: Bool = false
    // 第 4 轮：银行
    var loans: [Loan] = []
    var defaults: Int = 0
    var bankruptcies: Int = 0
    var everBorrowed: Int = 0
    var bankIntro: Bool = false
    // 第 5 轮：抉择卡
    var pendings: [Pending] = []
    var nextCardAt: Double = 0
    var recentCards: [String] = []
    var cardsIntro: Bool = false
    var cardCount: Int = 0
    var cardSlow: Bool = false
    var perks: [String] = []
    var carUpkeep: Double = 0
    var cars: Int = 0
    // 第 6 轮：风险
    var vaccineUntil: Int = 0
    var droughtUntil: Double = 0
    var blizzardUntil: Double = 0
    var insSheep: Bool = false
    var insSheepSince: Double = 0
    var insBiz: Bool = false
    var insBizSince: Double = 0
    var claims: Int = 0
    var insPaidOut: Int = 0
    var premiumTotal: Double = 0
    var watchman: Bool = false
    var disaster: String = ""
    var disasterAt: Double = 0
    var disasterReal: Bool = false
    var disasterWarned: Bool = false
    var disasterPrep: Bool = false
    var lastDisaster: Double = -1_000_000
    var riskKey: Int = -1
    var riskIntro: Bool = false
    var disasterLog: [String] = []
    // 第 7 轮：人生三值
    var happy: Double = 60
    var rep: Double = 30
    var homesOwned: [Int] = [0]
    var carsOwned: [Int] = []
    var carUse: Int = -1
    var workLoad: Double = 0
    var lastVacation: Int = -10
    var burnoutYear: Int = -1
    var lifeIntro: Bool = false
    // 第 8 轮：人生阶段与结局
    var stageSeen: Int = -1
    var stageIntro: Bool = false
    var dream: String = ""
    var dreamDone: String = ""
    var fastTrack: Bool = false
    var retired: Bool = false
    var peakWealth: Int = 0
    var lifeCurve: [Int] = []
    var curveYear: Int = -1
    var lives: [LifeRecord] = []
    // 第 9 轮：人生日记
    var insightAt: [String: Int] = [:]
    var insightMark: Int = 0
    var diaryTotal: Int = 0
    var dayKey: String = ""
    var dayIncome: Int = 0
    var dayExpense: Int = 0
    var dayBill: Double = 0
    var dayStartWealth: Int = 0
    var dayStartInsights: Int = 0
    var dayStartSold: Int = 0
    var dayStartDriven: Int = 0
    var dayStartAge: Int = 0
    var dayChoices: Int = 0
    var dayPlay: Double = 0
    var daySummaryShown: Bool = false
    var dailyLog: [String] = []
    var reviewAge: Int = 0
    var reviewWealth: Int = 0
    var reviewEarned: Int = 0
    var reviewLost: Int = 0
    var reviewSold: Int = 0
    var reviewBorn: Int = 0
    var reviewInsights: Int = 0
    var reviewDiaryTotal: Int = 0
    var reviewLog: [String] = []
    var focus: Int = 0
    var journalIntro: Bool = false
    // 第 10 轮：打磨与传承
    var staged: Bool = false
    var legacies: [String] = []
    // 人生主线 & 新手引导版本
    var mainStep: Int = -1
    var mainDone: [String] = []
    var tutorialVersion: Int = 0
    var mainVersion: Int = 0
    // 人生大劫
    var nextCatAt: Double = -1
    var catPending: String = ""
    var catAt: Double = 0
    var catKind: String = ""
    var catW0: Int = 0
    var catSheep0: Int = 0
    var catLog: [String] = []
    var catDone: [String] = []
    var lastCat: String = ""
    var calmSeasons: Int = 0
    var awayUntil: Double = 0
    var awayWhy: String = ""
    var saleUntil: Double = 0
}

/// 读档时缺少的字段用默认值，老存档升级不会丢档
extension GameState {
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ k: CodingKeys, _ d: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? d }
        coins = v(.coins, coins)
        sheep = v(.sheep, sheep)
        nextId = v(.nextId, nextId)
        lastSave = v(.lastSave, lastSave)
        watchInterval = v(.watchInterval, watchInterval)
        marketInterval = v(.marketInterval, marketInterval)
        watchElapsed = v(.watchElapsed, watchElapsed)
        marketElapsed = v(.marketElapsed, marketElapsed)
        breedElapsed = v(.breedElapsed, breedElapsed)
        pinnedOnTop = v(.pinnedOnTop, pinnedOnTop)
        clickThrough = v(.clickThrough, clickThrough)
        pasture = try? c.decodeIfPresent([Double].self, forKey: .pasture)
        totalEarned = v(.totalEarned, totalEarned)
        fieldAlpha = v(.fieldAlpha, fieldAlpha)
        hay = v(.hay, hay)
        questsDone = v(.questsDone, questsDone)
        titleLevel = v(.titleLevel, titleLevel)
        tutorialDone = v(.tutorialDone, tutorialDone)
        soundOn = v(.soundOn, soundOn)
        wolfPopUp = v(.wolfPopUp, wolfPopUp)
        showDock = v(.showDock, showDock)
        areaChosen = v(.areaChosen, areaChosen)
        autoPauseIdle = v(.autoPauseIdle, autoPauseIdle)
        forcedLoans = v(.forcedLoans, forcedLoans)
        feed = v(.feed, feed)
        away = v(.away, away)
        lastAway = v(.lastAway, lastAway)
        hideTips = v(.hideTips, hideTips)
        hideBadge = v(.hideBadge, hideBadge)
        badgeSound = v(.badgeSound, badgeSound)
        autoCollapse = v(.autoCollapse, autoCollapse)
        badgePos = try? c.decodeIfPresent([Double].self, forKey: .badgePos)
        rulesSeen = try? c.decodeIfPresent(Bool.self, forKey: .rulesSeen)
        totalLost = v(.totalLost, totalLost)
        sold = v(.sold, sold)
        born = v(.born, born)
        wolvesDriven = v(.wolvesDriven, wolvesDriven)
        sheepLost = v(.sheepLost, sheepLost)
        wealthHistory = v(.wealthHistory, wealthHistory)
        lifestyle = v(.lifestyle, lifestyle)
        year = v(.year, year)
        yearElapsed = v(.yearElapsed, yearElapsed)
        bill = v(.bill, bill)
        paid = v(.paid, paid)
        income = v(.income, income)
        ledger = v(.ledger, ledger)
        forcedSoldTotal = v(.forcedSoldTotal, forcedSoldTotal)
        diary = v(.diary, diary)
        insights = v(.insights, insights)
        financeIntro = v(.financeIntro, financeIntro)
        priceIndex = v(.priceIndex, priceIndex)
        priceNext = v(.priceNext, priceNext)
        priceTrend = v(.priceTrend, priceTrend)
        trendLeft = v(.trendLeft, trendLeft)
        priceTick = v(.priceTick, priceTick)
        priceHistory = v(.priceHistory, priceHistory)
        news = v(.news, news)
        newsCall = v(.newsCall, newsCall)
        newsRight = v(.newsRight, newsRight)
        newsTotal = v(.newsTotal, newsTotal)
        insiderCall = v(.insiderCall, insiderCall)
        insiderMag = v(.insiderMag, insiderMag)
        insiderRight = v(.insiderRight, insiderRight)
        insiderTotal = v(.insiderTotal, insiderTotal)
        lockIndex = v(.lockIndex, lockIndex)
        lockLeft = v(.lockLeft, lockLeft)
        lockQty = v(.lockQty, lockQty)
        lockDiff = v(.lockDiff, lockDiff)
        reviewKind = v(.reviewKind, reviewKind)
        reviewIndex = v(.reviewIndex, reviewIndex)
        reviewLeft = v(.reviewLeft, reviewLeft)
        priceIntro = v(.priceIntro, priceIntro)
        biz = v(.biz, biz)
        bizSpent = v(.bizSpent, bizSpent)
        bizMood = v(.bizMood, bizMood)
        bizEvMult = v(.bizEvMult, bizEvMult)
        bizEvLeft = v(.bizEvLeft, bizEvLeft)
        bizEvText = v(.bizEvText, bizEvText)
        bizEventTimer = v(.bizEventTimer, bizEventTimer)
        econ = v(.econ, econ)
        econPhase = v(.econPhase, econPhase)
        econNext = v(.econNext, econNext)
        econLeft = v(.econLeft, econLeft)
        econForecast = v(.econForecast, econForecast)
        econHistory = v(.econHistory, econHistory)
        ftGrace = v(.ftGrace, ftGrace)
        dreamRisky = v(.dreamRisky, dreamRisky)
        shares = v(.shares, shares)
        shareCost = v(.shareCost, shareCost)
        sharePrice = v(.sharePrice, sharePrice)
        shareMood = v(.shareMood, shareMood)
        shareHistory = v(.shareHistory, shareHistory)
        bizIntro = v(.bizIntro, bizIntro)
        freedomMark = v(.freedomMark, freedomMark)
        calendarSeasons = v(.calendarSeasons, calendarSeasons)
        loans = v(.loans, loans)
        defaults = v(.defaults, defaults)
        bankruptcies = v(.bankruptcies, bankruptcies)
        everBorrowed = v(.everBorrowed, everBorrowed)
        bankIntro = v(.bankIntro, bankIntro)
        pendings = v(.pendings, pendings)
        nextCardAt = v(.nextCardAt, nextCardAt)
        recentCards = v(.recentCards, recentCards)
        cardsIntro = v(.cardsIntro, cardsIntro)
        cardCount = v(.cardCount, cardCount)
        cardSlow = v(.cardSlow, cardSlow)
        perks = v(.perks, perks)
        carUpkeep = v(.carUpkeep, carUpkeep)
        cars = v(.cars, cars)
        vaccineUntil = v(.vaccineUntil, vaccineUntil)
        droughtUntil = v(.droughtUntil, droughtUntil)
        blizzardUntil = v(.blizzardUntil, blizzardUntil)
        insSheep = v(.insSheep, insSheep)
        insSheepSince = v(.insSheepSince, insSheepSince)
        insBiz = v(.insBiz, insBiz)
        insBizSince = v(.insBizSince, insBizSince)
        claims = v(.claims, claims)
        insPaidOut = v(.insPaidOut, insPaidOut)
        premiumTotal = v(.premiumTotal, premiumTotal)
        watchman = v(.watchman, watchman)
        disaster = v(.disaster, disaster)
        disasterAt = v(.disasterAt, disasterAt)
        disasterReal = v(.disasterReal, disasterReal)
        disasterWarned = v(.disasterWarned, disasterWarned)
        disasterPrep = v(.disasterPrep, disasterPrep)
        lastDisaster = v(.lastDisaster, lastDisaster)
        riskKey = v(.riskKey, riskKey)
        riskIntro = v(.riskIntro, riskIntro)
        disasterLog = v(.disasterLog, disasterLog)
        happy = v(.happy, happy)
        rep = v(.rep, rep)
        homesOwned = v(.homesOwned, homesOwned)
        carsOwned = v(.carsOwned, carsOwned)
        carUse = v(.carUse, carUse)
        workLoad = v(.workLoad, workLoad)
        lastVacation = v(.lastVacation, lastVacation)
        burnoutYear = v(.burnoutYear, burnoutYear)
        lifeIntro = v(.lifeIntro, lifeIntro)
        stageSeen = v(.stageSeen, stageSeen)
        stageIntro = v(.stageIntro, stageIntro)
        dream = v(.dream, dream)
        dreamDone = v(.dreamDone, dreamDone)
        fastTrack = v(.fastTrack, fastTrack)
        retired = v(.retired, retired)
        peakWealth = v(.peakWealth, peakWealth)
        lifeCurve = v(.lifeCurve, lifeCurve)
        curveYear = v(.curveYear, curveYear)
        lives = v(.lives, lives)
        insightAt = v(.insightAt, insightAt)
        insightMark = v(.insightMark, insightMark)
        diaryTotal = v(.diaryTotal, diaryTotal)
        dayKey = v(.dayKey, dayKey)
        dayIncome = v(.dayIncome, dayIncome)
        dayExpense = v(.dayExpense, dayExpense)
        dayBill = v(.dayBill, dayBill)
        dayStartWealth = v(.dayStartWealth, dayStartWealth)
        dayStartInsights = v(.dayStartInsights, dayStartInsights)
        dayStartSold = v(.dayStartSold, dayStartSold)
        dayStartDriven = v(.dayStartDriven, dayStartDriven)
        dayStartAge = v(.dayStartAge, dayStartAge)
        dayChoices = v(.dayChoices, dayChoices)
        dayPlay = v(.dayPlay, dayPlay)
        daySummaryShown = v(.daySummaryShown, daySummaryShown)
        dailyLog = v(.dailyLog, dailyLog)
        reviewAge = v(.reviewAge, reviewAge)
        reviewWealth = v(.reviewWealth, reviewWealth)
        reviewEarned = v(.reviewEarned, reviewEarned)
        reviewLost = v(.reviewLost, reviewLost)
        reviewSold = v(.reviewSold, reviewSold)
        reviewBorn = v(.reviewBorn, reviewBorn)
        reviewInsights = v(.reviewInsights, reviewInsights)
        reviewDiaryTotal = v(.reviewDiaryTotal, reviewDiaryTotal)
        reviewLog = v(.reviewLog, reviewLog)
        focus = v(.focus, focus)
        journalIntro = v(.journalIntro, journalIntro)
        staged = v(.staged, staged)
        legacies = v(.legacies, legacies)
        mainStep = v(.mainStep, mainStep)
        mainDone = v(.mainDone, mainDone)
        tutorialVersion = v(.tutorialVersion, tutorialVersion)
        mainVersion = v(.mainVersion, mainVersion)
        nextCatAt = v(.nextCatAt, nextCatAt)
        catPending = v(.catPending, catPending)
        catAt = v(.catAt, catAt)
        catKind = v(.catKind, catKind)
        catW0 = v(.catW0, catW0)
        catSheep0 = v(.catSheep0, catSheep0)
        catLog = v(.catLog, catLog)
        catDone = v(.catDone, catDone)
        lastCat = v(.lastCat, lastCat)
        calmSeasons = v(.calmSeasons, calmSeasons)
        awayUntil = v(.awayUntil, awayUntil)
        awayWhy = v(.awayWhy, awayWhy)
        saleUntil = v(.saleUntil, saleUntil)
    }
}

struct Motion {
    var vx = 0.0
    var vy = 0.0
    var rest = 0.0
    var faceRight = false
    var hopStart = Date.distantPast
    var alarmUntil = Date.distantPast
}

enum Quest: String, CaseIterable {
    case pet, buy, shear, critter, wolf, sell
    var title: String {
        switch self {
        case .pet: return lz("摸摸一只羊（点它）")
        case .buy: return lz("买一只小羊")
        case .shear: return lz("剪一次羊毛（点毛茸茸的大羊）")
        case .critter: return lz("抓蝴蝶 / 抓老鼠 / 赶老鹰")
        case .wolf: return lz("赶走一次狼")
        case .sell: return lz("卖掉一只大羊")
        }
    }
    var reward: Int {
        switch self {
        case .pet, .critter: return 5
        case .buy, .shear: return 10
        case .wolf, .sell: return 15
        }
    }
}

// 特效
struct FloatText {
    var text: String
    var x: Double
    var y: Double
    var color: NSColor
    var size: Double
    var born = Date()
    var life = 1.6
}

struct Particle {
    var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0
    var gravity = 0.0
    var size = 10.0
    var angle = 0.0, spin = 0.0
    var emoji: String? = nil
    var color: NSColor? = nil
    var born = Date()
    var life = 1.0
    var homing = false
    var sx = 0.0, sy = 0.0, tx = 0.0, ty = 0.0
}

/// 离场的动物（被赶跑的狼、冲过来的牧羊犬、卖掉的羊……）
struct Leaver {
    var x: Double
    var y: Double
    var vx: Double
    var vy: Double
    var size: Double
    var emoji: String
    var rider: String? = nil
    var riderDY = 12.0
    var trail: String? = nil
    var hop = false
    var born = Date()
    var life = 3.0
}

enum CritterKind { case butterfly, mouse, eagle }

/// 草地上的小惊喜：瞥一眼就能点
struct Drop {
    var id: Int
    var x: Double
    var y: Double
    var born = Date()
    var emoji: String
    var value: Int
}

struct Critter {
    var id: Int
    var kind: CritterKind
    var x: Double
    var y: Double
    var vx = 0.0, vy = 0.0
    var t = 0.0
    var state = 0
    var phase = 0.0
    var cx = 0.0, cy = 0.0, rx = 0.0, ry = 0.0
    var sx = 0.0, sy = 0.0, tx = 0.0, ty = 0.0
    var targetId = 0
}

// MARK: - 通知（点通知 → 牧场浮上来让你看一眼）
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()
    var useSystem = false
    var onClick: (() -> Void)?
    /// 用户没开系统通知时，在游戏画面里提示
    var fallback: ((String, String) -> Void)?

    func setup() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let c = UNUserNotificationCenter.current()
        c.delegate = self
        c.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            DispatchQueue.main.async { Notifier.shared.useSystem = ok }
        }
    }

    func send(_ title: String, _ body: String) {
        if useSystem {
            let ct = UNMutableNotificationContent()
            ct.title = title
            ct.body = body
            ct.sound = .default
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: UUID().uuidString, content: ct, trigger: nil), withCompletionHandler: nil)
            return
        }
        fallback?(title, body)
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        DispatchQueue.main.async { Notifier.shared.onClick?() }
        completionHandler()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}

// MARK: - 游戏逻辑
final class Game {
    var s = GameState()
    var paused = false
    var size = CGSize(width: 400, height: 300)
    var onNotify: ((String, String) -> Void)?
    var onLevelChange: (() -> Void)?
    var onWolf: (() -> Void)?
    var onOpenWealth: (() -> Void)?
    var onOpenLedger: (() -> Void)?
    var onOpenMarket: (() -> Void)?
    var onOpenBiz: (() -> Void)?
    var onOpenBank: (() -> Void)?
    var onOpenRisk: (() -> Void)?
    var onOpenLife: (() -> Void)?
    var onOpenDream: (() -> Void)?
    var onOpenJournal: (() -> Void)?
    var onPeek: (() -> Void)?
    var fxKind = ""
    var snapshotting = false
    var onSnapshot: (() -> NSImage?)?
    var onShareMenu: (() -> Void)?
    var settingsOpen = false
    var alertsOpen = false
    var openWealthTab: ((Int) -> Void)?
    /// 🤖 AI 经理人在经营（上帝视角：玩家只能看）
    var aiControl = false
    /// 时间流速：AI 评测时可以加快（按现实时间走的倒计时也跟着缩短）
    var timeScale = 1.0
    var aiWolves = 0
    var aiWolfLate = 0
    var aiChoicesOffered = 0
    var financeKeysNormalized = false
    /// 压力测试时为 true：产业收入按「经济衰退 + 走背运」算
    var bizStress = false
    var settingsTab = 0
    var onSettingAction: ((String, Int) -> Void)?
    /// 玩家此刻看得见牧场吗（📮 你不在的时候）
    var watching = true
    var lastFeedAt = Date.distantPast
    var awayOpen = false
    var awayPage = 0
    var awayFresh = Set<Double>()
    var fxStart = Date.distantPast
    var fxUntil = Date.distantPast
    var mainOpen = false
    var mainTimer = 0.0
    var mainFlashUntil = Date.distantPast
    var propAcc = 0.0
    var propPayTimer = 0.0
    var waitNoted = false
    var emergencyYear = -1
    var bizAcc: [String: Double] = [:]
    var bizIconLift = 0.0
    var bizPayTimer = 0.0
    var priceFlashUntil = Date.distantPast
    var tradeQuiet = false

    var wolfActive = false
    var wolfDeadline = Date.distantPast
    var wolfX = 0.0
    var wolfY = 0.0
    var wolfSpawnedAt = Date.distantPast
    var wolfFaceRight = true
    var wolfMoving = false
    var drops: [Drop] = []
    var nextDropId = 1
    var dropTimer = 60.0
    var historyAcc = 0.0
    var hungerLossAcc = 0.0
    static var sounds: [String: NSSound] = [:]
    var wolfOverdue = false
    var wolfBites = 0
    var wolfNextBite = Date.distantPast
    var rulesOpen = false
    var wealthOpen = false
    var choice: Choice?
    var choiceOpen = false
    var choiceQueue: [(Date, Choice)] = []
    var billWarned = false
    var rulesTab = 0
    var lockReasons = Set<String>()
    var lockedAt: Date?
    var goodFlashUntil = Date.distantPast
    var marketUntil = Date.distantPast
    var wasMarketOpen = false

    var bubble = ""
    var bubbleUntil = Date.distantPast
    var bannerText = ""
    var bannerBorn = Date.distantPast
    var bannerLife = 0.0

    var motion: [Int: Motion] = [:]
    var floats: [FloatText] = []
    var particles: [Particle] = []
    var leavers: [Leaver] = []
    var critters: [Critter] = []
    var nextCritterId = 1
    var butterflyTimer = 3.0
    var mouseTimer = 40.0
    var eagleTimer = Double.random(in: 150...300)

    var hungry = false
    var hayWarned = false
    var lastHundred = -1
    var graduateAt: Date?
    var hoverPoint: CGPoint?
    var tutorialStep: Int?
    var peekUntil = Date.distantPast

    // 季节与昼夜（默认跟随真实日历和时钟；预览/演示不存档）
    var seasonOverride: Season?
    var hourOverride: Double?
    var demoStart: Date?
    var lastSeason: Season?

    static let key = "SheepHerdState.v2"

    var W: Double { max(1, Double(size.width)) }
    var H: Double { max(1, Double(size.height)) }
    var hy: Double { H * Rule.horizon }
    /// 金币飞去的位置（右上角金币面板）
    var coinTarget: (Double, Double) { (W - 70, H - 22) }

    var currentHour: Double {
        if let d = demoStart { return (Date().timeIntervalSince(d) / 2 + 6).truncatingRemainder(dividingBy: 24) }
        if let h = hourOverride { return h }
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
        return Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60 + Double(c.second ?? 0) / 3600
    }
    var currentSeason: Season {
        if let d = demoStart {
            let k = Int(Date().timeIntervalSince(d) / 48) + Season.of(Date()).rawValue
            return Season(rawValue: k % 4) ?? .summer
        }
        if let s = seasonOverride { return s }
        if self.s.calendarSeasons { return Season.of(Date()) }
        return Season(rawValue: min(3, Int(self.s.yearElapsed / (Finance.yearLength / 4)))) ?? .spring
    }
    var seasonRule: SeasonRule { currentSeason.rule }

    var marketOpen: Bool { Date() < marketUntil }
    /// 有动画正在播放时满帧刷新，否则半帧率省电
    var isBusy: Bool {
        Date() < fxUntil || wolfActive || !particles.isEmpty || !floats.isEmpty || !leavers.isEmpty || hoverPoint != nil
            || tutorialStep != nil || rulesOpen || settingsOpen || awayOpen || alertsOpen || Date().timeIntervalSince(bannerBorn) < bannerLife
            || critters.contains { $0.kind == .eagle && $0.state >= 1 }
    }
    var adults: [Sheep] { s.sheep.filter { $0.isAdult } }
    var areaCap: Int { max(3, Int(W * H / 6000)) }
    var capacity: Int { min(level.cap, areaCap) + landBonus }
    var lambPrice: Int { max(1, Int((Double(seasonRule.lambPrice) * s.priceIndex).rounded())) }
    var wolfInterval: Double { s.watchInterval * seasonRule.wolfIntervalMult }
    var wolfThreat: Double { wolfActive ? 1 : min(1, s.watchElapsed / max(1, wolfInterval)) }
    var woolReadyCount: Int { s.sheep.filter { $0.woolReady }.count }
    var levelIndex: Int { min(max(0, s.titleLevel), levels.count - 1) }
    var level: LevelInfo { levels[levelIndex] }
    var title: String { "Lv\(levelIndex + 1) \(level.name)" }
    /// 距离下一级的进度 0~1
    var titleProgress: Double {
        guard levelIndex + 1 < levels.count else { return 1 }
        let lo = levels[levelIndex].need, hi = levels[levelIndex + 1].need
        return max(0, min(1, Double(wealth - lo) / Double(max(1, hi - lo))))
    }

    func value(_ sh: Sheep) -> Int {
        sh.isAdult
            ? Int(Rule.baseSheepPrice + min(Rule.fattenCap, (sh.age - Rule.adultAge) / 60))
            : Int(25 + 35 * sh.progress)
    }
    func sellPrice(_ sh: Sheep) -> Int { priceAt(sh, sellIndex) }
    var bestSellPrice: Int? { adults.map { sellPrice($0) }.max() }
    var wealth: Int { s.coins + s.sheep.reduce(0) { $0 + marketValue($1) } + bizValue + propertyValue - totalDebt }

    // MARK: 繁殖
    enum BreedStatus { case ok, needPair, full, hungry }
    var breedPairs: Int { adults.count / 2 }
    var breedStatus: BreedStatus {
        if breedPairs == 0 { return .needPair }
        if s.sheep.count >= capacity { return .full }
        if hungry { return .hungry }
        return .ok
    }
    var breedProgress: Double { min(1, s.breedElapsed / seasonRule.breedEvery) }
    var breedMinutesLeft: Int { Int(ceil(max(0, seasonRule.breedEvery - s.breedElapsed) / 60)) }
    /// 每对羊爸妈里的羊妈妈（按编号两两配对）
    var motherIds: [Int] {
        let a = adults.sorted { $0.id < $1.id }
        return stride(from: 0, to: breedPairs * 2, by: 2).map { a[$0].id }
    }
    var breedStatusText: String {
        switch breedStatus {
        case .ok: return lz("💕 {0} 对羊爸妈，约 {1} 分钟后生 {2} 只小羊", breedPairs, breedMinutesLeft, breedPairs)
        case .needPair: return lz("💔 至少要 2 只大羊才能繁殖")
        case .full: return lz("🚫 羊群到上限（{0} 只），暂停繁殖：卖掉些羊或升级", capacity)
        case .hungry: return lz("😣 羊饿着肚子，暂停繁殖")
        }
    }

    // MARK: 规则说明（界面右上角 ❗）
    var rulesTabs: [(String, String)] {
        let r = seasonRule, se = currentSeason
        let grow = Int((Rule.adultAge / 60 / r.growth).rounded())
        let grace = Int(Rule.wolfGrace / 60), bite = Int(Rule.wolfBiteEvery)
        let months = s.calendarSeasons ? [lz("3–5 月"), lz("6–8 月"), lz("9–11 月"), lz("12–2 月")] : [lz("每年 0–15 分"), lz("15–30 分"), lz("30–45 分"), lz("45–60 分")]
        let earn = [
            lz("财富值 📈 = 金币 + 所有羊的身价。养大、剪毛、卖羊、赶跑坏蛋都能让它涨。"),
            lz("• 小羊身价 25💰 起，约 {0} 分钟长成大羊（身价 60💰）；大羊每多养 1 分钟 +1💰，最高 100💰", grow),
            lz("• 卖大羊按身价拿金币；集市（每 {0} 分钟开 10 分钟）卖价 ×1.5，秋天再 +20%", Int(s.marketInterval / 60)),
            lz("• 剪羊毛：大羊每 30 分钟长满一身毛，剪一次约 +{0}💰，跟着羊价浮动（夏天快一倍，冬天不长）", woolPrice),
            lz("• 赶走狼 +{0}💰（30 秒内赶走 ×2）；抓蝴蝶 +2💰、抓老鼠 +3💰、赶走老鹰 +5💰", r.wolfReward),
            lz("• 摸摸羊它会多长 30 秒；新手任务有奖励；财富达到门槛自动升级，羊群上限变大、解锁房子和车，还奖励一只小羊"),
        ]
        let lose = [
            lz("这些情况会让财富值减少（会有红色 📉 提示）："),
            lz("• 🐺 狼来了 {0} 分钟没赶走 → 狼群开始吃羊：每 {1} 秒拖走 1 只（先抓小羊），一次最多 {2} 只（冬天 4 只）。吃羊后再赶走能止损，但没有奖励", grace, bite, r.wolfMaxBite),
            lz("• 🦅 老鹰盘旋 40 秒没赶走 → 俯冲：{0}% 机会叼走一只小羊，否则吓得附近小羊少长 2 分钟", Int(Rule.eagleGrabChance * 100)),
            lz("• 🐁 老鼠溜出牧场 → 偷 1💰（秋天偷 2💰，冬天偷 2 份草料）"),
            lz("• ❄️ 冬天草料吃光 → 羊不长大、不繁殖，大羊每分钟掉 1💰 身价，直到补上草料"),
            lz("• 🐣 买小羊要花 {0}💰，比小羊身价略高，养大了才赚回来", lambPrice),
            lz("💡 锁屏、睡眠、暂停或退出游戏时狼不会来，羊照常长大（最多算 8 小时）"),
        ]
        let breed = [
            lz("• 每 2 只大羊自动配成 1 对羊爸妈，快生的时候羊妈妈头上冒 💕"),
            lz("• 每对羊每 {0} 分钟生 1 只小羊（现在是{1}天）", Int(r.breedEvery / 60), se.name) + (r.twinChance > 0 ? lz("，{0}% 机会生双胞胎", Int(r.twinChance * 100)) : ""),
            lz("• 季节不同：春 30 分钟一窝、可能双胞胎｜夏、秋 1 小时｜冬 2 小时"),
            lz("• 牧场满了（现在 {0}/{1} 只）或冬天挨饿时，暂停繁殖", s.sheep.count, capacity),
            lz("• 小羊长大后也能当羊爸妈，羊越多生得越快——记得在集市卖掉一些"),
            lz("现在：{0}", breedStatusText),
        ]
        var seasons: [String] = []
        for x in [Season.spring, .summer, .autumn, .winter] {
            seasons.append((x == se ? "▶ " : "    ") + lz("{0} {1}（{2}）：{3}", x.icon, x.name, months[x.rawValue], x.rule.summary))
        }
        seasons.append((s.calendarSeasons ? lz("季节跟随 Mac 的日历") : lz("季节跟随人生年份：每年春夏秋冬各 15 分钟，冬天紧挨着年终结算"))
            + lz("；昼夜跟随时钟，晚上羊多半在睡觉 💤。菜单栏「季节与昼夜」可以切换和预览。"))
        let ops = [
            lz("• 右下角按钮：🐣 买小羊、💰 卖大羊、✂️ 剪毛、🌾 草料；Shift+点击 = 买 5 只 / 全部卖掉"),
            lz("• 点羊摸摸它，点毛茸茸的羊剪毛，右键单独卖某只羊，鼠标停在羊身上看身价"),
            lz("• 狼来时画面变红：点狼或按 🐕 赶狼；点蝴蝶、老鼠、老鹰抓住或赶走"),
            lz("• 牧场是一个普通窗口：按住空白处拖动；右下角「🗺 圈地」重新圈地，「⏸ 暂停」暂停；🙈 藏起来"),
            lz("• 合上电脑、锁屏、睡眠、退出游戏、走开 10 分钟都会自动暂停：狼不来、账单不涨、人生时钟停住；羊照常长大（最多按 8 小时算）"),
        ]
        var lv: [String] = [lz("财富值达到门槛自动升级（只升不降）。羊群上限 = 等级上限和牧场大小里较小的那个。")]
        for (i, L) in levels.enumerated() {
            lv.append((i == levelIndex ? "▶ " : "    ") + lz("Lv{0} {1}：📈{2} 起，最多 {3} 只羊，{4}{5} + {6}{7}", i + 1, L.name, L.need, L.cap, L.house, L.houseName, L.car, L.carName))
        }
        lv.append(lz("点左上角的等级面板，可以看看你的房子和车子。"))
        return [(lz("📈 赚钱"), earn.joined(separator: "\n")), (lz("🏆 等级"), lv.joined(separator: "\n")), (lz("📉 损失"), lose.joined(separator: "\n")),
                (lz("🐣 繁殖"), breed.joined(separator: "\n")), (lz("🍃 季节"), seasons.joined(separator: "\n")),
                (lz("🎮 操作"), ops.joined(separator: "\n")), (lz("💸 账单"), billRulesText), (lz("📈 行情"), marketRulesText), (lz("🏪 产业"), bizRulesText), (lz("🏦 银行"), bankRulesText), (lz("🎴 抉择"), cardsRulesText), (lz("🛡 风险"), riskRulesText), (lz("❤️ 人生"), lifeRulesText), (lz("🌟 梦想"), stageRulesText), (lz("📖 日记"), journalRulesText), (lz("🧭 攻略"), guideRulesText), (lz("⚡ 大劫"), catRulesText)]
    }

    func openRules(tab: Int? = nil) {
        guard !(aiControl && AIManager.shared.acting) else { return }
        rulesOpen = true
        if let t = tab { rulesTab = t }
        s.rulesSeen = true
        sfx("Tink", 0.2)
        onLevelChange?()
    }

    func openWealth() {
        sfx("Tink", 0.2)
        onOpenWealth?()
    }

    func closeWealth() {
        wealthOpen = false
        onLevelChange?()
    }

    func closeRules() {
        rulesOpen = false
        save()
        onLevelChange?()
    }

    // MARK: 锁屏 / 睡眠时暂停（狼不来，羊照常长大）
    func lock(_ why: String) {
        if lockReasons.isEmpty { lockedAt = Date(); save() }
        lockReasons.insert(why)
    }

    func unlock(_ why: String) {
        lockReasons.remove(why)
        guard lockReasons.isEmpty, let t = lockedAt else { return }
        lockedAt = nil
        let away = min(Rule.offlineCap, Date().timeIntervalSince(t))
        if wolfActive {
            wolfOverdue = false
            wolfDeadline = max(wolfDeadline, Date().addingTimeInterval(wolfGraceSecs))
        }
        if away > 60 { applyOffline(away) }
    }

    func pos(_ sh: Sheep) -> (Double, Double) { (sh.x * W, sh.y * H) }
    func sheepSize(_ sh: Sheep) -> Double {
        let depth = min(1, sh.y / Rule.horizon)
        return (16 + 14 * sh.progress) * (1 - 0.35 * depth) * (sh.woolReady ? 1.12 : 1)
    }
    func sheepAt(_ x: Double, _ y: Double) -> Sheep? {
        var best: Sheep?
        var bestD = Double.greatestFiniteMagnitude
        for sh in s.sheep {
            let (px, py) = pos(sh)
            let d = hypot(px - x, py - y)
            if d < sheepSize(sh) * 0.62 && d < bestD { best = sh; bestD = d }
        }
        return best
    }

    // MARK: 反馈小工具
    func sfx(_ name: String, _ vol: Float = 0.35) {
        guard s.soundOn else { return }
        if Game.sounds[name] == nil, let base = NSSound(named: name) { Game.sounds[name] = base }
        guard let snd = Game.sounds[name]?.copy() as? NSSound else { return }
        snd.volume = vol
        snd.play()
    }
    func say(_ t: String, _ secs: Double = 6) {
        if !watching && !t.hasPrefix("📰") { logFeed(t) }
        bubble = t
        bubbleUntil = Date().addingTimeInterval(secs)
    }
    func banner(_ t: String, _ secs: Double = 4) {
        logFeed(t)
        bannerText = t
        bannerBorn = Date()
        bannerLife = secs
    }
    func float(_ t: String, _ x: Double, _ y: Double, _ c: NSColor, _ size: Double = 14, life: Double = 1.6) {
        floats.append(FloatText(text: t, x: x, y: y, color: c, size: size, life: life))
        if floats.count > 40 { floats.removeFirst(floats.count - 40) }
    }
    func burst(_ emoji: String, _ x: Double, _ y: Double, n: Int, speed: Double = 60, up: Double = 40,
               gravity: Double = -60, size: Double = 12, life: Double = 1.2) {
        for _ in 0..<n {
            let a = Double.random(in: 0..<(2 * Double.pi))
            let sp = Double.random(in: (speed * 0.4)...speed)
            particles.append(Particle(x: x, y: y, vx: cos(a) * sp, vy: sin(a) * sp * 0.6 + up, gravity: gravity,
                                      size: size * Double.random(in: 0.8...1.2), emoji: emoji,
                                      life: life * Double.random(in: 0.8...1.2)))
        }
        trimParticles()
    }
    func puff(_ x: Double, _ y: Double, n: Int, color: NSColor, size: Double = 6) {
        for _ in 0..<n {
            let a = Double.random(in: 0..<(2 * Double.pi))
            let sp = Double.random(in: 20...70)
            particles.append(Particle(x: x, y: y, vx: cos(a) * sp, vy: sin(a) * sp + 20, gravity: -40,
                                      size: size * Double.random(in: 0.6...1.3), color: color,
                                      life: Double.random(in: 0.6...1.1)))
        }
        trimParticles()
    }
    func coinsFly(from x: Double, _ y: Double, n: Int) {
        let (tx, ty) = coinTarget
        for i in 0..<n {
            particles.append(Particle(x: x, y: y, size: 12, emoji: "🪙",
                                      born: Date().addingTimeInterval(Double(i) * 0.06), life: 0.9, homing: true,
                                      sx: x + Double.random(in: -10...10), sy: y + Double.random(in: -6...6),
                                      tx: tx, ty: ty))
        }
        trimParticles()
    }
    func confetti() {
        let colors: [NSColor] = [.systemRed, .systemOrange, .systemYellow, .systemGreen, .systemBlue, .systemPurple, .systemPink]
        for _ in 0..<90 {
            particles.append(Particle(x: Double.random(in: 0...W), y: H + Double.random(in: 0...40),
                                      vx: Double.random(in: -40...40), vy: Double.random(in: (-60.0)...(-10.0)),
                                      gravity: -50, size: Double.random(in: 4...7),
                                      angle: Double.random(in: 0...6), spin: Double.random(in: -8...8),
                                      color: colors.randomElement(), life: Double.random(in: 2.5...4)))
        }
        trimParticles()
    }
    private func trimParticles() {
        if particles.count > 500 { particles.removeFirst(particles.count - 500) }
    }
    func gain(_ n: Int, at x: Double, _ y: Double, label: String, cat: String = Cat.bonus) {
        recordIncome(n, cat)
        s.coins += n
        s.totalEarned += n
        float(label, x, y + 18, gold, 13)
        coinsFly(from: x, y, n: min(10, max(2, n / 3)))
    }

    // MARK: 开局 / 存档
    @discardableResult
    func addSheep(age: Double, x: Double? = nil, y: Double? = nil, wool: Double = 0) -> Int {
        let id = s.nextId
        s.sheep.append(Sheep(id: id, age: age, x: x ?? Double.random(in: 0.2...0.8),
                             y: y ?? Double.random(in: 0.25...0.6), wool: wool))
        s.nextId += 1
        return id
    }

    /// 小羊从小路口跑进牧场
    func addLambAtGate(_ i: Int = 0) {
        let gx = 0.635 + Double.random(in: -0.03...0.03)
        let gy = min(0.5, 34 / H)
        let id = addSheep(age: 0, x: gx, y: gy)
        var m = Motion()
        m.vx = Double.random(in: -8...8)
        m.vy = 28
        m.rest = 1.6 + Double(i) * 0.25
        m.hopStart = Date()
        motion[id] = m
        burst("✨", gx * W, gy * H + 6, n: 4, speed: 40, up: 30, gravity: -20, size: 10, life: 1)
    }

    func newGame(keepSettings: Bool) {
        let old = s
        s = GameState()
        s.staged = true   // 新开局：新玩法分批解锁
        s.mainStep = 0
        s.mainVersion = MQ.version
        if keepSettings {
            s.pasture = old.pasture
            s.areaChosen = old.areaChosen
            s.autoPauseIdle = old.autoPauseIdle
            s.pinnedOnTop = old.pinnedOnTop
            s.clickThrough = old.clickThrough
            s.watchInterval = old.watchInterval
            s.marketInterval = old.marketInterval
            s.fieldAlpha = old.fieldAlpha
            s.soundOn = old.soundOn
            s.tutorialDone = old.tutorialDone
            s.tutorialVersion = old.tutorialVersion
        }
        motion.removeAll()
        critters.removeAll()
        leavers.removeAll()
        wolfActive = false
        lastHundred = -1
        addSheep(age: Rule.adultAge + 5 * 60, wool: 1)   // 一只已经毛茸茸，可以马上剪
        addSheep(age: Rule.adultAge, wool: 0.6)
        addSheep(age: 0)
        say(lz("🌾 新牧场开张！两只大羊一只小羊，好好养～"))
    }

    func load() {
        if let d = UserDefaults.standard.data(forKey: Game.key),
           let st = try? JSONDecoder().decode(GameState.self, from: d) {
            s = st
            s.titleLevel = min(max(0, s.titleLevel), levels.count - 1)
            let away = min(Rule.offlineCap, max(0, Date().timeIntervalSince1970 - s.lastSave))
            if away > 60 { applyOffline(away) }
        } else {
            newGame(keepSettings: false)
        }
        if s.wealthHistory.isEmpty { recordWealth() }
        for n in ["Pop", "Glass", "Tink", "Purr", "Hero", "Basso", "Sosumi", "Funk", "Bottle"] where Game.sounds[n] == nil {
            if let snd = NSSound(named: n) { Game.sounds[n] = snd }
        }
    }

    private func applyOffline(_ away: Double) {
        let r = currentSeason.rule
        var grow = away
        if r.needsHay && !s.sheep.isEmpty {
            let need = Double(s.sheep.count) * hayFactor * away / Rule.hayPerSheepSeconds
            if s.hay >= need {
                s.hay -= need
            } else {
                grow = s.hay * Rule.hayPerSheepSeconds / (Double(s.sheep.count) * hayFactor)
                s.hay = 0
            }
        }
        for i in s.sheep.indices {
            s.sheep[i].age += grow * r.growth
            if s.sheep[i].isAdult && r.woolMult > 0 {
                s.sheep[i].wool = min(1, s.sheep[i].wool + grow * r.woolMult / Rule.woolEvery)
            }
        }
        var bornN = 0
        if !(r.needsHay && s.hay <= 0) {
            s.breedElapsed += grow
            while s.breedElapsed >= r.breedEvery && breedPairs > 0 && s.sheep.count < capacity {
                s.breedElapsed -= r.breedEvery
                for mid in motherIds where s.sheep.count < capacity {
                    if let mom = s.sheep.first(where: { $0.id == mid }) {
                        addSheep(age: 0, x: min(0.92, mom.x + 0.03), y: mom.y)
                        bornN += 1
                    }
                }
            }
            s.breedElapsed = min(s.breedElapsed, r.breedEvery)
        }
        var msg = awayMessage(away) + lz("\n羊照常长大、长毛了一些 🌱（最多按 8 小时算）")
        s.born += bornN
        if bornN > 0 { msg += lz("\n期间生了 {0} 只小羊 🐣", bornN) }
        if r.needsHay && s.hay <= 0 { msg += lz("\n不过草料吃光了，快去买草料！") }
        banner(msg, 6)
    }

    func save() {
        s.lastSave = Date().timeIntervalSince1970
        if let d = try? JSONEncoder().encode(s) { UserDefaults.standard.set(d, forKey: Game.key) }
    }

    // MARK: 每帧
    func tick(_ dt: Double) {
        let season = currentSeason
        if lastSeason != season {
            if lastSeason != nil {
                if Date().timeIntervalSince(bannerBorn) < bannerLife {
                    say("\(season.arrival) · \(season.rule.summary)", 8)
                } else {
                    banner("\(season.arrival)\n\(season.rule.summary)", 6)
                }
                sfx("Glass")
                if demoStart == nil && seasonOverride == nil && s.calendarSeasons { onNotify?(season.arrival, season.rule.summary) }
            }
            lastSeason = season
        }
        updateFX(dt)
        guard !paused, lockedAt == nil else { return }
        tickFinance(dt)
        tickMarket(dt)
        tickBiz(dt)
        tickBank(dt)
        tickCards(dt)
        tickRisk(dt)
        tickLife(dt)
        tickStage(dt)
        tickJournal(dt)
        tickMain(dt)
        tickCatastrophe(dt)
        let rule = season.rule
        let night = DayCycle.night(currentHour)

        // 冬天喂草料
        var growth = rule.growth * growthRisk * happyGrowth
        hungry = false
        if (rule.needsHay || droughtBites) && !s.sheep.isEmpty {
            let need = Double(s.sheep.count) * hayFactor * hayRiskMult * dt / Rule.hayPerSheepSeconds
            if s.hay >= need {
                s.hay -= need
            } else {
                s.hay = 0
                hungry = true
                growth = 0
            }
            let minutesLeft = s.hay / (Double(s.sheep.count) * hayFactor) * Rule.hayPerSheepSeconds / 60
            if minutesLeft < 30 {
                if !hayWarned {
                    hayWarned = true
                    say(lz("🌾 草料不多了，点「🌾 草料」按钮补一捆"), 10)
                    onNotify?(lz("🌾 草料快吃完了"), lz("冬天没有青草，补点草料，不然羊会饿得不长个"))
                }
            } else {
                hayWarned = false
            }
        }

        // 成长 & 长毛
        for i in s.sheep.indices {
            let wasLamb = !s.sheep[i].isAdult
            s.sheep[i].age += dt * growth
            if hungry && !wasLamb && s.sheep[i].age > Rule.adultAge {   // 挨饿：大羊每分钟掉 1💰 身价
                s.sheep[i].age = max(Rule.adultAge, s.sheep[i].age - dt)
                hungerLossAcc += dt / 60
            }
            if wasLamb && s.sheep[i].isAdult {
                let (x, y) = pos(s.sheep[i])
                float(lz("长大啦！"), x, y + 22, .systemGreen, 12)
                burst("✨", x, y + 8, n: 5, speed: 40, up: 30, gravity: -20, size: 10, life: 1)
            }
            if s.sheep[i].isAdult && rule.woolMult > 0 && !hungry && !droughtBites && s.sheep[i].wool < 1 {
                s.sheep[i].wool = min(1, s.sheep[i].wool + dt * rule.woolMult / Rule.woolEvery)
            }
        }

        if hungerLossAcc >= 1 {
            let n = Int(hungerLossAcc)
            s.totalLost += n
            hungerLossAcc -= Double(n)
        }

        // 繁殖：每 2 只大羊配成 1 对，每对每轮生 1 只小羊（春天可能双胞胎）
        if breedStatus == .ok {
            s.breedElapsed += dt
            if s.breedElapsed >= rule.breedEvery {
                s.breedElapsed = 0
                giveBirth(rule)
            }
        }

        // 狼
        if !wolfActive {
            s.watchElapsed += dt
            if s.watchElapsed >= wolfInterval && !s.sheep.isEmpty { spawnWolf() }
        } else if Date() > wolfDeadline {
            if s.watchman && !wolfOverdue {
                watchmanDrive()
            } else {
                if !wolfOverdue {
                    wolfOverdue = true
                    aiWolfLate += 1
                    wolfNextBite = Date()
                }
                if Date() >= wolfNextBite { wolfBite() }
            }
        }

        // 集市
        s.marketElapsed += dt
        if s.marketElapsed >= s.marketInterval {
            s.marketElapsed = 0
            marketUntil = Date().addingTimeInterval(Rule.marketDuration / timeScale)
            banner(lz("🛒 集市开张！\n10 分钟内卖大羊 ×1.5"), 4)
            sfx("Glass")
            onNotify?(lz("🛒 集市开张啦"), lz("10 分钟内卖大羊 1.5 倍价，顺手买几只小羊补栏（{0}💰 一只）", lambPrice))
        }
        if wasMarketOpen && !marketOpen { say(lz("🛒 集市收摊了，下次早点来～")) }
        wasMarketOpen = marketOpen

        updateCritters(dt, night: night)
        updateDrops(dt)
        moveSheep(dt, sleepy: night)
        moveWolf(dt)
        checkWealth()
        historyAcc += dt
        if historyAcc >= 120 {
            historyAcc = 0
            recordWealth()
        }
    }

    func recordWealth() {
        s.wealthHistory.append(wealth)
        if s.wealthHistory.count > 360 { s.wealthHistory.removeFirst(s.wealthHistory.count - 360) }
    }

    private func updateDrops(_ dt: Double) {
        let now = Date()
        drops.removeAll { now.timeIntervalSince($0.born) > 600 }
        dropTimer -= dt
        guard dropTimer <= 0 else { return }
        dropTimer = Double.random(in: 150...300)
        guard drops.count < 3 else { return }
        let r = Double.random(in: 0...1)
        let kind: (String, Int) = r < 0.05 ? ("💎", 25) : (r < 0.2 ? ("🍄", 8) : ("🍀", Int.random(in: 3...6)))
        let lo = 48.0, hi = max(52.0, hy * 0.62)
        drops.append(Drop(id: nextDropId, x: W * Double.random(in: 0.08...0.9), y: Double.random(in: lo...hi),
                          emoji: kind.0, value: kind.1))
        nextDropId += 1
    }

    private func updateFX(_ dt: Double) {
        let now = Date()
        floats.removeAll { now.timeIntervalSince($0.born) > $0.life }
        for i in particles.indices where !particles[i].homing {
            particles[i].vy += particles[i].gravity * dt
            particles[i].x += particles[i].vx * dt
            particles[i].y += particles[i].vy * dt
            particles[i].angle += particles[i].spin * dt
        }
        particles.removeAll { now.timeIntervalSince($0.born) > $0.life }
        for i in leavers.indices {
            leavers[i].x += leavers[i].vx * dt
            leavers[i].y += leavers[i].vy * dt
        }
        leavers.removeAll { now.timeIntervalSince($0.born) > $0.life }
        if let g = graduateAt, now >= g {
            graduateAt = nil
            banner(lz("🎓 新手毕业！送你两只小羊"), 4)
            confetti()
            sfx("Hero", 0.45)
            for i in 0..<2 where s.sheep.count < capacity { addLambAtGate(i) }
        }
    }

    private func giveBirth(_ rule: SeasonRule) {
        var born = 0
        var twins = 0
        for mid in motherIds {
            guard s.sheep.count < capacity, let mom = s.sheep.first(where: { $0.id == mid }) else { continue }
            var n = 1
            if Double.random(in: 0...1) < rule.twinChance + (s.perks.contains("ram") ? 0.25 : 0) && s.sheep.count + 2 <= capacity {
                n = 2
                twins += 1
            }
            let (x, y) = pos(mom)
            for k in 0..<n {
                let id = addSheep(age: 0, x: min(0.92, mom.x + 0.03 + Double(k) * 0.025), y: max(0.05, mom.y - 0.02))
                var m = Motion()
                m.hopStart = Date().addingTimeInterval(Double(k) * 0.25)
                m.rest = 2
                motion[id] = m
                born += 1
            }
            var mm = motion[mid] ?? Motion()
            mm.hopStart = Date()
            motion[mid] = mm
            burst("❤️", x, y + 10, n: 5, speed: 30, up: 45, gravity: 5, size: 10, life: 1.4)
            float(n == 2 ? lz("👶👶 双胞胎！") : "🐣 +1", x, y + 26, .systemPink, 14)
        }
        guard born > 0 else { return }
        s.born += born
        banner(lz("🐣 羊妈妈生了 {0} 只小羊！", born) + (twins > 0 ? lz("\n其中 {0} 窝是双胞胎 🎉", twins) : ""), 3.5)
        sfx("Pop")
    }

    // MARK: 羊和狼的移动
    private func moveSheep(_ dt: Double, sleepy: Double) {
        let mx = 22 / W, my = 30 / H, maxY = Rule.horizon - 0.07
        let now = Date()
        let swoop = critters.first(where: { $0.kind == .eagle && $0.state >= 1 })
        for i in s.sheep.indices {
            let id = s.sheep[i].id
            var m = motion[id] ?? Motion()
            let px = s.sheep[i].x * W, py = s.sheep[i].y * H
            var fleeing = false
            if wolfActive {
                let dx = px - wolfX, dy = py - wolfY
                let d = max(1, hypot(dx, dy))
                if d < 140 {
                    m.vx = dx / d * 50; m.vy = dy / d * 50; m.rest = 0.3
                    m.alarmUntil = now.addingTimeInterval(0.6)
                    fleeing = true
                }
            }
            if !fleeing, let e = swoop {
                let dx = px - e.x, dy = py - e.y
                let d = max(1, hypot(dx, dy))
                if d < 90 {
                    m.vx = dx / d * 60; m.vy = dy / d * 60; m.rest = 0.3
                    m.alarmUntil = now.addingTimeInterval(1)
                    fleeing = true
                }
            }
            if !fleeing {
                m.rest -= dt
                if m.rest <= 0 {
                    if Double.random(in: 0...1) < 0.45 + 0.45 * sleepy {
                        m.vx = 0; m.vy = 0
                        m.rest = Double.random(in: 1.5...5) * (1 + 2 * sleepy)   // 吃草 / 睡觉
                    } else {
                        let a = Double.random(in: 0..<(2 * Double.pi))
                        let sp = Double.random(in: 6...22) * (hungry ? 0.5 : 1)
                        m.vx = cos(a) * sp; m.vy = sin(a) * sp
                        m.rest = Double.random(in: 1...3.5)
                    }
                }
            }
            var nx = s.sheep[i].x + m.vx * dt / W
            var ny = s.sheep[i].y + m.vy * dt / H
            if nx < mx || nx > 1 - mx { m.vx = -m.vx; nx = min(max(nx, mx), 1 - mx) }
            if ny < my || ny > maxY { m.vy = -m.vy; ny = min(max(ny, my), maxY) }
            if m.vx > 1 { m.faceRight = true } else if m.vx < -1 { m.faceRight = false }
            s.sheep[i].x = nx
            s.sheep[i].y = ny
            motion[id] = m
        }
    }

    private func moveWolf(_ dt: Double) {
        guard wolfActive, !s.sheep.isEmpty else { return }
        var best = Double.greatestFiniteMagnitude, tx = wolfX, ty = wolfY
        for sh in s.sheep {
            let (x, y) = pos(sh)
            let d = (x - wolfX) * (x - wolfX) + (y - wolfY) * (y - wolfY)
            if d < best { best = d; tx = x; ty = y }
        }
        let dx = tx - wolfX, dy = ty - wolfY
        let d = max(1, hypot(dx, dy))
        let speed = currentSeason == .winter ? 20.0 : 15.0
        wolfMoving = d > 40
        if abs(dx) > 2 { wolfFaceRight = dx > 0 }
        if wolfMoving { wolfX += dx / d * speed * dt; wolfY += dy / d * speed * dt }
    }

    // MARK: 草原小动物
    private func updateCritters(_ dt: Double, night: Double) {
        let season = currentSeason
        // 蝴蝶：春夏白天
        let bTarget = night > 0.4 ? 0 : (season == .spring ? 3 : (season == .summer ? 2 : 0))
        let bCount = critters.filter { $0.kind == .butterfly }.count
        if bCount > bTarget, let i = critters.firstIndex(where: { $0.kind == .butterfly }) { critters.remove(at: i) }
        butterflyTimer -= dt
        if bCount < bTarget && butterflyTimer <= 0 {
            butterflyTimer = 25
            critters.append(Critter(id: nextCritterId, kind: .butterfly,
                                    x: W * Double.random(in: 0.1...0.9), y: hy * Double.random(in: 0.3...0.75)))
            nextCritterId += 1
        }
        // 老鼠：秋天最多
        mouseTimer -= dt
        if mouseTimer <= 0 {
            switch season {
            case .autumn: mouseTimer = Double.random(in: 35...70)
            case .winter: mouseTimer = Double.random(in: 60...120)
            default: mouseTimer = Double.random(in: 100...200)
            }
            let left = Bool.random()
            critters.append(Critter(id: nextCritterId, kind: .mouse, x: left ? -12 : W + 12,
                                    y: Double.random(in: 20...max(24, hy * 0.45)),
                                    vx: (left ? 1 : -1) * Double.random(in: 50...75),
                                    phase: Double.random(in: 1...2.5)))
            nextCritterId += 1
        }
        // 老鹰：白天偶尔来盘旋
        if !critters.contains(where: { $0.kind == .eagle }) {
            eagleTimer -= dt
            if eagleTimer <= 0 && night < 0.3 && !s.sheep.isEmpty {
                eagleTimer = Double.random(in: 420...900)
                let cx = W * Double.random(in: 0.3...0.7)
                let skyH = H - hy
                let cy = hy + max(12, skyH * 0.5)
                critters.append(Critter(id: nextCritterId, kind: .eagle, x: cx, y: cy,
                                        cx: cx, cy: cy, rx: min(90, W * 0.2), ry: max(6, skyH * 0.25)))
                nextCritterId += 1
                say(lz("🦅 老鹰在天上盘旋……点它赶走！"), 8)
            }
        }

        var gone: [Int] = []
        for i in critters.indices {
            var c = critters[i]
            c.t += dt
            let ox = c.x
            switch c.kind {
            case .butterfly:
                c.phase -= dt
                if c.phase <= 0 {
                    c.phase = Double.random(in: 0.8...2.5)
                    let a = Double.random(in: 0..<(2 * Double.pi))
                    c.vx = cos(a) * 18
                    c.vy = sin(a) * 10
                }
                c.x += c.vx * dt
                c.y += c.vy * dt
                if c.x < 10 || c.x > W - 10 { c.vx = -c.vx; c.x = min(max(c.x, 10), W - 10) }
                if c.y < 25 || c.y > hy * 0.9 { c.vy = -c.vy; c.y = min(max(c.y, 25), hy * 0.9) }
            case .mouse:
                if c.state == 0 {
                    c.x += c.vx * dt
                    c.phase -= dt
                    if c.phase <= 0 { c.state = 1; c.phase = Double.random(in: 0.4...1.2) }
                } else {
                    c.phase -= dt
                    if c.phase <= 0 { c.state = 0; c.phase = Double.random(in: 1...2.5) }
                }
                if c.x < -20 || c.x > W + 20 {
                    gone.append(c.id)
                    mouseEscaped(c)
                }
            case .eagle:
                if c.state == 0 {
                    c.phase += dt * 1.1
                    c.x = c.cx + c.rx * cos(c.phase)
                    c.y = c.cy + c.ry * sin(c.phase)
                    if c.t > 40 {
                        c.t = 0
                        c.sx = c.x
                        c.sy = c.y
                        if let target = s.sheep.min(by: { $0.age < $1.age }) {
                            let (tx, ty) = pos(target)
                            c.tx = tx
                            c.ty = ty + 12
                            c.targetId = target.id
                            c.state = 1
                        } else {
                            c.tx = c.x + 100
                            c.state = 2
                        }
                    }
                } else if c.state == 1 {
                    let p = min(1, c.t / 1.2)
                    c.x = c.sx + (c.tx - c.sx) * p
                    c.y = c.sy + (c.ty - c.sy) * p * p
                    if p >= 1 {
                        c.state = 2
                        c.t = 0
                        if eagleGrab(c) { gone.append(c.id) } else { scareAt(c.tx, c.ty) }
                    }
                } else {
                    let dir: Double = c.tx >= c.sx ? 1 : -1
                    c.x += dir * 190 * dt
                    c.y += 150 * dt
                    if c.x < -40 || c.x > W + 40 || c.y > H + 40 { gone.append(c.id) }
                }
            }
            if c.kind != .mouse { c.vx = c.kind == .eagle ? (c.x - ox) / max(dt, 0.001) : c.vx }
            critters[i] = c
        }
        if !gone.isEmpty { critters.removeAll { gone.contains($0.id) } }
    }

    private func mouseEscaped(_ c: Critter) {
        let x = min(max(c.x, 40), W - 40), y = c.y
        switch currentSeason {
        case .winter where s.hay >= 1:
            s.hay = max(0, s.hay - 2)
            s.totalLost += 2
            float("🐁 -2🌾", x, y + 16, .systemRed, 13)
            say(lz("🐁 老鼠偷吃了 2 份草料！下次抓住它"))
        case .autumn where s.coins > 0:
            s.coins = max(0, s.coins - 2)
            s.totalLost += 2
            recordPaid(2, Cat.theft)
            float("🐁 -2💰", x, y + 16, .systemRed, 13)
            say(lz("🐁 老鼠偷吃了粮食 -2💰"))
        default:
            if s.coins > 0 {
                s.coins -= 1
                s.totalLost += 1
                recordPaid(1, Cat.theft)
                float("🐁 -1💰", x, y + 16, .systemRed, 13)
                say(lz("🐁 老鼠偷吃了粮食 -1💰"))
            }
        }
    }

    /// 老鹰俯冲：有一定概率叼走目标小羊
    private func eagleGrab(_ c: Critter) -> Bool {
        guard let i = s.sheep.firstIndex(where: { $0.id == c.targetId }), !s.sheep[i].isAdult,
              Double.random(in: 0...1) < Rule.eagleGrabChance else { return false }
        let lamb = s.sheep.remove(at: i)
        motion[lamb.id] = nil
        let loss = value(lamb)
        s.sheepLost += 1
        noteGone(lz("🦅 老鹰叼走"))
        s.totalLost += loss
        claimSheep(marketValue(lamb))
        let (x, y) = pos(lamb)
        let dir: Double = c.tx >= c.sx ? 1 : -1
        leavers.append(Leaver(x: x, y: y + 14, vx: dir * 170, vy: 120, size: 22, emoji: "🦅", rider: "🐑",
                              riderDY: -13, life: 3))
        float(lz("🦅 叼走小羊 📉-{0}", loss), x, y + 26, .systemRed, 14)
        burst("🪶", x, y + 10, n: 4, speed: 40, up: 20, gravity: -40, size: 10, life: 1.2)
        for id in Array(motion.keys) {
            motion[id]?.alarmUntil = Date().addingTimeInterval(2)
        }
        say(lz("😢 老鹰叼走了一只小羊！看到老鹰盘旋要赶快点它"))
        sfx("Sosumi", 0.35)
        return true
    }

    private func scareAt(_ x: Double, _ y: Double) {
        var hurt = 0
        for i in s.sheep.indices {
            let (px, py) = pos(s.sheep[i])
            if hypot(px - x, py - y) < 100 {
                let id = s.sheep[i].id
                var m = motion[id] ?? Motion()
                m.alarmUntil = Date().addingTimeInterval(2.5)
                m.hopStart = Date()
                motion[id] = m
                if !s.sheep[i].isAdult {
                    s.sheep[i].age = max(0, s.sheep[i].age - 120)
                    hurt += 1
                }
            }
        }
        float(lz("吓！"), x, y + 20, .systemOrange, 15)
        puff(x, y, n: 8, color: NSColor(white: 1, alpha: 0.9), size: 5)
        say(hurt > 0 ? lz("🦅 老鹰俯冲！受惊的小羊少长了 2 分钟") : lz("🦅 老鹰俯冲，羊群吓了一跳！"))
    }

    // MARK: 狼来了
    private func spawnWolf() {
        s.watchElapsed = 0
        wolfActive = true
        wolfDeadline = Date().addingTimeInterval(wolfGraceSecs / timeScale)
        wolfSpawnedAt = Date()
        aiWolves += 1
        wolfOverdue = false
        wolfBites = 0
        wolfX = Bool.random() ? 18 : W - 18
        wolfY = max(30, hy - 12)
        wolfFaceRight = wolfX < W / 2
        wolfMoving = false
        float(lz("嗷呜～"), wolfX, wolfY + 22, .systemRed, 16)
        banner(lz("⚠️ 狼来了！\n点狼或按「🐕 赶狼」，30 秒内赶走奖励翻倍"), 3)
        for id in Array(motion.keys) { motion[id]?.alarmUntil = Date().addingTimeInterval(2); motion[id]?.hopStart = Date() }
        onWolf?()
        say(lz("🐺 狼来了！点狼或「🐕 赶狼」按钮"), Rule.wolfGrace)
        sfx("Basso", 0.5)
        if !aiControl { onNotify?(lz("🐺 狼来了，看着点羊！"), lz("3 分钟内点通知看看牧场，按「🐕 赶狼」或直接点狼")) }
    }

    func driveWolf() {
        guard wolfActive else { return }
        wolfActive = false
        s.watchElapsed = 0
        let dir: Double = wolfX < W / 2 ? -1 : 1
        leavers.append(Leaver(x: wolfX, y: wolfY, vx: dir * 230, vy: 20, size: 30, emoji: "🐺",
                              trail: "💨", hop: true, life: 3))
        leavers.append(Leaver(x: dir < 0 ? W + 24 : -24, y: wolfY - 8, vx: dir * 320, vy: 0, size: 24,
                              emoji: "🐕", hop: true, life: 4))
        float(lz("汪汪！走开！"), wolfX, wolfY + 40, .systemOrange, 14)
        s.wolvesDriven += 1
        let overdue = wolfOverdue
        let lost = wolfBites
        wolfOverdue = false
        let quick = !overdue && Date().timeIntervalSince(wolfSpawnedAt) < 30 / timeScale
        let reward = overdue ? 0 : seasonRule.wolfReward * (quick ? 2 : 1)
        burst("⭐", wolfX, wolfY + 10, n: 8, speed: 90, up: 50, gravity: -90, size: 13, life: 1.3)
        burst("💥", wolfX, wolfY, n: 2, speed: 20, up: 10, gravity: 0, size: 18, life: 0.5)
        goodFlashUntil = Date().addingTimeInterval(0.7)
        if reward > 0 {
            gain(reward, at: wolfX, wolfY, label: "💪 +\(reward)💰")
            coinsFly(from: wolfX, wolfY, n: 8)
            banner(lz("💪 狼被赶跑啦！+{0}💰", reward) + (quick ? lz("\n⚡ 神速反应，奖励翻倍！") : lz("\n羊群安全了")), 3)
        } else {
            float(lz("🛡 止损！"), wolfX, wolfY + 22, .systemOrange, 15)
            banner(lz("🛡 狼被赶跑了，止损成功\n这次损失了 {0} 只羊，没有奖励", lost), 3.5)
        }
        if quick { confetti() }
        say(lz("🐑 羊儿们松了一口气～"))
        sfx("Hero", 0.45)
        complete(.wolf)
    }

    /// 超时没赶走：狼群每隔一段时间拖走一只羊（先抓小羊），直到吃够或被赶走
    private func wolfBite() {
        let maxBite = seasonRule.wolfMaxBite
        guard let idx = s.sheep.indices.min(by: { s.sheep[$0].age < s.sheep[$1].age }) else { wolfLeaves(); return }
        let gone = s.sheep.remove(at: idx)
        motion[gone.id] = nil
        wolfBites += 1
        let loss = value(gone)
        s.sheepLost += 1
        noteGone(lz("🐺 狼叼走"))
        s.totalLost += loss
        claimSheep(marketValue(gone))
        let (x, y) = pos(gone)
        let dir: Double = x < W / 2 ? -1 : 1
        leavers.append(Leaver(x: x, y: y, vx: dir * 150, vy: 6, size: 26, emoji: "🐺", rider: "🐑", life: 6))
        float("-1🐑  📉-\(loss)", x, y + 22, .systemRed, 16)
        burst("💢", x, y + 10, n: 3, speed: 30, up: 20, gravity: 0, size: 12, life: 0.8)
        burst("💧", x, y + 8, n: 5, speed: 30, up: 20, gravity: -60, size: 10, life: 1)
        for id in Array(motion.keys) {
            motion[id]?.alarmUntil = Date().addingTimeInterval(2)
        }
        sfx("Sosumi", 0.45)
        if wolfBites == 1 {
            banner(lz("😱 狼群开始吃羊了！\n每 {0} 秒拖走一只，最多 {1} 只，快赶狼！", Int(Rule.wolfBiteEvery), maxBite), 4)
            if !aiControl { onNotify?(lz("😱 狼在吃你的羊！"), lz("已经被拖走 1 只，再不赶狼每 {0} 秒少一只（最多 {1} 只）", Int(Rule.wolfBiteEvery), maxBite)) }
            onWolf?()
        } else {
            say(lz("😭 又被拖走一只！已损失 {0} 只", wolfBites) + (wolfBites < maxBite ? lz("，快赶狼！") : ""), 6)
        }
        if wolfBites >= maxBite || s.sheep.isEmpty {
            wolfLeaves()
        } else {
            wolfNextBite = Date().addingTimeInterval(Rule.wolfBiteEvery / timeScale)
        }
    }

    private func wolfLeaves() {
        let n = wolfBites
        wolfActive = false
        wolfOverdue = false
        s.watchElapsed = 0
        let dir: Double = wolfX < W / 2 ? -1 : 1
        leavers.append(Leaver(x: wolfX, y: wolfY, vx: dir * 220, vy: 0, size: 30, emoji: "🐺", life: 6))
        banner(lz("🐺 狼群吃饱走了……\n这次损失了 {0} 只羊", n), 4)
        onNotify?(lz("😭 狼群走了"), lz("这次被拖走 {0} 只羊，下次记得及时赶狼", n))
        save()
    }

    // MARK: 玩家操作
    func patrol() {
        if wolfActive {
            driveWolf()
        } else {
            s.watchElapsed = 0
            say(lz("👀 巡视了一圈，狼群退回去了"))
            sfx("Tink", 0.2)
        }
    }

    func pet(_ id: Int) {
        guard let i = s.sheep.firstIndex(where: { $0.id == id }) else { return }
        s.sheep[i].age += 30   // 心情好，长得快一点
        var m = motion[id] ?? Motion()
        m.hopStart = Date()
        m.vx = 0; m.vy = 0; m.rest = 1.5
        motion[id] = m
        let (x, y) = pos(s.sheep[i])
        burst("❤️", x, y + 10, n: 3, speed: 25, up: 45, gravity: 5, size: 11, life: 1.3)
        float([lz("咩～"), lz("咩咩！"), lz("蹭蹭你"), lz("好舒服～"), lz("再摸摸")].randomElement() ?? lz("咩～"), x, y + 26, .white, 12)
        sfx("Bottle", 0.2)
        s.happy = min(100, s.happy + 0.4)
        complete(.pet)
    }

    @discardableResult
    func shear(_ id: Int) -> Int {
        guard let i = s.sheep.firstIndex(where: { $0.id == id }), s.sheep[i].woolReady else { return 0 }
        if isAway {
            say(awayText, 4)
            return 0
        }
        s.sheep[i].wool = 0
        let (x, y) = pos(s.sheep[i])
        puff(x, y + 4, n: 10, color: NSColor(white: 1, alpha: 0.95), size: 7)
        s.workLoad += 1
        let wp = woolPrice
        if s.lockLeft > 0 { s.lockDiff += wp - marketWoolPrice }
        gain(wp, at: x, y, label: "✂️ +\(wp)💰", cat: Cat.wool)
        complete(.shear)
        return wp
    }

    func shearAll() {
        if isAway {
            say(awayText, 5)
            sfx("Funk", 0.25)
            return
        }
        let ids = s.sheep.filter { $0.woolReady }.map { $0.id }
        guard !ids.isEmpty else {
            say(currentSeason == .winter ? lz("冬天羊毛要留着保暖，不长毛哦") : lz("还没有长满毛的羊，等它们毛茸茸再来"))
            sfx("Funk", 0.25)
            return
        }
        var total = 0
        for id in ids { total += shear(id) }
        say(lz("✂️ 剪了 {0} 只羊的毛，+{1}💰", ids.count, total))
        sfx("Purr")
    }

    @discardableResult
    func sell(id: Int) -> Int {
        guard let idx = s.sheep.firstIndex(where: { $0.id == id }), s.sheep[idx].isAdult else { return 0 }
        let sh = s.sheep[idx]
        let p = sellPrice(sh)
        noteContractSale(sh, p)
        let (x, y) = pos(sh)
        let size = sheepSize(sh)
        s.sheep.remove(at: idx)
        motion[id] = nil
        s.coins += p
        s.totalEarned += p
        s.sold += 1
        noteGone(lz("💰 卖掉"))
        recordIncome(p, Cat.sell)
        leavers.append(Leaver(x: x, y: y, vx: (x < W / 2 ? -1 : 1) * 160, vy: 0, size: size, emoji: "🐑",
                              hop: true, life: 3))
        float("+\(p)💰", x, y + 24, gold, 16)
        coinsFly(from: x, y, n: min(12, 3 + p / 15))
        return p
    }

    func sellOne(id: Int? = nil) {
        let target: Int?
        if let id = id {
            target = id
        } else {
            target = adults.max(by: { sellPrice($0) < sellPrice($1) })?.id
        }
        guard let t = target else { say(lz("还没有大羊可以卖，等小羊长大吧")); sfx("Funk", 0.25); return }
        let p = sell(id: t)
        guard p > 0 else { return }
        noteTrade(sell: true, n: 1)
        say(lz("💰 卖出一只大羊 +{0}", p) + (marketOpen ? lz("（集市价）") : ""))
        sfx("Glass", 0.35)
        complete(.sell)
    }

    func sellAll() {
        let ids = adults.map { $0.id }
        guard !ids.isEmpty else { say(lz("还没有大羊可以卖，等小羊长大吧")); sfx("Funk", 0.25); return }
        var total = 0
        for id in ids { total += sell(id: id) }
        noteTrade(sell: true, n: ids.count)
        say(lz("💰 卖出 {0} 只大羊 +{1}", ids.count, total) + (marketOpen ? lz("（集市价）") : ""))
        sfx("Glass", 0.4)
        complete(.sell)
    }

    func buyLambs(_ n: Int) {
        let room = capacity - s.sheep.count
        guard room > 0 else {
            if level.cap <= areaCap, levelIndex + 1 < levels.count {
                let N = levels[levelIndex + 1]
                say(lz("🐑 Lv{0} 最多养 {1} 只；财富到 {2} 升 Lv{3} 能养 {4} 只", levelIndex + 1, level.cap, N.need, levelIndex + 2, N.cap), 8)
            } else {
                say(lz("牧场太小啦，重新圈块更大的地吧"))
            }
            sfx("Funk", 0.25)
            return
        }
        let price = lambPrice
        let k = min(n, room, s.coins / price)
        guard k > 0 else { say(lz("金币不够买小羊 😅（{0}💰 一只）", price)); sfx("Funk", 0.25); return }
        s.coins -= k * price
        for i in 0..<k { addLambAtGate(i) }
        noteTrade(sell: false, n: k)
        let (tx, ty) = coinTarget
        float("-\(k * price)💰", tx, ty - 30, .systemRed, 13)
        float("+\(k) 🐑", 0.635 * W, 64, .systemGreen, 15)
        say(lz("🐑 买入 {0} 只小羊，它们正从小路跑进牧场～", k))
        sfx("Pop")
        complete(.buy)
    }

    func buyHay() {
        guard s.coins >= Rule.hayPackPrice else { say(lz("金币不够买草料（{0}💰）", Rule.hayPackPrice)); sfx("Funk", 0.25); return }
        s.coins -= Rule.hayPackPrice
        recordPaid(Rule.hayPackPrice, Cat.hay)
        s.hay += Rule.hayPackSize
        float("🌾 +\(Int(Rule.hayPackSize))", 0.15 * W, hy * 0.5 + 16, .systemYellow, 14)
        burst("🌾", 0.15 * W, hy * 0.5, n: 4, speed: 40, up: 30, gravity: -50, size: 12, life: 1)
        say(lz("🌾 买了一捆草料，现在有 {0} 份", Int(s.hay)))
        sfx("Pop")
    }

    /// 点击牧场（不是按钮的地方）
    func click(_ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        if wolfActive && hypot(x - wolfX, y - wolfY) < 38 { driveWolf(); return }
        if let i = critters.lastIndex(where: { hit($0, x, y) }) { catchCritter(i); return }
        if let i = drops.firstIndex(where: { hypot($0.x - x, $0.y - y) < 17 }) {
            let d = drops.remove(at: i)
            gain(d.value, at: d.x, d.y, label: "\(d.emoji) +\(d.value)💰")
            burst("✨", d.x, d.y, n: 6, speed: 45, up: 25, gravity: -20, size: 9, life: 0.9)
            sfx("Tink", 0.3)
            return
        }
        if let sh = sheepAt(x, y) {
            if sh.woolReady { shear(sh.id); sfx("Purr", 0.3) } else { pet(sh.id) }
        } else {
            puff(x, y, n: 4, color: NSColor(calibratedRed: 0.55, green: 0.82, blue: 0.35, alpha: 0.9), size: 3)
        }
    }

    func hit(_ c: Critter, _ x: Double, _ y: Double) -> Bool {
        hypot(c.x - x, c.y - y) < (c.kind == .eagle ? 22 : 15)
    }

    private func catchCritter(_ i: Int) {
        let c = critters.remove(at: i)
        switch c.kind {
        case .butterfly:
            gain(2, at: c.x, c.y, label: lz("🦋 抓到啦 +2💰"))
            burst("✨", c.x, c.y, n: 5, speed: 40, up: 20, gravity: -20, size: 9, life: 0.9)
            butterflyTimer = 30
        case .mouse:
            gain(3, at: c.x, c.y, label: lz("🐁 抓到老鼠 +3💰"))
            puff(c.x, c.y, n: 6, color: NSColor(white: 0.6, alpha: 0.9), size: 4)
        case .eagle:
            gain(5, at: c.x, c.y, label: lz("🦅 赶走老鹰 +5💰"))
            leavers.append(Leaver(x: c.x, y: c.y, vx: (c.x < W / 2 ? -1 : 1) * 160, vy: 140, size: 22,
                                  emoji: "🦅", life: 2.5))
            eagleTimer = Double.random(in: 420...900)
        }
        sfx("Tink", 0.3)
        complete(.critter)
    }

    // MARK: 任务 & 财富
    func complete(_ q: Quest) {
        guard !s.questsDone.contains(q.rawValue) else { return }
        s.questsDone.append(q.rawValue)
        s.coins += q.reward
        recordIncome(q.reward, Cat.bonus)
        s.totalEarned += q.reward
        banner(lz("✅ 新手任务：{0}\n奖励 {1}💰", q.title, q.reward), 3.5)
        coinsFly(from: W / 2, H / 2, n: 5)
        sfx("Purr", 0.35)
        if s.questsDone.count == Quest.allCases.count { graduateAt = Date().addingTimeInterval(3.8) }
    }

    private func checkWealth() {
        let w = wealth
        let h = w / 100
        var promoted = false
        while s.titleLevel + 1 < levels.count && w >= levels[s.titleLevel + 1].need {
            s.titleLevel += 1
            promoted = true
            let L = levels[s.titleLevel]
            banner(lz("🎉 升到 Lv{0}「{1}」！\n羊群上限 {2} 只 · 解锁 {3}{4} + {5}{6}\n点左上角等级面板看看新家", s.titleLevel + 1, L.name, L.cap, L.house, L.houseName, L.car, L.carName), 6)
            confetti()
            sfx("Hero", 0.5)
            onNotify?(lz("🎉 升到 Lv{0}「{1}」", s.titleLevel + 1, L.name), lz("羊群上限 {0} 只，解锁{1}和{2}，还奖励一只小羊！", L.cap, L.houseName, L.carName))
            if s.sheep.count < capacity { addLambAtGate() }
        }
        if promoted { offerHomeUpgrade() }
        if lastHundred < 0 {
            lastHundred = h
        } else if h > lastHundred {
            lastHundred = h
            if !promoted {
                let (tx, ty) = coinTarget
                float(lz("📈 财富突破 {0}！", h * 100), tx - 40, ty - 40, .systemGreen, 13, life: 2)
                burst("✨", tx - 40, ty - 30, n: 5, speed: 40, up: 10, gravity: -20, size: 9, life: 1)
                sfx("Tink", 0.2)
            }
        } else if h < lastHundred {
            lastHundred = h
        }
    }

    // MARK: 新手引导
    var tutorialPages: [(String, String)] {
        [
            (lz("👋 欢迎来到你的草原"),
             lz("这是一场 42 小时的人生：游戏开着每 1 小时 = 1 年，你 18 岁开始放羊，60 岁退休。牧场躺在所有窗口下面，不打扰工作；狼来了、有事要你选时，会弹通知提醒你。")),
            (lz("🎮 怎么放羊"),
             lz("右下角按钮：🐣 买小羊、💰 卖大羊、✂️ 剪毛、🌾 草料、🏪 产业、🏦 银行。点羊摸摸它，点毛茸茸的羊剪毛，右键单独卖。蝴蝶、老鼠、老鹰、草地上的 🍀 点一下有金币。狼来了画面变红，点狼或按 🐕 赶狼。")),
            (lz("💸 日子要过，账要算"),
             lz("每年要付生活费、养羊费、房租、利息……每小时年终结算一次。现金不够，先贱卖羊，再卖产业和房车；全部卖光还不够，就破产。右上角 💸 是现金流，❤️ 幸福、⭐ 声望也在那里，点它打开账本。")),
            (lz("📈 低买高卖"),
             lz("羊价每 10 分钟变一次（60%–160%），买卖都跟着变。📰 日报大约 7 成准，🕵 内部消息大约 9 成准，偶尔还有暴涨暴跌。羊价低时买小羊，养大了等高位再卖。")),
            (lz("🏪 让钱替你干活"),
             lz("剪毛卖羊是主动收入，一停手就没了。买下产业、股票，把房子租出去，就有了被动收入。被动收入 ≥ 支出，就走上 🚀 快车道。🏦 银行可以借钱加速，但杠杆让你赢得快，也输得快。")),
            (lz("🎴 人生是一连串选择"),
             lz("大约每半小时来一张抉择卡：小买卖、大机会、诱惑、人情、骗局、天灾……很多结果要过一阵才揭晓，每次都会留下一句 💡 感悟。天灾有预警，但预警会误报；保险要在风平浪静时买。")),
            (lz("🏁 你想过怎样的一生"),
             lz("选一个 🌟 人生梦想，走上快车道后去实现它。60 岁退休时，按财富、幸福、声望和经历得到 8 种结局之一，还能留一条 🏮 家训开始新的一生。左上角的 🎯 主线会一步步告诉你下一步做什么，点它能看整条人生路。{0}右上角 ❗ 看规则和 🧭 攻略，📖 随时重看这份引导。", unlockNote)),
        ]
    }

    func startTutorial() {
        guard !(aiControl && AIManager.shared.acting) else { return }
        tutorialStep = 0
        onLevelChange?()
    }
    func nextTutorial() {
        guard let k = tutorialStep else { return }
        if k + 1 < tutorialPages.count {
            tutorialStep = k + 1
            sfx("Tink", 0.2)
        } else {
            endTutorial()
        }
    }
    func endTutorial() {
        tutorialStep = nil
        s.tutorialDone = true
        s.tutorialVersion = MQ.tutorialVersion
        save()
        onLevelChange?()
        banner(lz("开始放羊吧！🐑\n先摸摸一只羊试试"), 4)
        sfx("Pop")
    }
}

// MARK: - 绘制工具
/// 缓存静态画面时显式将点坐标映射到 Retina 像素，和当前主屏幕的缩放无关。
func rasterize(_ size: NSSize, _ body: () -> Bool) -> NSImage {
    let image = NSImage(size: size)
    guard size.width > 0, size.height > 0 else { return image }
    let pw = Int(ceil(size.width * 2)), ph = Int(ceil(size.height * 2))
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
    context.scaleBy(x: CGFloat(pw) / size.width, y: CGFloat(ph) / size.height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    let drawn = body()
    NSGraphicsContext.restoreGraphicsState()
    guard drawn, let bitmap = context.makeImage() else { return image }
    let rep = NSBitmapImageRep(cgImage: bitmap)
    rep.size = size
    image.addRepresentation(rep)
    return image
}

func drawEmoji(_ e: String, at c: NSPoint, size: CGFloat, flip: Bool, alpha: CGFloat = 1, sx: CGFloat = 1) {
    guard size > 0.5, alpha > 0.01 else { return }
    let half = size / 2
    if !flip && sx == 1 {
        GameIcons.draw(e, in: NSRect(x: c.x - half, y: c.y - half, width: size, height: size), alpha: alpha)
        return
    }
    NSGraphicsContext.saveGraphicsState()
    let t = NSAffineTransform()
    t.translateX(by: c.x, yBy: c.y)
    t.scaleX(by: flip ? -sx : sx, yBy: 1)
    t.concat()
    GameIcons.draw(e, in: NSRect(x: -half, y: -half, width: size, height: size), alpha: alpha)
    NSGraphicsContext.restoreGraphicsState()
}

func drawText(_ text: String, center: NSPoint, size: CGFloat, color: NSColor, alpha: CGFloat = 1, scale: CGFloat = 1,
              weight: NSFont.Weight = .heavy) {
    let font = gameFont(size, weight)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color.withAlphaComponent(alpha)]
    let shade: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor(white: 0, alpha: 0.55 * alpha)]
    let sz = GameIcons.textSize(text, with: attrs)
    NSGraphicsContext.saveGraphicsState()
    let t = NSAffineTransform()
    t.translateX(by: center.x, yBy: center.y)
    t.scale(by: scale)
    t.concat()
    // 深色字（比如亮色选中卡片上的棕字）不画阴影，否则看起来像重影
    let c = color.usingColorSpace(.deviceRGB) ?? color
    let lum = 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent
    if lum > 0.45 {
        GameIcons.drawText(text, at: NSPoint(x: -sz.width / 2, y: -sz.height / 2 - 0.8), with: shade, drawIcons: false)
    }
    GameIcons.drawText(text, at: NSPoint(x: -sz.width / 2, y: -sz.height / 2), with: attrs)
    NSGraphicsContext.restoreGraphicsState()
}

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: r, green: g, blue: b, alpha: a)
}

struct Palette {
    var grassNear: NSColor
    var grassFar: NSColor
    var hillFar: NSColor
    var hillNear: NSColor
    var patchLight: NSColor
    var patchDark: NSColor
    var road: NSColor
    var blades: [NSColor]
    var bladeDensity: CGFloat
    var flowers: [NSColor]
    var flowerDensity: CGFloat

    static func of(_ s: Season) -> Palette {
        switch s {
        case .spring:
            return Palette(grassNear: rgb(0.36, 0.64, 0.24), grassFar: rgb(0.72, 0.88, 0.50),
                           hillFar: rgb(0.62, 0.78, 0.70), hillNear: rgb(0.58, 0.80, 0.46),
                           patchLight: rgb(0.85, 0.95, 0.55, 0.22), patchDark: rgb(0.20, 0.45, 0.15, 0.14),
                           road: rgb(0.80, 0.70, 0.50, 0.50),
                           blades: [rgb(0.32, 0.60, 0.20), rgb(0.50, 0.76, 0.30), rgb(0.72, 0.88, 0.42)],
                           bladeDensity: 0.9,
                           flowers: [NSColor.white, rgb(1, 0.62, 0.78), rgb(1, 0.85, 0.30), rgb(0.80, 0.68, 1), rgb(1, 0.75, 0.85)],
                           flowerDensity: 2.2)
        case .summer:
            return Palette(grassNear: rgb(0.34, 0.53, 0.25), grassFar: rgb(0.63, 0.75, 0.41),
                           hillFar: rgb(0.56, 0.71, 0.65), hillNear: rgb(0.54, 0.71, 0.44),
                           patchLight: rgb(0.80, 0.88, 0.52, 0.17), patchDark: rgb(0.22, 0.39, 0.17, 0.14),
                           road: rgb(0.82, 0.72, 0.52, 0.58),
                           blades: [rgb(0.36, 0.52, 0.22), rgb(0.48, 0.65, 0.32), rgb(0.67, 0.79, 0.45)],
                           bladeDensity: 0.9,
                           flowers: [rgb(1, 0.96, 0.82), rgb(1, 0.79, 0.43), rgb(0.98, 0.70, 0.71), rgb(0.77, 0.69, 0.93)],
                           flowerDensity: 0.85)
        case .autumn:
            return Palette(grassNear: rgb(0.60, 0.47, 0.17), grassFar: rgb(0.86, 0.75, 0.42),
                           hillFar: rgb(0.72, 0.62, 0.50), hillNear: rgb(0.80, 0.58, 0.28),
                           patchLight: rgb(0.96, 0.84, 0.45, 0.22), patchDark: rgb(0.45, 0.28, 0.10, 0.16),
                           road: rgb(0.70, 0.55, 0.38, 0.55),
                           blades: [rgb(0.66, 0.46, 0.16), rgb(0.82, 0.62, 0.24), rgb(0.93, 0.80, 0.44)],
                           bladeDensity: 0.85,
                           flowers: [rgb(0.95, 0.55, 0.20), rgb(0.85, 0.30, 0.20), rgb(1, 0.80, 0.30)],
                           flowerDensity: 0.35)
        case .winter:
            return Palette(grassNear: rgb(0.84, 0.88, 0.93), grassFar: rgb(0.95, 0.97, 1.0),
                           hillFar: rgb(0.78, 0.83, 0.90), hillNear: rgb(0.90, 0.93, 0.97),
                           patchLight: rgb(1, 1, 1, 0.5), patchDark: rgb(0.55, 0.62, 0.72, 0.14),
                           road: rgb(0.70, 0.68, 0.66, 0.35),
                           blades: [rgb(0.55, 0.50, 0.38), rgb(0.66, 0.62, 0.48), rgb(0.78, 0.75, 0.64)],
                           bladeDensity: 0.25,
                           flowers: [],
                           flowerDensity: 0)
        }
    }
}


// MARK: - 狼（矢量绘制：侧身、竖耳、长嘴、龇牙、炸毛、大尾巴，一眼就是狼）
// 路径指令：0 移动 x y · 1 直线 x y · 2 曲线 x1 y1 x2 y2 x y · 3 闭合；单位 = 狼的体长
enum WolfArt {
    static let tail: [CGFloat] = [0, -0.45, 0.5, 2, -0.6, 0.53, -0.71, 0.42, -0.73, 0.26, 2, -0.74, 0.16, -0.71, 0.08, -0.645, 0.05, 2, -0.6, 0.12, -0.585, 0.24, -0.555, 0.3, 2, -0.525, 0.36, -0.485, 0.4, -0.45, 0.42, 3]
    static let tailTip: [CGFloat] = [0, -0.735, 0.2, 2, -0.74, 0.14, -0.71, 0.08, -0.645, 0.05, 2, -0.625, 0.09, -0.625, 0.14, -0.665, 0.19, 3]
    static let body: [CGFloat] = [0, -0.47, 0.44, 2, -0.45, 0.57, -0.2, 0.59, 0.05, 0.56, 2, 0.2, 0.55, 0.3, 0.62, 0.37, 0.57, 2, 0.45, 0.5, 0.45, 0.34, 0.36, 0.27, 2, 0.2, 0.23, -0.05, 0.3, -0.25, 0.29, 2, -0.41, 0.28, -0.51, 0.32, -0.47, 0.44, 3]
    static let saddle: [CGFloat] = [0, -0.42, 0.51, 2, -0.2, 0.59, 0.05, 0.56, 0.32, 0.6, 2, 0.08, 0.51, -0.2, 0.51, -0.44, 0.46, 3]
    static let chest: [CGFloat] = [0, 0.35, 0.27, 2, 0.43, 0.34, 0.44, 0.46, 0.38, 0.53, 2, 0.31, 0.45, 0.28, 0.35, 0.29, 0.27, 3]
    static let belly: [CGFloat] = [0, 0.2, 0.26, 2, 0.05, 0.29, -0.1, 0.31, -0.25, 0.3, 2, -0.1, 0.33, 0.06, 0.33, 0.22, 0.3, 3]
    static let neck: [CGFloat] = [0, 0.26, 0.57, 2, 0.34, 0.66, 0.45, 0.69, 0.53, 0.64, 1, 0.57, 0.49, 2, 0.49, 0.4, 0.41, 0.33, 0.34, 0.29, 3]
    static let ruff: [CGFloat] = [0, 0.5, 0.53, 1, 0.465, 0.475, 1, 0.5, 0.485, 1, 0.445, 0.415, 1, 0.49, 0.43, 1, 0.42, 0.355, 1, 0.47, 0.37, 1, 0.38, 0.3, 2, 0.46, 0.33, 0.55, 0.4, 0.62, 0.48, 3]
    static let head: [CGFloat] = [0, 0.48, 0.67, 2, 0.54, 0.74, 0.64, 0.72, 0.7, 0.655, 1, 0.89, 0.585, 2, 0.925, 0.575, 0.925, 0.53, 0.885, 0.525, 1, 0.7, 0.515, 2, 0.62, 0.49, 0.54, 0.49, 0.5, 0.53, 2, 0.455, 0.57, 0.45, 0.63, 0.48, 0.67, 3]
    static let muzzle: [CGFloat] = [0, 0.66, 0.47, 1, 0.88, 0.515, 2, 0.86, 0.5, 0.8, 0.47, 0.74, 0.455, 2, 0.7, 0.45, 0.67, 0.455, 0.66, 0.47, 3]
    static let earFar: [CGFloat] = [0, 0.505, 0.68, 1, 0.525, 0.855, 1, 0.585, 0.695, 3]
    static let earNear: [CGFloat] = [0, 0.555, 0.685, 1, 0.61, 0.885, 1, 0.665, 0.675, 3]
    static let earIn: [CGFloat] = [0, 0.58, 0.695, 1, 0.608, 0.83, 1, 0.64, 0.685, 3]
    static let brow: [CGFloat] = [0, 0.632, 0.632, 1, 0.7, 0.612, 1, 0.7, 0.6, 1, 0.634, 0.618, 3]
    static let fang: [CGFloat] = [0, 0.795, 0.503, 1, 0.807, 0.468, 1, 0.82, 0.506, 3]
    static let fang2: [CGFloat] = [0, 0.745, 0.494, 1, 0.753, 0.47, 1, 0.762, 0.496, 3]
    static let legF: [CGFloat] = [0, -0.045, 0, 1, 0.045, 0, 2, 0.04, -0.1, 0.035, -0.22, 0.03, -0.33, 1, 0.06, -0.35, 1, 0.06, -0.37, 1, -0.035, -0.37, 1, -0.025, -0.33, 2, -0.03, -0.22, -0.04, -0.1, -0.045, 0, 3]
    static let legR: [CGFloat] = [0, -0.065, 0.03, 1, 0.055, 0.03, 2, 0.05, -0.06, 0.01, -0.14, -0.005, -0.19, 1, 0.02, -0.33, 1, 0.055, -0.35, 1, 0.055, -0.37, 1, -0.03, -0.37, 1, -0.02, -0.33, 1, -0.055, -0.2, 2, -0.075, -0.12, -0.075, -0.04, -0.065, 0.03, 3]
    static let mouthIn: [CGFloat] = [0, 0.7, 0.522, 1, 0.884, 0.527, 1, 0.848, 0.478, 1, 0.68, 0.497, 3]
    static let jaw: [CGFloat] = [0, 0.63, 0.507, 2, 0.68, 0.49, 0.76, 0.475, 0.852, 0.478, 1, 0.846, 0.46, 2, 0.78, 0.45, 0.7, 0.453, 0.62, 0.476, 3]
    static let teethUp: [CGFloat] = [0, 0.865, 0.526, 1, 0.856, 0.497, 1, 0.848, 0.526, 3, 0, 0.805, 0.524, 1, 0.797, 0.503, 1, 0.789, 0.523, 3, 0, 0.765, 0.521, 1, 0.759, 0.506, 1, 0.752, 0.52, 3]
    static let teethLo: [CGFloat] = [0, 0.835, 0.479, 1, 0.828, 0.5, 1, 0.822, 0.48, 3, 0, 0.78, 0.482, 1, 0.775, 0.497, 1, 0.769, 0.483, 3]
    static let hackB: [CGFloat] = [0, 0, 0.556, 1, 0.05, 0.6, 1, 0.08, 0.566, 1, 0.13, 0.615, 1, 0.16, 0.575, 1, 0.215, 0.632, 1, 0.24, 0.585, 1, 0.3, 0.64, 1, 0.32, 0.59, 2, 0.2, 0.57, 0.1, 0.56, 0, 0.535, 3]
    static let hackN: [CGFloat] = [0, 0.28, 0.6, 1, 0.33, 0.675, 1, 0.355, 0.635, 1, 0.41, 0.705, 1, 0.43, 0.665, 1, 0.49, 0.725, 1, 0.51, 0.672, 2, 0.42, 0.64, 0.35, 0.62, 0.28, 0.585, 3]
}

func wolfRot(_ x: CGFloat, _ y: CGFloat, _ rot: CGFloat, _ cx: CGFloat = 0.30, _ cy: CGFloat = 0.56) -> NSPoint {
    if rot == 0 { return NSPoint(x: x, y: y) }
    let c = cos(rot), s = sin(rot)
    return NSPoint(x: cx + (x - cx) * c - (y - cy) * s, y: cy + (x - cx) * s + (y - cy) * c)
}

func wolfPath(_ c: [CGFloat], rot: CGFloat = 0, cx: CGFloat = 0, cy: CGFloat = 0, dx: CGFloat = 0, dy: CGFloat = 0) -> NSBezierPath {
    let p = NSBezierPath()
    func pt(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
        let r = wolfRot(x, y, rot, cx, cy)
        return NSPoint(x: r.x + dx, y: r.y + dy)
    }
    var i = 0
    while i < c.count {
        switch Int(c[i]) {
        case 0:
            p.move(to: pt(c[i + 1], c[i + 2])); i += 3
        case 1:
            p.line(to: pt(c[i + 1], c[i + 2])); i += 3
        case 2:
            p.curve(to: pt(c[i + 5], c[i + 6]), controlPoint1: pt(c[i + 1], c[i + 2]), controlPoint2: pt(c[i + 3], c[i + 4]))
            i += 7
        default:
            p.close(); i += 1
        }
    }
    return p
}

/// 狼的嘴（叼羊的位置）和眼睛在屏幕上的位置
func wolfMouth(at p: NSPoint, size s: CGFloat, faceRight: Bool, lift: CGFloat = -0.10) -> NSPoint {
    let m = wolfRot(0.80, 0.49, lift)
    return NSPoint(x: p.x + (faceRight ? 1 : -1) * m.x * s, y: p.y + m.y * s)
}

func wolfEye(at p: NSPoint, size s: CGFloat, faceRight: Bool, lift: CGFloat = -0.10) -> NSPoint {
    let m = wolfRot(0.668, 0.600, lift)
    return NSPoint(x: p.x + (faceRight ? 1 : -1) * m.x * s, y: p.y + m.y * s)
}

/// p = 狼脚下的地面点；s = 体长（像素）；phase 驱动四条腿交替摆动；lift > 0 抬头嚎叫
func drawWolf(at p: NSPoint, size s: CGFloat, faceRight: Bool, phase: CGFloat, amp: CGFloat = 0.35,
              lift: CGFloat = -0.10, alpha: CGFloat = 1, shadow: Bool = true) {
    let fur = rgb(0.46, 0.47, 0.50), dark = rgb(0.23, 0.235, 0.27), light = rgb(0.87, 0.86, 0.84)
    let ink = rgb(0.11, 0.11, 0.13), ear = rgb(0.59, 0.35, 0.35), eyeCol = rgb(1, 0.80, 0.12)
    NSGraphicsContext.saveGraphicsState()
    if alpha < 1 { NSGraphicsContext.current?.cgContext.setAlpha(alpha) }
    if shadow {
        NSColor(white: 0, alpha: 0.22).setFill()
        NSBezierPath(ovalIn: NSRect(x: p.x - 0.55 * s, y: p.y - 0.06 * s, width: 1.1 * s, height: 0.12 * s)).fill()
    }
    let tr = NSAffineTransform()
    tr.translateX(by: p.x, yBy: p.y)
    tr.scaleX(by: faceRight ? s : -s, yBy: s)
    tr.concat()
    let lw = 1.3 / s
    func fill(_ c: [CGFloat], _ col: NSColor, outline: Bool = true, rot: CGFloat = 0, cx: CGFloat = 0, cy: CGFloat = 0,
              dx: CGFloat = 0, dy: CGFloat = 0) {
        let path = wolfPath(c, rot: rot, cx: cx, cy: cy, dx: dx, dy: dy)
        col.setFill()
        path.fill()
        if outline {
            ink.setStroke()
            path.lineWidth = lw
            path.lineJoinStyle = .round
            path.stroke()
        }
    }
    func legs(_ far: Bool) {
        let hips: [(CGFloat, CGFloat, CGFloat, Bool)] = far
            ? [(-0.33, 0.38, 0, true), (0.27, 0.40, CGFloat.pi, false)]
            : [(-0.39, 0.38, CGFloat.pi * 0.5, true), (0.32, 0.40, CGFloat.pi * 1.5, false)]
        for h in hips {
            fill(h.3 ? WolfArt.legR : WolfArt.legF, far ? dark : fur, rot: amp * sin(phase + h.2), dx: h.0, dy: h.1)
        }
    }
    legs(true)
    fill(WolfArt.tail, fur)
    fill(WolfArt.tailTip, dark, outline: false)
    fill(WolfArt.hackB, dark)
    fill(WolfArt.body, fur)
    fill(WolfArt.saddle, dark, outline: false)
    fill(WolfArt.belly, light, outline: false)
    fill(WolfArt.chest, light, outline: false)
    legs(false)
    let hx: CGFloat = 0.30, hy: CGFloat = 0.56
    fill(WolfArt.earFar, dark, rot: lift, cx: hx, cy: hy)
    fill(WolfArt.hackN, dark, rot: lift, cx: hx, cy: hy)
    fill(WolfArt.neck, fur, rot: lift, cx: hx, cy: hy)
    fill(WolfArt.jaw, light, rot: lift, cx: hx, cy: hy)
    fill(WolfArt.mouthIn, rgb(0.67, 0.1, 0.12), outline: false, rot: lift, cx: hx, cy: hy)
    fill(WolfArt.teethLo, .white, outline: false, rot: lift, cx: hx, cy: hy)
    fill(WolfArt.head, fur, rot: lift, cx: hx, cy: hy)
    fill(WolfArt.teethUp, .white, outline: false, rot: lift, cx: hx, cy: hy)
    fill(WolfArt.ruff, light, rot: lift, cx: hx, cy: hy)
    fill(WolfArt.earNear, fur, rot: lift, cx: hx, cy: hy)
    fill(WolfArt.earIn, ear, outline: false, rot: lift, cx: hx, cy: hy)
    let e = wolfRot(0.668, 0.600, lift)
    let r: CGFloat = 0.03
    rgb(1, 0.86, 0.25, 0.28).setFill()
    NSBezierPath(ovalIn: NSRect(x: e.x - r * 2, y: e.y - r * 1.8, width: r * 4, height: r * 3.6)).fill()
    let eyeP = NSBezierPath(ovalIn: NSRect(x: e.x - r * 1.25, y: e.y - r, width: r * 2.5, height: r * 2))
    eyeCol.setFill()
    eyeP.fill()
    ink.setStroke()
    eyeP.lineWidth = lw * 0.8
    eyeP.stroke()
    rgb(0.08, 0.04, 0.04).setFill()
    NSBezierPath(ovalIn: NSRect(x: e.x - r * 0.3, y: e.y - r * 0.85, width: r * 0.6, height: r * 1.7)).fill()
    fill(WolfArt.brow, ink, outline: false, rot: lift, cx: hx, cy: hy)
    let n = wolfRot(0.892, 0.556, lift)
    rgb(0.06, 0.06, 0.07).setFill()
    NSBezierPath(ovalIn: NSRect(x: n.x - 0.026, y: n.y - 0.026, width: 0.052, height: 0.052)).fill()
    NSGraphicsContext.restoreGraphicsState()
}

struct SeededRNG {
    var s: UInt64
    mutating func next() -> CGFloat {
        s = s &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((s >> 33) % 1_000_000) / 1_000_000
    }
}

/// 牧场里的游戏按钮
struct GameButton {
    var id: String
    var icon: String
    var title: String
    var sub: String
    var enabled: Bool
    var top: NSColor
    var bottom: NSColor
    var edge: NSColor
    var tip: String
    var pulse = false
    var rect = NSRect.zero
}

// MARK: - 牧场视图
final class PastureView: NSView {
    weak var game: Game?

    private struct Blade { var x: CGFloat; var y: CGFloat; var h: CGFloat; var lean: CGFloat; var phase: CGFloat; var shade: Int }
    private struct Cloud { var x0: CGFloat; var y: CGFloat; var w: CGFloat; var speed: CGFloat }
    private struct Mote { var x0: CGFloat; var off: CGFloat; var speed: CGFloat; var phase: CGFloat; var size: CGFloat; var c: Int }
    private struct Star { var x: CGFloat; var y: CGFloat; var r: CGFloat; var phase: CGFloat }

    private var cachedSize = CGSize.zero
    private var cachedSeason: Season?
    private var palette = Palette.of(.summer)
    private var landImage: NSImage?
    private var blades: [Blade] = []
    private var frontBlades: [Blade] = []
    private var clouds: [Cloud] = []
    private var motes: [Mote] = []
    private var stars: [Star] = []
    private let born = Date()

    private var lastDraw = Date()
    private var shownWealth = -1.0
    private var shownCoins = -1.0
    private var coinBumpAt = Date.distantPast
    private var coinUp = true
    private var wealthRiseUntil = Date.distantPast
    private var buttons: [GameButton] = []
    private var pressedId: String?
    private var pressedAt = Date.distantPast
    private var tutorialNextRect = NSRect.zero
    private var tutorialSkipRect = NSRect.zero
    private var tracking: NSTrackingArea?
    private var wealthDropUntil = Date.distantPast
    var rulesBtnRect = NSRect.zero
    private var rulesTabRects: [NSRect] = []
    private var rulesCloseRect = NSRect.zero
    private var rulesCardRect = NSRect.zero
    private var statusRect = NSRect.zero
    var financeRect = NSRect.zero
    var tickerRect = NSRect.zero
    var mainTrackerRect = NSRect.zero
    var guideBtnRect = NSRect.zero
    var settingsBtnRect = NSRect.zero
    var hideBtnRect = NSRect.zero
    var alertPillRect = NSRect.zero
    var debtTagRect = NSRect.zero
    var alertCardRect = NSRect.zero
    var alertCloseRect = NSRect.zero
    var alertHits: [(NSRect, Int)] = []
    var awayBtnRect = NSRect.zero
    var awayCardRect = NSRect.zero
    var awayCloseRect = NSRect.zero
    var awayHits: [(NSRect, String)] = []
    var settingsCardRect = NSRect.zero
    var settingsCloseRect = NSRect.zero
    var settingsTabRects: [NSRect] = []
    var settingsHits: [(NSRect, () -> Void)] = []
    var mainCardRect = NSRect.zero
    var mainCloseRect = NSRect.zero
    var mainBtnRects: [(NSRect, String)] = []
    var actionTrayBounds = NSRect.zero
    var bizIconRects: [NSRect] = []
    var bizIconIds: [String] = []
    var choiceButtonRects: [NSRect] = []
    var choiceLaterRect = NSRect.zero
    var choiceCardRect = NSRect.zero
    var choicePillRect = NSRect.zero
    private var wealthCloseRect = NSRect.zero
    private var wealthCardRect = NSRect.zero

    // MARK: 鼠标
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    override func mouseMoved(with event: NSEvent) { game?.hoverPoint = convert(event.locationInWindow, from: nil) }
    override func mouseExited(with event: NSEvent) { game?.hoverPoint = nil }

    override func mouseDown(with event: NSEvent) {
        guard let g = game else { return }
        let p = convert(event.locationInWindow, from: nil)
        if g.tutorialStep != nil {
            if tutorialNextRect.contains(p) { g.nextTutorial() } else if tutorialSkipRect.contains(p) { g.endTutorial() }
            return
        }
        if handleAlertClick(g, p) { return }
        if handleAwayClick(g, p) { return }
        if handleSettingsClick(g, p) { return }
        if g.rulesOpen {
            if rulesCloseRect.contains(p) || !rulesCardRect.contains(p) {
                g.closeRules()
            } else if let i = rulesTabRects.firstIndex(where: { $0.contains(p) }) {
                g.rulesTab = i
                g.sfx("Tink", 0.2)
            }
            return
        }
        if handleMainClick(g, p) { return }
        if g.aiControl, g.choice != nil, g.choiceOpen, !g.wolfActive,
           choiceButtonRects.contains(where: { $0.contains(p) }) || choiceLaterRect.contains(p) {
            g.say(lz("🤖 上帝视角：这张卡交给 AI 经理人来选"), 4)
            return
        }
        if handleOverlayClick(g, p) { return }
        if g.wealthOpen {
            if wealthCloseRect.contains(p) || !wealthCardRect.contains(p) { g.closeWealth() }
            return
        }
        if rulesBtnRect.contains(p) {
            g.openRules()
            return
        }
        if statusRect.contains(p) {
            g.openWealth()
            return
        }
        if g.aiControl && buttons.contains(where: { $0.rect.contains(p) && $0.id != "pause" && $0.id != "area" }) {
            g.say(lz("🤖 上帝视角：AI 经理人在经营，你只能看"), 4)
            return
        }
        if let b = buttons.first(where: { $0.rect.contains(p) }) {
            pressedId = b.id
            pressedAt = Date()
            let shift = event.modifierFlags.contains(.shift)
            switch b.id {
            case "buy": g.buyLambs(shift ? 5 : 1)
            case "sell": if shift { g.sellAll() } else { g.sellOne() }
            case "shear": g.shearAll()
            case "hay": g.buyHay()
            case "wolf": g.driveWolf()
            case "biz": g.onOpenBiz?()
            case "bank": g.onOpenBank?()
            case "pause": g.onSettingAction?("pause", 0)
            case "area": g.onSettingAction?("select", 0)
            default: break
            }
            g.save()
            return
        }
        // 空白处（没有羊、狼、小动物）按住：拖动牧场窗口
        if !hitsSomething(g, p) {
            window?.performDrag(with: event)
            return
        }
        if g.aiControl { return }
        g.click(p)
    }

    override func rightMouseDown(with event: NSEvent) {
        guard let g = game, g.tutorialStep == nil, !g.rulesOpen, !g.wealthOpen, !g.mainOpen, !g.settingsOpen, !g.awayOpen, !g.aiControl else { return }
        let p = convert(event.locationInWindow, from: nil)
        guard let sh = g.sheepAt(Double(p.x), Double(p.y)) else { return }
        let menu = NSMenu()
        menu.autoenablesItems = false
        func item(_ title: String, _ sel: Selector, enabled: Bool = true) {
            let it = gameMenuItem(title, action: sel)
            it.target = self
            it.tag = sh.id
            it.isEnabled = enabled
            menu.addItem(it)
        }
        if sh.isAdult {
            item(lz("💰 卖掉这只（+{0}💰）", g.sellPrice(sh)), #selector(ctxSell(_:)))
        } else {
            item(lz("🐑 小羊还没长大，不能卖"), #selector(ctxPet(_:)), enabled: false)
        }
        item(lz("✂️ 剪毛（+{0}💰）", g.woolPrice), #selector(ctxShear(_:)), enabled: sh.woolReady)
        item(lz("❤️ 摸摸它"), #selector(ctxPet(_:)))
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    @objc func ctxSell(_ sender: NSMenuItem) { game?.sellOne(id: sender.tag); game?.save() }
    @objc func ctxShear(_ sender: NSMenuItem) { game?.shear(sender.tag); game?.sfx("Purr", 0.3); game?.save() }
    @objc func ctxPet(_ sender: NSMenuItem) { game?.pet(sender.tag) }

    // MARK: 天空颜色
    private static let skyKeys: [(h: CGFloat, bottom: [CGFloat], top: [CGFloat])] = [
        (0,    [0.10, 0.13, 0.28], [0.03, 0.05, 0.14]),
        (5.0,  [0.10, 0.13, 0.28], [0.03, 0.05, 0.14]),
        (6.0,  [0.98, 0.70, 0.52], [0.36, 0.44, 0.70]),
        (7.5,  [0.90, 0.96, 0.99], [0.52, 0.76, 0.96]),
        (16.8, [0.90, 0.96, 0.99], [0.52, 0.76, 0.96]),
        (17.9, [1.00, 0.62, 0.35], [0.55, 0.45, 0.70]),
        (18.9, [0.45, 0.30, 0.45], [0.12, 0.12, 0.30]),
        (19.8, [0.10, 0.13, 0.28], [0.03, 0.05, 0.14]),
        (24,   [0.10, 0.13, 0.28], [0.03, 0.05, 0.14]),
    ]

    private func skyColors(_ h: CGFloat, winter: Bool) -> (NSColor, NSColor) {
        let ks = PastureView.skyKeys
        var i = 0
        while i < ks.count - 2 && h >= ks[i + 1].h { i += 1 }
        let a = ks[i], b = ks[i + 1]
        let t = max(0, min(1, (h - a.h) / max(0.001, b.h - a.h)))
        func mix(_ x: [CGFloat], _ y: [CGFloat]) -> NSColor {
            var c: [CGFloat] = (0..<3).map { x[$0] + (y[$0] - x[$0]) * t }
            if winter { c = c.map { $0 * 0.82 + 0.13 } }
            return rgb(c[0], c[1], c[2])
        }
        return (mix(a.bottom, b.bottom), mix(a.top, b.top))
    }

    // MARK: 静态背景（尺寸或季节变化时重建）
    private func rebuild(_ season: Season) {
        let size = bounds.size
        cachedSize = size
        cachedSeason = season
        let pal = Palette.of(season)
        palette = pal
        let W = size.width, H = size.height, hy = H * CGFloat(Rule.horizon)
        var rng = SeededRNG(s: 20261130)

        landImage = rasterize(size) {
            var r = SeededRNG(s: 77)
            func hill(_ base: CGFloat, _ amp: CGFloat, _ f: CGFloat, _ ph: CGFloat, _ c: NSColor) {
                let p = NSBezierPath()
                p.move(to: NSPoint(x: 0, y: 0))
                var x: CGFloat = 0
                while x <= W + 4 {
                    p.line(to: NSPoint(x: x, y: base + amp * sin(x * f + ph) + amp * 0.45 * sin(x * f * 2.7 + ph * 1.9)))
                    x += 4
                }
                p.line(to: NSPoint(x: W + 4, y: 0))
                p.close()
                c.setFill()
                p.fill()
            }
            hill(hy + 10, 6, 0.011, 0.8, pal.hillFar)
            hill(hy + 3, 4, 0.019, 2.4, pal.hillNear)
            NSGradient(colors: [pal.grassNear, pal.grassFar])?.draw(in: NSRect(x: 0, y: 0, width: W, height: hy), angle: 90)
            for _ in 0..<Int(W * hy / 1400) {
                let x = r.next() * W, y = r.next() * hy, depth = y / hy
                let w = (28 + r.next() * 70) * (1 - depth * 0.6), h = w * (0.22 + 0.1 * (1 - depth))
                (r.next() < 0.5 ? pal.patchLight : pal.patchDark).setFill()
                NSBezierPath(ovalIn: NSRect(x: x - w / 2, y: y - h / 2, width: w, height: h)).fill()
            }
            var left: [NSPoint] = [], right: [NSPoint] = []
            for i in 0...40 {
                let t = CGFloat(i) / 40, y = t * hy
                let cx = W * (0.55 + 0.15 * sin(t * 3.4 + 0.6) * (1 - t))
                let half = (1 - t) * min(24, W * 0.05) + 1
                left.append(NSPoint(x: cx - half, y: y))
                right.append(NSPoint(x: cx + half, y: y))
            }
            let road = NSBezierPath()
            road.move(to: left[0])
            left.dropFirst().forEach { road.line(to: $0) }
            right.reversed().forEach { road.line(to: $0) }
            road.close()
            pal.road.setFill()
            road.fill()
            if !pal.flowers.isEmpty {
                for _ in 0..<Int(W * hy / 700 * pal.flowerDensity) {
                    let x = r.next() * W, y = r.next() * hy, depth = y / hy
                    let s = 0.8 + (1.0 + 1.6 * r.next()) * (1 - depth * 0.7)
                    pal.flowers[min(pal.flowers.count - 1, Int(r.next() * CGFloat(pal.flowers.count)))]
                        .withAlphaComponent(0.9).setFill()
                    NSBezierPath(ovalIn: NSRect(x: x - s, y: y - s, width: 2 * s, height: 2 * s)).fill()
                }
            }
            let wood = NSColor(calibratedRed: 0.52, green: 0.36, blue: 0.20, alpha: 0.95)
            wood.setFill(); wood.setStroke()
            for yRail in [CGFloat(8), 15] {
                let p = NSBezierPath()
                p.move(to: NSPoint(x: 0, y: yRail)); p.line(to: NSPoint(x: W, y: yRail))
                p.lineWidth = 2; p.stroke()
            }
            var px: CGFloat = 10
            while px < W {
                NSBezierPath(roundedRect: NSRect(x: px - 2, y: 3, width: 4, height: 17), xRadius: 1.5, yRadius: 1.5).fill()
                px += 30
            }
            for side in [CGFloat(7), W - 7] {
                let rail = NSBezierPath()
                rail.move(to: NSPoint(x: side, y: 10)); rail.line(to: NSPoint(x: side, y: hy - 2))
                rail.lineWidth = 1.5; rail.stroke()
                var y: CGFloat = 20
                while y < hy - 4 {
                    let k = 1 - 0.65 * y / hy
                    NSBezierPath(rect: NSRect(x: side - 1.5 * k, y: y, width: 3 * k, height: 14 * k)).fill()
                    y += 26 * k
                }
            }
            if season == .winter {
                NSColor(white: 1, alpha: 0.95).setFill()
                var sx: CGFloat = 10
                while sx < W {
                    NSBezierPath(ovalIn: NSRect(x: sx - 3.5, y: 18, width: 7, height: 4)).fill()
                    sx += 30
                }
                for yRail in [CGFloat(9.5), 16.5] {
                    NSBezierPath(rect: NSRect(x: 0, y: yRail, width: W, height: 1.2)).fill()
                }
                drawEmoji("⛄", at: NSPoint(x: W * 0.14, y: hy * 0.6), size: 20, flip: false)
            }
            return true
        }

        let n = min(700, max(30, Int(W * hy / 160 * pal.bladeDensity)))
        blades = (0..<n).map { _ in
            let y = pow(rng.next(), 1.5) * hy * 0.98
            let depth = y / hy
            return Blade(x: rng.next() * W, y: y, h: (5 + rng.next() * 9) * (1 - depth * 0.65),
                         lean: (rng.next() - 0.5) * 4, phase: rng.next() * 6.283, shade: min(2, Int(rng.next() * 3)))
        }
        frontBlades = (0..<max(8, Int(W / 5 * pal.bladeDensity))).map { _ in
            Blade(x: rng.next() * W, y: rng.next() * 6, h: 12 + rng.next() * 14,
                  lean: (rng.next() - 0.5) * 5, phase: rng.next() * 6.283, shade: min(1, Int(rng.next() * 2)))
        }
        // 远处的草叶几乎看不出摆动：直接画进背景位图，每帧只动近处的草
        let staticBlades = blades.filter { $0.y > hy * 0.32 }
        blades = blades.filter { $0.y <= hy * 0.32 }
        if let base = landImage {
            landImage = rasterize(size) {
                base.draw(in: NSRect(origin: .zero, size: size), from: .zero, operation: .sourceOver, fraction: 1)
                strokeBlades(staticBlades, t: 0, gust: 0.6, alpha: 0.9, width: 1.2)
                return true
            }
        }
        clouds = (0..<3).map { i in
            Cloud(x0: rng.next() * W, y: hy + (H - hy) * (0.45 + rng.next() * 0.35),
                  w: 26 + rng.next() * 24, speed: 3 + rng.next() * 4 + CGFloat(i))
        }
        stars = (0..<max(12, Int(W * (H - hy) / 450))).map { _ in
            Star(x: rng.next() * W, y: hy + 20 + rng.next() * max(2, H - hy - 22),
                 r: 0.5 + rng.next() * 1.1, phase: rng.next() * 6.283)
        }
        let count: Int
        switch season {
        case .spring: count = 16
        case .summer: count = 14
        case .autumn: count = 12
        case .winter: count = min(160, max(40, Int(W * H / 1500)))
        }
        motes = (0..<count).map { _ in
            let r1 = rng.next(), r2 = rng.next()
            let speed: CGFloat, size: CGFloat
            switch season {
            case .spring: speed = 8 + 6 * r1; size = 2.2 + 1.2 * r2
            case .summer: speed = 0; size = 1
            case .autumn: speed = 14 + 10 * r1; size = 8 + 4 * r2
            case .winter: speed = 10 + 16 * r1; size = 0.8 + 1.6 * r2
            }
            return Mote(x0: rng.next() * W, off: rng.next(), speed: speed, phase: rng.next() * 6.283,
                        size: size, c: Int(rng.next() * 3))
        }
    }

    private func strokeBlades(_ list: [Blade], t: CGFloat, gust: CGFloat, alpha: CGFloat, width: CGFloat) {
        let cols = palette.blades
        let paths = cols.map { _ in NSBezierPath() }
        for b in list {
            let sway = (sin(t * 1.7 - b.x * 0.035 + b.phase) * 2.0 + 1.6) * gust * (b.h / 12)
            let dx = b.lean + sway
            let p = paths[min(b.shade, paths.count - 1)]
            p.move(to: NSPoint(x: b.x, y: b.y))
            p.curve(to: NSPoint(x: b.x + dx, y: b.y + b.h),
                    controlPoint1: NSPoint(x: b.x, y: b.y + b.h * 0.45),
                    controlPoint2: NSPoint(x: b.x + dx * 0.5, y: b.y + b.h * 0.85))
        }
        for (i, p) in paths.enumerated() {
            p.lineWidth = width
            p.lineCapStyle = .round
            cols[i].withAlphaComponent(alpha).setStroke()
            p.stroke()
        }
    }

    private func fallY(_ m: Mote, _ t: CGFloat, _ H: CGFloat) -> CGFloat {
        H + 6 - (t * m.speed + m.off * (H + 12)).truncatingRemainder(dividingBy: H + 12)
    }

    private func drawMotes(_ season: Season, t: CGFloat, night: CGFloat, W: CGFloat, H: CGFloat, hy: CGFloat) {
        let fade = 1 - 0.4 * night
        switch season {
        case .spring:
            let pinks = [rgb(1, 0.75, 0.85), rgb(1, 0.88, 0.93), rgb(1, 0.66, 0.80)]
            for m in motes {
                let y = fallY(m, t, H)
                let x = (m.x0 + t * 5 + sin(t * 0.9 + m.phase) * 12).truncatingRemainder(dividingBy: W + 10) - 5
                pinks[m.c % 3].withAlphaComponent(0.9 * fade).setFill()
                NSBezierPath(ovalIn: NSRect(x: x, y: y, width: m.size * 1.6, height: m.size)).fill()
            }
        case .summer:
            if night > 0.2 {
                for m in motes {
                    let x = m.x0 + sin(t * 0.45 + m.phase) * 22
                    let y = 14 + m.off * hy * 0.85 + sin(t * 0.6 + m.phase * 1.7) * 10
                    let al = night * max(0, sin(t * 2.2 + m.phase))
                    rgb(1, 0.95, 0.45, al * 0.3).setFill()
                    NSBezierPath(ovalIn: NSRect(x: x - 4, y: y - 4, width: 8, height: 8)).fill()
                    rgb(1, 1, 0.65, al).setFill()
                    NSBezierPath(ovalIn: NSRect(x: x - 1.4, y: y - 1.4, width: 2.8, height: 2.8)).fill()
                }
            }
        case .autumn:
            let leaves = ["🍂", "🍁", "🍂"]
            for m in motes {
                let y = fallY(m, t, H)
                let x = (m.x0 + t * 6 + sin(t * 1.1 + m.phase) * 18).truncatingRemainder(dividingBy: W + 10) - 5
                drawEmoji(leaves[m.c % 3], at: NSPoint(x: x, y: y), size: m.size,
                          flip: sin(t * 1.5 + m.phase) > 0, alpha: 0.95 * fade)
            }
        case .winter:
            NSColor(white: 1, alpha: 0.92).setFill()
            for m in motes {
                let y = fallY(m, t, H)
                let x = (m.x0 + t * 2 + sin(t * 0.7 + m.phase) * 8).truncatingRemainder(dividingBy: W + 6) - 3
                NSBezierPath(ovalIn: NSRect(x: x - m.size, y: y - m.size, width: 2 * m.size, height: 2 * m.size)).fill()
            }
        }
    }

    /// 天上的鸟群（人字形，会扇翅膀）
    private func drawBirds(t: CGFloat, W: CGFloat, H: CGFloat, hy: CGFloat, count: Int, night: CGFloat) {
        guard night < 0.6, H - hy > 18 else { return }
        NSColor(white: 0.15, alpha: 0.75 * (1 - night)).setStroke()
        for k in 0..<count {
            let period: CGFloat = 38 + CGFloat(k) * 11
            let raw = t + CGFloat(k) * 17
            let cycle = floor(raw / period)
            let ph = raw - cycle * period
            let dur: CGFloat = 16
            guard ph < dur else { continue }
            let dirRight = Int(cycle + CGFloat(k)) % 2 == 0
            let prog = ph / dur
            let baseX = dirRight ? -30 + (W + 60) * prog : W + 30 - (W + 60) * prog
            let r = abs(sin(cycle * 12.9898 + CGFloat(k) * 4.1))
            let baseY = hy + 12 + max(0, H - hy - 24) * (0.25 + 0.6 * r)
            let n = 3 + (k % 3)
            for j in 0..<n {
                let off = CGFloat(j)
                let bx = baseX - (dirRight ? 1 : -1) * off * 9
                let by = baseY + (j % 2 == 0 ? 1 : -1) * off * 3
                let flap = sin(t * 9 + off * 1.3) * 2.2
                let s: CGFloat = 4
                let p = NSBezierPath()
                p.move(to: NSPoint(x: bx - s, y: by + 1.5 + flap))
                p.curve(to: NSPoint(x: bx, y: by), controlPoint1: NSPoint(x: bx - s * 0.5, y: by + 2 + flap),
                        controlPoint2: NSPoint(x: bx - 1, y: by + 1))
                p.curve(to: NSPoint(x: bx + s, y: by + 1.5 + flap), controlPoint1: NSPoint(x: bx + 1, y: by + 1),
                        controlPoint2: NSPoint(x: bx + s * 0.5, y: by + 2 + flap))
                p.lineWidth = 1.3
                p.stroke()
            }
        }
    }

    // MARK: 主绘制
    override func draw(_ dirtyRect: NSRect) {
        guard let g = game else { return }
        let now = Date()
        let dtv = min(0.5, now.timeIntervalSince(lastDraw))
        lastDraw = now
        let season = g.currentSeason
        if cachedSize != bounds.size || cachedSeason != season { rebuild(season) }
        let W = bounds.width, H = bounds.height, hy = H * CGFloat(Rule.horizon)
        let a = CGFloat(g.s.fieldAlpha)
        let t = CGFloat(now.timeIntervalSince(born))
        let hour = g.currentHour
        let h = CGFloat(hour)
        let night = CGFloat(DayCycle.night(hour))
        let glow = CGFloat(min(1, DayCycle.glow(hour)))
        let gust: CGFloat = (season == .winter ? 0.35 : 0.55) + 0.45 * sin(t * 0.33)
        let threat = CGFloat(g.wolfThreat)
        let lurking = !g.wolfActive && threat > 0.6 && !g.s.sheep.isEmpty
        let lurkN = lurking ? min(4, 1 + Int((threat - 0.6) / 0.1)) : 0
        let lurkX: [CGFloat] = [0.2, 0.8, 0.36, 0.64]
        func lurk(_ k: Int) -> (CGFloat, Bool) {
            let ph = t * 0.35 + CGFloat(k) * 1.7
            return (W * lurkX[k] + sin(ph) * 26, cos(ph) > 0)
        }
        var wolfEyePt: NSPoint?

        NSGraphicsContext.saveGraphicsState()
        let frame = NSBezierPath(roundedRect: bounds.insetBy(dx: 2, dy: 2), xRadius: 14, yRadius: 14)
        frame.addClip()
        let ctx = NSGraphicsContext.current?.cgContext

        // ① 天空 + 远景 + 草地（受「草原浓度」影响）
        let layered = a < 0.999   // 只有调低「草原浓度」时才需要整层透明（很耗性能）
        if layered {
            ctx?.saveGState()
            ctx?.setAlpha(a)
            ctx?.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        let (skyLow, skyHigh) = skyColors(h, winter: season == .winter)
        NSGradient(colors: [skyLow, skyHigh])?.draw(in: NSRect(x: 0, y: hy - 10, width: W, height: H - hy + 10), angle: 90)
        if h > 5.4 && h < 18.9 {
            let p = (h - 5.4) / 13.5
            let sx = W * (0.08 + 0.84 * p), sy = hy - 6 + (H - hy) * 0.85 * sin(.pi * p)
            for (r, al) in [(CGFloat(22), CGFloat(0.12)), (14, 0.25), (8, 0.95)] {
                rgb(1, 0.92 - 0.3 * glow, 0.55 - 0.3 * glow, al).setFill()
                NSBezierPath(ovalIn: NSRect(x: sx - r, y: sy - r, width: 2 * r, height: 2 * r)).fill()
            }
        }
        let shade = 1 - 0.45 * night
        rgb(shade, shade, min(1, shade + 0.08), 0.85 - 0.35 * night).setFill()
        for c in clouds {
            let span = W + c.w * 2
            let x = (c.x0 + t * c.speed).truncatingRemainder(dividingBy: span) - c.w
            for (dx, dy, s) in [(CGFloat(0), CGFloat(0), CGFloat(1)), (0.3, 0.25, 0.7), (-0.3, 0.1, 0.6)] {
                let w = c.w * s, ch = c.w * 0.42 * s
                NSBezierPath(ovalIn: NSRect(x: x + dx * c.w - w / 2, y: c.y + dy * c.w * 0.4 - ch / 2, width: w, height: ch)).fill()
            }
        }
        drawBirds(t: t, W: W, H: H, hy: hy, count: season == .winter ? 1 : 3, night: night)
        // 狼群在远山后面来回踱步（被山挡住半个身子）
        for k in 0..<lurkN {
            let lp = lurk(k)
            drawWolf(at: NSPoint(x: lp.0, y: hy + 7), size: 20, faceRight: lp.1, phase: t * 6, amp: 0.3, lift: 0.05, shadow: false)
        }
        landImage?.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1)
        strokeBlades(blades, t: t, gust: gust, alpha: 0.9, width: 1.2)
        if layered {
            ctx?.endTransparencyLayer()
            ctx?.restoreGState()
        }

        // ② 地面上的动物
        for c in g.critters where c.kind == .eagle {
            let sh = CGFloat(max(0.3, 1 - (c.y - g.hy * 0.3) / max(1, g.H)))
            NSColor(white: 0, alpha: 0.12 * sh).setFill()
            NSBezierPath(ovalIn: NSRect(x: c.x - 10, y: hy * 0.3 - 3, width: 20, height: 6)).fill()
        }
        for c in g.critters where c.kind == .mouse {
            let bounce: CGFloat = c.state == 0 ? abs(sin(t * 20 + CGFloat(c.id))) * 1.5 : 0
            drawMouseArt(at: NSPoint(x: c.x, y: c.y - 5 + Double(bounce)), size: 18, faceRight: c.vx > 0,
                         phase: c.state == 0 ? t * 12 + CGFloat(c.id) : CGFloat(c.id))
        }

        for d in g.drops {
            let age = now.timeIntervalSince(d.born)
            let fade = CGFloat(age > 570 ? max(0, (600 - age) / 30) : 1)
            let bob = sin(t * 2.2 + CGFloat(d.id)) * 2
            rgb(1, 0.95, 0.5, 0.28 * fade).setFill()
            NSBezierPath(ovalIn: NSRect(x: d.x - 11, y: d.y - 9, width: 22, height: 12)).fill()
            drawEmoji(d.emoji, at: NSPoint(x: d.x, y: d.y + Double(bob)), size: 15, flip: false, alpha: fade)
            if sin(t * 3 + CGFloat(d.id)) > 0.8 {
                drawEmoji("✨", at: NSPoint(x: d.x + 8, y: d.y + 10), size: 8, flip: false, alpha: fade)
            }
        }
        if g.s.perks.contains("dog") {
            let dp = NSPoint(x: W * 0.42, y: 27)
            let bark = g.wolfActive && sin(t * 8) > 0.55
            drawDogArt(at: NSPoint(x: dp.x, y: dp.y + (bark ? 3 : 0)), size: 30,
                       faceRight: g.wolfActive ? g.wolfX > Double(dp.x) : true, phase: t * 4, run: false)
            if bark { drawText(lz("汪！"), center: NSPoint(x: dp.x + 12, y: dp.y + 34), size: 11, color: .white) }
        }
        let maxY = CGFloat(Rule.horizon)
        var sleepers: [NSPoint] = []
        let moms = Set(g.breedStatus == .ok ? g.motherIds : [])
        let breedP = g.breedProgress
        for sh in g.s.sheep.sorted(by: { $0.y > $1.y }) {
            let (dx, dy) = g.pos(sh)
            let size = CGFloat(g.sheepSize(sh))
            let mo = g.motion[sh.id]
            let hopT = now.timeIntervalSince(mo?.hopStart ?? .distantPast)
            let hop: CGFloat = hopT < 0.6 ? CGFloat(sin(Double.pi * hopT / 0.6)) * 9 : 0
            let c = NSPoint(x: dx, y: dy)
            _ = maxY
            // 手绘羊：走路迈腿、停下低头吃草、夜里趴着睡；毛长满了会更蓬，刚剪过的偏粉
            let speed = mo.map { abs($0.vx) + abs($0.vy) } ?? 0
            let moving = speed > 1
            var pose = 0
            if night > 0.7 && !moving {
                pose = 3
            } else if moving {
                pose = 1
            } else if sin(t * 0.45 + CGFloat(sh.id) * 1.7) > 0.15 {
                pose = 2
            }
            let woolB = !sh.isAdult ? 1 : (sh.woolReady ? 2 : (sh.wool < 0.34 ? 0 : 1))
            let artS = size / (sh.woolReady ? 1.12 : 1) * 1.18
            drawSheepArt(ground: NSPoint(x: c.x, y: c.y - size * 0.42), size: artS, faceRight: mo?.faceRight ?? false,
                         wool: woolB, lamb: !sh.isAdult, pose: pose, phase: t * (5 + CGFloat(min(speed, 60)) * 0.15) + CGFloat(sh.id), hop: hop)
            var badge: String?
            if g.fxKind == "plague" && now < g.fxUntil && sh.id % 3 == 0 {
                badge = "🤒"
            } else if let m = mo, m.alarmUntil > now {
                badge = "❗"
            } else if g.hungry && Int(t + CGFloat(sh.id)) % 3 == 0 {
                badge = "😣"
            } else if moms.contains(sh.id) && breedP > 0.6 {
                badge = "💕"
            } else if sh.woolReady && sin(t * 3 + CGFloat(sh.id)) > -0.3 {
                badge = "✂️"
            }
            if let b = badge {
                drawEmoji(b, at: NSPoint(x: c.x + size * 0.3, y: c.y + hop + size * 0.58), size: 12, flip: false)
            }
            if night > 0.7, let m = mo, abs(m.vx) + abs(m.vy) < 0.5 {
                sleepers.append(NSPoint(x: c.x + size * 0.45, y: c.y + size * 0.5))
            }
        }
        if g.wolfActive {
            let wS: CGFloat = 42
            let age = now.timeIntervalSince(g.wolfSpawnedAt)
            let howl = CGFloat(max(0, min(1, (1.8 - age) / 0.3)) * min(1, age / 0.25))   // 刚出场先仰头嚎叫
            let lift: CGFloat = -0.10 + 0.6 * howl
            let origin = NSPoint(x: g.wolfX, y: g.wolfY - Double(wS * 0.42))
            drawWolf(at: origin, size: wS, faceRight: g.wolfFaceRight, phase: g.wolfMoving ? t * 9 : 0,
                     amp: g.wolfMoving ? 0.35 : 0.04, lift: lift)
            wolfEyePt = wolfEye(at: origin, size: wS, faceRight: g.wolfFaceRight, lift: lift)
            let left = max(0, Int(g.wolfDeadline.timeIntervalSinceNow))
            drawText(g.wolfOverdue ? lz("🍖 吃羊中") : "⏳ \(left / 60):" + String(format: "%02d", left % 60), center: NSPoint(x: g.wolfX, y: g.wolfY + 30),
                     size: 11, color: .systemRed)
        }
        for l in g.leavers {
            let age = now.timeIntervalSince(l.born)
            let hop: CGFloat = l.hop ? CGFloat(abs(sin(age * 12))) * 5 : 0
            let p = NSPoint(x: l.x, y: l.y + Double(hop))
            if let tr = l.trail {
                drawEmoji(tr, at: NSPoint(x: p.x - (l.vx > 0 ? 1 : -1) * CGFloat(l.size) * 0.7, y: p.y - 4),
                          size: CGFloat(l.size) * 0.5, flip: l.vx > 0, alpha: 0.8)
            }
            if l.emoji == "🐺" {
                let wS = CGFloat(l.size) * 1.4
                let o = NSPoint(x: p.x, y: p.y - wS * 0.42)
                let wl: CGFloat = l.rider != nil ? 0.05 : -0.05
                drawWolf(at: o, size: wS, faceRight: l.vx > 0, phase: CGFloat(age) * 16, amp: 0.55, lift: wl)
                if l.rider != nil {
                    let m = wolfMouth(at: o, size: wS, faceRight: l.vx > 0, lift: wl)
                    drawSheepArt(ground: NSPoint(x: m.x, y: m.y - 13), size: 17, faceRight: l.vx > 0, wool: 1, lamb: true,
                                 pose: 0, shadow: false)
                }
                continue
            }
            switch l.emoji {
            case "🐑":
                drawSheepArt(ground: NSPoint(x: l.x, y: l.y - l.size * 0.42), size: CGFloat(l.size) * 1.12, faceRight: l.vx > 0,
                             wool: 1, lamb: l.size < 21, pose: 1, phase: CGFloat(age) * 16, hop: hop)
            case "🐕":
                drawDogArt(at: NSPoint(x: p.x, y: CGFloat(l.y) - 12 + hop), size: CGFloat(l.size) * 1.5, faceRight: l.vx > 0,
                           phase: CGFloat(age) * 18, run: true)
            case "🦅":
                if l.rider != nil {
                    drawSheepArt(ground: NSPoint(x: p.x, y: p.y + CGFloat(l.riderDY) - 10), size: 16, faceRight: l.vx > 0, wool: 1,
                                 lamb: true, pose: 0, shadow: false)
                }
                drawEagleArt(at: p, size: CGFloat(l.size) * 1.6, faceRight: l.vx > 0, flap: sin(CGFloat(age) * 11))
            default:
                drawEmoji(l.emoji, at: p, size: CGFloat(l.size), flip: l.vx > 0)
                if let r = l.rider { drawEmoji(r, at: NSPoint(x: p.x, y: p.y + 12), size: 15, flip: l.vx > 0) }
            }
        }
        for c in g.critters where c.kind == .butterfly {
            let flap = 0.45 + 0.55 * abs(sin(t * 14 + CGFloat(c.id)))
            drawButterflyArt(at: NSPoint(x: c.x, y: c.y + Double(sin(t * 6 + CGFloat(c.id)) * 3)), size: 15, flap: flap,
                             variant: c.id)
        }
        for c in g.critters where c.kind == .eagle {
            drawEagleArt(at: NSPoint(x: c.x, y: c.y), size: 36, faceRight: c.vx > 0,
                         flap: c.state == 1 ? 0.3 : 0.5 + 0.5 * sin(t * 5 + CGFloat(c.id)))
        }
        strokeBlades(frontBlades, t: t, gust: gust, alpha: a, width: 1.6)

        // ③ 昼夜光照
        let k = 0.4 + 0.6 * a
        if night > 0.01 {
            rgb(0.04, 0.06, 0.20, 0.5 * night * k).setFill()
            bounds.fill(using: .sourceOver)
        }
        if glow > 0.01 {
            rgb(1, 0.5, 0.2, 0.12 * glow * k).setFill()
            bounds.fill(using: .sourceOver)
        }

        // ④ 星星、月亮、夜里狼的眼睛、季节飘落物、睡觉的羊
        if night > 0.05 {
            for st in stars {
                let tw = 0.55 + 0.45 * sin(t * 2 + st.phase)
                rgb(1, 1, 0.9, night * a * tw).setFill()
                NSBezierPath(ovalIn: NSRect(x: st.x - st.r, y: st.y - st.r, width: 2 * st.r, height: 2 * st.r)).fill()
            }
            let hh = h < 12 ? h + 24 : h
            if hh > 18.3 && hh < 30.2 {
                let p = (hh - 18.3) / 11.9
                let mx = W * (0.1 + 0.8 * p)
                let my = min(H - 10, max(hy + 14, hy + 4 + (H - hy) * 0.8 * sin(.pi * p)))
                drawEmoji("🌙", at: NSPoint(x: mx, y: my), size: 16, flip: false, alpha: night * max(a, 0.6))
            }
        }
        if night >= 0.35 {   // 夜里只看得见狼的眼睛在发光
            for kk in 0..<lurkN {
                let lp = lurk(kk)
                let e = wolfEye(at: NSPoint(x: lp.0, y: hy + 7), size: 20, faceRight: lp.1, lift: 0.05)
                rgb(1, 0.9, 0.2, 0.35 * night).setFill()
                NSBezierPath(ovalIn: NSRect(x: e.x - 3.5, y: e.y - 3.5, width: 7, height: 7)).fill()
                rgb(1, 0.95, 0.4, night).setFill()
                NSBezierPath(ovalIn: NSRect(x: e.x - 1.4, y: e.y - 1.4, width: 2.8, height: 2.8)).fill()
            }
            if let e = wolfEyePt {
                rgb(1, 0.9, 0.2, 0.4 * night).setFill()
                NSBezierPath(ovalIn: NSRect(x: e.x - 6, y: e.y - 6, width: 12, height: 12)).fill()
                rgb(1, 0.95, 0.4, night).setFill()
                NSBezierPath(ovalIn: NSRect(x: e.x - 2, y: e.y - 2, width: 4, height: 4)).fill()
            }
        }
        drawMotes(season, t: t, night: night, W: W, H: H, hy: hy)
        drawDisasterFX(g, t: t, W: W, H: H, hy: hy)
        for (i, p) in sleepers.enumerated() {
            drawEmoji("💤", at: NSPoint(x: p.x, y: p.y + 2 * sin(t * 1.5 + CGFloat(i))), size: 9, flip: false)
        }

        // ⑤ 粒子特效与飘字
        for p in g.particles {
            let age = now.timeIntervalSince(p.born)
            if age < 0 { continue }
            let kk = age / p.life
            let al = CGFloat(kk > 0.7 ? max(0, (1 - kk) / 0.3) : 1)
            var x = p.x, y = p.y
            if p.homing {
                let e = min(1, kk)
                let ee = e * e * (3 - 2 * e)
                x = p.sx + (p.tx - p.sx) * ee
                y = p.sy + (p.ty - p.sy) * ee + sin(Double.pi * ee) * 50
            }
            if let e = p.emoji {
                if e == "🪙" {
                    drawCoinArt(NSPoint(x: x, y: y), size: CGFloat(p.size) * 1.05, alpha: p.homing ? 1 : al)
                } else {
                    drawEmoji(e, at: NSPoint(x: x, y: y), size: CGFloat(p.size), flip: false, alpha: p.homing ? 1 : al)
                }
            } else if let c = p.color {
                c.withAlphaComponent(al).setFill()
                let w = CGFloat(p.size)
                if p.spin != 0 {
                    let hh = w * 0.5 * CGFloat(abs(cos(p.angle))) + 1
                    NSBezierPath(rect: NSRect(x: CGFloat(x) - w / 2, y: CGFloat(y) - hh / 2, width: w, height: hh)).fill()
                } else {
                    NSBezierPath(ovalIn: NSRect(x: CGFloat(x) - w / 2, y: CGFloat(y) - w / 2, width: w, height: w)).fill()
                }
            }
        }
        for f in g.floats {
            let age = now.timeIntervalSince(f.born)
            let kk = age / f.life
            let al = CGFloat(kk > 0.6 ? max(0, (1 - kk) / 0.4) : 1)
            let sc = CGFloat(age < 0.15 ? 0.6 + age / 0.15 * 0.6 : (age < 0.3 ? 1.2 - (age - 0.15) / 0.15 * 0.2 : 1))
            let fx = min(max(CGFloat(f.x), 50), W - 50)
            drawText(f.text, center: NSPoint(x: fx, y: CGFloat(f.y) + 28 * CGFloat(min(1, kk * 1.2))),
                     size: CGFloat(f.size), color: f.color, alpha: al, scale: sc)
        }
        NSGraphicsContext.restoreGraphicsState()

        // 狼来了：整个画面泛红闪烁 + 四周红色警示边 + 警告条
        if g.wolfActive {
            let pulse = 0.5 + 0.5 * sin(t * 6)
            NSGraphicsContext.saveGraphicsState()
            frame.addClip()
            rgb(0.9, 0.05, 0.05, (g.wolfOverdue ? 0.2 : 0.1) + 0.12 * pulse).setFill()
            bounds.fill(using: .sourceOver)
            for i in 0..<6 {   // 向内渐淡的红边
                let inset = CGFloat(3 + i * 4)
                rgb(0.95, 0.1, 0.1, (0.55 - CGFloat(i) * 0.09) * (0.6 + 0.4 * pulse)).setStroke()
                let vb = NSBezierPath(roundedRect: bounds.insetBy(dx: inset, dy: inset), xRadius: 12, yRadius: 12)
                vb.lineWidth = 4
                vb.stroke()
            }
            NSGraphicsContext.restoreGraphicsState()
            let left = max(0, Int(g.wolfDeadline.timeIntervalSinceNow))
            drawText(g.wolfOverdue ? lz("😱 狼在吃羊！已被拖走 {0} 只，快赶狼", g.wolfBites) : lz("⚠️ 狼来了！{0} 秒内赶走它", left), center: NSPoint(x: W / 2, y: hy * 0.62),
                     size: 16, color: rgb(1, 0.25, 0.2), alpha: 0.75 + 0.25 * CGFloat(pulse), scale: 1 + 0.04 * CGFloat(pulse))
        }
        if now < g.goodFlashUntil {   // 赶跑狼：绿色闪光
            let k = CGFloat(g.goodFlashUntil.timeIntervalSince(now) / 0.7)
            NSGraphicsContext.saveGraphicsState()
            frame.addClip()
            rgb(0.4, 1, 0.4, 0.25 * k).setFill()
            bounds.fill(using: .sourceOver)
            NSGraphicsContext.restoreGraphicsState()
        }
        inkStroke(frame, PastureUI.ink.withAlphaComponent(max(a, 0.56)), 2)
        let trim = NSBezierPath(roundedRect: bounds.insetBy(dx: 4, dy: 4), xRadius: 12, yRadius: 12)
        inkStroke(trim, PastureUI.cream.withAlphaComponent(0.49 * max(a, 0.5)), 0.8)

        // ⑥ 游戏界面
        drawButtons(g, now: now, t: t)
        drawBizIcons(g, t: t)
        drawStatusPanel(g, hour: hour, season: season, dt: dtv, now: now, lurking: lurking)
        drawPausedCard(g)
        drawMainTracker(g, t: t)
        drawCoinPanel(g, dt: dtv, now: now)
        drawRulesButton(g, t: t)
        drawGuideButton(g, t: t)
        drawSettingsButton(g, t: t)
        drawHideButton(g, t: t)
        drawAwayButton(g, t: t)
        drawFinancePanel(g, t: t)
        drawDebtTag(g, t: t)
        drawDragGrip(g)
        drawTicker(g, t: t)
        let aiOff: CGFloat = g.aiControl ? 26 : 0
        drawAIBadge(g, t: t)
        if g.marketOpen {
            let left = Int(ceil(g.marketUntil.timeIntervalSinceNow / 60))
            pill(lz("🛒 集市营业中 卖价 ×1.5 · 还剩 {0} 分钟", left), fontSize: 11, anchor: NSPoint(x: W / 2, y: H - 30 - aiOff),
                 centered: true, tint: rgb(1, 0.6, 0.2, 0.92), textColor: .white)
        }
        if g.snapshotting { return }   // 分享截图：不画弹窗和提示
        if now < g.bubbleUntil, !g.bubble.isEmpty {
            pill(g.bubble, fontSize: 12.5, anchor: NSPoint(x: W / 2, y: H - (g.marketOpen ? 56 : 34) - aiOff), centered: true)
        }
        drawHover(g)
        drawChoice(g, t: t)
        drawBanner(g, now: now)
        if g.rulesOpen { drawRules(g) }
        if g.mainOpen { drawMainQuest(g, t: t) }
        if g.settingsOpen { drawSettings(g, t: t) }
        if g.awayOpen { drawAway(g, t: t) }
        drawAlertPanel(g)
        if let step = g.tutorialStep { drawTutorial(g, step: step) }
    }

    // MARK: 游戏 UI 组件
    func panel(_ r: NSRect, radius: CGFloat = 10) {
        woodPanel(r, radius: radius)
    }

    /// 左上角：季节时钟表盘 + 称号 + 财富进度条
    private func drawStatusPanel(_ g: Game, hour: Double, season: Season, dt: Double, now: Date, lurking: Bool) {
        let H = bounds.height
        let d: CGFloat = 46
        let dial = NSRect(x: 10, y: H - d - 10, width: d, height: d)
        let trackerShift: CGFloat = HUD.trackerH + 6
        let pw = HUD.statusPW(bounds.width)
        panel(NSRect(x: dial.midX, y: dial.minY + 3, width: pw + d / 2, height: d - 6), radius: 9)

        // 角色头像：新设计的小羊图标（和应用图标、藏起来时的小图标是同一只羊）+ 季节贴纸
        let circle = NSBezierPath(ovalIn: dial)
        if let av = AppArt.avatar(d) {
            av.draw(in: dial, from: .zero, operation: .sourceOver, fraction: 1)
            // 夜里头像稍微暗一点，还能看出现在是白天还是晚上
            let night = hour < 6 || hour >= 19
            let dusk = (hour >= 17 && hour < 19) || (hour >= 5 && hour < 7)
            if night || dusk {
                NSGraphicsContext.saveGraphicsState()
                circle.addClip()
                rgb(0.10, 0.12, 0.30, night ? 0.30 : 0.14).setFill()
                dial.fill(using: .sourceOver)
                NSGraphicsContext.restoreGraphicsState()
            }
        } else {
            // 找不到应用图标时：退回原来的天色表盘
            let (lo, hi) = skyColors(CGFloat(hour), winter: season == .winter)
            NSGradient(colors: [lo, hi])?.draw(in: circle, angle: 90)
            NSGraphicsContext.saveGraphicsState()
            circle.addClip()
            Palette.of(season).grassNear.setFill()
            NSBezierPath(rect: NSRect(x: dial.minX, y: dial.minY, width: d, height: d * 0.32)).fill()
            let isDay = hour >= 6 && hour < 18
            let p = isDay ? (hour - 6) / 12 : ((hour < 6 ? hour + 24 : hour) - 18) / 12
            let ang = Double.pi * (1 - p)
            let orb = NSPoint(x: dial.midX + CGFloat(cos(ang)) * d * 0.33, y: dial.minY + d * 0.32 + CGFloat(sin(ang)) * d * 0.42)
            drawEmoji(isDay ? "☀️" : "🌙", at: orb, size: 13, flip: false)
            NSGraphicsContext.restoreGraphicsState()
        }
        inkStroke(circle, inkBrown, 1.75)
        PastureUI.honey.setStroke()
        let inner = NSBezierPath(ovalIn: dial.insetBy(dx: 2.5, dy: 2.5))
        inner.lineWidth = 1.4
        inner.stroke()
        // 季节贴纸
        let badge = NSRect(x: dial.maxX - 15, y: dial.minY - 3, width: 19, height: 19)
        PastureUI.paper.setFill()
        NSBezierPath(ovalIn: badge).fill()
        inkStroke(NSBezierPath(ovalIn: badge), inkBrown, 1.4)
        drawEmoji(season.icon, at: NSPoint(x: badge.midX, y: badge.midY), size: 11, flip: false)

        // 文字和进度条：右边给房子留出位置，文字放不下就缩小或截断
        let tx = dial.maxX + 8
        statusRect = NSRect(x: dial.minX, y: dial.minY, width: d / 2 + pw + d / 2, height: d)
        let textW = statusRect.maxX - 28 - tx
        let y1 = dial.minY + 25
        drawEmoji("🏅", at: NSPoint(x: tx + 6, y: hudMid(y1, gameFont(12, .heavy))), size: 12, flip: false)
        hudText(g.title, x: tx + 15, y: y1, maxW: textW - 15, size: 12, color: gold) { gameFont($0, .heavy) }
        let bar = NSRect(x: tx, y: dial.minY + 17, width: textW, height: 6)
        rgb(0, 0, 0, 0.45).setFill()
        NSBezierPath(roundedRect: bar, xRadius: 3, yRadius: 3).fill()
        let prog = CGFloat(g.titleProgress)
        if prog > 0 {
            let fill = NSRect(x: bar.minX, y: bar.minY, width: max(6, bar.width * prog), height: bar.height)
            NSGradient(colors: [rgb(1, 0.9, 0.4), rgb(1, 0.6, 0.1)])?.draw(in: NSBezierPath(roundedRect: fill, xRadius: 3, yRadius: 3), angle: 0)
        }
        inkBarOutline(bar, dark: true)
        let timeStr = lz("{0}天 · {1} {2}", season.name, DayCycle.name(hour), DayCycle.clock(hour))
        hudText(timeStr, x: tx, y: dial.minY + 3, maxW: textW, size: 10, color: NSColor(white: 1, alpha: 0.9)) { gameMono($0, .semibold) }
        drawEmoji(g.home.house, at: NSPoint(x: statusRect.maxX - 15, y: dial.minY + 20), size: 14, flip: false)

        if drawAlertPill(g, anchor: NSPoint(x: 10, y: dial.minY - 22 - trackerShift)) {
            // ⚠️ 警报：点开能看全部原因
        } else if g.droughtActive {
            pill(lz("☀️ 旱灾中：羊只长一半、不长毛、要吃草料"), fontSize: 10, anchor: NSPoint(x: 10, y: dial.minY - 22 - trackerShift), centered: false,
                 tint: rgb(0.85, 0.55, 0.1, 0.9), textColor: .white)
        } else if lurking {
            pill(lz("🐺👀 狼群在附近徘徊…"), fontSize: 10, anchor: NSPoint(x: 10, y: dial.minY - 22 - trackerShift), centered: false,
                 tint: rgb(0.75, 0.12, 0.1, 0.85), textColor: .white)
        } else if g.breedStatus == .ok {
            pill(lz("💕 {0} 对羊爸妈 · {1} 分钟后生小羊", g.breedPairs, g.breedMinutesLeft), fontSize: 10,
                 anchor: NSPoint(x: 10, y: dial.minY - 22 - trackerShift), centered: false, tint: rgb(0.92, 0.42, 0.6, 0.88), textColor: .white)
        } else if g.breedStatus == .full {
            pill(lz("🚫 牧场满了，暂停繁殖"), fontSize: 10, anchor: NSPoint(x: 10, y: dial.minY - 22 - trackerShift), centered: false,
                 tint: rgb(0.35, 0.35, 0.35, 0.85), textColor: .white)
        }
    }

    /// 右上角：金币（滚动计数 + 跳动）、羊群数量、财富值
    private func drawCoinPanel(_ g: Game, dt: Double, now: Date) {
        let W = bounds.width, H = bounds.height
        let coins = Double(g.s.coins)
        if shownCoins < 0 { shownCoins = coins }
        if abs(coins - shownCoins) >= 1 && now.timeIntervalSince(coinBumpAt) > 0.35 {
            coinBumpAt = now
            coinUp = coins > shownCoins
        }
        let cd = coins - shownCoins
        shownCoins = abs(cd) < 0.5 ? coins : shownCoins + cd * min(1, dt * 6)

        let wealth = Double(g.wealth)
        if shownWealth < 0 { shownWealth = wealth }
        let wd = wealth - shownWealth
        if wd > 0.5 { wealthRiseUntil = now.addingTimeInterval(1.2) }
        if wd < -0.5 { wealthDropUntil = now.addingTimeInterval(1.5) }
        shownWealth = abs(wd) < 0.5 ? wealth : shownWealth + wd * min(1, dt * 3)
        let rising = now < wealthRiseUntil
        let dropping = now < wealthDropUntil

        // 下面一行：每个数字前面的图标单独画，按宽度排开
        let infoColor = dropping ? rgb(1, 0.45, 0.4) : (rising ? rgb(0.6, 1, 0.5) : NSColor(white: 1, alpha: 0.9))
        var parts: [(String, String)] = [("🐑", g.seasonRule.needsHay ? "\(g.s.sheep.count)" : "\(g.s.sheep.count)/\(g.capacity)")]
        if g.seasonRule.needsHay { parts.append(("🌾", "\(Int(g.s.hay))")) }
        parts.append(("📈", "\(Int(shownWealth.rounded()))" + (dropping ? "▼" : (rising ? "▲" : ""))))

        // 面板宽度跟着内容走：金币数字、下面一行都要放得下（▲▼ 按一直有来算，免得宽度跳来跳去）
        let infoF = gameMono(10, .semibold)
        var infoW: CGFloat = 9 + 8
        for (k, pt) in parts.enumerated() {
            // 财富按「动画中的数」和「最终的数」里更长的那个量，数字滚动时面板不跟着抖
            let w = k == parts.count - 1
                ? max(hudWidth("\(Int(shownWealth.rounded()))▲", infoF), hudWidth("\(Int(wealth.rounded()))▲", infoF))
                : hudWidth(pt.1, infoF)
            infoW += 13 + w + (k == parts.count - 1 ? 0 : 9)
        }
        let coinF = gameMono(17, .heavy)
        let coinTopW = 31 + max(hudWidth("\(Int(shownCoins.rounded()))", coinF), hudWidth("\(Int(coins.rounded()))", coinF)) + (g.paused ? 24 : 8)
        HUD.coinW = min(HUD.coinMaxW, max(HUD.coinMinW, ceil(max(infoW, coinTopW))))

        let pw = HUD.coinW, ph: CGFloat = 46
        let r = NSRect(x: W - pw - 10, y: H - ph - 10, width: pw, height: ph)
        panel(r)
        let bump = now.timeIntervalSince(coinBumpAt)
        let sc = CGFloat(bump < 0.3 ? 1 + 0.3 * sin(Double.pi * bump / 0.3) : 1)
        drawCoinArt(NSPoint(x: r.minX + 17, y: r.maxY - 15), size: 19 * sc)
        let coinColor: NSColor = bump < 0.4 ? (coinUp ? rgb(0.6, 1, 0.5) : rgb(1, 0.5, 0.45)) : (g.s.coins < 0 ? rgb(1, 0.45, 0.4) : gold)
        hudText("\(Int(shownCoins.rounded()))", x: r.minX + 31, y: r.maxY - 26, maxW: r.width - 31 - (g.paused ? 24 : 8),
                size: 17 * sc, color: coinColor, minScale: 0.7) { gameMono($0, .heavy) }
        let sf = infoF
        var ix = r.minX + 9
        for (k, pt) in parts.enumerated() {
            let left = r.maxX - 8 - ix - 13
            guard left > 10 else { break }
            drawEmoji(pt.0, at: NSPoint(x: ix + 6, y: hudMid(r.minY + 4, sf)), size: 11, flip: false)
            let w = hudText(pt.1, x: ix + 13, y: r.minY + 4, maxW: left, size: 10, color: infoColor, minScale: 0.85) { gameMono($0, .semibold) }
            ix += 13 + w + (k == parts.count - 1 ? 0 : 9)
        }
        if g.paused { drawEmoji("⏸", at: NSPoint(x: r.maxX - 12, y: r.maxY - 14), size: 13, flip: false) }
    }

    /// 右下角：买小羊 / 卖大羊 / 剪毛 / 草料 / 赶狼
    private func layoutButtons(_ g: Game) -> [GameButton] {
        var list: [GameButton] = []
        if g.wolfActive {
            let left = max(0, Int(g.wolfDeadline.timeIntervalSinceNow))
            list.append(GameButton(id: "wolf", icon: "🐕", title: lzk("赶狼"), sub: g.wolfOverdue ? "-\(g.wolfBites)🐑" : "\(left / 60):" + String(format: "%02d", left % 60),
                                   enabled: true, top: rgb(1, 0.38, 0.3), bottom: rgb(0.78, 0.12, 0.1), edge: rgb(0.45, 0.05, 0.05),
                                   tip: lz("放牧羊犬把狼赶走！"), pulse: true))
        }
        let price = g.lambPrice
        list.append(GameButton(id: "buy", icon: "🐣", title: lzk("买小羊"), sub: "\(price)💰",
                               enabled: g.s.coins >= price && g.s.sheep.count < g.capacity,
                               top: rgb(0.45, 0.80, 0.32), bottom: rgb(0.24, 0.56, 0.16), edge: rgb(0.12, 0.33, 0.08),
                               tip: lz("买一只小羊，羊价 {0}%（Shift+点击 买 5 只）", Market.pct(g.s.priceIndex))))
        let best = g.bestSellPrice
        list.append(GameButton(id: "sell", icon: "💰", title: lzk("卖大羊"), sub: best.map { "+\($0)" } ?? lz("无"),
                               enabled: best != nil,
                               top: rgb(1, 0.82, 0.3), bottom: rgb(0.92, 0.55, 0.08), edge: rgb(0.6, 0.33, 0.03),
                               tip: (g.marketOpen ? lz("集市价 ×1.5！") : "") + lz("羊价 {0}% · 卖掉最值钱的大羊（Shift+点击 全部卖掉）", Market.pct(g.sellIndex)),
                               pulse: g.marketOpen && best != nil))
        let wool = g.woolReadyCount
        list.append(GameButton(id: "shear", icon: "✂️", title: lzk("剪毛"), sub: wool > 0 ? "×\(wool)" : "—",
                               enabled: wool > 0,
                               top: rgb(0.55, 0.75, 1), bottom: rgb(0.28, 0.48, 0.85), edge: rgb(0.14, 0.27, 0.55),
                               tip: lz("剪下所有长满的羊毛，每身 {0}💰（羊价 {1}%）", g.woolPrice, Market.pct(g.s.priceIndex))))
        list.append(GameButton(id: "hay", icon: "🌾", title: lzk("草料"), sub: "\(Rule.hayPackPrice)💰",
                               enabled: g.s.coins >= Rule.hayPackPrice,
                               top: rgb(0.84, 0.62, 0.36), bottom: rgb(0.6, 0.4, 0.2), edge: rgb(0.36, 0.22, 0.1),
                               tip: lz("买一捆草料（{0} 份），冬天喂羊用；现在有 {1} 份", Int(Rule.hayPackSize), Int(g.s.hay)),
                               pulse: g.hungry || (g.currentSeason == .autumn && g.s.hay < Double(g.s.sheep.count) * 1.5)))
        let passive = g.passivePerHour
        list.append(GameButton(id: "biz", icon: "🏪", title: lzk("产业"),
                               sub: passive > 0 ? lz("+{0}/时", Int(passive.rounded())) : "\(g.ownedBizCount)/\(Biz.all.count)",
                               enabled: true,
                               top: rgb(0.72, 0.52, 1), bottom: rgb(0.46, 0.28, 0.82), edge: rgb(0.26, 0.14, 0.5),
                               tip: lz("经营产业，赚被动收入（打开产业页）")))
        let debt = g.totalDebt
        list.append(GameButton(id: "bank", icon: "🏦", title: lzk("银行"),
                               sub: debt > 0 ? "-\(debt >= 10000 ? "\(debt / 1000)k" : "\(debt)")" : lz("可借"),
                               enabled: true,
                               top: rgb(0.4, 0.75, 0.85), bottom: rgb(0.18, 0.48, 0.6), edge: rgb(0.08, 0.28, 0.36),
                               tip: g.bankTip, pulse: g.principalDueNow > 0 && g.billWarned))
        list.append(GameButton(id: "area", icon: "🗺", title: lzk("圈地"), sub: "",
                               enabled: true,
                               top: rgb(0.62, 0.8, 0.5), bottom: rgb(0.36, 0.56, 0.28), edge: rgb(0.18, 0.32, 0.12),
                               tip: lz("在屏幕上重新圈一块地放羊（也可以按住空白处直接拖动牧场）")))
        list.append(GameButton(id: "pause", icon: g.paused ? "▶️" : "⏸", title: g.paused ? lzk("继续") : lzk("暂停"), sub: "",
                               enabled: true,
                               top: g.paused ? rgb(0.45, 0.82, 0.35) : rgb(0.7, 0.72, 0.78), bottom: g.paused ? rgb(0.22, 0.55, 0.15) : rgb(0.45, 0.47, 0.55),
                               edge: g.paused ? rgb(0.1, 0.3, 0.06) : rgb(0.22, 0.24, 0.3),
                               tip: g.paused ? lz("继续放羊") : lz("暂停：狼不来、账单不涨、人生时钟停住。合上电脑、锁屏、睡眠、退出游戏、走开 10 分钟也会自动暂停"),
                               pulse: g.paused))
        return list
    }

    private func drawButtons(_ g: Game, now: Date, t: CGFloat) {
        var list = layoutButtons(g)
        let W = bounds.width
        let titleFont = gameFont(11, .heavy)
        let subFont = gameMono(10, .bold)
        let titleAttributes: [NSAttributedString.Key: Any] = [.font: titleFont]
        let subAttributes: [NSAttributedString.Key: Any] = [.font: subFont]
        let gap: CGFloat = 4, buttonHeight: CGFloat = 32
        func widthOf(_ button: GameButton, compact: Bool) -> CGFloat {
            let titleWidth = compact ? 0 : GameIcons.textSize(button.title, with: titleAttributes).width + 5
            let subWidth = button.sub.isEmpty ? 0 : GameIcons.textSize(button.sub, with: subAttributes).width + 11
            return 31 + titleWidth + subWidth
        }
        let spacing = gap * CGFloat(max(0, list.count - 1))
        let openWidth = list.reduce(spacing) { $0 + widthOf($1, compact: false) }
        let leftReserve = max(16, CGFloat(g.ownedIconIds.count) * 28 + 20)
        let compact = openWidth + leftReserve > W - 22
        let widths = list.map { widthOf($0, compact: compact) }
        let requiredWidth = widths.reduce(spacing, +)
        let availableWidth = W - 24
        let compression = min(1, (availableWidth - spacing) / (requiredWidth - spacing))
        let total = (requiredWidth - spacing) * compression + spacing
        let y: CGFloat = 10
        var x = W - total - 12
        let tray = NSRect(x: x - 4, y: y - 4, width: total + 8, height: buttonHeight + 8)
        actionTrayBounds = tray
        let trayPath = NSBezierPath(roundedRect: tray, xRadius: 13, yRadius: 13)
        PastureUI.fieldShadow.withAlphaComponent(0.88).setFill()
        trayPath.fill()
        inkStroke(trayPath, PastureUI.cream.withAlphaComponent(0.38), 0.8)

        for i in list.indices {
            let width = widths[i] * compression
            list[i].rect = NSRect(x: x, y: y, width: width, height: buttonHeight)
            x += width + gap
        }
        buttons = list

        for b in list {
            let pressed = pressedId == b.id && now.timeIntervalSince(pressedAt) < 0.14
            let hovering = b.enabled && (g.hoverPoint.map { b.rect.contains($0) } ?? false)
            let top = b.enabled ? (b.top.blended(withFraction: 0.46, of: PastureUI.paper) ?? b.top) : rgb(0.76, 0.74, 0.67)
            let bottom = b.enabled ? (b.bottom.blended(withFraction: 0.33, of: PastureUI.paper) ?? b.bottom) : rgb(0.58, 0.57, 0.51)
            let edge = b.enabled ? b.edge : rgb(0.35, 0.34, 0.30)
            let face = inkButton(b.rect, top: top, bottom: bottom, edge: edge, hover: hovering, pressed: pressed,
                                 seed: b.id.utf8.reduce(0) { $0 &* 31 &+ Int($1) })
            let iconCenter = b.sub.isEmpty && compact ? face.midX : face.minX + 14
            drawEmoji(b.icon, at: NSPoint(x: iconCenter, y: face.midY), size: 20, flip: false, alpha: b.enabled ? 1 : 0.68)

            var tx = face.minX + 25
            if !compact {
                let size = GameIcons.textSize(b.title, with: titleAttributes)
                GameIcons.drawText(b.title, at: NSPoint(x: tx, y: face.midY - size.height / 2),
                                   with: [.font: titleFont, .foregroundColor: PastureUI.ink])
                tx += size.width + 5
            }
            if !b.sub.isEmpty {
                let chip = NSRect(x: tx, y: face.midY - 8, width: max(8, face.maxX - tx - 4), height: 16)
                paperChip(chip, seed: Int(chip.width))
                let (value, font, width) = hudFit(b.sub, chip.width - 4, size: 10, minScale: 0.76) { gameMono($0, .bold) }
                let size = GameIcons.textSize(value, with: [.font: font])
                GameIcons.drawText(value, at: NSPoint(x: chip.midX - width / 2, y: chip.midY - size.height / 2),
                                   with: [.font: font, .foregroundColor: PastureUI.ink])
            }
            if b.pulse && b.enabled {
                let rim = NSBezierPath(roundedRect: face.insetBy(dx: 2, dy: 2), xRadius: 7, yRadius: 7)
                inkStroke(rim, PastureUI.paper.withAlphaComponent(0.64 + 0.30 * sin(t * 6)), 1)
            }
        }
    }

    /// 金币面板旁的 ❗ 规则按钮
    private func drawRulesButton(_ g: Game, t: CGFloat) {
        let W = bounds.width, H = bounds.height
        let d: CGFloat = 26
        let base: NSRect
        if W < 460 {
            base = NSRect(x: W - 10 - HUD.finW - 8 - d, y: H - 10 - 46 - 6 - HUD.finH / 2 - d / 2, width: d, height: d)
        } else {
            let right = HUD.showTicker(W) ? W - 10 - HUD.coinW - 8 - HUD.tickerW - 8 : W - 10 - HUD.coinW - 8
            base = NSRect(x: right - d, y: H - 10 - 23 - d / 2, width: d, height: d)
        }
        rulesBtnRect = base.insetBy(dx: -4, dy: -4)
        let unseen = g.s.rulesSeen != true
        let k: CGFloat = unseen ? 0.08 * sin(t * 5) : 0
        let r = base.insetBy(dx: -d * k / 2, dy: -d * k / 2)
        iconButton("❗", in: r, accent: PastureUI.honey, hover: g.hoverPoint.map { base.contains($0) } ?? false)
        if unseen {
            NSColor.systemRed.setFill()
            NSBezierPath(ovalIn: NSRect(x: r.maxX - 8, y: r.maxY - 8, width: 9, height: 9)).fill()
        }
    }

    /// 规则面板：分页显示
    private func drawRules(_ g: Game) {
        let W = bounds.width, H = bounds.height
        PastureUI.fieldShadow.withAlphaComponent(0.48).setFill()
        bounds.fill(using: .sourceOver)
        let cw = min(740, W - 20), ch = H - 14
        let card = NSRect(x: (W - cw) / 2, y: 7, width: cw, height: ch)
        rulesCardRect = card
        parchment(card, radius: 14)

        let tabs = g.rulesTabs
        let sel = min(max(0, g.rulesTab), tabs.count - 1)
        let ty = card.maxY - 8 - 22
        var x = card.minX + 12
        let title = lz("📜 游戏规则")
        let titleStyle: [NSAttributedString.Key: Any] = [.font: handFont(15), .foregroundColor: PastureUI.ink]
        let titleSize = GameIcons.textSize(title, with: titleStyle)
        if cw >= 600 {
            GameIcons.drawText(title, at: NSPoint(x: x + 3, y: ty + (22 - titleSize.height) / 2), with: titleStyle)
            x += titleSize.width + 16
        }
        let tabFont = gameFont(11.5, .bold)
        let tabStyle: [NSAttributedString.Key: Any] = [.font: tabFont]
        let endX = card.maxX - 42
        let labelWidth = tabs.reduce(CGFloat(0)) { $0 + GameIcons.textSize($1.0, with: tabStyle).width + 19 }
        let short = x + labelWidth > endX
        rulesTabRects = []
        for (i, tab) in tabs.enumerated() {
            let label = short ? String(tab.0.split(separator: " ").first ?? "") : tab.0
            let w = GameIcons.textSize(label, with: tabStyle).width + 14
            let r = NSRect(x: x, y: ty, width: w, height: 22)
            rulesTabRects.append(r)
            let face = inkButton(r, top: i == sel ? PastureUI.honey : PastureUI.paper,
                                 bottom: i == sel ? rgb(0.85, 0.59, 0.26) : PastureUI.paperShadow,
                                 edge: PastureUI.mutedInk, hover: g.hoverPoint.map { r.contains($0) } ?? false, radius: 7)
            centered(label, in: face, size: 11.5, color: PastureUI.ink, weight: .bold)
            x += w + 5
        }
        rulesCloseRect = NSRect(x: card.maxX - 32, y: ty, width: 22, height: 22)
        iconButton("✕", in: rulesCloseRect, accent: PastureUI.paperShadow,
                   hover: g.hoverPoint.map { rulesCloseRect.contains($0) } ?? false)

        // 正文（放不下时自动缩小字号）
        let showBar = sel == 3
        let area = NSRect(x: card.minX + 16, y: card.minY + 10, width: cw - 32, height: ty - 8 - (card.minY + 10))
        let areaH = area.height - (showBar ? 18 : 0)
        let body = tabs[sel].1
        let ink = NSColor(white: 0.15, alpha: 1)
        var fs: CGFloat = 12
        var (att, sz) = textBlock(body, font: gameFont(fs), color: ink, maxWidth: area.width, align: .left)
        while sz.height > areaH && fs > 8.5 {
            fs -= 0.5
            (att, sz) = textBlock(body, font: gameFont(fs), color: ink, maxWidth: area.width, align: .left)
        }
        let hh = min(sz.height, areaH)
        att.draw(in: NSRect(x: area.minX, y: area.maxY - hh, width: area.width, height: hh))

        if showBar {
            let bar = NSRect(x: area.minX, y: card.minY + 12, width: min(260, area.width * 0.6), height: 8)
            rgb(0.85, 0.78, 0.65).setFill()
            NSBezierPath(roundedRect: bar, xRadius: 4, yRadius: 4).fill()
            let prog = CGFloat(g.breedStatus == .ok ? g.breedProgress : 0)
            if prog > 0 {
                let f = NSRect(x: bar.minX, y: bar.minY, width: max(8, bar.width * prog), height: bar.height)
                NSGradient(colors: [rgb(1, 0.6, 0.75), rgb(0.92, 0.35, 0.55)])?.draw(in: NSBezierPath(roundedRect: f, xRadius: 4, yRadius: 4), angle: 0)
            }
            GameIcons.drawText(lz("💕 繁殖进度 {0}%", Int(prog * 100)), at: NSPoint(x: bar.maxX + 8, y: bar.minY - 3),
                               with: [.font: gameFont(10.5, .bold), .foregroundColor: rgb(0.64, 0.23, 0.37)])
        }
    }

    private func drawHover(_ g: Game) {
        guard g.tutorialStep == nil, !g.rulesOpen, !g.wealthOpen, !g.mainOpen, !g.settingsOpen, !g.awayOpen, !g.alertsOpen, !(g.choice != nil && g.choiceOpen && !g.wolfActive),
              let hp = g.hoverPoint else { return }
        if mainHoverTip(g, hp) { return }
        if settingsHoverTip(g, hp) { return }
        if hideHoverTip(g, hp) { return }
        if awayHoverTip(g, hp) { return }
        if let k = bizIconRects.firstIndex(where: { $0.contains(hp) }) {
            let r = bizIconRects[k]
            pill(bizIconTip(g, k), fontSize: 10.5, anchor: NSPoint(x: r.midX, y: r.maxY + 4), centered: true)
            return
        }
        if tickerRect.contains(hp) {
            pill(g.marketTip, fontSize: 10.5, anchor: NSPoint(x: tickerRect.midX, y: tickerRect.minY - 22), centered: true)
            return
        }
        if financeRect.contains(hp) {
            pill(g.financeTip, fontSize: 10.5, anchor: NSPoint(x: financeRect.midX, y: financeRect.minY - 22), centered: true)
            return
        }
        if statusRect.contains(hp) {
            pill(lz("🏆 点击查看财富等级：你的房子和车子"), fontSize: 10.5, anchor: NSPoint(x: statusRect.minX, y: statusRect.minY - 44), centered: false)
            return
        }
        if rulesBtnRect.contains(hp) {
            pill(lz("❗ 查看游戏规则"), fontSize: 10.5, anchor: NSPoint(x: rulesBtnRect.midX, y: rulesBtnRect.minY - 22), centered: true)
            return
        }
        if let b = buttons.first(where: { $0.rect.contains(hp) }) {
            pill(b.tip, fontSize: 10.5, anchor: NSPoint(x: b.rect.midX, y: b.rect.maxY + 6), centered: true)
            return
        }
        let x = Double(hp.x), y = Double(hp.y)
        if g.wolfActive && hypot(x - g.wolfX, y - g.wolfY) < 38 {
            pill(lz("点我把狼赶走！"), fontSize: 10.5, anchor: NSPoint(x: g.wolfX, y: g.wolfY + 40), centered: true)
            return
        }
        if let c = g.critters.last(where: { g.hit($0, x, y) }) {
            let tip: String
            switch c.kind {
            case .butterfly: tip = lz("🦋 点我抓住 +2💰")
            case .mouse: tip = lz("🐁 快点我！+3💰")
            case .eagle: tip = lz("🦅 点我赶走 +5💰（不赶会叼小羊）")
            }
            pill(tip, fontSize: 10.5, anchor: NSPoint(x: c.x, y: c.y + 18), centered: true)
            return
        }
        if let d = g.drops.first(where: { hypot($0.x - x, $0.y - y) < 17 }) {
            let name = d.emoji == "💎" ? lz("宝石") : (d.emoji == "🍄" ? lz("蘑菇") : lz("幸运草"))
            pill(lz("{0} {1} · 点我捡 +{2}💰", d.emoji, name, d.value), fontSize: 10.5, anchor: NSPoint(x: d.x, y: d.y + 16), centered: true)
            return
        }
        if let sh = g.sheepAt(x, y) {
            var text: String
            if sh.isAdult {
                text = lz("大羊 · 身价 {0}💰", g.sellPrice(sh)) + (sh.woolReady ? lz(" · 点我剪毛 ✂️") : lz(" · 羊毛 {0}%", Int(sh.wool * 100)))
            } else {
                let mins = Int(ceil((Rule.adultAge - sh.age) / 60 / max(0.1, g.seasonRule.growth)))
                text = lz("小羊 · 约 {0} 分钟后长大 · 点我摸摸", mins)
            }
            if g.breedStatus == .ok && g.motherIds.contains(sh.id) {
                text += lz(" · 💕 羊妈妈，约 {0} 分钟后生小羊", g.breedMinutesLeft)
            }
            let (px, py) = g.pos(sh)
            pill(text, fontSize: 10.5, anchor: NSPoint(x: px, y: py + g.sheepSize(sh) * 0.6 + 4), centered: true)
        }
    }

    func textBlock(_ text: String, font: NSFont, color: NSColor, maxWidth: CGFloat,
                           align: NSTextAlignment = .center) -> (NSAttributedString, NSSize) {
        let ps = NSMutableParagraphStyle()
        ps.alignment = align
        ps.lineSpacing = 2
        let a = gameAttributedText(text, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: ps])
        let r = a.boundingRect(with: NSSize(width: maxWidth, height: 1000), options: [.usesLineFragmentOrigin, .usesFontLeading])
        return (a, NSSize(width: ceil(r.width) + 2, height: ceil(r.height)))
    }

    private func drawBanner(_ g: Game, now: Date) {
        let age = now.timeIntervalSince(g.bannerBorn)
        guard age < g.bannerLife, !g.bannerText.isEmpty else { return }
        let W = bounds.width, H = bounds.height
        let sc = CGFloat(age < 0.2 ? 0.7 + age * 1.5 : 1)
        let al = CGFloat(age > g.bannerLife - 0.5 ? max(0, (g.bannerLife - age) / 0.5) : 1)
        let (att, sz) = textBlock(g.bannerText, font: handFont(16),
                                  color: PastureUI.ink, maxWidth: min(460, W - 68))
        let box = NSRect(x: -sz.width / 2 - 20, y: -sz.height / 2 - 12, width: sz.width + 40, height: sz.height + 24)
        NSGraphicsContext.saveGraphicsState()
        let tr = NSAffineTransform()
        tr.translateX(by: W / 2, yBy: min(H * 0.56, H - box.height / 2 - 8))
        tr.scale(by: sc)
        tr.concat()
        let context = NSGraphicsContext.current?.cgContext
        if al < 1 {
            context?.setAlpha(al)
            context?.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        parchment(box, radius: 10)
        scrollEnds(box)
        att.draw(in: NSRect(x: -sz.width / 2, y: -sz.height / 2, width: sz.width, height: sz.height))
        if al < 1 { context?.endTransparencyLayer() }
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawTutorial(_ g: Game, step: Int) {
        let pages = g.tutorialPages
        let k = min(step, pages.count - 1)
        let (titleStr, body) = pages[k]
        NSColor(white: 0, alpha: 0.3).setFill()
        bounds.fill(using: .sourceOver)
        let small = bounds.height < 210
        let cw = min(520, bounds.width - 24)
        let (ta, ts) = textBlock(titleStr, font: handFont(small ? 14.5 : 16.5),
                                 color: rgb(0.35, 0.2, 0.05), maxWidth: cw - 28, align: .left)
        let (ba, bs) = textBlock(body, font: gameFont(small ? 11.5 : 12.5), color: NSColor(white: 0.15, alpha: 1),
                                 maxWidth: cw - 28, align: .left)
        let btnH: CGFloat = 24
        let ch = min(bounds.height - 10, 12 + ts.height + 6 + bs.height + 10 + btnH + 10)
        let card = NSRect(x: (bounds.width - cw) / 2, y: max(5, (bounds.height - ch) / 2), width: cw, height: ch)
        parchment(card, radius: 14)
        var y = card.maxY - 12 - ts.height
        ta.draw(in: NSRect(x: card.minX + 14, y: y, width: cw - 28, height: ts.height))
        y -= 6 + bs.height
        ba.draw(in: NSRect(x: card.minX + 14, y: y, width: cw - 28, height: bs.height))

        // 进度点
        for i in 0..<pages.count {
            (i == k ? rgb(0.9, 0.55, 0.1) : rgb(0.8, 0.75, 0.65)).setFill()
            let dx = card.midX - CGFloat(pages.count) * 6 + CGFloat(i) * 12
            NSBezierPath(ovalIn: NSRect(x: dx, y: card.minY + 18, width: 7, height: 7)).fill()
        }
        let last = k == pages.count - 1
        let nw: CGFloat = last ? 100 : 86
        tutorialNextRect = NSRect(x: card.maxX - 12 - nw, y: card.minY + 9, width: nw, height: btnH)
        let nf = inkButton(tutorialNextRect, top: rgb(0.47, 0.82, 0.34), bottom: rgb(0.24, 0.56, 0.16), edge: rgb(0.12, 0.33, 0.08),
                           hover: g.hoverPoint.map { tutorialNextRect.contains($0) } ?? false, seed: 77, radius: 11)
        inkText(last ? lz("开始放羊！") : lz("下一步 →"), center: NSPoint(x: nf.midX, y: nf.midY), font: handFont(13), color: .white,
                outline: rgb(0.12, 0.33, 0.08))
        if last {
            tutorialSkipRect = .zero
        } else {
            tutorialSkipRect = NSRect(x: card.minX + 10, y: card.minY + 9, width: 70, height: btnH)
            centered(lz("跳过引导"), in: tutorialSkipRect, size: 11, color: NSColor(white: 0.45, alpha: 1), weight: .medium)
        }
    }

    func centered(_ text: String, in r: NSRect, size: CGFloat, color: NSColor, weight: NSFont.Weight = .heavy) {
        let attrs: [NSAttributedString.Key: Any] = [.font: gameFont(size, weight), .foregroundColor: color]
        let sz = GameIcons.textSize(text, with: attrs)
        GameIcons.drawText(text, at: NSPoint(x: r.midX - sz.width / 2, y: r.midY - sz.height / 2), with: attrs)
    }

    func pill(_ text: String, fontSize: CGFloat, anchor: NSPoint, centered: Bool,
                      tint: NSColor? = nil, textColor: NSColor = rgb(0.22, 0.13, 0.05)) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: gameFont(fontSize, .semibold),
            .foregroundColor: textColor,
        ]
        let fitted = fitLine(text, gameFont(fontSize, .semibold), bounds.width - 30)
        let sz = GameIcons.textSize(fitted, with: attrs)
        let w = min(sz.width + 18, bounds.width - 10)
        var x = centered ? anchor.x - w / 2 : anchor.x
        x = min(max(4, x), bounds.width - w - 4)
        let y = min(max(4, anchor.y), bounds.height - sz.height - 10)
        let rect = NSRect(x: x, y: y, width: w, height: sz.height + 6)
        if let tc = tint {
            let p = wobblyPath(rect, radius: 8, amp: 0.4, seed: Int(rect.width))
            tc.setFill()
            p.fill()
            inkStroke(p, tc.shadow(withLevel: 0.55) ?? inkBrown, 1.3)
        } else {
            parchment(rect, radius: 8)
        }
        GameIcons.drawText(fitted, at: NSPoint(x: rect.minX + 9, y: rect.minY + 3), with: attrs)
    }
}


// MARK: - 财富庄园（独立窗口）
let numFmt: NumberFormatter = {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    return f
}()

func fmt(_ n: Int) -> String { numFmt.string(from: NSNumber(value: n)) ?? "\(n)" }

final class WealthView: NSView {
    weak var game: Game?
    var selected: Int?
    private var tileRects: [NSRect] = []
    private var hoverTile: Int?
    private var tracking: NSTrackingArea?
    private var images: [Int: NSImage] = [:]
    var tab = 0
    var tabRects: [NSRect] = []
    var houseRects: [NSRect] = []
    var insiderRect = NSRect.zero
    var bizHits: [(NSRect, String)] = []
    var bizPage = 0
    var currentCardRight: CGFloat = 0
    var bankHits: [(NSRect, String)] = []
    var shareBtnRect = NSRect.zero
    var riskHits: [(NSRect, String)] = []
    var lifeHits: [(NSRect, String)] = []
    var dreamHits: [(NSRect, String)] = []
    var journalHits: [(NSRect, String)] = []
    var aiHits: [(NSRect, String)] = []
    var journalPage = 0
    var insightPage = 0
    var pendingSell = ""
    var pendingSellAt = Date.distantPast
    private var shownWealth = -1.0
    private var lastDraw = Date()
    private let born = Date()

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        hoverTile = tileRects.firstIndex(where: { $0.contains(p) })
    }

    override func mouseExited(with event: NSEvent) { hoverTile = nil }

    override func mouseDown(with event: NSEvent) {
        guard let g = game else { return }
        let p = convert(event.locationInWindow, from: nil)
        if shareBtnRect.contains(p) {
            showShareMenu()
            return
        }
        if handleLedgerClick(g, p) { return }
        if let i = tileRects.firstIndex(where: { $0.contains(p) }) {
            selected = i == g.levelIndex ? nil : i
            g.sfx("Tink", 0.2)
        }
    }

    func reset() {
        selected = nil
        shownWealth = -1
    }

    private func image(_ i: Int) -> NSImage? {
        if let im = images[i] { return im }
        guard let url = Bundle.main.url(forResource: "estate_\(i + 1)", withExtension: "jpg"),
              let im = NSImage(contentsOf: url) else { return nil }
        images[i] = im
        return im
    }

    func txt(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: NSColor,
                     weight: NSFont.Weight = .bold, right: Bool = false, mono: Bool = false) {
        let font = mono ? gameMono(size, weight) : gameFont(size, weight)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let w = right ? GameIcons.textSize(s, with: attrs).width : 0
        GameIcons.drawText(s, at: NSPoint(x: x - w, y: y), with: attrs)
    }

    func card(_ r: NSRect, _ title: String) {
        woodPanel(r, radius: 12, dark: true, stitch: true, nails: false)
        GameIcons.drawText(title, at: NSPoint(x: r.minX + 13, y: r.maxY - 25),
                           with: [.font: handFont(13.5), .foregroundColor: PastureUI.honey])
    }

    func pillTag(_ s: String, _ p: NSPoint) {
        let attrs: [NSAttributedString.Key: Any] = [.font: gameFont(11, .heavy),
                                                    .foregroundColor: rgb(0.3, 0.16, 0.02)]
        let sz = GameIcons.textSize(s, with: attrs)
        let r = NSRect(x: p.x, y: p.y, width: sz.width + 14, height: sz.height + 4)
        let tp = wobblyPath(r, radius: r.height / 2, amp: 0.4, seed: Int(r.width))
        NSGradient(colors: [rgb(1, 0.9, 0.45), rgb(0.95, 0.62, 0.15)])?.draw(in: tp, angle: -90)
        inkStroke(tp, rgb(0.3, 0.15, 0.02), 1.4)
        GameIcons.drawText(s, at: NSPoint(x: r.minX + 7, y: r.minY + 2), with: attrs)
    }

    /// 等比铺满并裁切
    private func drawImage(_ im: NSImage, in r: NSRect) {
        let s = im.size
        guard s.width > 0, s.height > 0 else { return }
        let k = max(r.width / s.width, r.height / s.height)
        let w = s.width * k, h = s.height * k
        im.draw(in: NSRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h), from: .zero, operation: .sourceOver, fraction: 1)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let g = game else { return }
        let now = Date()
        let dt = min(0.5, now.timeIntervalSince(lastDraw))
        lastDraw = now
        let t = CGFloat(now.timeIntervalSince(born))
        let W = bounds.width, H = bounds.height
        let pad: CGFloat = 24
        let lv = g.levelIndex
        let L = levels[lv]

        // 木桌底色与抬高的抬头栏分开，让不同页面共享清楚的视觉层级。
        plankBackground(bounds)

        // ① 顶部：等级徽章 + 名字 + 财富值
        let top = H - 40
        let heading = NSRect(x: pad, y: top - 79, width: W - pad * 2, height: 86)
        woodPanel(heading, radius: 13, dark: true, nails: false)
        let badge = NSRect(x: pad + 14, y: top - 65, width: 60, height: 60)
        drawBadge(lv, badge, t: t)
        GameIcons.drawText(L.name, at: NSPoint(x: badge.maxX + 16, y: top - 38),
                           with: [.font: handFont(28), .foregroundColor: PastureUI.cream])
        txt(lz("Lv{0} / {1}  ·  羊群上限 {2} 只  ·  {3} 岁  ·  住{4}", lv + 1, levels.count, L.cap, g.age, g.home.houseName),
            badge.maxX + 17, top - 58, 12, PastureUI.cream.withAlphaComponent(0.79), weight: .semibold)

        let wealth = Double(g.wealth)
        if shownWealth < 0 { shownWealth = wealth * 0.6 }
        let wd = wealth - shownWealth
        shownWealth = abs(wd) < 0.5 ? wealth : shownWealth + wd * min(1, dt * 4)
        let accountRight = heading.maxX - 16
        txt(lz("📈 财富值"), accountRight, top - 16, 12, PastureUI.cream.withAlphaComponent(0.82), weight: .semibold, right: true)
        txt(fmt(Int(shownWealth.rounded())), accountRight, top - 51, 30, PastureUI.honey, weight: .heavy, right: true, mono: true)
        let hist = g.s.wealthHistory
        if hist.count >= 2 {
            let d = g.wealth - hist[max(0, hist.count - 31)]
            let up = d >= 0
            txt((up ? "▲ +" : "▼ ") + fmt(d) + lz("  近 1 小时"), accountRight, top - 68, 11,
                up ? rgb(0.55, 0.95, 0.45) : rgb(1, 0.45, 0.4), right: true)
        }

        drawTabs(g, center: NSPoint(x: W / 2, y: heading.minY - 20))
        drawShareButton(g, NSRect(x: W - pad - 300, y: top - 52, width: 112, height: 34))

        // ② 升级进度条（带流光）
        let barR = NSRect(x: pad, y: heading.minY - 62, width: W - pad * 2, height: 18)
        let bp = NSBezierPath(roundedRect: barR, xRadius: 9, yRadius: 9)
        NSColor(white: 0, alpha: 0.45).setFill()
        bp.fill()
        let prog = CGFloat(g.titleProgress)
        if prog > 0 {
            let f = NSRect(x: barR.minX, y: barR.minY, width: max(18, barR.width * prog), height: barR.height)
            let fp = NSBezierPath(roundedRect: f, xRadius: 9, yRadius: 9)
            NSGradient(colors: [rgb(1, 0.9, 0.45), rgb(1, 0.58, 0.1)])?.draw(in: fp, angle: 0)
            NSGraphicsContext.saveGraphicsState()
            fp.addClip()
            let sx = f.minX + (t * 120).truncatingRemainder(dividingBy: max(1, f.width + 80)) - 40
            NSGradient(colors: [NSColor(white: 1, alpha: 0), NSColor(white: 1, alpha: 0.5), NSColor(white: 1, alpha: 0)])?
                .draw(in: NSRect(x: sx, y: f.minY, width: 40, height: f.height), angle: 0)
            NSGraphicsContext.restoreGraphicsState()
        }
        gold.withAlphaComponent(0.6).setStroke()
        bp.lineWidth = 1
        bp.stroke()
        let barText: String
        if lv + 1 < levels.count {
            let N = levels[lv + 1]
            barText = lz("距 Lv{0}「{1}」还差 {2} 💰  ·  解锁 {3} + {4}  ·  羊群上限 {5} 只", lv + 2, N.name, fmt(max(0, N.need - g.wealth)), N.houseName, N.carName, N.cap)
        } else {
            barText = lz("👑 已经满级：你就是草原上的传说牧神")
        }
        let (progressText, progressFont, progressWidth) = hudFit(barText, barR.width - 26, size: 11) { gameFont($0, .bold) }
        let progressLabel = NSRect(x: barR.midX - progressWidth / 2 - 9, y: barR.minY + 1,
                                   width: progressWidth + 18, height: barR.height - 2)
        paperChip(progressLabel)
        inkText(progressText, center: NSPoint(x: barR.midX, y: barR.midY), font: progressFont, color: PastureUI.ink, outline: nil)

        if tab >= 1 {
            tileRects = []
            // 这一页有红点：底部写清楚原因和怎么办
            let area0 = NSRect(x: pad, y: pad, width: W - pad * 2, height: barR.minY - 16 - pad)
            let used = (1...8).contains(tab) ? drawTabAlerts(g, area0) : 0
            let area = NSRect(x: area0.minX, y: area0.minY + used, width: area0.width, height: area0.height - used)
            if tab != 1 { houseRects = [] }
            if tab != 2 { insiderRect = .zero }
            if tab != 3 { bizHits = [] }
            if tab != 4 { bankHits = [] }
            if tab != 5 { riskHits = [] }
            if tab != 6 { lifeHits = [] }
            if tab != 7 { dreamHits = [] }
            if tab != 8 { journalHits = [] }
            if tab != 9 { aiHits = [] }
            switch tab {
            case 1: drawLedger(g, area, t: t)
            case 2: drawMarket(g, area, t: t)
            case 3: drawBiz(g, area, t: t)
            case 4: drawBank(g, area, t: t)
            case 5: drawRisk(g, area, t: t)
            case 6: drawLife(g, area, t: t)
            case 7: drawDream(g, area, t: t)
            case 8: drawJournal(g, area, t: t)
            default: drawAITab(g, area, t: t)
            }
            return
        }
        houseRects = []
        insiderRect = .zero
        bizHits = []
        bankHits = []
        riskHits = []
        lifeHits = []
        dreamHits = []
        journalHits = []
        aiHits = []

        // ③ 底部：8 级产业缩略图，点击预览
        let gap: CGFloat = 10
        let tw = (W - pad * 2 - gap * CGFloat(levels.count - 1)) / CGFloat(levels.count)
        let th = tw * 0.75
        let tileY = pad
        tileRects = []
        for i in 0..<levels.count {
            let info = levels[i]
            let up: CGFloat = hoverTile == i ? 3 : 0
            let r = NSRect(x: pad + CGFloat(i) * (tw + gap), y: tileY + 20 + up, width: tw, height: th)
            tileRects.append(NSRect(x: r.minX, y: tileY, width: tw, height: th + 24))
            let unlocked = i <= lv
            let clip = NSBezierPath(roundedRect: r, xRadius: 8, yRadius: 8)
            NSGraphicsContext.saveGraphicsState()
            clip.addClip()
            if let im = image(i) {
                drawImage(im, in: r)
            } else {
                rgb(0.3, 0.5, 0.25).setFill()
                r.fill()
                drawEmoji(info.house, at: NSPoint(x: r.midX, y: r.midY), size: th * 0.5, flip: false)
            }
            if !unlocked {
                NSColor(white: 0, alpha: 0.62).setFill()
                r.fill(using: .sourceOver)
                drawEmoji("🔒", at: NSPoint(x: r.midX, y: r.midY + 7), size: 18, flip: false)
                drawText("📈" + fmt(info.need), center: NSPoint(x: r.midX, y: r.midY - 14), size: 10, color: .white, weight: .bold)
            }
            NSGraphicsContext.restoreGraphicsState()
            if i == lv {
                let ring = NSBezierPath(roundedRect: r.insetBy(dx: -2, dy: -2), xRadius: 10, yRadius: 10)
                gold.withAlphaComponent(0.75 + 0.25 * sin(t * 4)).setStroke()
                ring.lineWidth = 3
                ring.stroke()
                pillTag(lz("当前"), NSPoint(x: r.minX + 5, y: r.maxY - 21))
            } else if selected == i {
                let ring = NSBezierPath(roundedRect: r.insetBy(dx: -1.5, dy: -1.5), xRadius: 9.5, yRadius: 9.5)
                NSColor.white.setStroke()
                ring.lineWidth = 2
                ring.stroke()
            } else {
                NSColor(white: 1, alpha: 0.15).setStroke()
                clip.lineWidth = 1
                clip.stroke()
            }
            let col: NSColor = i == lv ? gold : (unlocked ? NSColor(white: 1, alpha: 0.9) : NSColor(white: 1, alpha: 0.45))
            drawText("Lv\(i + 1) \(info.name)", center: NSPoint(x: r.midX, y: tileY + 8), size: 11, color: col, weight: .bold)
        }

        // ④ 中间：大插画 + 三张数据卡片
        let mainTop = barR.minY - 16
        let mainBottom = tileY + 20 + th + 18
        let mainH = max(120, mainTop - mainBottom)
        let ew = min(mainH * 4 / 3, (W - pad * 2) * 0.56)
        let eh = ew * 0.75
        let estate = NSRect(x: pad, y: mainBottom + (mainH - eh) / 2, width: ew, height: eh)
        drawEstate(g, selected ?? lv, in: estate, t: t)

        let rx = estate.maxX + 18
        let rw = W - pad - rx
        let h1 = mainH * 0.38, h2 = mainH * 0.30
        let c1 = NSRect(x: rx, y: mainTop - h1, width: rw, height: h1)
        let c2 = NSRect(x: rx, y: c1.minY - 10 - h2, width: rw, height: h2)
        let c3 = NSRect(x: rx, y: mainBottom, width: rw, height: max(40, c2.minY - 10 - mainBottom))
        drawAssets(g, c1)
        drawTrend(g, c2, t: t)
        drawStats(g, c3)
        drawToast(g)
    }

    private func drawBadge(_ lv: Int, _ r: NSRect, t: CGFloat) {
        let ribbons: [(CGFloat, NSColor)] = [(-10, rgb(0.52, 0.31, 0.21)), (10, rgb(0.43, 0.25, 0.18))]
        for (dx, col) in ribbons {
            let rib = NSBezierPath()
            rib.move(to: NSPoint(x: r.midX + dx - 9, y: r.minY + 14))
            rib.line(to: NSPoint(x: r.midX + dx + 9, y: r.minY + 14))
            rib.line(to: NSPoint(x: r.midX + dx + 9, y: r.minY - 7))
            rib.line(to: NSPoint(x: r.midX + dx, y: r.minY - 3))
            rib.line(to: NSPoint(x: r.midX + dx - 9, y: r.minY - 7))
            rib.close()
            col.setFill()
            rib.fill()
        }
        let outer = NSBezierPath(ovalIn: r)
        NSGradient(colors: [PastureUI.honey, rgb(0.69, 0.41, 0.21)])?.draw(in: outer, angle: -90)
        inkStroke(outer, PastureUI.ink, 1.35)
        let inner = NSBezierPath(ovalIn: r.insetBy(dx: 4, dy: 4))
        NSGradient(colors: [rgb(0.42, 0.49, 0.31), rgb(0.24, 0.32, 0.21)])?.draw(in: inner, angle: -90)
        inkStroke(inner, PastureUI.cream.withAlphaComponent(0.55), 0.8)
        drawText("Lv", center: NSPoint(x: r.midX, y: r.midY + 14), size: 10, color: rgb(1, 0.88, 0.5), weight: .bold)
        drawText("\(lv + 1)", center: NSPoint(x: r.midX, y: r.midY - 4), size: 26, color: gold)
        NSGraphicsContext.saveGraphicsState()
        outer.addClip()
        let sx = r.minX - 30 + (t * 40).truncatingRemainder(dividingBy: 160)
        NSGradient(colors: [NSColor(white: 1, alpha: 0), NSColor(white: 1, alpha: 0.35), NSColor(white: 1, alpha: 0)])?
            .draw(in: NSRect(x: sx, y: r.minY, width: 22, height: r.height), angle: 0)
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawEstate(_ g: Game, _ i: Int, in r: NSRect, t: CGFloat) {
        let info = levels[i]
        let lv = g.levelIndex
        let unlocked = i <= lv
        for k in 0..<3 {   // 金色光晕
            let o = CGFloat(k + 1) * 4
            gold.withAlphaComponent(0.10 / CGFloat(k + 1)).setFill()
            NSBezierPath(roundedRect: r.insetBy(dx: -o, dy: -o), xRadius: 16 + o, yRadius: 16 + o).fill()
        }
        let clip = NSBezierPath(roundedRect: r, xRadius: 16, yRadius: 16)
        NSGraphicsContext.saveGraphicsState()
        clip.addClip()
        if let im = image(i) {
            drawImage(im, in: r)
        } else {
            NSGradient(colors: [rgb(0.55, 0.78, 0.95), rgb(0.4, 0.7, 0.3)])?.draw(in: r, angle: -90)
            drawEmoji(info.house, at: NSPoint(x: r.midX - r.width * 0.12, y: r.midY), size: r.height * 0.45, flip: false)
            drawEmoji(info.car, at: NSPoint(x: r.midX + r.width * 0.25, y: r.minY + r.height * 0.28), size: r.height * 0.22, flip: true)
        }
        if unlocked {
            for k in 0..<(4 + i * 2) {   // 等级越高闪光越多
                let fk = CGFloat(k)
                let sx = r.minX + r.width * (0.08 + 0.84 * abs(sin(fk * 12.9898 + 1)))
                let sy = r.minY + r.height * (0.2 + 0.75 * abs(sin(fk * 78.233 + 2)))
                let a = max(0, sin(t * 2.2 + fk * 1.9))
                if a > 0.05 { drawEmoji("✨", at: NSPoint(x: sx, y: sy), size: 10 + CGFloat(i), flip: false, alpha: a) }
            }
        } else {
            NSColor(white: 0, alpha: 0.6).setFill()
            r.fill(using: .sourceOver)
            drawEmoji("🔒", at: NSPoint(x: r.midX, y: r.midY + 30), size: 44, flip: false)
            drawText(lz("财富达到 {0} 解锁", fmt(info.need)), center: NSPoint(x: r.midX, y: r.midY - 12), size: 18, color: gold)
            drawText(lz("还差 {0} 💰", fmt(max(0, info.need - g.wealth))), center: NSPoint(x: r.midX, y: r.midY - 36), size: 13,
                     color: .white, weight: .bold)
        }
        NSGradient(colors: [NSColor(white: 0, alpha: 0), NSColor(white: 0, alpha: 0.7)])?
            .draw(in: NSRect(x: r.minX, y: r.minY, width: r.width, height: 66), angle: -90)
        txt("Lv\(i + 1) \(info.name)", r.minX + 14, r.minY + 12, 15, gold, weight: .heavy)
        txt(lz("{0} {1}   {2} {3}   🐑 上限 {4} 只", info.house, info.houseName, info.car, info.carName, info.cap), r.maxX - 14, r.minY + 13, 12,
            .white, weight: .semibold, right: true)
        NSGraphicsContext.restoreGraphicsState()
        pillTag(i == g.homeIndex ? lz("🏠 住在这里") : (unlocked ? lz("✓ 可以入住") : lz("👀 预览")), NSPoint(x: r.minX + 12, y: r.maxY - 30))
        gold.setStroke()
        clip.lineWidth = 3
        clip.stroke()
    }

    private func drawAssets(_ g: Game, _ r: NSRect) {
        card(r, lz("💼 资产构成"))
        let adults = g.adults
        let lambs = g.s.sheep.filter { !$0.isAdult }
        let av = adults.reduce(0) { $0 + g.marketValue($1) }
        let lvv = lambs.reduce(0) { $0 + g.marketValue($1) }
        let coins = max(0, g.s.coins)
        let total = max(1, coins + av + lvv + g.bizValue + g.propertyValue)
        let parts: [(String, Int, NSColor)] = [
            (lz("🪙 金币"), coins, gold),
            (lz("🐑 大羊 ×{0}", adults.count), av, rgb(0.97, 0.94, 0.86)),
            (lz("🐣 小羊 ×{0}", lambs.count), lvv, rgb(0.55, 0.85, 0.42)),
            (lz("🏪 产业 ×{0}", g.ownedBizCount + (g.s.shares > 0 ? 1 : 0)), g.bizValue, rgb(0.62, 0.45, 1)),
        ]
        let d = max(40, min(r.height - 40, 104))
        let c = NSPoint(x: r.minX + 18 + d / 2, y: r.minY + (r.height - 26) / 2)
        let rad = d / 2 - 8
        let ring = NSBezierPath()
        ring.appendArc(withCenter: c, radius: rad, startAngle: 0, endAngle: 360)
        NSColor(white: 1, alpha: 0.08).setStroke()
        ring.lineWidth = 14
        ring.stroke()
        var a0: CGFloat = 90
        for part in parts where part.1 > 0 {
            let sweep = 360 * CGFloat(part.1) / CGFloat(total)
            let arc = NSBezierPath()
            arc.appendArc(withCenter: c, radius: rad, startAngle: a0, endAngle: a0 - sweep, clockwise: true)
            part.2.setStroke()
            arc.lineWidth = 14
            arc.stroke()
            a0 -= sweep
        }
        drawText(fmt(g.wealth), center: NSPoint(x: c.x, y: c.y + 5), size: 14, color: .white)
        drawText(lz("总资产"), center: NSPoint(x: c.x, y: c.y - 11), size: 9.5, color: NSColor(white: 1, alpha: 0.7), weight: .semibold)

        let lx = c.x + d / 2 + 14
        let rowH = min(22, (r.height - 34) / 6)
        var y = r.maxY - 34 - rowH * 0.5
        for part in parts {
            part.2.setFill()
            NSBezierPath(ovalIn: NSRect(x: lx, y: y + 3, width: 9, height: 9)).fill()
            txt(part.0, lx + 15, y, 12, .white, weight: .semibold)
            let pct = Int((Double(part.1) / Double(total) * 100).rounded())
            txt("\(fmt(part.1))  \(pct)%", r.maxX - 14, y, 12, NSColor(white: 1, alpha: 0.85), weight: .bold, right: true, mono: true)
            y -= rowH
        }
        let wool = g.woolReadyCount
        txt(lz("✂️ 待剪羊毛 {0} 身 ≈ +{1}💰   🌾 草料 {2} 份", wool, wool * g.woolPrice, Int(g.s.hay)) + (g.totalDebt > 0 ? lz("   🏦 负债 -{0}", fmt(g.totalDebt)) : ""), lx, y, 10.5,
            NSColor(white: 1, alpha: 0.6), weight: .medium)
    }

    private func drawTrend(_ g: Game, _ r: NSRect, t: CGFloat) {
        card(r, lz("📈 财富走势"))
        let h = g.s.wealthHistory + [g.wealth]
        let area = NSRect(x: r.minX + 14, y: r.minY + 14, width: r.width - 28, height: r.height - 50)
        guard h.count >= 3, area.height > 10 else {
            drawText(lz("数据收集中…每 2 分钟记一次"), center: NSPoint(x: r.midX, y: r.minY + (r.height - 24) / 2), size: 11,
                     color: NSColor(white: 1, alpha: 0.6), weight: .semibold)
            return
        }
        let lo = CGFloat(h.min() ?? 0), hi = CGFloat(h.max() ?? 1)
        let span = max(1, hi - lo)
        func pt(_ i: Int) -> NSPoint {
            NSPoint(x: area.minX + area.width * CGFloat(i) / CGFloat(h.count - 1),
                    y: area.minY + area.height * (CGFloat(h[i]) - lo) / span)
        }
        let line = NSBezierPath()
        line.move(to: pt(0))
        for i in 1..<h.count { line.line(to: pt(i)) }
        if let fillP = line.copy() as? NSBezierPath {
            fillP.line(to: NSPoint(x: area.maxX, y: area.minY))
            fillP.line(to: NSPoint(x: area.minX, y: area.minY))
            fillP.close()
            NSGradient(colors: [gold.withAlphaComponent(0.02), gold.withAlphaComponent(0.35)])?.draw(in: fillP, angle: 90)
        }
        gold.setStroke()
        line.lineWidth = 2
        line.lineJoinStyle = .round
        line.stroke()
        let end = pt(h.count - 1)
        let pr = 4 + 2 * abs(sin(t * 3))
        gold.withAlphaComponent(0.35).setFill()
        NSBezierPath(ovalIn: NSRect(x: end.x - pr * 1.8, y: end.y - pr * 1.8, width: pr * 3.6, height: pr * 3.6)).fill()
        gold.setFill()
        NSBezierPath(ovalIn: NSRect(x: end.x - 3.5, y: end.y - 3.5, width: 7, height: 7)).fill()
        let hours = Double(h.count - 1) * 2 / 60
        txt(hours < 1 ? lz("近 {0} 分钟", Int(hours * 60)) : String(format: lz("近 %.1f 小时"), hours), r.maxX - 14, r.maxY - 22, 10.5,
            NSColor(white: 1, alpha: 0.6), weight: .semibold, right: true)
        txt(lz("最高 {0}", fmt(Int(hi))), area.minX, area.maxY - 10, 9.5, NSColor(white: 1, alpha: 0.55), weight: .semibold)
        txt(lz("最低 {0}", fmt(Int(lo))), area.minX, area.minY - 1, 9.5, NSColor(white: 1, alpha: 0.55), weight: .semibold)
    }

    private func drawStats(_ g: Game, _ r: NSRect) {
        card(r, lz("🏅 生涯战绩"))
        let items: [(String, String, Int, NSColor)] = [
            ("💰", lz("累计收入"), g.s.totalEarned, gold),
            ("📉", lz("累计损失"), g.s.totalLost, rgb(1, 0.5, 0.45)),
            ("🐑", lz("卖出大羊"), g.s.sold, .white),
            ("🐣", lz("新生小羊"), g.s.born, rgb(0.6, 0.9, 0.5)),
            ("🐕", lz("赶跑狼"), g.s.wolvesDriven, .white),
            ("🐺", lz("被叼走的羊"), g.s.sheepLost, rgb(1, 0.5, 0.45)),
        ]
        let area = NSRect(x: r.minX + 8, y: r.minY + 6, width: r.width - 16, height: r.height - 34)
        let cw = area.width / 3, ch = area.height / 2
        let muted = NSColor(white: 1, alpha: 0.6)
        /// 让一行字的视觉中线落在 mid 上（给 hudText 用的 y）
        func at(_ mid: CGFloat, _ f: NSFont) -> CGFloat { mid + f.descender - f.capHeight / 2 }
        let stacked = ch >= 44
        for (i, it) in items.enumerated() {
            let cx = area.minX + cw * CGFloat(i % 3)
            let cy = area.maxY - ch * CGFloat(i / 3 + 1)
            let mid = cy + ch / 2
            if i % 3 > 0 {
                NSColor(white: 1, alpha: 0.07).setFill()
                NSRect(x: cx, y: cy + 6, width: 1, height: ch - 12).fill()
            }
            if stacked {
                // 数字在上、名字在下，两行一起在格子里垂直居中
                drawEmoji(it.0, at: NSPoint(x: cx + 17, y: mid), size: 20, flip: false)
                hudText(fmt(it.2), x: cx + 34, y: at(mid + 8, gameMono(15, .heavy)), maxW: cw - 40, size: 15, color: it.3,
                        minScale: 0.75) { gameMono($0, .heavy) }
                hudText(it.1, x: cx + 34, y: at(mid - 10, gameFont(10, .semibold)), maxW: cw - 40, size: 10, color: muted,
                        minScale: 0.85) { gameFont($0, .semibold) }
            } else {
                // 矮的时候排成一行：图标 · 名字 …… 数字（数字靠右）
                drawEmoji(it.0, at: NSPoint(x: cx + 14, y: mid), size: 16, flip: false)
                let nf = gameMono(13.5, .heavy)
                let nw = hudText(fmt(it.2), x: cx + cw - 8, y: at(mid, nf), maxW: cw - 70, size: 13.5, color: it.3, right: true,
                                 minScale: 0.75) { gameMono($0, .heavy) }
                hudText(it.1, x: cx + 28, y: at(mid, gameFont(10.5, .semibold)), maxW: cw - 28 - nw - 14, size: 10.5, color: muted,
                        minScale: 0.8) { gameFont($0, .semibold) }
            }
        }
    }
}

// MARK: - 圈地
final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class SelectionView: NSView {
    var start: NSPoint?
    var current: NSPoint?
    var onDone: ((NSRect?) -> Void)?
    var onRecommend: (() -> Void)?
    var firstRun = false
    var canKeep = true
    private var recRect = NSRect.zero
    private var keepRect = NSRect.zero

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    var selRect: NSRect? {
        guard let a = start, let b = current else { return nil }
        return NSRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor(white: 0, alpha: 0.32).setFill()
        bounds.fill()
        if let r = selRect {
            NSColor.clear.setFill()
            r.fill(using: .copy)
            NSColor(calibratedRed: 0.45, green: 0.8, blue: 0.35, alpha: 0.2).setFill()
            r.fill()
            let p = NSBezierPath(rect: r)
            p.lineWidth = 2
            NSColor.systemGreen.setStroke()
            p.stroke()
            let tooSmall = r.width < PastureSize.minW || r.height < PastureSize.minH
            let small = r.width < PastureSize.recW || r.height < PastureSize.recH
            let note = tooSmall ? lz("太小了：至少 {0} × {1}", Int(PastureSize.minW), Int(PastureSize.minH))
                : (small ? lz("能用，但设置页会有点挤") : lz("👍 推荐大小"))
            let label = "\(Int(r.width)) × \(Int(r.height))  ·  " + note as NSString
            label.draw(at: NSPoint(x: r.minX + 4, y: r.maxY + 6), withAttributes: [
                .font: gameFont(14, .bold), .foregroundColor: tooSmall ? NSColor.systemOrange : (small ? NSColor.systemYellow : NSColor.systemGreen),
            ])
        }
        // 引导卡
        let cw = min(640, bounds.width - 80)
        let ch: CGFloat = firstRun ? 186 : 150
        let card = NSRect(x: bounds.midX - cw / 2, y: bounds.maxY - 100 - ch, width: cw, height: ch)
        parchment(card, radius: 16)
        let brown = rgb(0.35, 0.2, 0.05), ink = rgb(0.25, 0.16, 0.06)
        let title = firstRun ? lz("🐑 先给你的羊群圈一块地") : lz("🗺 重新圈地")
        (title as NSString).draw(at: NSPoint(x: card.minX + 20, y: card.maxY - 40), withAttributes: [.font: handFont(22), .foregroundColor: brown])
        var lines = [lz("按住鼠标，在屏幕上拖出一个长方形，松开就在这里放羊"),
                     lz("建议 {0} × {1} 以上（宽一点、矮一点）；最小 {2} × {3}", Int(PastureSize.recW), Int(PastureSize.recH), Int(PastureSize.minW), Int(PastureSize.minH))]
        if firstRun { lines.append(lz("牧场是一个普通窗口：按住空白处能拖动，右下角「🗺 圈地」能重新圈，🙈 能藏起来")) }
        var y = card.maxY - 66
        for l in lines {
            (l as NSString).draw(at: NSPoint(x: card.minX + 22, y: y), withAttributes: [.font: gameFont(13, .semibold), .foregroundColor: ink])
            y -= 22
        }
        // 按钮
        let bf = gameFont(13, .heavy)
        let rt = lz("✨ 用推荐大小")
        let rw = (rt as NSString).size(withAttributes: [.font: bf]).width + 36
        recRect = NSRect(x: card.minX + 20, y: card.minY + 14, width: rw, height: 32)
        let rf = inkButton(recRect, top: rgb(0.47, 0.82, 0.34), bottom: rgb(0.24, 0.56, 0.16), edge: rgb(0.12, 0.33, 0.08), seed: 3)
        inkText(rt, center: NSPoint(x: rf.midX, y: rf.midY), font: bf, color: .white, outline: rgb(0.12, 0.33, 0.08))
        keepRect = .zero
        if canKeep {
            let kt = firstRun ? lz("保持现在的位置") : lz("取消")
            let kw = (kt as NSString).size(withAttributes: [.font: bf]).width + 36
            keepRect = NSRect(x: recRect.maxX + 12, y: recRect.minY, width: kw, height: 32)
            let kf = inkButton(keepRect, top: rgb(0.99, 0.94, 0.82), bottom: rgb(0.87, 0.77, 0.58), edge: rgb(0.5, 0.33, 0.15), seed: 5)
            inkText(kt, center: NSPoint(x: kf.midX, y: kf.midY), font: bf, color: rgb(0.32, 0.18, 0.06), outline: nil)
        }
        let esc = canKeep ? lz("Esc = {0}", firstRun ? lz("保持现在的位置") : lz("取消")) : lz("Esc = 用推荐大小")
        let es = (esc as NSString).size(withAttributes: [.font: gameFont(11, .semibold)])
        (esc as NSString).draw(at: NSPoint(x: card.maxX - 20 - es.width, y: card.minY + 22),
                               withAttributes: [.font: gameFont(11, .semibold), .foregroundColor: rgb(0.45, 0.32, 0.18)])
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if recRect.contains(p) {
            let cb = onRecommend
            DispatchQueue.main.async { cb?() }
            return
        }
        if keepRect.contains(p) {
            let cb = onDone
            DispatchQueue.main.async { cb?(nil) }
            return
        }
        start = p
        current = start
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard start != nil else { return }
        current = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard start != nil else { return }
        current = convert(event.locationInWindow, from: nil)
        guard let r = selRect, r.width >= PastureSize.minW, r.height >= PastureSize.minH, let win = window else {
            start = nil; current = nil; needsDisplay = true
            return
        }
        let screenRect = win.convertToScreen(convert(r, to: nil))
        let cb = onDone
        DispatchQueue.main.async { cb?(screenRect) }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {   // Esc
            if canKeep {
                let cb = onDone
                DispatchQueue.main.async { cb?(nil) }
            } else {
                let cb = onRecommend
                DispatchQueue.main.async { cb?() }
            }
        }
    }
}

// MARK: - App
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let g = Game()
    var statusItem: NSStatusItem!
    var pastureWindow: NSPanel?
    var pastureView: PastureView?
    var overlays: [NSWindow] = []
    var timer: Timer?
    var last = Date()
    var titleAcc = 0.0
    private var lastStatusTitle: String?
    var saveAcc = 0.0
    var pastureHidden = false
    var lastFront: Bool?
    var frameCount = 0
    var wealthWindow: NSWindow?
    var wealthView: WealthView?
    /// 打开大面板时窗口被临时放大：原来的位置和大小
    var pastureBaseFrame: NSRect?
    var settingFrame = false
    var tutorialAfterArea = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        Notifier.shared.setup()
        Notifier.shared.onClick = { [weak self] in self?.peek() }
        g.onNotify = { [weak self] t, b in
            // AI 托管时不发系统通知（卸任那一条除外：那时托管已经结束）
            if self?.g.aiControl != true { Notifier.shared.send(t, b) }
            // 不在看的时候：通知也记进 📮（横幅刚记过同一件事就不重复记）
            if let g = self?.g, !g.watching, Date().timeIntervalSince(g.lastFeedAt) > 2 { g.logFeed(t + " · " + b) }
        }
        Notifier.shared.fallback = { [weak self] t, b in self?.g.say(t + " · " + b, 6) }
        g.onLevelChange = { [weak self] in self?.applyLevel() }
        g.onOpenWealth = { [weak self] in
            guard !AIManager.shared.acting else { return }   // AI 选的卡片想开窗口：不弹
            self?.showWealth()
        }
        g.onOpenLedger = { [weak self] in
            guard !AIManager.shared.acting else { return }   // AI 选的卡片想开窗口：不弹
            self?.showWealth(tab: 1)
        }
        g.onOpenMarket = { [weak self] in
            guard !AIManager.shared.acting else { return }   // AI 选的卡片想开窗口：不弹
            self?.showWealth(tab: 2)
        }
        g.onOpenBiz = { [weak self] in
            guard !AIManager.shared.acting else { return }   // AI 选的卡片想开窗口：不弹
            self?.showWealth(tab: 3)
        }
        g.onOpenBank = { [weak self] in
            guard !AIManager.shared.acting else { return }   // AI 选的卡片想开窗口：不弹
            self?.showWealth(tab: 4)
        }
        g.onOpenRisk = { [weak self] in
            guard !AIManager.shared.acting else { return }   // AI 选的卡片想开窗口：不弹
            self?.showWealth(tab: 5)
        }
        g.onOpenLife = { [weak self] in
            guard !AIManager.shared.acting else { return }   // AI 选的卡片想开窗口：不弹
            self?.showWealth(tab: 6)
        }
        g.onOpenDream = { [weak self] in
            guard !AIManager.shared.acting else { return }   // AI 选的卡片想开窗口：不弹
            self?.showWealth(tab: 7)
        }
        g.onOpenJournal = { [weak self] in
            guard !AIManager.shared.acting else { return }   // AI 选的卡片想开窗口：不弹
            self?.showWealth(tab: 8)
        }
        g.onPeek = { [weak self] in
            // AI 托管时，天灾、大劫也不把牧场叫到最前面
            guard let self = self, !self.g.aiControl else { return }
            self.peekFor(seconds: 30)
        }
        g.onSnapshot = { [weak self] in self?.snapshotPasture() }
        g.onShareMenu = { [weak self] in
            guard !AIManager.shared.acting else { return }
            self?.showShareMenuAtMouse()
        }
        g.onSettingAction = { [weak self] a, v in self?.handleSetting(a, v) }
        g.openWealthTab = { [weak self] tab in
            guard !AIManager.shared.acting else { return }
            self?.showWealth(tab: tab)
        }
        g.onWolf = { [weak self] in
            // AI 托管时由经理人去赶狼，牧场不浮上来打扰你
            guard let self = self, self.g.s.wolfPopUp, !self.g.aiControl else { return }
            self.peekFor(seconds: 10)
        }
        g.load()
        buildMainMenu()
        setupAI()
        applyDockPolicy()

        // 锁屏 / 睡眠时暂停：狼不会来，回来后按离开时长补上成长
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(forName: NSNotification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            self?.g.lock("screen")
        }
        dnc.addObserver(forName: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            self?.g.unlock("screen")
        }
        let wnc = NSWorkspace.shared.notificationCenter
        wnc.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.g.lock("sleep")
        }
        wnc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.g.unlock("sleep")
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu

        var rect = defaultRect()
        let hadPasture = g.s.pasture != nil
        if let p = g.s.pasture, p.count == 4 {
            let r = NSRect(x: p[0], y: p[1], width: p[2], height: p[3])
            if NSScreen.screens.contains(where: { $0.frame.intersects(r) }) { rect = r }
        }
        g.s.pasture = [Double(rect.origin.x), Double(rect.origin.y), Double(rect.width), Double(rect.height)]
        showPasture(rect)
        let needTutorial = !g.s.tutorialDone || g.s.tutorialVersion < MQ.tutorialVersion
        if StoreShotsCLI.on {
            // 命令行截图（store_shots.sh）：不弹圈地和新手引导，等画面画好就截
            #if DEBUG
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.runStoreShotsCLI() }
            #endif
        } else if !g.s.areaChosen {
            // 第一次启动：先引导在屏幕上圈一块地，圈好再开始新手引导
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.tutorialAfterArea = needTutorial
                self?.startSelection(firstRun: true, keep: hadPasture)
            }
        } else if needTutorial {
            g.startTutorial()
        }

        let t = Timer(timeInterval: 1.0 / 30, target: self, selector: #selector(step), userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        timer = t
        last = Date()
        updateTitle()
    }

    func applicationWillTerminate(_ notification: Notification) {
        AIManager.shared.onTerminate()   // 评测没跑完：先把玩家自己的农场放回去
        g.save()
    }

    @objc func step() {
        let now = Date()
        let dt = min(0.5, now.timeIntervalSince(last))
        last = now
        // 🤖 AI 评测：等它思考时游戏暂停；时间可以加快
        let ai = AIManager.shared
        if !ai.holding { g.tick(dt * ai.timeScale) }
        ai.step(dt)
        // 被窗口完全挡住时不重画；没有动画时降到 15 帧，省电不卡
        frameCount += 1
        if frameCount % 15 == 0 { checkWatching() }
        updateHideBadge()
        if frameCount % 15 == 0 { autoCollapseCheck() }   // 30 帧/秒：每半秒查一次
        if !pastureHidden, g.isBusy || frameCount % 2 == 0, let w = pastureWindow, w.occlusionState.contains(.visible) {
            pastureView?.needsDisplay = true
        }
        if let w = wealthWindow, w.isVisible, w.occlusionState.contains(.visible) {
            wealthView?.needsDisplay = true
        }
        if wantsFront != lastFront { applyLevel() }
        titleAcc += dt
        if titleAcc >= 1 { titleAcc = 0; updateTitle() }
        saveAcc += dt
        if saveAcc >= 30 { saveAcc = 0; g.save() }
    }

    func updateTitle() {
        var parts: [String] = []
        if g.aiControl { parts.append("🤖") }
        if g.paused || !g.lockReasons.isEmpty { parts.append("⏸") }
        if g.sharkLoanTotal > 0 { parts.append("💀") }
        if g.wolfActive { parts.append("🐺") }
        if g.choice != nil { parts.append("📜") }
        if !g.riskBadge.isEmpty { parts.append(g.riskBadge) }
        if g.marketOpen { parts.append("🛒") }
        if g.hungry { parts.append("😣") }
        parts.append("🐑\u{2009}\(g.s.sheep.count)")
        parts.append("💰\u{2009}\(g.s.coins)")
        let title = parts.joined(separator: "  ")
        if let button = statusItem.button, lastStatusTitle != title {
            button.attributedTitle = gameAttributedText(title, attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .medium)])
            button.setAccessibilityLabel(title)
            lastStatusTitle = title
        }
        updateDockBadge()
    }

    // MARK: 牧场窗口：默认在屏幕底部、所有窗口后面
    func defaultRect() -> NSRect { recommendedRect() }

    var wantsFront: Bool { g.s.pinnedOnTop || g.tutorialStep != nil || g.rulesOpen || g.wealthOpen || g.mainOpen || g.settingsOpen || g.awayOpen || g.alertsOpen || Date() < g.peekUntil }

    func showPasture(_ r: NSRect) {
        if pastureWindow == nil {
            // 普通窗口：可以被别的窗口盖住，点它就到前面；按住空白处能拖动
            let w = PastureWindow(contentRect: r, styleMask: [.borderless], backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.hidesOnDeactivate = false
            w.isFloatingPanel = false
            w.becomesKeyOnlyIfNeeded = false
            w.isOpaque = false
            w.backgroundColor = .clear
            w.hasShadow = true
            w.isMovable = true
            w.minSize = NSSize(width: PastureSize.minW, height: PastureSize.minH)
            w.collectionBehavior = [.managed, .participatesInCycle, .fullScreenAuxiliary]
            w.delegate = self
            let v = PastureView(frame: NSRect(origin: .zero, size: r.size))
            v.autoresizingMask = [.width, .height]
            v.game = g
            w.contentView = v
            pastureWindow = w
            pastureView = v
        }
        pastureBaseFrame = nil
        setPastureFrame(r)
        pastureHidden = false
        applyLevel()
    }

    func applyLevel() {
        guard let w = pastureWindow else { return }
        let front = wantsFront
        lastFront = front
        // 平时是普通窗口；置顶、看一眼、打开面板时浮到最前
        w.level = front ? .floating : .normal
        w.ignoresMouseEvents = g.s.clickThrough && g.tutorialStep == nil && !g.settingsOpen && !g.awayOpen && !g.alertsOpen
        if !pastureHidden && (front || !w.isVisible) { w.orderFrontRegardless() }
        fitPastureForPanels()
    }

    @objc func peek() { peekFor(seconds: 30) }

    func peekFor(seconds: Double) {
        pastureHidden = false
        g.peekUntil = max(g.peekUntil, Date().addingTimeInterval(seconds))
        applyLevel()
    }

    // MARK: 圈地
    func startSelection(firstRun: Bool = false, keep: Bool = true) {
        endSelection()
        NSApp.activate(ignoringOtherApps: true)
        for screen in NSScreen.screens {
            let w = OverlayWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.level = .screenSaver
            w.isOpaque = false
            w.backgroundColor = .clear
            w.setFrame(screen.frame, display: false)
            let v = SelectionView(frame: NSRect(origin: .zero, size: screen.frame.size))
            v.firstRun = firstRun
            v.canKeep = keep
            v.onDone = { [weak self] rect in self?.finishSelection(rect) }
            v.onRecommend = { [weak self] in
                guard let self = self else { return }
                self.finishSelection(self.recommendedRect())
            }
            w.contentView = v
            w.orderFrontRegardless()
            overlays.append(w)
        }
        let mouse = NSEvent.mouseLocation
        if let w = overlays.first(where: { $0.frame.contains(mouse) }) ?? overlays.first {
            w.makeKeyAndOrderFront(nil)
            w.makeFirstResponder(w.contentView)
        }
    }

    func finishSelection(_ rect: NSRect?) {
        endSelection()
        let first = !g.s.areaChosen
        g.s.areaChosen = true
        if let r = rect {
            setPasture(r)
            g.say(lz("🌾 新牧场圈好啦！羊群上限 {0} 只", g.capacity) + (first ? lz(" · 按住空白处可以拖动它") : ""))
        } else {
            g.save()
            if pastureHidden { showPastureAgain() }
        }
        if tutorialAfterArea {
            tutorialAfterArea = false
            g.startTutorial()
        }
    }

    func setPasture(_ r: NSRect) {
        g.s.pasture = [Double(r.origin.x), Double(r.origin.y), Double(r.width), Double(r.height)]
        showPasture(r)
        g.save()
    }

    func endSelection() {
        overlays.forEach { $0.orderOut(nil) }
        overlays.removeAll()
    }

    // MARK: 菜单
    @discardableResult
    func add(_ menu: NSMenu, _ title: String, _ sel: Selector?, enabled: Bool = true, on: Bool = false, tag: Int = 0) -> NSMenuItem {
        let it = gameMenuItem(title, action: sel)
        it.target = self
        it.isEnabled = enabled
        it.state = on ? .on : .off
        it.tag = tag
        menu.addItem(it)
        return it
    }

    func submenu(_ menu: NSMenu, _ title: String, _ build: (NSMenu) -> Void) {
        let parent = gameMenuItem(title, action: nil)
        let sub = NSMenu()
        sub.autoenablesItems = false
        build(sub)
        parent.submenu = sub
        menu.addItem(parent)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let a = g.adults.count
        let l = g.s.sheep.count - a
        let rule = g.seasonRule
        let season = g.currentSeason
        // ① 一眼看清：等级、钱、现金流
        let next = g.levelIndex + 1 < levels.count
            ? lz("（下一级「{0}」：📈{1}，上限 {2} 只）", levels[g.levelIndex + 1].name, levels[g.levelIndex + 1].need, levels[g.levelIndex + 1].cap) : lz("（已满级）")
        add(menu, "🏅 \(g.title) \(next)", nil)
        add(menu, lz("💰 金币：{0}      📈 财富值：{1}", g.s.coins, g.wealth), nil)
        let cf = Int(g.cashflowPerHour.rounded())
        add(menu, lz("💸 现金流 {0}{1}/时 · 🏝 财务自由 {2}% · {3} 岁（年终结算还有 {4} 分钟）", cf >= 0 ? "+" : "", cf, Int((g.freedom * 100).rounded()), g.age, Int(ceil(g.yearLeft / 60))), nil)
        if g.wolfActive {
            add(menu, g.wolfOverdue ? lz("😱 狼在吃羊！已被拖走 {0} 只，快赶狼！", g.wolfBites)
                : lz("🐺 狼来了！还剩 {0} 秒，快赶狼！", max(0, Int(g.wolfDeadline.timeIntervalSinceNow))), nil)
        } else if g.marketOpen {
            add(menu, lz("🛒 集市营业中：卖价 ×1.5，还剩 {0} 分钟", Int(ceil(g.marketUntil.timeIntervalSinceNow / 60))), nil)
        }
        menu.addItem(.separator())

        add(menu, g.feedUnseen > 0 ? lz("📮 你不在的时候（{0} 条新动态）", g.feedUnseen) : lz("📮 你不在的时候"), #selector(openAwayMenu))
        menu.addItem(.separator())

        // ② 常用操作
        add(menu, (g.wolfActive ? lz("🐕 赶狼！") : lz("👀 巡视羊群（把狼群逼退）")), #selector(patrol))
        add(menu, lz("✂️ 剪全部羊毛（{0} 只）", g.woolReadyCount), #selector(shearAll), enabled: g.woolReadyCount > 0)
        add(menu, lz("💰 卖 1 只大羊") + (g.bestSellPrice.map { lz("（+{0}💰）", $0) } ?? lz("（暂无大羊）")), #selector(sellOne), enabled: a > 0)
        add(menu, g.paused ? lz("▶️ 继续放羊") : lz("⏸ 暂停（开会时）"), #selector(togglePause))
        menu.addItem(.separator())

        // ③ 分类子菜单
        submenu(menu, lz("🐑 羊群与集市（{0}/{1} 只）", g.s.sheep.count, g.capacity)) { sub in
            let menu = sub
            add(menu, lz("🐑 羊群：{0}/{1} 只（大羊 {2} · 小羊 {3} · 可剪毛 {4}）", g.s.sheep.count, g.capacity, a, l, g.woolReadyCount), nil)
            add(menu, lz("{0} {1}天：{2}", season.icon, season.name, rule.summary), nil)
            let mins = g.s.sheep.isEmpty ? 0 : Int(g.s.hay / (Double(g.s.sheep.count) * g.hayFactor) * Rule.hayPerSheepSeconds / 60)
            add(menu, lz("🌾 草料：{0} 份", Int(g.s.hay)) + (rule.needsHay ? (g.hungry ? lz("（吃光了！羊在挨饿）") : lz("（约够 {0} 分钟）", mins)) : lz("（冬天才需要，可以提前囤）")), nil)
            if g.wolfActive {
                add(menu, g.wolfOverdue ? lz("😱 狼在吃羊！已被拖走 {0} 只，快赶狼！", g.wolfBites)
                    : lz("🐺 狼来了！还剩 {0} 秒，快赶狼！", max(0, Int(g.wolfDeadline.timeIntervalSinceNow))), nil)
            } else {
                let m = Int(ceil((g.wolfInterval - g.s.watchElapsed) / 60))
                add(menu, (g.wolfThreat > 0.6 ? lz("🐺👀 狼群在附近徘徊，约 ") : lz("👀 下次狼来：约 ")) + lz("{0} 分钟后", m), nil)
            }
            add(menu, g.breedStatusText, nil)
            if g.marketOpen {
                add(menu, lz("🛒 集市营业中：卖价 ×1.5，还剩 {0} 分钟", Int(ceil(g.marketUntil.timeIntervalSinceNow / 60))), nil)
            } else {
                add(menu, lz("🛒 下次集市：约 {0} 分钟后", Int(ceil((g.s.marketInterval - g.s.marketElapsed) / 60))), nil)
            }
            menu.addItem(.separator())
            add(menu, lz("🐣 买 1 只小羊（{0}💰）", g.lambPrice), #selector(buy1), enabled: g.s.coins >= g.lambPrice)
            add(menu, lz("🐣 买 5 只小羊（{0}💰）", g.lambPrice * 5), #selector(buy5), enabled: g.s.coins >= g.lambPrice)
            add(menu, lz("💰 卖 1 只大羊") + (g.bestSellPrice.map { lz("（+{0}💰）", $0) } ?? lz("（暂无大羊）")), #selector(sellOne), enabled: a > 0)
            add(menu, lz("💰 卖掉全部大羊"), #selector(sellAll), enabled: a > 0)
            add(menu, lz("✂️ 剪全部羊毛（{0} 只）", g.woolReadyCount), #selector(shearAll), enabled: g.woolReadyCount > 0)
            add(menu, lz("🌾 买一捆草料（{0}💰 / {1} 份）", Rule.hayPackPrice, Int(Rule.hayPackSize)), #selector(buyHay),
                enabled: g.s.coins >= Rule.hayPackPrice)
            menu.addItem(.separator())
            submenu(menu, lz("🏠 住处：{0} {1}（住房开销 {2}/时）", g.home.house, g.home.houseName, Int(g.homeCostIfLive(g.homeIndex).rounded()))) { sub in
                for i in 0...g.levelIndex {
                    let L = levels[i]
                    add(sub, lz("{0} {1} · {2}/时", L.house, L.houseName, Int(g.homeCostIfLive(i).rounded())) + (g.ownsHome(i) && i > 0 ? " 🔑" : ""),
                        #selector(moveHomeMenu(_:)), on: i == g.homeIndex, tag: i)
                }
            }
            submenu(menu, lz("📋 新手任务（{0}/{1}）", g.s.questsDone.count, Quest.allCases.count)) { sub in
                for q in Quest.allCases {
                    let done = g.s.questsDone.contains(q.rawValue)
                    add(sub, (done ? "✅ " : "⬜️ ") + q.title + "  +\(q.reward)💰", nil)
                }
                sub.addItem(.separator())
                add(sub, lz("全部完成再送 2 只小羊 🎓"), nil)
            }
        }
        submenu(menu, lz("💰 财富与人生（产业 · 银行 · 梦想）")) { sub in
            add(sub, lz("❤️ 幸福 {0} · ⭐ 声望 {1}（{2}）", Int(g.s.happy.rounded()), Int(g.s.rep.rounded()), g.repTitle), nil)
            sub.addItem(.separator())
            add(sub, lz("🏆 财富等级（房子和车子）"), #selector(openWealth))
            add(sub, lz("📒 账本（收支 · 财务自由）"), #selector(openLedger))
            add(sub, lz("📈 行情（羊价 · 日报 · 合同）"), #selector(openMarket))
            add(sub, lz("🏪 产业（被动收入 +{0}/时 · 已有 {1} 个）", rateStr(g.passivePerHour), g.ownedBizCount), #selector(openBiz))
            add(sub, lz("🏦 银行（") + (g.totalDebt > 0 ? lz("负债 {0} · 利息 {1}/时", fmt(g.totalDebt), rateStr(g.interestPerHour)) : lz("可借 {0}", fmt(g.bankAvailable))) + lz("）"),
                #selector(openBank))
            add(sub, lz("🛡 风险与保险") + (g.s.disasterWarned ? lz("（⚠️ {0} {1} 分钟后）", Risk.names[g.s.disaster] ?? "", g.disasterMinutes)
                : lz("（保险每时 {0}）", rateStr(g.insurancePerHour))), #selector(openRisk))
            add(sub, lz("❤️ 人生（幸福 {0} · 声望 {1} · 房车）", Int(g.s.happy.rounded()), Int(g.s.rep.rounded())), #selector(openLife))
            add(sub, lz("🌟 梦想与人生阶段（{0}{1} · ", g.stage.icon, g.stage.name) + (g.s.retired ? lz("已退休") : lz("离退休 {0} 年", g.yearsToRetire))
                + (g.s.fastTrack ? lz(" · 🚀 快车道") : "") + lz("）"), #selector(openDream))
            add(sub, lz("📖 日记与感悟（{0} 条感悟 · {1} 岁十年复盘）", g.s.insights.count, g.nextReviewAge), #selector(openJournal))
            sub.addItem(.separator())
            let menu = sub
            let (mc, mi) = g.bestCall
            add(menu, lz("📈 羊价 {0}%（{1}）· {2}：下期{3} · {4} 分钟后变动", Market.pct(g.s.priceIndex), g.regimeName, mi ? lz("🕵 内部消息") : lz("📰 日报"), Market.call(mc), g.priceMinutesLeft)
                + (g.s.lockLeft > 0 ? lz(" · ✍️ 锁价 {0}%", Market.pct(g.s.lockIndex)) : ""), nil)
            add(sub, g.hasInsider ? lz("🕵 本期内部消息：下期{0}，约 {1}", Market.call(g.s.insiderCall), Market.signedPct(g.s.insiderMag))
                : lz("🕵 买内部消息（{0}💰，大约 9 成准）", g.insiderCost), #selector(buyInsiderMenu),
                enabled: !g.hasInsider && g.s.coins >= g.insiderCost)
            add(sub, g.canVacation ? lz("🏖 带家人度假（{0}💰 · 幸福 +20）", fmt(g.vacationCost)) : lz("🏖 今年已经度过假了"), #selector(vacationMenu),
                enabled: g.canVacation && g.s.coins >= g.vacationCost)
            add(sub, lz("🎴 抉择卡：下一张约 {0} 分钟后 · 待揭晓 {1} 件", g.cardMinutesLeft, g.s.pendings.count), nil)
        }
        add(menu, g.aiControl ? lz("🤖 AI 经理人在经营（点开看）") : lz("🤖 AI 经理人 · 大模型评测"), #selector(openAITab))
        add(menu, lz("🎯 人生主线（") + (g.mainComplete ? lz("已圆满") : lz("第 {0} 章 · {1}", g.mainChapter + 1, g.mainCurrent?.title ?? "")) + lz("）"), #selector(openMainQuest))
        let shareParent = gameMenuItem(lzk("📤 分享我的草原人生"), action: nil)
        shareParent.submenu = makeShareMenu(target: self, action: #selector(shareTagged(_:)))
        menu.addItem(shareParent)
        submenu(menu, lz("❓ 帮助")) { sub in
            add(sub, lz("📜 游戏规则"), #selector(openRules))
            add(sub, lz("📖 新手引导"), #selector(showTutorial))
            sub.addItem(.separator())
            add(sub, lz("🔒 隐私政策"), #selector(showPrivacy))
            add(sub, lz("💬 技术支持与反馈"), #selector(showSupport))
            add(sub, lz("ℹ️ 关于放羊"), #selector(showAbout))
        }
        menu.addItem(.separator())

        // ④ 牧场窗口 + 设置
        add(menu, lz("👀 看一眼牧场（浮到最前 30 秒）"), #selector(peek))
        add(menu, pastureHidden ? lz("显示牧场") : lz("暂时隐藏牧场"), #selector(toggleHidden))
        add(menu, lz("🗺 重新圈地"), #selector(startSelectionMenu))
        add(menu, lz("⚙️ 设置…（牧场 · 玩法 · 季节 · 语言）"), #selector(openSettingsMenu))
        #if DEBUG
        // 测试工具只在开发版里有，上架版（bash build.sh mas）不编译进去
        submenu(menu, lz("🧪 测试工具")) { sub in
            add(sub, lz("🧪 立刻抽一张卡（测试用）"), #selector(drawCardNow))
            add(sub, lz("🧪 立刻来一次本季天灾预警（测试用）"), #selector(testDisaster))
            add(sub, lz("🧪 立刻来一场人生大劫（测试用）"), #selector(testCatastrophe))
            add(sub, lz("🧪 快进 10 岁（测试用）"), #selector(skipTenYears), enabled: !g.s.retired)
            add(sub, lz("🧪 立刻出今日账单（测试用）"), #selector(testDaily))
        }
        #endif
        addLanguageMenu(menu)
        menu.addItem(.separator())
        add(menu, lz("退出放羊"), #selector(quit))
    }

    // MARK: 菜单动作
    @objc func patrol() { guard !aiBlocked() else { return }; g.patrol(); updateTitle() }
    @objc func sellOne() { guard !aiBlocked() else { return }; g.sellOne(); updateTitle(); g.save() }
    @objc func sellAll() { guard !aiBlocked() else { return }; g.sellAll(); updateTitle(); g.save() }
    @objc func buy1() { guard !aiBlocked() else { return }; g.buyLambs(1); updateTitle(); g.save() }
    @objc func buy5() { guard !aiBlocked() else { return }; g.buyLambs(5); updateTitle(); g.save() }
    @objc func shearAll() { guard !aiBlocked() else { return }; g.shearAll(); updateTitle(); g.save() }
    @objc func buyHay() { guard !aiBlocked() else { return }; g.buyHay(); updateTitle(); g.save() }
    @objc func showTutorial() { pastureHidden = false; g.startTutorial() }
    @objc func openRules() { pastureHidden = false; g.openRules() }
    @objc func openMainQuest() { pastureHidden = false; g.openMain() }
    @objc func openWealth() { showWealth() }
    @objc func shareTagged(_ sender: NSMenuItem) {
        let b = statusItem.button
        g.shareAction(sender.tag, view: b, rect: b?.bounds ?? .zero)
    }

    /// 分享用：把牧场此刻的画面截下来（不带弹窗）
    func snapshotPasture() -> NSImage? {
        guard let v = pastureView, v.bounds.width > 10 else { return nil }
        g.snapshotting = true
        defer { g.snapshotting = false }
        guard let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return nil }
        v.cacheDisplay(in: v.bounds, to: rep)
        let im = NSImage(size: v.bounds.size)
        im.addRepresentation(rep)
        return im
    }

    func showShareMenuAtMouse() {
        let m = makeShareMenu(target: self, action: #selector(shareTagged(_:)))
        NSApp.activate(ignoringOtherApps: true)
        m.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }
    @objc func openLedger() { showWealth(tab: 1) }
    @objc func openMarket() { showWealth(tab: 2) }
    @objc func openBiz() { showWealth(tab: 3) }
    @objc func openBank() { showWealth(tab: 4) }
    @objc func drawCardNow() { g.drawCard(force: true); g.save() }
    @objc func openRisk() { showWealth(tab: 5) }
    @objc func openLife() { showWealth(tab: 6) }
    @objc func testCatastrophe() { g.forceCatastrophe() }
    @objc func openDream() { showWealth(tab: 7) }
    @objc func openJournal() { showWealth(tab: 8) }
    @objc func testDaily() { g.showDailySummary(late: false) }
    @objc func skipTenYears() {
        g.s.year += 10
        g.s.yearElapsed = 0
        g.say(lz("🧪 快进了 10 年：现在 {0} 岁", g.age))
        g.save()
    }
    @objc func vacationMenu() { guard !aiBlocked() else { return }; g.takeVacation(); g.save() }
    @objc func testDisaster() {
        guard g.s.disaster.isEmpty else { g.say(lz("已经有一场天灾在路上了")); return }
        if !g.s.riskIntro { g.s.riskIntro = true; g.s.riskKey = g.s.year * 4 + g.currentSeason.rawValue }
        let k = Risk.seasonKind[g.currentSeason.rawValue]
        g.s.disaster = k
        g.s.disasterReal = true
        g.warn(k)
        g.save()
    }
    @objc func toggleSeasonMode() { g.s.calendarSeasons.toggle(); g.lastSeason = nil; g.save() }
    @objc func buyInsiderMenu() { guard !aiBlocked() else { return }; g.buyInsider() }
    @objc func moveHomeMenu(_ sender: NSMenuItem) { guard !aiBlocked() else { return }; g.moveHome(sender.tag) }

    func showWealth(tab: Int = 0) {
        if wealthWindow == nil {
            let rect = NSRect(x: 0, y: 0, width: 980, height: 680)
            let w = NSWindow(contentRect: rect, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            w.title = lz("我的财富庄园")
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.appearance = NSAppearance(named: .darkAqua)
            w.isReleasedWhenClosed = false
            w.isMovableByWindowBackground = true
            let v = WealthView(frame: rect)
            v.autoresizingMask = [.width, .height]
            v.game = g
            w.contentView = v
            w.center()
            wealthWindow = w
            wealthView = v
        }
        wealthView?.reset()
        wealthView?.tab = tab
        NSApp.activate(ignoringOtherApps: true)
        wealthWindow?.makeKeyAndOrderFront(nil)
    }
    @objc func resetPosition() { setPasture(defaultRect()) }

    @objc func togglePin() { g.s.pinnedOnTop.toggle(); applyLevel(); g.save() }
    @objc func toggleClickThrough() { g.s.clickThrough.toggle(); applyLevel(); g.save() }
    @objc func toggleSound() { g.s.soundOn.toggle(); g.save() }
    @objc func toggleWolfPopUp() { g.s.wolfPopUp.toggle(); g.save() }

    @objc func toggleHidden() { pastureHidden ? showPastureAgain() : hidePasture() }

    @objc func followReal() { g.seasonOverride = nil; g.hourOverride = nil; g.demoStart = nil }
    @objc func setSeason(_ sender: NSMenuItem) { g.demoStart = nil; g.seasonOverride = Season(rawValue: sender.tag) }
    @objc func setHour(_ sender: NSMenuItem) { g.demoStart = nil; g.hourOverride = Double(sender.tag) / 10 }
    @objc func toggleDemo() { g.demoStart = g.demoStart == nil ? Date() : nil }

    @objc func setAlpha(_ sender: NSMenuItem) { g.s.fieldAlpha = Double(sender.tag) / 100; g.save() }
    @objc func setWatch(_ sender: NSMenuItem) { g.s.watchInterval = Double(sender.tag * 60); g.s.watchElapsed = 0; g.save() }
    @objc func setMarket(_ sender: NSMenuItem) { g.s.marketInterval = Double(sender.tag * 60); g.s.marketElapsed = 0; g.save() }

    @objc func togglePause() {
        g.paused.toggle()
        if !g.paused && g.wolfActive { g.wolfDeadline = Date().addingTimeInterval(g.wolfGraceSecs) }
        if g.paused {
            g.say(lz("⏸ 暂停了：狼不来、账单不涨、人生时钟停住"), 6)
            g.diary(lz("⏸ 暂停了游戏"))
        } else {
            g.say(lz("▶️ 继续放羊！"))
        }
        updateTitle()
    }

    @objc func resetGame() {
        guard !aiBlocked() else { return }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = lz("重新开始？")
        alert.informativeText = lz("羊群、金币、称号和任务会清空（牧场位置和设置保留）。")
        alert.addButton(withTitle: lz("重新开始"))
        alert.addButton(withTitle: lz("取消"))
        if alert.runModal() == .alertFirstButtonReturn {
            g.newGame(keepSettings: true)
            g.save()
            updateTitle()
            g.startTutorial()
        }
    }

    @objc func quit() {
        g.save()
        NSApp.terminate(nil)
    }
}

// MARK: - 启动
Lang.syncOnLaunch()   // 应用名、系统弹窗跟着游戏语言走
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)   // Dock 里有图标；设置里关掉后启动时会改回只在菜单栏
app.run()
