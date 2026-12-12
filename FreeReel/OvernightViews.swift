import SwiftUI

/// Overnight tab: (1) Tonight — drop a topic or voiceover before bed; the
/// video is researched, scripted, shot, voiced, scored and rendered, then
/// waiting in Projects in the morning. (2) AI Agents — scheduled background
/// workflows (lead research, email drafts, news/price monitoring, staged
/// code updates) that run without a chat tab open.
struct OvernightView: View {
    @EnvironmentObject var store: Store
    @StateObject private var overnight = OvernightStore()
    @State private var tab = 0
    @State private var busy = false
    @State private var log = ""
    @State private var historyAgentID: AgentWorkflow.ID?

    // Tonight form
    @State private var kind: OvernightInputKind = .topic
    @State private var source = ""
    @State private var style: VideoStyle = .moneyExplainer
    @State private var format: VideoFormat = .long1080
    @State private var sceneCount = 8
    @State private var renderFinal = true
    @State private var runAt: Date = OvernightEngine.nextTonight()

    // Agent form
    @State private var aKind: AgentKind = .leadResearch
    @State private var aName = ""
    @State private var aInstructions = ""
    @State private var aTarget = ""
    @State private var aSchedule: AgentSchedule = .daily

    var body: some View {
        NavigationStack {
            Form {
                Picker("Section", selection: $tab) {
                    Text("Tonight's videos").tag(0)
                    Text("AI Agents").tag(1)
                }.pickerStyle(.segmented)
                if tab == 0 { tonightSections } else { agentSections }
            }
            .navigationTitle(tab == 0 ? "Overnight · Free" : "AI Agents · Free")
            .navigationDestination(for: UUID.self) { ProjectDetailView(projectID: $0) }
            .sheet(item: Binding<AgentWorkflow.ID?>(get: { historyAgentID }, set: { historyAgentID = $0 })) { id in
                AgentHistorySheet(overnight: overnight, agentID: id)
            }
        }
    }

    // MARK: Tonight

    @ViewBuilder private var tonightSections: some View {
        Section("Drop it before bed") {
            Picker("Input", selection: $kind) {
                ForEach(OvernightInputKind.allCases) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented)
            TextEditor(text: $source).frame(height: 110).font(.callout)
                .accessibilityLabel(kind == .topic ? "Topic" : "Voiceover, one line per scene")
            Text(kind == .topic
                 ? "A topic: overnight research + script stay free (cloud key → LAN Ollama → offline writer)."
                 : "Paste your recorded voiceover script — one narration line per scene. Voices/music are added at render; tweak per-scene voice in the Editor tomorrow.")
                .font(.caption).foregroundStyle(.secondary)
            Picker("Style", selection: $style) { ForEach(VideoStyle.allCases) { Text($0.rawValue).tag($0) } }
            Picker("Format", selection: $format) { ForEach(VideoFormat.allCases) { Text($0.rawValue).tag($0) } }
            if kind == .topic { Stepper("Scenes: \(sceneCount)", value: $sceneCount, in: 4...30) }
            Toggle("Render final MP4 (music bed + voices)", isOn: $renderFinal)
            DatePicker("Run at", selection: $runAt)
            Button(busy ? "Working…" : "Queue for tonight (free)") { queueJob() }
                .disabled(busy || source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Run everything due now") { Task { await runDue() } }.disabled(busy)
            if !log.isEmpty { Text(log).font(.footnote).foregroundStyle(.secondary) }
            Text("Runs on this phone: now via the button, or in the background via iOS BGProcessingTask when the scheduled time comes (iOS decides exact timing; plug in overnight for best results).")
                .font(.caption2).foregroundStyle(.secondary)
        }
        Section("Tonight's queue") {
            if overnight.jobs.isEmpty {
                Text("Nothing queued. Add a topic or voiceover above — then sleep, review in the morning.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(overnight.jobs.sorted { $0.runAt < $1.runAt }) { job in
                VStack(alignment: .leading, spacing: 4) {
                    if let pid = job.projectID {
                        NavigationLink(job.title, value: pid).font(.headline)
                    } else { Text(job.title).font(.headline) }
                    Text("\(job.kind.rawValue) · \(job.style.rawValue) · \(job.format.rawValue)")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("\(job.runAt.formatted(date: .abbreviated, time: .shortened)) · \(job.status.label)")
                        .font(.caption)
                    if !job.providerUsed.isEmpty { Text("via \(job.providerUsed)").font(.caption2) }
                    if !job.note.isEmpty { Text(job.note).font(.caption2).foregroundStyle(.secondary) }
                    if job.status == .queued || job.status == .failed {
                        Button("Run now") { Task { busy = true; await runJob(job); busy = false } }
                            .font(.callout)
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) { overnight.jobs.removeAll { $0.id == job.id } } label: { Label("Delete", systemImage: "trash") }
                }
            }
        }
    }

    private func queueJob() {
        let job = OvernightJob(kind: kind, source: source.trimmingCharacters(in: .whitespacesAndNewlines),
                               style: style, format: format, sceneCount: sceneCount,
                               renderFinal: renderFinal, runAt: runAt)
        overnight.jobs.insert(job, at: 0)
        OvernightBackground.schedule()
        log = "Queued for \(runAt.formatted(date: .abbreviated, time: .shortened)). Sleep well — it will be in Projects in the morning."
        source = ""
    }

    private func runJob(_ job: OvernightJob) async {
        var running = job; running.status = .running
        overnight.replaceJob(running)
        log = "Rendering tonight's job: \(job.title)"
        overnight.replaceJob(await OvernightEngine.process(running, store: store))
        log = "Done: \(job.title) — ready in Projects."
    }

    private func runDue() async {
        busy = true; log = "Running everything due…"
        await OvernightEngine.processDue(store: store, overnight: overnight)
        OvernightBackground.schedule()
        log = "All due work finished. Videos are in Projects; agent runs are under AI Agents."
        busy = false
    }

    // MARK: Agents

    @ViewBuilder private var agentSections: some View {
        Section("New background agent") {
            Picker("Type", selection: $aKind) { ForEach(AgentKind.allCases) { Text($0.rawValue).tag($0) } }
            Text(aKind.blurb).font(.footnote).foregroundStyle(.secondary)
            TextField("Name (e.g. Morning lead scout)", text: $aName)
            TextEditor(text: $aInstructions).frame(height: 80).font(.callout)
                .accessibilityLabel("Instructions")
            TextField(aKind.targetLabel, text: $aTarget).textInputAutocapitalization(.never)
            Picker("Schedule", selection: $aSchedule) { ForEach(AgentSchedule.allCases) { Text($0.rawValue).tag($0) } }
            Button("Add agent") { addAgent() }.disabled(aInstructions.isEmpty)
            Button("Run due agents now") { Task { await runDue() } }.disabled(busy)
            Text("Agents run through the same free chain as videos (your cloud key → LAN Ollama → offline writer). Emails are drafts only; code agents stage proposals — nothing is sent or applied without you.")
                .font(.caption).foregroundStyle(.secondary)
        }
        Section("Your agents") {
            if overnight.agents.isEmpty {
                Text("No agents yet. Create one above — it runs on schedule in the background, no chat tab needed.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            ForEach($overnight.agents) { $agent in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label(agent.name, systemImage: agent.kind.systemImage).font(.headline)
                        Spacer()
                        Toggle("On", isOn: $agent.enabled).toggleStyle(.switch).labelsHidden()
                    }
                    Text("\(agent.kind.rawValue) · \(agent.schedule.rawValue)").font(.caption).foregroundStyle(.secondary)
                    Text(agent.instructions).font(.caption2).foregroundStyle(.secondary).lineLimit(3)
                    if let next = agent.nextRun, agent.enabled {
                        Text("Next run: \(next.formatted(date: .abbreviated, time: .shortened))").font(.caption2)
                    }
                    if let last = agent.lastRun {
                        Text("Last run: \(last.formatted(date: .abbreviated, time: .shortened)) · \(agent.runs.count) saved").font(.caption2).foregroundStyle(.secondary)
                    }
                    HStack {
                        Button("Run now") {
                            Task {
                                busy = true
                                let (done, _) = await OvernightEngine.runAgent(agent.wrappedValue)
                                overnight.replaceAgent(done); OvernightBackground.schedule()
                                busy = false
                            }
                        }.font(.callout)
                        Button("History") { historyAgentID = agent.id }.font(.callout)
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) { overnight.agents.removeAll { $0.id == agent.id } } label: { Label("Delete", systemImage: "trash") }
                }
            }
        }
    }

    private func addAgent() {
        var agent = AgentWorkflow(name: aName.isEmpty ? aKind.rawValue : aName, kind: aKind,
                                  instructions: aInstructions, target: aTarget,
                                  schedule: aSchedule, enabled: true)
        agent.nextRun = aSchedule.nextAfter(Date())
        overnight.agents.insert(agent, at: 0)
        OvernightBackground.schedule()
        aName = ""; aInstructions = ""; aTarget = ""
        log = "Agent added. It will run on its schedule in the background."
    }
}

/// Past runs/artifacts for one agent — review in the morning, act yourself.
struct AgentHistorySheet: View {
    @ObservedObject var overnight: OvernightStore
    let agentID: AgentWorkflow.ID
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let agent = overnight.agents.first(where: { $0.id == agentID }) {
                    if agent.runs.isEmpty {
                        ContentUnavailableView("No runs yet", systemImage: "clock",
                            description: Text("Run it now or wait for its schedule."))
                    } else {
                        List(agent.runs) { run in
                            Section(run.date.formatted(date: .abbreviated, time: .shortened) + " · via " + run.provider) {
                                Text(run.artifact).font(.footnote).textSelection(.enable)
                            }
                        }
                    }
                } else {
                    ContentUnavailableView("Agent deleted", systemImage: "trash")
                }
            }
            .navigationTitle("Agent history")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
