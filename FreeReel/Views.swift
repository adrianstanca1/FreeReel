import SwiftUI
import Photos

/// In-memory store persisted to Documents/projects.json (device only).
@MainActor final class Store: ObservableObject {
    @Published var projects: [Project] = [] { didSet { save() } }
    private var file: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("projects.json")
    }
    init() {
        if let data = try? Data(contentsOf: file),
           let decoded = try? JSONDecoder().decode([Project].self, from: data) {
            projects = decoded
        }
    }
    func save() {
        if let data = try? JSONEncoder().encode(projects) { try? data.write(to: file) }
    }
    func index(of id: UUID) -> Int? { projects.firstIndex(where: { $0.id == id }) }
}

func makeChain() -> FallbackChain {
    FallbackChain.make(config: ProviderConfig.load(), cloudKey: KeychainKey.cloud())
}

struct CreateView: View {
    @EnvironmentObject var store: Store
    @State private var topic = ""
    @State private var seed = ""
    @State private var suggestions: [String] = []
    @State private var style: VideoStyle = .moneyExplainer
    @State private var format: VideoFormat = .long1080
    @State private var sceneCount = 8
    @State private var busy = false
    @State private var status = "Free forever · no account · every style unlocked"
    @State private var openID: UUID?

    var body: some View {
        NavigationStack {
            Form {
                Section("Showrunner — topic ideas") {
                    HStack {
                        TextField("Seed (e.g. EV batteries)", text: $seed)
                        Button("Suggest") { Task { await suggest() } }.disabled(busy)
                    }
                    ForEach(suggestions, id: \.self) { s in
                        Button(s) { topic = s }.buttonStyle(.plain).font(.callout)
                    }
                }
                Section("1 · Topic & style") {
                    TextField("e.g. Why the AI bubble popped in 2026", text: $topic, axis: .vertical)
                    Picker("Style", selection: $style) {
                        ForEach(VideoStyle.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Text(style.blurb).font(.footnote).foregroundStyle(.secondary)
                    Picker("Format", selection: $format) {
                        ForEach(VideoFormat.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Stepper("Scenes: \(sceneCount)", value: $sceneCount, in: 4...30)
                }
                Section("2 · Research → script → shots → voice → export") {
                    Button(busy ? "Working…" : "Make my video (free)") { Task { await make() } }
                        .disabled(busy || topic.isEmpty)
                    Text(status).font(.footnote).foregroundStyle(.secondary)
                    if let id = openID {
                        NavigationLink("Open in Editor →", value: id)
                    }
                }
                Section("Free-model fallback chain") {
                    Text("Cloud (your free key) → your LAN Ollama → built-in offline writer. Voice: record per scene, your ElevenLabs/Fish key, or device speech. Music: generated on-device. Nothing is paywalled.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("FreeReel")
            .navigationDestination(for: UUID.self) { id in ProjectDetailView(projectID: id) }
            .onChange(of: style) { if style.suggestsVertical, !format.isVertical { format = .short1080 } }
        }
    }

    private func suggest() async {
        busy = true; status = "Asking providers for ideas…"
        if let (text, used) = try? await makeChain().suggestTopics(seed: seed, style: style) {
            suggestions = cleanLines(text); status = "Ideas via \(used). Tap one to use it."
        }
        busy = false
    }

    private func make() async {
        busy = true; currentReset(); status = "Researching…"
        let chain = makeChain()
        do {
            let (brief, bUsed) = try await chain.research(topic: topic, style: style)
            status = "Writing script (research via \(bUsed))…"
            let (script, used) = try await chain.script(topic: topic, style: style, count: sceneCount)
            let scenes = Pipeline.scenes(from: script, style: style, topic: topic)
            var proj = Project(topic: topic, style: style, format: format, script: script,
                               scenes: scenes, providerUsed: used, researchBrief: brief)
            proj.status = ProjectStatus.rendering.rawValue
            status = "Rendering slides + music bed on-device…"
            let final = try await Pipeline.exportFinal(project: proj, config: ProviderConfig.load())
            proj.finalPath = final.path; proj.status = ProjectStatus.done.rawValue
            store.projects.insert(proj, at: 0); openID = proj.id
            status = "Done via \(used). Open the Editor to polish, voice and re-render."
        } catch { status = "Failed: \(error.localizedDescription)" }
        busy = false
    }
    private func currentReset() { openID = nil }
}

struct ProjectsView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            List {
                ForEach(store.projects) { p in
                    NavigationLink(value: p.id) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(p.topic).font(.headline)
                            Text("\(p.style.rawValue) · \(p.format.rawValue) · \(p.scenes.count) scenes · \(Int(p.totalSeconds))s")
                                .font(.caption).foregroundStyle(.secondary)
                            Text("\(p.language) · via \(p.providerUsed)").font(.caption2)
                        }
                    }
                }.onDelete { idx in store.projects.remove(atOffsets: idx) }
            }
            .navigationTitle("Projects")
            .navigationDestination(for: UUID.self) { ProjectDetailView(projectID: $0) }
            .overlay { if store.projects.isEmpty { ContentUnavailableView("No projects yet", systemImage: "film") } }
        }
    }
}

/// Free Studio: batch queue rendered on-device (no human crew, no fees).
struct StudioView: View {
    @EnvironmentObject var store: Store
    @State private var queueText = ""
    @State private var style: VideoStyle = .moneyExplainer
    @State private var format: VideoFormat = .short1080
    @State private var running = false
    @State private var log = "One topic per line, then Run all. Research, script, shots, music and export happen on this phone — that's what makes it free."
    var body: some View {
        NavigationStack {
            Form {
                Section("Free Studio queue") {
                    Picker("Style", selection: $style) { ForEach(VideoStyle.allCases) { Text($0.rawValue).tag($0) } }
                    Picker("Format", selection: $format) { ForEach(VideoFormat.allCases) { Text($0.rawValue).tag($0) } }
                    TextEditor(text: $queueText).frame(height: 120).font(.callout)
                    Button(running ? "Rendering…" : "Run all (free, on-device)") { Task { await runAll() } }
                        .disabled(running)
                    Text(log).font(.footnote).foregroundStyle(.secondary)
                    ForEach(store.projects.prefix(8)) { Text("✓ \(p.topic)").font(.callout) }
                }
            }.navigationTitle("Studio · Free")
        }
    }
    private func runAll() async {
        running = true
        let topics = queueText.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let chain = makeChain(); let cfg = ProviderConfig.load()
        for topic in topics {
            log = "Rendering: \(topic)"
            guard let (script, used) = try? await chain.script(topic: topic, style: style, count: 8) else { continue }
            let brief = (try? await chain.research(topic: topic, style: style))?.0 ?? ""
            let scenes = Pipeline.scenes(from: script, style: style, topic: topic)
            var proj = Project(topic: topic, style: style, format: format, script: script,
                               scenes: scenes, providerUsed: used, researchBrief: brief)
            if let final = try? await Pipeline.exportFinal(project: proj, config: cfg) {
                proj.finalPath = final.path; store.projects.insert(proj, at: 0)
            }
        }
        log = "Queue done. \(topics.count) video(s) rendered free on-device."
        running = false
    }
}

struct SettingsView: View {
    @State private var cfg = ProviderConfig.load()
    @State private var cloudKey = KeychainKey.cloud()
    @State private var elevenKey = KeychainKey.eleven()
    @State private var fishKey = KeychainKey.fish()
    var body: some View {
        NavigationStack {
            Form {
                Section("Free cloud model (optional, your key)") {
                    Toggle("Use cloud provider", isOn: $cfg.cloudEnabled)
                    TextField("Base URL", text: $cfg.cloudBaseURL).textInputAutocapitalization(.never)
                    TextField("Model", text: $cfg.cloudModel).textInputAutocapitalization(.never)
                    SecureField("API key (Keychain only)", text: $cloudKey)
                    Text("Any OpenAI-compatible endpoint: Groq, OpenRouter free models, Gemini compat, LM Studio… Leave off to fall back to Ollama/offline.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Local Ollama (optional)") {
                    Toggle("Use my Mac/PC Ollama", isOn: $cfg.ollamaEnabled)
                    TextField("LAN URL e.g. http://192.168.1.20:11434", text: $cfg.ollamaBaseURL).textInputAutocapitalization(.never)
                    TextField("Model", text: $cfg.ollamaModel).textInputAutocapitalization(.never)
                }
                Section("Cloud voice (optional, your keys)") {
                    SecureField("ElevenLabs API key", text: $elevenKey)
                    TextField("ElevenLabs voice ID", text: $cfg.elevenVoiceID).textInputAutocapitalization(.never)
                    SecureField("Fish Audio API key", text: $fishKey)
                    TextField("Fish reference voice ID (optional)", text: $cfg.fishReferenceID).textInputAutocapitalization(.never)
                    Text("Fallback: ElevenLabs → Fish → record your voice → device speech preview. Free tiers are enough for this.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Music") {
                    Toggle("Generated music bed in exports", isOn: $cfg.musicEnabled)
                    Text("Original on-device chord-arpeggio bed (royalty-free). Per-scene SFX cues are listed in the Editor.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Fallback order") {
                    Text("Script: cloud → Ollama → offline writer. Voice: ElevenLabs → Fish → recorder → device speech. The app always finishes a video, even offline with no keys.")
                        .font(.footnote)
                }
                Button("Save settings") {
                    cfg.save()
                    KeychainKey.save(cloudKey, account: "cloud")
                    KeychainKey.save(elevenKey, account: "eleven")
                    KeychainKey.save(fishKey, account: "fish")
                }
            }.navigationTitle("Settings · Free")
        }
    }
}

func saveVideoToPhotos(_ path: String) {
    PHPhotoLibrary.requestAuthorization { _ in
        Task { try? await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset(fromVideoAtFileURL: URL(fileURLWithPath: path))
        } }
    }
}
