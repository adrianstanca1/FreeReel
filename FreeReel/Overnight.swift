import Foundation
import BackgroundTasks

// MARK: - Overnight video jobs ("drop it before bed, review in the morning")

enum OvernightInputKind: String, Codable, CaseIterable, Identifiable {
    case topic = "Topic"
    case voiceover = "Voiceover text"
    var id: String { rawValue }
}

enum OvernightJobStatus: String, Codable {
    case queued, running, ready, failed
    var label: String {
        switch self {
        case .queued: return "Queued for tonight"
        case .running: return "Rendering…"
        case .ready: return "Ready — review in Projects"
        case .failed: return "Failed (tap Run now to retry)"
        }
    }
}

struct OvernightJob: Identifiable, Codable, Hashable {
    var id = UUID()
    var kind: OvernightInputKind = .topic
    var source: String                 // topic, or pasted voiceover lines (one per scene)
    var style: VideoStyle = .moneyExplainer
    var format: VideoFormat = .long1080
    var sceneCount: Int = 8
    var renderFinal: Bool = true       // final MP4 w/ music+voices vs silent slides
    var runAt: Date
    var status: OvernightJobStatus = .queued
    var projectID: UUID? = nil
    var providerUsed: String = ""
    var note: String = ""
    var createdAt = Date()
    var finishedAt: Date? = nil
    var title: String {
        kind == .topic ? source : String(source.prefix(60))
    }
}

// MARK: - AI Agents (scheduled background workflows)

enum AgentKind: String, Codable, CaseIterable, Identifiable {
    case leadResearch   = "Lead Research"
    case emailDraft     = "Email Drafts"
    case newsMonitor    = "News Monitor"
    case priceMonitor   = "Price Monitor"
    case codeStager     = "Code Update Stager"
    var id: String { rawValue }
    var blurb: String {
        switch self {
        case .leadResearch: return "Finds and ranks prospects from your criteria; you get a lead sheet each run."
        case .emailDraft: return "Drafts outreach/follow-up emails from your brief. Nothing is ever sent automatically."
        case .newsMonitor: return "Watches a URL/topic on a schedule and summarises what changed."
        case .priceMonitor: return "Watches a product/asset page or topic and reports moves worth noticing."
        case .codeStager: return "Stages a proposed change (plan/diff text) for your review. Never applies code on its own."
        }
    }
    var targetLabel: String {
        switch self {
        case .leadResearch: return "Criteria (niche, region, firm size…)"
        case .emailDraft: return "Recipient / audience"
        case .newsMonitor, .priceMonitor: return "URL to watch (optional)"
        case .codeStager: return "Repo / area (e.g. FreeReel Pipeline)"
        }
    }
    var systemImage: String {
        switch self {
        case .leadResearch: return "target"
        case .emailDraft: return "envelope"
        case .newsMonitor: return "newspaper"
        case .priceMonitor: return "chart.line.uptrend.xyaxis"
        case .codeStager: return "chevron.left.forwardslash.chevron.right"
        }
    }
}

enum AgentSchedule: String, Codable, CaseIterable, Identifiable {
    case daily = "Daily"
    case every12h = "Every 12 hours"
    case every6h = "Every 6 hours"
    case weekly = "Weekly"
    case manual = "Manual only"
    var id: String { rawValue }
    func nextAfter(_ date: Date) -> Date? {
        let cal = Calendar.current
        switch self {
        case .daily: return cal.date(byAdding: .day, value: 1, to: date)
        case .every12h: return cal.date(byAdding: .hour, value: 12, to: date)
        case .every6h: return cal.date(byAdding: .hour, value: 6, to: date)
        case .weekly: return cal.date(byAdding: .day, value: 7, to: date)
        case .manual: return nil
        }
    }
}

struct AgentRun: Identifiable, Codable, Hashable {
    var id = UUID()
    var date = Date()
    var summary: String
    var artifact: String
    var provider: String
}

struct AgentWorkflow: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var kind: AgentKind
    var instructions: String           // the brief/prompt the agent works from
    var target: String = ""            // criteria / recipient / URL / repo note
    var schedule: AgentSchedule = .daily
    var enabled: Bool = true
    var nextRun: Date? = nil
    var lastRun: Date? = nil
    var runs: [AgentRun] = []          // newest first, capped in the store
}

// MARK: - Store (persisted to Documents/overnight.json)

@MainActor final class OvernightStore: ObservableObject {
    @Published var jobs: [OvernightJob] = [] { didSet { save() } }
    @Published var agents: [AgentWorkflow] = [] { didSet { save() } }
    private struct Payload: Codable { var jobs: [OvernightJob]; var agents: [AgentWorkflow] }
    private var file: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("overnight.json")
    }
    init() {
        if let data = try? Data(contentsOf: file),
           let decoded = try? JSONDecoder().decode(Payload.self, from: data) {
            jobs = decoded.jobs; agents = decoded.agents
        } else {
            agents = Self.seedAgents()
        }
    }
    func save() {
        if let data = try? JSONEncoder().encode(Payload(jobs: jobs, agents: agents)) {
            try? data.write(to: file)
        }
    }
    func replaceJob(_ job: OvernightJob) {
        if let i = jobs.firstIndex(where: { $0.id == job.id }) { jobs[i] = job }
    }
    func replaceAgent(_ agent: AgentWorkflow) {
        if let i = agents.firstIndex(where: { $0.id == agent.id }) { agents[i] = agent }
    }
    func jobDueNow(_ now: Date = Date()) -> [OvernightJob] {
        jobs.filter { $0.status == .queued && $0.runAt <= now }
    }
    func agentsDueNow(_ now: Date = Date()) -> [AgentWorkflow] {
        agents.filter { a in a.enabled && a.schedule != .manual && (a.nextRun ?? .distantPast) <= now }
    }
    static func seedAgents() -> [AgentWorkflow] {
        [
            AgentWorkflow(name: "Morning lead scout", kind: .leadResearch,
                instructions: "Find 10 small businesses (fitness studios) in my city that run ads but post rarely. Rank by fit, note one personalisation hook each.",
                target: "Austin TX, under 20 staff, has Instagram", schedule: .daily, enabled: false),
            AgentWorkflow(name: "Follow-up email drafter", kind: .emailDraft,
                instructions: "Three short, friendly follow-ups referencing the lead's recent post. No hype, one clear ask per email.",
                target: "Prospect name + studio from lead sheet", schedule: .manual, enabled: false),
            AgentWorkflow(name: "AI news watch", kind: .newsMonitor,
                instructions: "Summarise only genuinely new developments since last run. Max 5 bullets, link sources.",
                target: "https://news.ycombinator.com", schedule: .every12h, enabled: false),
            AgentWorkflow(name: "Weekly code stager", kind: .codeStager,
                instructions: "Propose ONE small, safe improvement to the app (plan + unified-diff sketch). Stage it for my review; change nothing.",
                target: "FreeReel iOS — Pipeline.swift", schedule: .weekly, enabled: false),
        ]
    }
}

// MARK: - Engine

enum OvernightEngine {

    /// Tonight at 23:00 (or tomorrow 23:00 if that time has passed).
    static func nextTonight() -> Date {
        let cal = Calendar.current, now = Date()
        let tonight = cal.date(bySettingHour: 23, minute: 0, second: 0, of: now)
            ?? now.addingTimeInterval(6 * 3600)
        return tonight > now ? tonight : (cal.date(byAdding: .day, value: 1, to: tonight) ?? tonight)
    }

    /// Runs one queued job to completion and returns the finished job.
    /// Topic jobs go research → script → shots → export; voiceover jobs use
    /// the dropped lines directly as narration. Result lands in `store`.
    @MainActor
    static func process(_ job: OvernightJob, store: Store) async -> OvernightJob {
        var job = job
        job.status = .running; job.note = "Working while you sleep…"
        let chain = makeChain(), cfg = ProviderConfig.load()
        do {
            let script: String, brief: String, used: String
            if job.kind == .voiceover {
                script = job.source; brief = ""; used = "Your voiceover text"
            } else {
                brief = (try? await chain.research(topic: job.source, style: job.style))?.0 ?? ""
                let r = try await chain.script(topic: job.source, style: job.style, count: job.sceneCount)
                script = r.0; used = r.1
            }
            let scenes = Pipeline.scenes(from: script, style: job.style, topic: job.title)
            var proj = Project(topic: job.title, style: job.style, format: job.format,
                               script: script, scenes: scenes, providerUsed: used, researchBrief: brief)
            proj.status = ProjectStatus.rendering.rawValue
            if job.renderFinal {
                let final = try await Pipeline.exportFinal(project: proj, config: cfg)
                proj.finalPath = final.path
            } else {
                let silent = try await Pipeline.exportMP4(scenes: scenes, style: job.style,
                                                          format: job.format, title: job.title)
                proj.silentPath = silent.path
            }
            proj.status = ProjectStatus.done.rawValue
            store.projects.insert(proj, at: 0)
            job.projectID = proj.id; job.providerUsed = used
            job.status = .ready; job.finishedAt = Date()
            job.note = "Ready for morning review — open it in Projects to edit, voice and share."
        } catch {
            job.status = .failed; job.finishedAt = Date()
            job.note = "Failed: \(error.localizedDescription). Tap Run now to retry."
        }
        return job
    }

    /// Runs one agent once and returns (completed agent, run record).
    /// Text work goes through the same free provider chain as scripts, so
    /// agents work offline too (template output) and never need a paid key.
    static func runAgent(_ agent: AgentWorkflow) async -> (AgentWorkflow, AgentRun) {
        let chain = makeChain()
        var artifact = "", provider = "offline writer"
        do {
            switch agent.kind {
            case .leadResearch:
                let r = try await chain.complete(
                    system: "You are a lead research agent. Return a ranked lead sheet as numbered rows: name/type, why it fits the criteria, evidence to verify, one personalisation hook. Mark unverified items clearly. Never invent contact details.",
                    prompt: "Criteria:\n\(agent.target)\n\nInstructions:\n\(agent.instructions)")
                artifact = "LEAD SHEET — \(agent.name)\nCriteria: \(agent.target)\n\n\(r.0)"; provider = r.1
            case .emailDraft:
                let r = try await chain.complete(
                    system: "You are an email drafting agent. Write short, human emails with a subject line and exactly one clear ask each. No hype, no fabricated personal details, no sending — drafts only.",
                    prompt: "Recipient/context: \(agent.target)\nBrief: \(agent.instructions)")
                artifact = "DRAFT — review before sending (nothing is sent automatically)\nTo/context: \(agent.target)\n\n\(r.0)"; provider = r.1
            case .newsMonitor, .priceMonitor:
                let excerpt = await fetchExcerpt(urlString: agent.target)
                let r = try await chain.complete(
                    system: "You are a monitoring agent. Summarise ONLY what the supplied excerpt supports (max 5 bullets). Say explicitly what could not be verified from it. Flag anything that changed or looks anomalous.",
                    prompt: "Task: \(agent.instructions)\nWatch target: \(agent.target)\n\nExcerpt fetched just now:\n\(excerpt.isEmpty ? "(fetch failed or empty — say so in the brief)" : excerpt)")
                artifact = "\(agent.kind.rawValue.uppercased()) SNAPSHOT — \(agent.name)\nWatch target: \(agent.target)\n\n--- Page excerpt ---\n\(excerpt.isEmpty ? "(could not fetch — check the URL / connection)" : excerpt)\n\n--- Brief ---\n\(r.0)"
                provider = r.1
            case .codeStager:
                let r = try await chain.complete(
                    system: "You are a code review agent staging ONE small, safe proposed change. Output: short plan, a unified-diff sketch (paths only, no invented large code), risks, and how to verify. Propose only — never claim to have applied anything.",
                    prompt: "Area: \(agent.target)\nInstructions: \(agent.instructions)")
                artifact = "STAGED PROPOSAL — review before applying. Nothing was changed automatically.\nArea: \(agent.target)\n\n\(r.0)"; provider = r.1
            }
        } catch {
            artifact = "Run failed (\(error.localizedDescription)). Brief was:\n\(agent.instructions)\nTarget: \(agent.target)"
        }
        let summary = String(artifact.split(separator: "\n").first ?? "").prefix(140)
        let run = AgentRun(date: Date(), summary: String(summary), artifact: artifact, provider: provider)
        var done = agent
        done.lastRun = run.date
        done.nextRun = agent.schedule.nextAfter(run.date)
        done.runs.insert(run, at: 0)
        done.runs = Array(done.runs.prefix(20))
        return (done, run)
    }

    /// Best-effort plain-text excerpt of a public URL (monitor agents).
    /// Bounded: 15s timeout, rejects >512KB bodies (typical news pages are <200KB).
    static func fetchExcerpt(urlString: String, limit: Int = 3000) async -> String {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespaces)) else { return "" }
        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        req.setValue("Mozilla/5.0 (compatible; FreeReelMonitor/1.0)", forHTTPHeaderField: "User-Agent")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, http.statusCode == 200,
              data.count <= 512 * 1024 else { return "" }
        let html = String(decoding: data, as: UTF8.self)
        let text = html.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        return String(text.prefix(limit))
    }

    /// Processes everything due (used by Run-now buttons and the BG task).
    @MainActor
    static func processDue(store: Store, overnight: OvernightStore) async {
        for job in overnight.jobDueNow() {
            var running = job; running.status = .running
            overnight.replaceJob(running)
            overnight.replaceJob(await process(running, store: store))
        }
        for agent in overnight.agentsDueNow() {
            let (done, _) = await runAgent(agent)
            overnight.replaceAgent(done)
        }
    }
}

// MARK: - Background scheduling (BGProcessingTask: runs while the phone rests)

enum OvernightBackground {
    static let taskID = "com.freereel.overnight"
    private static var registered = false

    /// Must be called once before the app finishes launching (AppDelegate).
    static func register() {
        guard !registered else { return }; registered = true
        BGTaskScheduler.shared.register(forTaskID: taskID, using: nil) { task in
            guard let task = task as? BGProcessingTask else { task.setTaskCompleted(success: false); return }
            schedule()
            // expirationHandler runs on a different queue than the Task below;
            // guard the Bool with a lock so setTaskCompleted fires exactly once.
            let lock = NSLock()
            var finished = false
            func completeOnce(_ success: Bool) {
                lock.lock(); defer { lock.unlock() }
                guard !finished else { return }
                finished = true
                task.setTaskCompleted(success: success)
            }
            let work = Task { @MainActor in
                let overnight = OvernightStore(), store = Store()
                await OvernightEngine.processDue(store: store, overnight: overnight)
                completeOnce(true)
            }
            task.expirationHandler = {
                work.cancel()
                completeOnce(false)
            }
        }
    }

    /// Asks iOS to wake the app for the next due job/agent (or within ~1h).
    static func schedule() {
        let req = BGProcessingTaskRequest(identifier: taskID,
                                          earliestBeginDate: Date().addingTimeInterval(3600))
        req.requiresNetworkAccess = false
        req.requiresExternalPower = false
        try? BGTaskScheduler.shared.submit(req)
    }
}
