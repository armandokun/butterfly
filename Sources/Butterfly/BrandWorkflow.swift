import AppKit
import Foundation
import SwiftUI

/// 7 canonical stages of the client brand creation process.
enum BrandStage: String, Codable, CaseIterable, Identifiable {
    case researchDiscovery     = "research_discovery"
    case moodboardingDirection = "moodboarding_direction"
    case conceptingLogo        = "concepting_logo"
    case typographyColor       = "typography_color"
    case applicationsMockups   = "applications_mockups"
    case guidelinesHandoff     = "guidelines_handoff"
    case clientRevisions       = "client_revisions"

    var id: String { rawValue }

    var index: Int {
        switch self {
        case .researchDiscovery:     return 0
        case .moodboardingDirection: return 1
        case .conceptingLogo:        return 2
        case .typographyColor:       return 3
        case .applicationsMockups:   return 4
        case .guidelinesHandoff:     return 5
        case .clientRevisions:       return 6
        }
    }

    var title: String {
        switch self {
        case .researchDiscovery:     return "Research & Discovery"
        case .moodboardingDirection: return "Moodboarding & Direction"
        case .conceptingLogo:        return "Concepting & Logo"
        case .typographyColor:       return "Typography & Color"
        case .applicationsMockups:   return "Applications & Mockups"
        case .guidelinesHandoff:     return "Guidelines & Handoff"
        case .clientRevisions:       return "Client Revisions"
        }
    }

    var shortTitle: String {
        switch self {
        case .researchDiscovery:     return "Discovery"
        case .moodboardingDirection: return "Moodboard"
        case .conceptingLogo:        return "Logo & Concept"
        case .typographyColor:       return "Type & Color"
        case .applicationsMockups:   return "Mockups"
        case .guidelinesHandoff:     return "Guidelines"
        case .clientRevisions:       return "Revisions"
        }
    }

    var symbol: String {
        switch self {
        case .researchDiscovery:     return "magnifyingglass"
        case .moodboardingDirection: return "square.grid.2x2.fill"
        case .conceptingLogo:        return "scribble.variable"
        case .typographyColor:       return "textformat.abc"
        case .applicationsMockups:   return "cube.transparent.fill"
        case .guidelinesHandoff:     return "book.closed.fill"
        case .clientRevisions:       return "arrow.triangle.2.circlepath"
        }
    }

    var tint: Color {
        switch self {
        case .researchDiscovery:     return Design.sky
        case .moodboardingDirection: return Design.violet
        case .conceptingLogo:        return Design.pink
        case .typographyColor:       return Design.orange
        case .applicationsMockups:   return Design.green
        case .guidelinesHandoff:     return Design.slate
        case .clientRevisions:       return Design.red
        }
    }

    /// Studio target share (%) for baseline comparison.
    var benchmarkSharePercent: Double {
        switch self {
        case .researchDiscovery:     return 12
        case .moodboardingDirection: return 10
        case .conceptingLogo:        return 25
        case .typographyColor:       return 15
        case .applicationsMockups:   return 20
        case .guidelinesHandoff:     return 10
        case .clientRevisions:       return 8
        }
    }
}

struct ClientBrandProject: Codable, Identifiable, Equatable {
    var id: String                  // e.g. "acme-corp"
    var name: String                // e.g. "Acme Corp"
    var keywords: [String]          // File names, Figma project names, folder names, client domain
    var hourlyRateOrBudgetHours: Double?
    var createdAt: Date
    var archived: Bool

    static func slug(for name: String) -> String {
        let s = name.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        return s.isEmpty ? "brand-\(Int(Date().timeIntervalSince1970))" : s
    }
}

/// Enriched screen memory entry persisted in ~/Library/Application Support/Butterfly/screen/YYYY-MM-DD.jsonl
struct BrandScreenEntry: Codable {
    var t: Date                     // Start of capture
    var until: Date                 // Extended while visual hash / OCR Jaccard >= 0.85
    var app: String                 // Frontmost app name
    var bundleId: String?           // e.g. "com.figma.Desktop"
    var title: String               // Focused window title
    var documentPath: String?       // AXDocument path or URL host
    var text: String                // Masked on-device OCR text
    var image: String?              // Optional encrypted frame (.jpg.enc)
    var activeInputSeconds: Int     // Seconds within [t, until] with keyDown/mouseDown < 10s
    var visualChanges: Int          // Number of thumbHash delta > 10 transitions merged into this entry
    var clientId: String?           // Matched ClientBrandProject.id
    var stage: BrandStage?          // Assigned BrandStage
    var stageConfidence: Double?    // 0.0 ... 1.0
    var revisionRound: Int?         // 0 = initial build, 1+ = post-feedback revision round

    init(
        t: Date,
        until: Date,
        app: String,
        bundleId: String? = nil,
        title: String,
        documentPath: String? = nil,
        text: String,
        image: String? = nil,
        activeInputSeconds: Int = 4,
        visualChanges: Int = 1,
        clientId: String? = nil,
        stage: BrandStage? = nil,
        stageConfidence: Double? = nil,
        revisionRound: Int? = nil
    ) {
        self.t = t
        self.until = until
        self.app = app
        self.bundleId = bundleId
        self.title = title
        self.documentPath = documentPath
        self.text = text
        self.image = image
        self.activeInputSeconds = activeInputSeconds
        self.visualChanges = visualChanges
        self.clientId = clientId
        self.stage = stage
        self.stageConfidence = stageConfidence
        self.revisionRound = revisionRound
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        t = try c.decode(Date.self, forKey: .t)
        until = try c.decode(Date.self, forKey: .until)
        app = try c.decode(String.self, forKey: .app)
        bundleId = try c.decodeIfPresent(String.self, forKey: .bundleId)
        title = try c.decode(String.self, forKey: .title)
        documentPath = try c.decodeIfPresent(String.self, forKey: .documentPath)
        text = try c.decode(String.self, forKey: .text)
        image = try c.decodeIfPresent(String.self, forKey: .image)
        activeInputSeconds = try c.decodeIfPresent(Int.self, forKey: .activeInputSeconds) ?? max(4, Int(until.timeIntervalSince(t)))
        visualChanges = try c.decodeIfPresent(Int.self, forKey: .visualChanges) ?? 1
        clientId = try c.decodeIfPresent(String.self, forKey: .clientId)
        stage = try c.decodeIfPresent(BrandStage.self, forKey: .stage)
        stageConfidence = try c.decodeIfPresent(Double.self, forKey: .stageConfidence)
        revisionRound = try c.decodeIfPresent(Int.self, forKey: .revisionRound)
    }
}

/// Micro-span merged from consecutive `BrandScreenEntry` records with the same `(clientId, stage, app, title)` separated by < 120s.
struct ActivitySpan: Codable, Identifiable {
    var id: String { "\(Int(from.timeIntervalSince1970))-\(app)" }
    var from: Date
    var to: Date
    var app: String
    var bundleId: String?
    var title: String
    var documentPath: String?
    var text: String
    var activeInputSeconds: Int
    var visualChanges: Int
    var clientId: String?
    var stage: BrandStage?
    var stageConfidence: Double?
    var revisionRound: Int?

    var durationSeconds: TimeInterval { max(4, to.timeIntervalSince(from) + 4) }
}

/// Coherent design stage block grouping consecutive `ActivitySpan`s belonging to the same `(clientId, stage)` with gaps < 10 minutes.
struct StageSessionBlock: Codable, Identifiable {
    var id: String { "\(clientId)-\(stage.rawValue)-\(Int(from.timeIntervalSince1970))" }
    var clientId: String
    var stage: BrandStage
    var from: Date
    var to: Date
    var durationSeconds: Int
    var focusedCreationSeconds: Int
    var referenceSeconds: Int
    var activeInputSeconds: Int
    var contextSwitches: Int
    var visualChanges: Int
    var apps: [String: Int]         // seconds per app
    var sampleTitles: [String]
    var revisionRound: Int

    var switchesPerHour: Double {
        let hrs = max(Double(durationSeconds) / 3600.0, 0.05)
        return Double(contextSwitches) / hrs
    }

    var thrashScore: Double {
        let fiveMinBlocks = max(1.0, Double(durationSeconds) / 300.0)
        let switchRate = Double(contextSwitches) / fiveMinBlocks
        let churnRate = Double(visualChanges) / fiveMinBlocks
        let refShare = durationSeconds > 0 ? Double(referenceSeconds) / Double(durationSeconds) : 0
        return min(1.0, (switchRate / 12.0) * 0.5 + (churnRate / 25.0) * 0.25 + refShare * 0.25)
    }
}

struct StageRegressionEvent: Codable, Equatable {
    var fromStage: BrandStage
    var toStage: BrandStage
    var date: Date
    var minutesLost: Int
    var summary: String
}

struct StageRollupMetrics: Codable, Identifiable, Equatable {
    var id: String { stage.rawValue }
    var stage: BrandStage
    var activeMinutes: Int
    var shareOfTotalPercent: Double
    var focusedCreationMinutes: Int
    var referenceMinutes: Int
    var sessionCount: Int
    var avgSessionMinutes: Int
    var longestDeepWorkMinutes: Int
    var fragmentedSessionsCount: Int
    var appBreakdown: [String: Int] // minutes per app
    var contextSwitchesPerHour: Double
    var revisionLoopMinutes: Int
    var topTransition: String?
    var stuckSessions: [String]
}

struct ClientBrandRollup: Codable, Equatable {
    var clientId: String
    var clientName: String
    var updatedAt: Date
    var totalActiveMinutes: Int
    var focusedCreationMinutes: Int
    var referenceMinutes: Int
    var totalReworkMinutes: Int
    var avgSwitchesPerHour: Double
    var stages: [StageRollupMetrics]
    var regressions: [StageRegressionEvent]

    var totalHours: Double { Double(totalActiveMinutes) / 60.0 }
}

/// Structured AI optimization output returned by Gemini and persisted per client.
struct BrandWorkflowAudit: Codable, Equatable {
    struct Bottleneck: Codable, Identifiable, Equatable {
        var id: String { stage + "-" + headline }
        var stage: String
        var headline: String
        var diagnosis: String
        var hoursImpacted: Double
    }
    struct Prescription: Codable, Identifiable, Equatable {
        var id: String { category + "-" + title }
        var category: String        // e.g. "Tool & Asset Pipeline", "Process Gate", "Stage Timeboxing", "Template & Automation"
        var title: String
        var action: String
        var estimatedHoursSaved: Double
    }

    var clientId: String
    var clientName: String
    var generatedAt: Date
    var totalHoursAnalyzed: Double
    var totalEstimatedHoursSaved: Double
    var executiveSummary: String
    var bottlenecks: [Bottleneck]
    var prescriptions: [Prescription]
    var markdownPath: String?
}

// MARK: - Two-Tier Attribution Pipeline (Heuristic + Batch Gemini Flash)

enum BrandClassifier {
    struct Classification {
        var clientId: String?
        var stage: BrandStage?
        var confidence: Double
        var revisionRound: Int
    }

    static let creationApps: Set<String> = [
        "figma", "adobe illustrator", "illustrator", "adobe photoshop", "photoshop",
        "adobe indesign", "indesign", "affinity designer", "affinity photo", "affinity publisher",
        "sketch", "blender", "cinema 4d", "spline", "adobe dimension", "procreate", "glyphs", "robofont", "keynote"
    ]

    static let referenceApps: Set<String> = [
        "dia", "safari", "google chrome", "chrome", "arc", "firefox", "brave browser",
        "pinterest", "eagle", "pureref", "cosmos", "finder", "preview", "fontbase", "rightfont"
    ]

    static func isCreationApp(_ app: String, bundleId: String? = nil) -> Bool {
        let lower = app.lowercased()
        if creationApps.contains(where: { lower.contains($0) }) { return true }
        if let b = bundleId?.lowercased() {
            return b.contains("figma") || b.contains("adobe.illustrator") || b.contains("adobe.photoshop")
                || b.contains("adobe.indesign") || b.contains("affinity") || b.contains("blender") || b.contains("sketch")
        }
        return false
    }

    static func isReferenceApp(_ app: String, bundleId: String? = nil) -> Bool {
        let lower = app.lowercased()
        if referenceApps.contains(where: { lower.contains($0) }) { return true }
        if let b = bundleId?.lowercased() {
            return b.contains("browser") || b.contains("safari") || b.contains("chrome") || b.contains("finder")
        }
        return false
    }

    /// Tier 1: Synchronous zero-latency local matcher for client brand and 7-stage taxonomy.
    static func localClassify(
        app: String,
        bundleId: String?,
        title: String,
        documentPath: String?,
        text: String,
        projects: [ClientBrandProject],
        pinnedClientId: String?,
        pinnedStage: BrandStage?
    ) -> Classification {
        let pathLower = (documentPath ?? "").lowercased()
        let titleLower = title.lowercased()
        let headerLower = String(text.prefix(1200)).lowercased()
        let appLower = app.lowercased()
        let combined = [appLower, titleLower, pathLower, headerLower].joined(separator: " ")

        // 1. Match Client
        var matchedClient: String? = pinnedClientId
        if matchedClient == nil {
            var bestScore = 0
            for p in projects where !p.archived {
                var s = 0
                let needles = ([p.name.lowercased(), p.id.lowercased()] + p.keywords.map { $0.lowercased() })
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { $0.count >= 2 }
                for kw in Set(needles) {
                    if pathLower.contains(kw) { s += 6 }
                    if titleLower.contains(kw) { s += 5 }
                    if headerLower.contains(kw) { s += 2 }
                }
                if s > bestScore {
                    bestScore = s
                    matchedClient = p.id
                }
            }
        }

        // Revision round detection from file names, window titles, or feedback tokens
        let revisionTokens = ["_rev", "rev2", "rev3", "_v2", "_v3", "_v4", "round 2", "round 3", "client feedback", "revision", "revisions", "pataisymai", "korektūros"]
        let isRevisionSignal = revisionTokens.contains { combined.contains($0) }
        let revRound = isRevisionSignal ? 1 : 0

        if let pinnedStage {
            return Classification(clientId: matchedClient, stage: pinnedStage, confidence: 1.0, revisionRound: revRound)
        }

        // 2. Score each of the 7 BrandStage candidates
        var scores: [BrandStage: Double] = [:]
        for st in BrandStage.allCases { scores[st] = 0.0 }

        func add(_ st: BrandStage, _ pts: Double, when cond: Bool) {
            if cond { scores[st, default: 0] += pts }
        }
        func hasAny(_ words: [String], in source: String) -> Int {
            words.reduce(0) { $0 + (source.contains($1) ? 1 : 0) }
        }

        // Stage 1: Research & Discovery
        let researchWords = ["brief", "discovery", "audit", "competitor", "competitors", "strategy", "positioning", "persona", "questionnaire", "market research", "brand strategy", "workshop", "kickoff", "tyrimas", "strategija", "konkurentai"]
        add(.researchDiscovery, Double(hasAny(researchWords, in: titleLower + " " + pathLower)) * 0.35, when: true)
        add(.researchDiscovery, Double(hasAny(researchWords, in: headerLower)) * 0.18, when: true)
        add(.researchDiscovery, 0.25, when: ["notion", "notes", "pages", "obsidian", "google docs", "acrobat", "preview"].contains { appLower.contains($0) || titleLower.contains($0) })
        add(.researchDiscovery, 0.30, when: pathLower.contains("01_") || pathLower.contains("/01 ") || pathLower.contains("/discovery") || pathLower.contains("/research") || pathLower.contains("/strategy"))

        // Stage 2: Moodboarding & Direction
        let moodWords = ["moodboard", "mood board", "references", "inspiration", "stylescape", "visual direction", "territory", "are.na", "pinterest", "cosmos", "behance", "dribbble", "pureref", "eagle", "kryptis", "referensai"]
        add(.moodboardingDirection, Double(hasAny(moodWords, in: titleLower + " " + pathLower)) * 0.40, when: true)
        add(.moodboardingDirection, Double(hasAny(moodWords, in: headerLower)) * 0.20, when: true)
        add(.moodboardingDirection, 0.45, when: ["pinterest", "pureref", "eagle", "cosmos", "are.na"].contains { appLower.contains($0) || titleLower.contains($0) || pathLower.contains($0) })
        add(.moodboardingDirection, 0.30, when: pathLower.contains("02_") || pathLower.contains("/02 ") || pathLower.contains("/moodboard") || pathLower.contains("/references"))

        // Stage 3: Concepting & Logo Exploration
        let logoWords = ["logo", "wordmark", "logomark", "monogram", "symbol", "glyph", "mark", "marks", "sketch", "sketches", "concept", "concepts", "explorations", "pathfinder", "anchor point", "bezier", "logotipas", "ženklas"]
        add(.conceptingLogo, Double(hasAny(logoWords, in: titleLower + " " + pathLower)) * 0.38, when: true)
        add(.conceptingLogo, Double(hasAny(logoWords, in: headerLower)) * 0.18, when: true)
        add(.conceptingLogo, 0.42, when: appLower.contains("illustrator") || (bundleId?.lowercased().contains("illustrator") == true) || pathLower.hasSuffix(".ai") || pathLower.hasSuffix(".svg") || pathLower.hasSuffix(".eps"))
        add(.conceptingLogo, 0.22, when: appLower.contains("figma") && (headerLower.contains("logo") || headerLower.contains("marks") || headerLower.contains("concepts") || headerLower.contains("vector")))
        add(.conceptingLogo, 0.35, when: pathLower.contains("03_") || pathLower.contains("/03 ") || pathLower.contains("/logo") || pathLower.contains("/concepts"))

        // Stage 4: Typography & Color System
        let typeColorWords = ["typography", "typeface", "font", "fonts", "kerning", "tracking", "leading", "type scale", "specimen", "opentype", "palette", "color system", "swatch", "swatches", "pantone", "cmyk", "oklch", "hex", "contrast", "coolors", "typewolf", "adobe fonts", "google fonts", "fontbase", "šriftas", "spalvos"]
        add(.typographyColor, Double(hasAny(typeColorWords, in: titleLower + " " + pathLower)) * 0.38, when: true)
        add(.typographyColor, Double(hasAny(typeColorWords, in: headerLower)) * 0.20, when: true)
        add(.typographyColor, 0.45, when: ["fontbase", "rightfont", "glyphs", "robofont"].contains { appLower.contains($0) })
        add(.typographyColor, 0.35, when: pathLower.contains("04_") || pathLower.contains("/04 ") || pathLower.contains("/typography") || pathLower.contains("/color") || pathLower.contains("/palette"))

        // Stage 5: Brand Applications & Mockups
        let mockupWords = ["mockup", "mockups", "packaging", "dieline", "stationery", "business card", "billboard", "poster", "merch", "apparel", "tote", "social media", "social templates", "smart object", "replace me", ".psd", ".psb", "3d", "render", "maketas", "pakuotė"]
        add(.applicationsMockups, Double(hasAny(mockupWords, in: titleLower + " " + pathLower)) * 0.38, when: true)
        add(.applicationsMockups, Double(hasAny(mockupWords, in: headerLower)) * 0.20, when: true)
        add(.applicationsMockups, 0.45, when: appLower.contains("photoshop") || appLower.contains("blender") || appLower.contains("dimension") || appLower.contains("spline") || pathLower.hasSuffix(".psd") || pathLower.hasSuffix(".psb") || pathLower.hasSuffix(".blend"))
        add(.applicationsMockups, 0.35, when: pathLower.contains("05_") || pathLower.contains("/05 ") || pathLower.contains("/mockups") || pathLower.contains("/applications") || pathLower.contains("/packaging"))

        // Stage 6: Guidelines & Handoff
        let guideWords = ["guidelines", "brand book", "brandbook", "brand manual", "style guide", "styleguide", "clearspace", "minimum size", "misuse", "do and don't", "do / don't", "handoff", "deliverables", "asset pack", "final assets", "export", "brand_assets", "gairės", "brandbukas"]
        add(.guidelinesHandoff, Double(hasAny(guideWords, in: titleLower + " " + pathLower)) * 0.40, when: true)
        add(.guidelinesHandoff, Double(hasAny(guideWords, in: headerLower)) * 0.22, when: true)
        add(.guidelinesHandoff, 0.42, when: appLower.contains("indesign") || appLower.contains("keynote") || pathLower.hasSuffix(".indd"))
        add(.guidelinesHandoff, 0.35, when: pathLower.contains("06_") || pathLower.contains("/06 ") || pathLower.contains("/guidelines") || pathLower.contains("/handoff") || pathLower.contains("/deliverables"))

        // Stage 7: Client Revisions & Feedback
        let revWords = ["client feedback", "revisions", "revision round", "changes requested", "feedback round", "comments", "loom", "amendments", "fixes", "round 2", "round 3", "kliento komentarai", "pataisymai"]
        add(.clientRevisions, Double(hasAny(revWords, in: titleLower + " " + pathLower)) * 0.42, when: true)
        add(.clientRevisions, Double(hasAny(revWords, in: headerLower)) * 0.22, when: true)
        add(.clientRevisions, 0.35, when: isRevisionSignal)
        add(.clientRevisions, 0.25, when: ["loom", "slack", "mail", "gmail"].contains { appLower.contains($0) || titleLower.contains($0) } && matchedClient != nil)
        add(.clientRevisions, 0.35, when: pathLower.contains("07_") || pathLower.contains("/revisions") || pathLower.contains("/feedback"))

        // Default fallback by design tool if no specific keywords matched yet
        if (scores.values.max() ?? 0) < 0.25 {
            if appLower.contains("illustrator") { scores[.conceptingLogo] = 0.55 }
            else if appLower.contains("photoshop") || appLower.contains("blender") { scores[.applicationsMockups] = 0.55 }
            else if appLower.contains("indesign") { scores[.guidelinesHandoff] = 0.55 }
            else if appLower.contains("figma") { scores[.conceptingLogo] = 0.45 }
        }

        let sorted = scores.sorted { $0.value > $1.value }
        guard let top = sorted.first, top.value > 0.15 else {
            return Classification(clientId: matchedClient, stage: nil, confidence: 0, revisionRound: revRound)
        }
        let second = sorted.dropFirst().first?.value ?? 0
        let rawConf = min(0.98, max(0.30, top.value - second * 0.25 + 0.35))
        return Classification(clientId: matchedClient, stage: top.key, confidence: rawConf, revisionRound: revRound)
    }

    /// Context carryover ("temporal sandwiching"): bridges unclassified reference spans (< 15 min) bounded by a known client/stage.
    static func applyTemporalSandwiching(_ entries: inout [BrandScreenEntry]) {
        guard entries.count >= 3 else { return }
        var i = 0
        while i < entries.count {
            guard let anchorClient = entries[i].clientId else { i += 1; continue }
            let anchorStage = entries[i].stage
            let anchorEnd = entries[i].until
            // Look ahead for the next entry with a client
            var j = i + 1
            while j < entries.count, entries[j].clientId == nil { j += 1 }
            if j > i + 1, j < entries.count, entries[j].clientId == anchorClient {
                let gap = entries[j].t.timeIntervalSince(anchorEnd)
                if gap <= 900 { // <= 15 minutes
                    for k in (i + 1)..<j {
                        entries[k].clientId = anchorClient
                        if entries[k].stage == nil, let anchorStage {
                            entries[k].stage = anchorStage
                            entries[k].stageConfidence = 0.68
                        }
                    }
                }
            }
            i = j
        }
    }
}

// MARK: - Per-Client Brand Stage Ledger & AI Optimization Engine

@MainActor
final class BrandWorkflowStore: ObservableObject {
    static let shared = BrandWorkflowStore()

    nonisolated static let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Butterfly/brands")
    nonisolated static let documentsRoot = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Butterfly Brands")

    private static let projectsFile = root.appendingPathComponent("projects.json")
    private static let pinnedClientKey = "brandWorkflowPinnedClientId"
    private static let pinnedStageKey = "brandWorkflowPinnedStage"

    @Published var projects: [ClientBrandProject] = []
    @Published var pinnedClientId: String? {
        didSet {
            if let pinnedClientId { UserDefaults.standard.set(pinnedClientId, forKey: Self.pinnedClientKey) }
            else { UserDefaults.standard.removeObject(forKey: Self.pinnedClientKey) }
        }
    }
    @Published var pinnedStage: BrandStage? {
        didSet {
            if let pinnedStage { UserDefaults.standard.set(pinnedStage.rawValue, forKey: Self.pinnedStageKey) }
            else { UserDefaults.standard.removeObject(forKey: Self.pinnedStageKey) }
        }
    }
    @Published private(set) var detectedClientId: String?
    @Published private(set) var detectedStage: BrandStage?
    @Published private(set) var rollups: [String: ClientBrandRollup] = [:]
    @Published private(set) var audits: [String: BrandWorkflowAudit] = [:]
    @Published var analyzingClientIds: Set<String> = []
    @Published var analysisError: String?

    private static let enc: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()
    private static let dec: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    init() {
        pinnedClientId = UserDefaults.standard.string(forKey: Self.pinnedClientKey)
        if let raw = UserDefaults.standard.string(forKey: Self.pinnedStageKey) {
            pinnedStage = BrandStage(rawValue: raw)
        }
        loadProjects()
        loadCachedRollupsAndAudits()
    }

    var activeClient: ClientBrandProject? {
        let id = pinnedClientId ?? detectedClientId ?? projects.first(where: { !$0.archived })?.id
        return projects.first { $0.id == id }
    }

    var activeStage: BrandStage? {
        pinnedStage ?? detectedStage
    }

    func recordLiveDetection(clientId: String?, stage: BrandStage?) {
        if let clientId { detectedClientId = clientId }
        if let stage { detectedStage = stage }
    }

    // MARK: Project Management

    func loadProjects() {
        try? FileManager.default.createDirectory(at: Self.root, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: Self.projectsFile),
           let loaded = try? Self.dec.decode([ClientBrandProject].self, from: data), !loaded.isEmpty {
            projects = loaded
        } else {
            let defaults = [
                ClientBrandProject(
                    id: "acme-corp",
                    name: "Acme Corp",
                    keywords: ["acme", "acmecorp", "acme_marks", "acme brand"],
                    hourlyRateOrBudgetHours: 40,
                    createdAt: Date(),
                    archived: false
                )
            ]
            projects = defaults
            saveProjects()
        }
    }

    func saveProjects() {
        try? FileManager.default.createDirectory(at: Self.root, withIntermediateDirectories: true)
        guard let data = try? Self.enc.encode(projects) else { return }
        try? data.write(to: Self.projectsFile, options: .atomic)
        for p in projects {
            let dir = Self.clientFolder(p.id)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            if let pd = try? Self.enc.encode(p) {
                try? pd.write(to: dir.appendingPathComponent("project.json"), options: .atomic)
            }
        }
    }

    @discardableResult
    func addProject(name: String, keywords: [String], budgetHours: Double? = nil) -> ClientBrandProject {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var slug = ClientBrandProject.slug(for: trimmed)
        var n = 2
        while projects.contains(where: { $0.id == slug }) { slug = "\(ClientBrandProject.slug(for: trimmed))-\(n)"; n += 1 }
        let kws = keywords.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let proj = ClientBrandProject(
            id: slug,
            name: trimmed,
            keywords: kws.isEmpty ? [trimmed.lowercased()] : kws,
            hourlyRateOrBudgetHours: budgetHours,
            createdAt: Date(),
            archived: false
        )
        projects.append(proj)
        saveProjects()
        _ = recomputeRollup(for: proj.id, entries: ScreenMemory.shared.allEntries)
        return proj
    }

    func updateProject(_ project: ClientBrandProject) {
        guard let idx = projects.firstIndex(where: { $0.id == project.id }) else { return }
        projects[idx] = project
        saveProjects()
        _ = recomputeRollup(for: project.id, entries: ScreenMemory.shared.allEntries)
    }

    func deleteProject(id: String) {
        projects.removeAll { $0.id == id }
        if pinnedClientId == id { pinnedClientId = nil }
        rollups[id] = nil
        audits[id] = nil
        saveProjects()
    }

    nonisolated static func clientFolder(_ clientId: String) -> URL {
        root.appendingPathComponent(clientId)
    }

    private func loadCachedRollupsAndAudits() {
        for p in projects {
            let dir = Self.clientFolder(p.id)
            if let d = try? Data(contentsOf: dir.appendingPathComponent("rollup.json")),
               let r = try? Self.dec.decode(ClientBrandRollup.self, from: d) {
                rollups[p.id] = r
            }
            if let d = try? Data(contentsOf: dir.appendingPathComponent("audit.json")),
               let a = try? Self.dec.decode(BrandWorkflowAudit.self, from: d) {
                audits[p.id] = a
            }
        }
    }

    // MARK: Aggregation & Rollup Computation

    func recomputeAllRollups(from entries: [BrandScreenEntry]) {
        var resolved = entries
        BrandClassifier.applyTemporalSandwiching(&resolved)
        for p in projects where !p.archived {
            _ = recomputeRollup(for: p.id, entries: resolved)
        }
    }

    @discardableResult
    func recomputeRollup(for clientId: String, entries: [BrandScreenEntry]) -> ClientBrandRollup {
        let projectName = projects.first(where: { $0.id == clientId })?.name ?? clientId
        var filtered = entries.filter { $0.clientId == clientId }
        // If no entries explicitly tagged yet and only 1 project exists or it's pinned, attribute design-tool entries
        if filtered.isEmpty, projects.count == 1 || pinnedClientId == clientId {
            filtered = entries.filter { $0.stage != nil || BrandClassifier.isCreationApp($0.app, bundleId: $0.bundleId) }
        }
        filtered.sort { $0.t < $1.t }

        // 1. Build ActivitySpans (merge consecutive entries with same stage + app + title within 120s)
        var spans: [ActivitySpan] = []
        for e in filtered {
            let st = e.stage ?? BrandClassifier.localClassify(
                app: e.app, bundleId: e.bundleId, title: e.title, documentPath: e.documentPath,
                text: e.text, projects: projects, pinnedClientId: clientId, pinnedStage: nil
            ).stage ?? .conceptingLogo

            if var last = spans.last, last.stage == st, last.app == e.app, last.title == e.title, e.t.timeIntervalSince(last.to) < 120 {
                let delta = max(4, Int(e.until.timeIntervalSince(e.t)) + 4)
                last.to = max(last.to, e.until)
                last.activeInputSeconds += max(e.activeInputSeconds, delta / 2)
                last.visualChanges += max(1, e.visualChanges)
                if e.text.count > last.text.count { last.text = e.text }
                spans[spans.count - 1] = last
            } else {
                spans.append(ActivitySpan(
                    from: e.t,
                    to: e.until,
                    app: e.app,
                    bundleId: e.bundleId,
                    title: e.title,
                    documentPath: e.documentPath,
                    text: e.text,
                    activeInputSeconds: max(4, e.activeInputSeconds),
                    visualChanges: max(1, e.visualChanges),
                    clientId: clientId,
                    stage: st,
                    stageConfidence: e.stageConfidence ?? 0.75,
                    revisionRound: e.revisionRound ?? 0
                ))
            }
        }

        // 2. Roll up ActivitySpans into StageSessionBlocks (consecutive spans of same stage with gap < 10 min)
        var blocks: [StageSessionBlock] = []
        for sp in spans {
            guard let st = sp.stage else { continue }
            let dur = Int(sp.durationSeconds)
            let isCreate = BrandClassifier.isCreationApp(sp.app, bundleId: sp.bundleId)
            let isRef = !isCreate && BrandClassifier.isReferenceApp(sp.app, bundleId: sp.bundleId)
            let createSec = isCreate ? dur : 0
            let refSec = isRef ? dur : 0

            if var last = blocks.last, last.stage == st, sp.from.timeIntervalSince(last.to) < 600 {
                let switched = last.sampleTitles.last != "\(sp.app): \(sp.title)"
                last.to = max(last.to, sp.to)
                last.durationSeconds += dur
                last.focusedCreationSeconds += createSec
                last.referenceSeconds += refSec
                last.activeInputSeconds += sp.activeInputSeconds
                if switched { last.contextSwitches += 1 }
                last.visualChanges += sp.visualChanges
                last.apps[sp.app, default: 0] += dur
                let label = sp.title.isEmpty ? sp.app : "\(sp.app) · \(sp.title)"
                if !last.sampleTitles.contains(label) && last.sampleTitles.count < 5 {
                    last.sampleTitles.append(label)
                }
                last.revisionRound = max(last.revisionRound, sp.revisionRound ?? 0)
                blocks[blocks.count - 1] = last
            } else {
                let label = sp.title.isEmpty ? sp.app : "\(sp.app) · \(sp.title)"
                blocks.append(StageSessionBlock(
                    clientId: clientId,
                    stage: st,
                    from: sp.from,
                    to: sp.to,
                    durationSeconds: dur,
                    focusedCreationSeconds: createSec,
                    referenceSeconds: refSec,
                    activeInputSeconds: sp.activeInputSeconds,
                    contextSwitches: 0,
                    visualChanges: sp.visualChanges,
                    apps: [sp.app: dur],
                    sampleTitles: [label],
                    revisionRound: sp.revisionRound ?? 0
                ))
            }
        }

        // 3. Detect Stage Regressions (backtracking from downstream stage j to earlier stage i after downstream logged >= 15 min)
        var cumulativeStageSeconds: [BrandStage: Int] = [:]
        var highestDownstream: BrandStage?
        var regressions: [StageRegressionEvent] = []
        var reworkSecondsByStage: [BrandStage: Int] = [:]

        for b in blocks {
            cumulativeStageSeconds[b.stage, default: 0] += b.durationSeconds
            if let high = highestDownstream, b.stage.index < high.index, b.stage != .clientRevisions,
               (cumulativeStageSeconds[high] ?? 0) >= 900 {
                let mins = max(1, b.durationSeconds / 60)
                reworkSecondsByStage[b.stage, default: 0] += b.durationSeconds
                regressions.append(StageRegressionEvent(
                    fromStage: high,
                    toStage: b.stage,
                    date: b.from,
                    minutesLost: mins,
                    summary: b.sampleTitles.first ?? "\(high.shortTitle) → \(b.stage.shortTitle)"
                ))
            }
            if b.stage != .clientRevisions, (cumulativeStageSeconds[b.stage] ?? 0) >= 900 {
                if highestDownstream == nil || b.stage.index > highestDownstream!.index {
                    highestDownstream = b.stage
                }
            }
        }

        // 4. Compute Per-Stage Rollup Metrics
        let totalSec = max(1, blocks.reduce(0) { $0 + $1.durationSeconds })
        let totalMin = max(0, (blocks.reduce(0) { $0 + $1.durationSeconds } + 30) / 60)
        var stageMetrics: [StageRollupMetrics] = []

        for st in BrandStage.allCases {
            let stBlocks = blocks.filter { $0.stage == st }
            let stSec = stBlocks.reduce(0) { $0 + $1.durationSeconds }
            let stMin = stSec > 0 ? max(1, (stSec + 30) / 60) : 0
            let createMin = (stBlocks.reduce(0) { $0 + $1.focusedCreationSeconds } + 30) / 60
            let refMin = (stBlocks.reduce(0) { $0 + $1.referenceSeconds } + 30) / 60
            let share = blocks.isEmpty ? 0 : (Double(stSec) / Double(totalSec)) * 100.0
            let count = stBlocks.count
            let avgMin = count > 0 ? max(1, stMin / count) : 0
            let longestMin = (stBlocks.map(\.durationSeconds).max() ?? 0) / 60
            let fragmented = stBlocks.filter { $0.durationSeconds < 900 && $0.contextSwitches >= 3 }.count

            var appSec: [String: Int] = [:]
            for b in stBlocks {
                for (k, v) in b.apps { appSec[k, default: 0] += v }
            }
            let appMin = appSec.mapValues { max(1, ($0 + 30) / 60) }
            let topApps = appSec.sorted { $0.value > $1.value }.map(\.key)
            let topTransition = topApps.count >= 2 ? "\(topApps[0]) ↔ \(topApps[1])" : nil

            let totalSwitches = stBlocks.reduce(0) { $0 + $1.contextSwitches }
            let switchesPerHr = stSec > 0 ? Double(totalSwitches) / max(0.1, Double(stSec) / 3600.0) : 0
            let reworkMin = ((reworkSecondsByStage[st] ?? 0) + (st == .clientRevisions ? stSec : 0)) / 60

            let stuck = stBlocks.filter { $0.durationSeconds >= 2700 && ($0.thrashScore >= 0.45 || $0.referenceSeconds > $0.focusedCreationSeconds) }
                .prefix(3)
                .map { b in
                    let f = DateFormatter(); f.dateFormat = "MMM d HH:mm"
                    return "\(f.string(from: b.from)) (\(b.durationSeconds / 60)m, \(b.referenceSeconds / 60)m ref) · \(b.sampleTitles.first ?? b.stage.shortTitle)"
                }

            stageMetrics.append(StageRollupMetrics(
                stage: st,
                activeMinutes: stMin,
                shareOfTotalPercent: (share * 10).rounded() / 10,
                focusedCreationMinutes: createMin,
                referenceMinutes: refMin,
                sessionCount: count,
                avgSessionMinutes: avgMin,
                longestDeepWorkMinutes: longestMin,
                fragmentedSessionsCount: fragmented,
                appBreakdown: appMin,
                contextSwitchesPerHour: (switchesPerHr * 10).rounded() / 10,
                revisionLoopMinutes: reworkMin,
                topTransition: topTransition,
                stuckSessions: Array(stuck)
            ))
        }

        let totalCreateMin = stageMetrics.reduce(0) { $0 + $1.focusedCreationMinutes }
        let totalRefMin = stageMetrics.reduce(0) { $0 + $1.referenceMinutes }
        let totalReworkMin = regressions.reduce(0) { $0 + $1.minutesLost } + (stageMetrics.first { $0.stage == .clientRevisions }?.activeMinutes ?? 0)
        let allSwitches = blocks.reduce(0) { $0 + $1.contextSwitches }
        let overallSwitchesHr = blocks.isEmpty ? 0 : (Double(allSwitches) / max(0.1, Double(totalSec) / 3600.0) * 10).rounded() / 10

        let rollup = ClientBrandRollup(
            clientId: clientId,
            clientName: projectName,
            updatedAt: Date(),
            totalActiveMinutes: totalMin,
            focusedCreationMinutes: totalCreateMin,
            referenceMinutes: totalRefMin,
            totalReworkMinutes: totalReworkMin,
            avgSwitchesPerHour: overallSwitchesHr,
            stages: stageMetrics,
            regressions: regressions
        )
        rollups[clientId] = rollup

        // Persist rollup.json and today's session blocks
        let dir = Self.clientFolder(clientId)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let d = try? Self.enc.encode(rollup) {
            try? d.write(to: dir.appendingPathComponent("rollup.json"), options: .atomic)
        }
        return rollup
    }

    // MARK: Tier 2 Periodic Batch AI Classification (`refineBatch`)

    /// Resolves low-confidence or untagged screen entries using Gemini Flash.
    func refineAmbiguousEntries(_ entries: [BrandScreenEntry]) async -> [Int: (clientId: String?, stage: BrandStage, confidence: Double)] {
        guard let key = Keychain.geminiKey, !entries.isEmpty else { return [:] }
        let candidates = entries.enumerated().filter { (_, e) in
            e.stage == nil || (e.stageConfidence ?? 0) < 0.75
        }.suffix(25)
        guard !candidates.isEmpty else { return [:] }

        let clientList = projects.filter { !$0.archived }.map { "\($0.id) (\($0.name): \($0.keywords.joined(separator: ", ")))" }.joined(separator: "; ")
        let stageList = BrandStage.allCases.map { "\($0.rawValue): \($0.title)" }.joined(separator: ", ")
        let rows = candidates.map { (idx, e) in
            let snippet = e.text.replacingOccurrences(of: "\n", with: " ").prefix(160)
            return "[\(idx)] app=\(e.app) | title=\(e.title) | path=\(e.documentPath ?? "-") | ocr=\(snippet)"
        }.joined(separator: "\n")

        let prompt = """
        You classify a brand designer's window captures into client brand projects and 7 canonical brand design stages.
        Available clients: \(clientList.isEmpty ? "none" : clientList)
        Stages: \(stageList)

        Captures:
        \(rows)

        Return ONLY a JSON array of objects:
        [{"index": 0, "clientId": "slug-or-null", "stage": "stage_id", "confidence": 0.85}]
        """

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": [
                "temperature": 0.1,
                "maxOutputTokens": 2048,
                "responseMimeType": "application/json",
                "thinkingConfig": ["thinkingBudget": 0]
            ]
        ]

        guard let resp = try? await MeetingTranscriber.request("POST", "/v1beta/models/\(MeetingTranscriber.model):generateContent", key: key, json: body, timeout: 45),
              let cand = (resp["candidates"] as? [[String: Any]])?.first,
              let parts = (cand["content"] as? [String: Any])?["parts"] as? [[String: Any]],
              let text = parts.compactMap({ $0["text"] as? String }).joined().data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: text) as? [[String: Any]] else {
            return [:]
        }

        var out: [Int: (clientId: String?, stage: BrandStage, confidence: Double)] = [:]
        for item in arr {
            guard let idx = item["index"] as? Int,
                  let stRaw = item["stage"] as? String,
                  let st = BrandStage(rawValue: stRaw) else { continue }
            let cid = (item["clientId"] as? String).flatMap { $0 == "null" || $0.isEmpty ? nil : $0 }
            let conf = item["confidence"] as? Double ?? 0.85
            out[idx] = (cid, st, conf)
        }
        return out
    }

    // MARK: AI Workflow Analysis & Optimization Engine

    func analyzeWorkflow(for clientId: String) async {
        guard !analyzingClientIds.contains(clientId) else { return }
        guard let key = Keychain.geminiKey else {
            analysisError = "Add your Gemini API key in Settings › API Keys to run AI workflow analysis."
            return
        }
        analyzingClientIds.insert(clientId)
        analysisError = nil
        defer { analyzingClientIds.remove(clientId) }

        // First refine any ambiguous recent entries via Gemini Flash
        await ScreenMemory.shared.refineRecentWithAI()
        let rollup = recomputeRollup(for: clientId, entries: ScreenMemory.shared.allEntries)

        let payload: [String: Any] = [
            "client": rollup.clientName,
            "totalHours": (rollup.totalHours * 10).rounded() / 10,
            "focusedCreationMinutes": rollup.focusedCreationMinutes,
            "referenceMinutes": rollup.referenceMinutes,
            "totalReworkMinutes": rollup.totalReworkMinutes,
            "avgSwitchesPerHour": rollup.avgSwitchesPerHour,
            "stages": rollup.stages.map { s in
                var dict: [String: Any] = [
                    "stage": s.stage.rawValue,
                    "title": s.stage.title,
                    "minutes": s.activeMinutes,
                    "hours": (Double(s.activeMinutes) / 60.0 * 10).rounded() / 10,
                    "sharePct": s.shareOfTotalPercent,
                    "benchmarkSharePct": s.stage.benchmarkSharePercent,
                    "focusedCreationMinutes": s.focusedCreationMinutes,
                    "referenceMinutes": s.referenceMinutes,
                    "apps": s.appBreakdown,
                    "switchesPerHour": s.contextSwitchesPerHour,
                    "fragmentedSessions": s.fragmentedSessionsCount,
                    "revisionLoopMinutes": s.revisionLoopMinutes
                ]
                if let top = s.topTransition { dict["topTransition"] = top }
                if !s.stuckSessions.isEmpty { dict["stuckSessions"] = s.stuckSessions }
                return dict
            },
            "regressions": rollup.regressions.map { r in
                [
                    "from": r.fromStage.rawValue,
                    "to": r.toStage.rawValue,
                    "minutesLost": r.minutesLost,
                    "summary": r.summary
                ]
            }
        ]

        let jsonTelemetry = (try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted]))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"

        let prompt = """
        You are an expert design operations and brand identity workflow advisor.
        Analyze the following telemetry captured from a brand designer's Mac while working on the client brand "\(rollup.clientName)".
        Note: Even if the project has a small sample of logged time so far, diagnose the observed patterns (or stage balance vs. studio benchmarks) and provide concrete, high-leverage workflow optimizations tailored to their actual apps (Figma, Illustrator, Photoshop, browser reference tools, etc.).

        Telemetry JSON:
        \(jsonTelemetry)

        Return ONLY a valid JSON object matching this exact schema:
        {
          "executiveSummary": "2-3 concise sentences diagnosing where time went, main context-switch or revision bottlenecks, and total time-saving opportunity.",
          "totalEstimatedHoursSaved": 4.5,
          "bottlenecks": [
            {
              "stage": "concepting_logo",
              "headline": "Short bottleneck title (e.g. Reference drift during vector execution)",
              "diagnosis": "Specific evidence-backed explanation referencing apps, switch rates, or stage regressions.",
              "hoursImpacted": 2.1
            }
          ],
          "prescriptions": [
            {
              "category": "Tool & Asset Pipeline | Process Gate | Stage Timeboxing | Template & Automation",
              "title": "Actionable recommendation title",
              "action": "Concrete step-by-step workflow change the designer can apply immediately.",
              "estimatedHoursSaved": 1.5
            }
          ]
        }
        """

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": [
                "temperature": 0.2,
                "maxOutputTokens": 4096,
                "responseMimeType": "application/json"
            ]
        ]

        do {
            var responseDict: [String: Any]?
            for m in [MeetingTranscriber.model, MeetingTranscriber.fallbackModel] {
                if let r = try? await MeetingTranscriber.request("POST", "/v1beta/models/\(m):generateContent", key: key, json: body, timeout: 90) {
                    responseDict = r
                    break
                }
            }
            guard let d = responseDict,
                  let cand = (d["candidates"] as? [[String: Any]])?.first,
                  let parts = (cand["content"] as? [String: Any])?["parts"] as? [[String: Any]] else {
                throw MeetingTranscriber.Failure(message: "Gemini returned no workflow analysis.")
            }
            let rawText = parts.filter { $0["thought"] as? Bool != true }.compactMap { $0["text"] as? String }.joined()
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let cleaned = Self.stripCodeFences(rawText)
            guard let jsonData = cleaned.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
                throw MeetingTranscriber.Failure(message: "Could not parse AI workflow recommendations.")
            }

            let bottlenecks: [BrandWorkflowAudit.Bottleneck] = ((obj["bottlenecks"] as? [[String: Any]]) ?? []).compactMap { b in
                guard let headline = b["headline"] as? String, let diagnosis = b["diagnosis"] as? String else { return nil }
                let stageRaw = b["stage"] as? String ?? "concepting_logo"
                let stageTitle = BrandStage(rawValue: stageRaw)?.title ?? stageRaw
                let hrs = (b["hoursImpacted"] as? NSNumber)?.doubleValue ?? 0.5
                return BrandWorkflowAudit.Bottleneck(stage: stageTitle, headline: headline, diagnosis: diagnosis, hoursImpacted: hrs)
            }

            let prescriptions: [BrandWorkflowAudit.Prescription] = ((obj["prescriptions"] as? [[String: Any]]) ?? []).compactMap { p in
                guard let title = p["title"] as? String, let action = p["action"] as? String else { return nil }
                let cat = p["category"] as? String ?? "Workflow Optimization"
                let saved = (p["estimatedHoursSaved"] as? NSNumber)?.doubleValue ?? 1.0
                return BrandWorkflowAudit.Prescription(category: cat, title: title, action: action, estimatedHoursSaved: saved)
            }

            let totalSaved = (obj["totalEstimatedHoursSaved"] as? NSNumber)?.doubleValue
                ?? prescriptions.reduce(0) { $0 + $1.estimatedHoursSaved }
            let summary = (obj["executiveSummary"] as? String) ?? "Workflow analysis completed for \(rollup.clientName)."

            var audit = BrandWorkflowAudit(
                clientId: clientId,
                clientName: rollup.clientName,
                generatedAt: Date(),
                totalHoursAnalyzed: (rollup.totalHours * 10).rounded() / 10,
                totalEstimatedHoursSaved: (totalSaved * 10).rounded() / 10,
                executiveSummary: summary,
                bottlenecks: bottlenecks,
                prescriptions: prescriptions,
                markdownPath: nil
            )

            // Write Markdown report to ~/Documents/Butterfly Brands/<Client>/workflow-audit.md
            let mdURL = saveMarkdownReport(audit: audit, rollup: rollup)
            audit.markdownPath = mdURL?.path

            audits[clientId] = audit
            let dir = Self.clientFolder(clientId)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            if let encoded = try? Self.enc.encode(audit) {
                try? encoded.write(to: dir.appendingPathComponent("audit.json"), options: .atomic)
            }
            if let mdURL, let md = try? String(contentsOf: mdURL, encoding: .utf8), Cortex.connected {
                Task { _ = await Cortex.sendDocument(id: "brand-audit-\(clientId)", title: "\(rollup.clientName) Brand Workflow Audit", markdown: md) }
            }
        } catch {
            analysisError = error.localizedDescription
        }
    }

    private static func stripCodeFences(_ s: String) -> String {
        var out = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if out.hasPrefix("```") {
            if let nl = out.firstIndex(of: "\n") { out = String(out[out.index(after: nl)...]) }
            if out.hasSuffix("```") { out = String(out.dropLast(3)) }
        }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func saveMarkdownReport(audit: BrandWorkflowAudit, rollup: ClientBrandRollup) -> URL? {
        let safeName = rollup.clientName.replacingOccurrences(of: "/", with: "-")
        let folder = Self.documentsRoot.appendingPathComponent(safeName)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("workflow-audit.md")

        var md = "# \(rollup.clientName) — Brand Workflow Stage Audit\n\n"
        md += "_Generated \(audit.generatedAt.formatted(date: .abbreviated, time: .shortened)) · Total tracked: \(String(format: "%.1fh", rollup.totalHours)) (\(rollup.totalActiveMinutes)m) · Est. savings: ~\(String(format: "%.1fh", audit.totalEstimatedHoursSaved))/brand_\n\n"
        md += "## Executive Summary\n\n\(audit.executiveSummary)\n\n"
        md += "## 7-Stage Time Breakdown\n\n"
        md += "| Stage | Time | Share | Creation vs. Ref | Switches/hr | Top Apps |\n"
        md += "|---|---|---|---|---|---|\n"
        for s in rollup.stages {
            let apps = s.appBreakdown.sorted { $0.value > $1.value }.prefix(3).map { "\($0.key) (\($0.value)m)" }.joined(separator: ", ")
            md += "| \(s.stage.title) | \(s.activeMinutes)m | \(String(format: "%.1f%%", s.shareOfTotalPercent)) | \(s.focusedCreationMinutes)m / \(s.referenceMinutes)m | \(String(format: "%.1f", s.contextSwitchesPerHour)) | \(apps.isEmpty ? "—" : apps) |\n"
        }
        if !audit.bottlenecks.isEmpty {
            md += "\n## Diagnosed Bottlenecks\n\n"
            for b in audit.bottlenecks {
                md += "- **\(b.stage) — \(b.headline)** (~\(String(format: "%.1fh", b.hoursImpacted)) impacted): \(b.diagnosis)\n"
            }
        }
        if !audit.prescriptions.isEmpty {
            md += "\n## Workflow Optimization Prescriptions\n\n"
            for p in audit.prescriptions {
                md += "### \(p.title) (`\(p.category)` · Save ~\(String(format: "%.1fh", p.estimatedHoursSaved))/brand)\n\(p.action)\n\n"
            }
        }
        try? md.write(to: file, atomically: true, encoding: .utf8)
        return file
    }
}
