import AppKit
import CryptoKit
import ScreenCaptureKit

/// Captures the front window every 4 seconds, masks sensitive/typed fields, extracts OCR + document path metadata,
/// and classifies each activity span into client brand projects and 7 canonical brand design stages.
/// Files: ~/Library/Application Support/Butterfly/screen/YYYY-MM-DD.jsonl, kept 30 days.
@MainActor
final class ScreenMemory {
    static let shared = ScreenMemory()

    typealias Entry = BrandScreenEntry

    nonisolated static let images = folder.appendingPathComponent("img")
    /// Frames are kept a week (text stays 30 days).
    static let imageDays = 7

    nonisolated static let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Butterfly/screen")
    static let key = "screenMemory"
    var enabled: Bool {
        get { UserDefaults.standard.object(forKey: Self.key) == nil ? true : UserDefaults.standard.bool(forKey: Self.key) }
        set { UserDefaults.standard.set(newValue, forKey: Self.key); if newValue { start() } else { stop() } }
    }

    private var timer: Timer?
    private var refineTimer: Timer?
    private var busy = false
    private var lastHash: [UInt8] = []
    private var lastTokens: Set<String> = []
    private var recent: [Entry] = []      // today + the last days, in memory for search and stage rollup
    private var loadedDays: Set<String> = []
    private(set) var count = 0
    var debug = ProcessInfo.processInfo.environment["BUTTERFLY_MEMORY_DEBUG"] != nil
    private func log(_ s: String) { if debug { print("  memory:", s) } }

    var allEntries: [Entry] { recent }

    /// Apps whose windows are never read. Yours to edit in Settings; these are the defaults (password managers, banks, private chats).
    nonisolated static let excludedKey = "screenMemoryExcludedApps"
    nonisolated static let defaultExcluded = ["1Password", "Bitwarden", "Keychain Access", "Passwords", "Messages", "WhatsApp", "Signal", "Telegram", "Revolut", "Swedbank", "SEB", "Luminor", "Wise", "Banking", "Bank"]
    nonisolated static var excludedApps: [String] {
        get { UserDefaults.standard.stringArray(forKey: excludedKey) ?? defaultExcluded }
        set { UserDefaults.standard.set(newValue, forKey: excludedKey) }
    }
    nonisolated private static var skipApps: Set<String> { Set(excludedApps).union(["Butterfly", "loginwindow"]) }
    private static let skipTitles = ["private browsing", "incognito", "private window"]

    /// Bytes used by the text files and frames on disk.
    nonisolated static var diskUsage: Int64 {
        guard let e = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        var n: Int64 = 0
        for case let u as URL in e { n += Int64((try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0) }
        return n
    }

    func start() {
        guard enabled, timer == nil else { return }
        load(days: 14)
        prune()
        BrandWorkflowStore.shared.recomputeAllRollups(from: recent)
        timer = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in Task { @MainActor in await self?.tick() } }
        refineTimer = Timer.scheduledTimer(withTimeInterval: 900, repeats: true) { [weak self] _ in Task { @MainActor in await self?.refineRecentWithAI() } }
    }

    func stop() {
        timer?.invalidate(); timer = nil
        refineTimer?.invalidate(); refineTimer = nil
    }

    // MARK: Capture

    private func tick() async {
        guard enabled, !busy else { log("skip: \(enabled ? "busy" : "disabled")"); return }
        // Not when the screen is locked, nobody's there, or the app is a password manager.
        if let s = CGSessionCopyCurrentDictionary() as? [String: Any], (s["CGSSessionScreenIsLocked"] as? Bool) == true { return }
        let sinceMove = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .mouseMoved)
        let sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        let sinceClick = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .leftMouseDown)
        if sinceMove > 90 && sinceKey > 90 && sinceClick > 90 { log("skip: idle"); return }
        guard let app = NSWorkspace.shared.frontmostApplication, let name = app.localizedName, !Self.isExcluded(name),
              app.bundleIdentifier != Bundle.main.bundleIdentifier else { log("skip: app"); return }
        let title = ScreenReader.windowTitle(app)
        if Self.skipTitles.contains(where: { title.lowercased().contains($0) }) { log("skip: private"); return }
        let docPath = ScreenReader.documentPath(app)
        let activelyManipulating = (sinceKey < 10 || sinceClick < 10)
        let activeTickSec = activelyManipulating ? 4 : 0

        busy = true; defer { busy = false }
        var shot: (image: CGImage, frame: CGRect)?
        do { shot = try await ScreenReader.windowCapture(app) } catch { NSLog("ScreenMemory: capture failed: %@", "\(error)"); return }
        guard let shot else { NSLog("ScreenMemory: no window for %@", name); return }
        // What you type stays yours: text fields, composers and password boxes are painted over before OCR and storage.
        let fields = await ScreenReader.inputFrames(pid: app.processIdentifier)
        let image = ScreenReader.mask(shot.image, window: shot.frame, fields: fields)
        if !fields.isEmpty { log("masked \(fields.count) inputs") }
        if debug, let d = Self.jpeg(image, maxSide: 1400, quality: 0.6) { try? d.write(to: URL(fileURLWithPath: "/tmp/butterfly-last-frame.jpg")) }
        // Cheap change detection: a 16×16 grey thumbnail; only OCR when the window really changed.
        let h = Self.thumbHash(image)
        if Self.distance(h, lastHash) < 10 {
            if var last = recent.last, last.app == name, Date().timeIntervalSince(last.until) < 30 {
                last.until = Date()
                last.activeInputSeconds += activeTickSec
                recent[recent.count - 1] = last
                rewriteToday()
                if let cid = last.clientId { BrandWorkflowStore.shared.recomputeRollup(for: cid, entries: recent) }
            }
            log("same frame (\(name))")
            return
        }
        lastHash = h
        guard let text = try? await ScreenReader.text(in: image), text.count >= 20 else { return }
        let tokens = Set(ScreenMemory.tokens(text))

        let store = BrandWorkflowStore.shared
        let classified = BrandClassifier.localClassify(
            app: name,
            bundleId: app.bundleIdentifier,
            title: title,
            documentPath: docPath,
            text: text,
            projects: store.projects,
            pinnedClientId: store.pinnedClientId,
            pinnedStage: store.pinnedStage
        )
        store.recordLiveDetection(clientId: classified.clientId, stage: classified.stage)

        // Same content as the last entry (scrolled a little, cursor moved): extend it instead of storing again.
        if !lastTokens.isEmpty, Self.jaccard(tokens, lastTokens) > 0.85, var last = recent.last, last.app == name {
            last.until = Date()
            last.activeInputSeconds += activeTickSec
            last.visualChanges += 1
            if text.count > last.text.count { last.text = text }
            if last.documentPath == nil, let docPath { last.documentPath = docPath }
            if last.clientId == nil, let cid = classified.clientId { last.clientId = cid }
            if let st = classified.stage, (classified.confidence >= (last.stageConfidence ?? 0)) {
                last.stage = st
                last.stageConfidence = classified.confidence
            }
            recent[recent.count - 1] = last
            lastTokens = tokens
            rewriteToday()
            store.recomputeAllRollups(from: recent)
            return
        }
        lastTokens = tokens
        let now = Date()
        let e = Entry(
            t: now,
            until: now,
            app: name,
            bundleId: app.bundleIdentifier,
            title: String(title.prefix(120)),
            documentPath: docPath,
            text: String(text.prefix(6000)),
            image: saveImage(image, at: now),
            activeInputSeconds: max(1, activeTickSec),
            visualChanges: 1,
            clientId: classified.clientId,
            stage: classified.stage,
            stageConfidence: classified.confidence,
            revisionRound: classified.revisionRound
        )
        recent.append(e)
        count += 1
        append(e)
        store.recomputeAllRollups(from: recent)
        log("saved \(name) · \(title.prefix(40)) · stage=\(e.stage?.rawValue ?? "none") · client=\(e.clientId ?? "none")")
    }

    /// Periodic Tier 2 AI refinement of low-confidence entries.
    func refineRecentWithAI() async {
        let updates = await BrandWorkflowStore.shared.refineAmbiguousEntries(recent)
        guard !updates.isEmpty else { return }
        var touchedToday = false
        let today = Self.day(Date())
        for (idx, upd) in updates where recent.indices.contains(idx) {
            if let cid = upd.clientId { recent[idx].clientId = cid }
            recent[idx].stage = upd.stage
            recent[idx].stageConfidence = upd.confidence
            if Self.day(recent[idx].t) == today { touchedToday = true }
        }
        if touchedToday { rewriteToday() }
        BrandWorkflowStore.shared.recomputeAllRollups(from: recent)
    }

    /// Frames are encrypted with a per-user key from the Keychain before they touch the disk (`.jpg.enc`), ~100–200 KB each.
    private func saveImage(_ image: CGImage, at t: Date) -> String? {
        try? FileManager.default.createDirectory(at: Self.images, withIntermediateDirectories: true)
        guard let data = Self.jpeg(image, maxSide: 1400, quality: 0.55), let sealed = try? ChaChaPoly.seal(data, using: Keychain.screenKey).combined else { return nil }
        let name = String(format: "%.0f.jpg.enc", t.timeIntervalSince1970)
        return (try? sealed.write(to: Self.images.appendingPathComponent(name))) != nil ? name : nil
    }

    /// "Bank" excludes "Bank of X" too; matching is by whole word, case-insensitive.
    nonisolated static func isExcluded(_ appName: String) -> Bool {
        let name = appName.lowercased()
        let words = Set(name.split { !$0.isLetter && !$0.isNumber }.map(String.init))
        return skipApps.contains { let s = $0.lowercased(); return s == name || words.contains(s) || (s.contains(" ") && name.contains(s)) }
    }

    nonisolated static func jpeg(_ image: CGImage, maxSide: CGFloat, quality: CGFloat) -> Data? {
        let scale = min(1, maxSide / CGFloat(max(image.width, image.height)))
        let w = Int(CGFloat(image.width) * scale), h = Int(CGFloat(image.height) * scale)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage().flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .jpeg, properties: [.compressionFactor: quality]) }
    }

    /// The saved frame for an entry, re-encoded small enough for the model. Older plain .jpg files still read.
    nonisolated static func frame(_ e: Entry, maxSide: CGFloat = 1100) -> Data? {
        guard let n = e.image, var data = try? Data(contentsOf: images.appendingPathComponent(n)) else { return nil }
        if n.hasSuffix(".enc") {
            guard let box = try? ChaChaPoly.SealedBox(combined: data), let open = try? ChaChaPoly.open(box, using: Keychain.screenKey) else { return nil }
            data = open
        }
        guard let img = NSImage(data: data)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        return jpeg(img, maxSide: maxSide, quality: 0.6)
    }

    nonisolated static func thumbHash(_ image: CGImage) -> [UInt8] {
        let n = 16
        guard let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) else { return [] }
        ctx.interpolationQuality = .low
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: n, height: n))
        guard let p = ctx.data else { return [] }
        return Array(UnsafeBufferPointer(start: p.assumingMemoryBound(to: UInt8.self), count: n * n))
    }
    nonisolated static func distance(_ a: [UInt8], _ b: [UInt8]) -> Int {
        guard a.count == b.count, !a.isEmpty else { return .max }
        return zip(a, b).reduce(0) { $0 + (abs(Int($1.0) - Int($1.1)) > 24 ? 1 : 0) }
    }
    nonisolated static func jaccard(_ a: Set<String>, _ b: Set<String>) -> Double {
        let u = a.union(b).count
        return u == 0 ? 1 : Double(a.intersection(b).count) / Double(u)
    }

    // MARK: Storage

    private static func day(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: d) }
    private static func file(_ day: String) -> URL { folder.appendingPathComponent(day + ".jsonl") }
    private static let enc: JSONEncoder = { let e = JSONEncoder(); e.dateEncodingStrategy = .secondsSince1970; return e }()
    private static let dec: JSONDecoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .secondsSince1970; return d }()

    private func append(_ e: Entry) {
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        guard var d = try? Self.enc.encode(e) else { return }
        d.append(0x0A)
        let url = Self.file(Self.day(e.t))
        if let h = try? FileHandle(forWritingTo: url) { defer { try? h.close() }; _ = try? h.seekToEnd(); try? h.write(contentsOf: d) }
        else { try? d.write(to: url) }
    }

    /// The last entry was extended: rewrite today's file (small, once per change).
    private func rewriteToday() {
        let today = Self.day(Date())
        let lines = recent.filter { Self.day($0.t) == today }.compactMap { try? Self.enc.encode($0) }.compactMap { String(data: $0, encoding: .utf8) }
        try? (lines.joined(separator: "\n") + "\n").write(to: Self.file(today), atomically: true, encoding: .utf8)
    }

    private func load(days: Int) {
        for i in 0..<days {
            let d = Self.day(Date().addingTimeInterval(-Double(i) * 86400))
            guard loadedDays.insert(d).inserted, let s = try? String(contentsOf: Self.file(d), encoding: .utf8) else { continue }
            recent += s.split(separator: "\n").compactMap { try? Self.dec.decode(Entry.self, from: Data($0.utf8)) }
        }
        recent.sort { $0.t < $1.t }
        count = recent.count
    }

    private func prune() {
        let keep = Set((0..<30).map { Self.day(Date().addingTimeInterval(-Double($0) * 86400)) })
        for f in (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil)) ?? [] where f.pathExtension == "jsonl" && !keep.contains(f.deletingPathExtension().lastPathComponent) {
            try? FileManager.default.removeItem(at: f)
        }
        let cutoff = Date().addingTimeInterval(-Double(Self.imageDays) * 86400).timeIntervalSince1970
        for f in (try? FileManager.default.contentsOfDirectory(at: Self.images, includingPropertiesForKeys: nil)) ?? [] {
            if let stem = f.lastPathComponent.split(separator: ".").first, let t = Double(stem), t < cutoff { try? FileManager.default.removeItem(at: f) }
        }
    }

    func forgetAll() {
        stop()
        try? FileManager.default.removeItem(at: Self.folder)
        recent = []; loadedDays = []; count = 0; lastHash = []; lastTokens = []
        BrandWorkflowStore.shared.recomputeAllRollups(from: [])
        if enabled { start() }
    }

    struct Span { let from: Date; let to: Date; let app: String; let title: String; let text: String; let stage: BrandStage?; let clientId: String? }

    /// What was on screen in a period, merged into spans per app+window, longest first within time order.
    func timeline(from: Date, to: Date, limit: Int = 40) -> [Span] {
        var spans: [Span] = []
        for e in recent where e.until >= from && e.t <= to {
            if var last = spans.last, last.app == e.app, last.title == e.title, e.t.timeIntervalSince(last.to) < 120 {
                last = Span(from: last.from, to: max(last.to, e.until), app: last.app, title: last.title, text: e.text.count > last.text.count ? e.text : last.text, stage: last.stage ?? e.stage, clientId: last.clientId ?? e.clientId)
                spans[spans.count - 1] = last
            } else {
                spans.append(Span(from: e.t, to: e.until, app: e.app, title: e.title, text: e.text, stage: e.stage, clientId: e.clientId))
            }
        }
        if spans.count <= limit { return spans }
        let keep = Set(spans.enumerated().sorted { $0.element.to.timeIntervalSince($0.element.from) > $1.element.to.timeIntervalSince($1.element.from) }.prefix(limit).map(\.offset))
        return spans.enumerated().filter { keep.contains($0.offset) }.map(\.element)
    }

    nonisolated static func tokens(_ s: String) -> [String] {
        s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count > 1 }
    }
    nonisolated static let stop: Set<String> = ["the", "and", "to", "in", "on", "of", "for", "me", "my", "it", "this", "that", "from", "can", "you", "please", "with", "an", "is", "at", "up", "do", "i"]

    nonisolated static func clock(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: d) }
}
