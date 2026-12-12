import SwiftUI

let exportLanguages = ["English", "Spanish", "French", "German", "Portuguese",
                       "Italian", "Hindi", "Japanese", "Korean", "Arabic"]

struct ProjectDetailView: View {
    @EnvironmentObject var store: Store
    let projectID: UUID
    var body: some View {
        if let idx = store.index(of: projectID) {
            EditorBody(project: $store.projects[idx])
        } else {
            ContentUnavailableView("Project gone", systemImage: "trash")
        }
    }
}

struct EditorBody: View {
    @Binding var project: Project
    @EnvironmentObject var store: Store
    @State private var busy = false
    @State private var note = ""
    @State private var language = "Spanish"
    @State private var recorder = SceneRecorder()
    @State private var recordingID: UUID?
    @State private var player = VoicePlayer()

    var body: some View {
        List {
            Section("Project") {
                TextField("Topic", text: $project.topic)
                Picker("Style", selection: $project.style) {
                    ForEach(VideoStyle.allCases) { Text($0.rawValue).tag($0) }
                }
                Picker("Format", selection: $project.format) {
                    ForEach(VideoFormat.allCases) { Text($0.rawValue).tag($0) }
                }
                Text("Via \(project.providerUsed) · \(project.scenes.count) scenes · \(Int(project.totalSeconds))s")
                    .font(.caption).foregroundStyle(.secondary)
                if !project.researchBrief.isEmpty {
                    Text(project.researchBrief).font(.footnote)
                }
                Button("Regenerate research brief") { Task { await research() } }.disabled(busy)
            }

            Section("Whole-film passes") {
                Button("✦ Deep Polish (rewrite tighter)") { Task { await polish() } }.disabled(busy)
                HStack {
                    Picker("Language", selection: $language) {
                        ForEach(exportLanguages, id: \.self) { Text($0).tag($0) }
                    }
                    Button("Translate copy") { Task { await translate() } }.disabled(busy)
                }
                if project.language != "English" {
                    Text("This is the \(project.language) version (voice clips were reset for re-recording).")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Button(busy ? "Rendering…" : "Re-render final MP4") { Task { await rerender() } }.disabled(busy)
                if let final = project.finalPath {
                    ShareLink("Share final MP4", item: URL(fileURLWithPath: final))
                    Button("Save final to Photos") { saveVideoToPhotos(final) }
                }
                if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }

            Section("Scenes — tap to edit shots, sound & voice") {
                ForEach(Array($project.scenes.enumerated()), id: \.element.wrappedValue.id) { idx, $scene in
                    sceneCard($scene, index: idx)
                }.onMove { from, to in project.scenes.move(fromOffsets: from, toOffset: to) }
                Button("＋ Add scene") {
                    var s = Scene(narration: "A new beat for the story.", caption: "A new beat")
                    s = Production.plan([s], style: project.style, topic: project.topic).first ?? s
                    project.scenes.append(s)
                }
            }
        }
        .navigationTitle("Editor")
        .toolbar { if busy { ProgressView() } }
    }

    @ViewBuilder private func sceneCard(_ scene: Binding<Scene>, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(uiImage: StyleRenderer.render(scene: scene.wrappedValue, index: index,
                                                total: project.scenes.count, style: project.style,
                                                size: project.format.isVertical ? (540, 960) : (960, 540)))
                .resizable().scaledToFit().frame(height: 170)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text("Scene \(index + 1)").font(.caption).bold()
            TextEditor(text: scene.narration).frame(height: 64).font(.callout)
            TextField("Caption on screen", text: scene.caption).font(.callout)
            Picker("Shot", selection: scene.shotType) {
                ForEach(shotTypes, id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.menu)
            Picker("Camera", selection: scene.cameraMove) {
                ForEach(cameraMoves, id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.menu)
            Text(scene.wrappedValue.visualPrompt).font(.caption2).foregroundStyle(.secondary)
            if !scene.wrappedValue.sfxCues.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("SFX cues — tap to preview the synthesized sound:").font(.caption2).foregroundStyle(.secondary)
                    ForEach(scene.wrappedValue.sfxCues, id: \.self) { cue in
                        Button { player.playSFX(cue) } label: {
                            Label(cue, systemImage: "speaker.wave.2").font(.caption2)
                        }.buttonStyle(.plain)
                    }
                }
            }
            Stepper("Scene length: \(Int(scene.wrappedValue.seconds))s",
                    value: Binding(get: { scene.wrappedValue.seconds },
                                   set: { scene.durationOverride.wrappedValue = $0 }),
                    in: 2...24, step: 0.5)
            voiceRow(scene)
            HStack {
                Button("↻ Rewrite line") { Task { await rewrite(scene) } }.disabled(busy)
                Spacer()
                Button("Delete", role: .destructive) {
                    project.scenes.remove(at: index)
                }
            }.font(.callout)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder private func voiceRow(_ scene: Binding<Scene>) -> some View {
        let s = scene.wrappedValue
        VStack(alignment: .leading, spacing: 6) {
            if let p = s.voicePath {
                Text("🎙 Voice clip ready").font(.caption)
                HStack {
                    Button("▶︎ Play clip") { player.play(URL(fileURLWithPath: p)) }
                    Button("Remove") { scene.voicePath.wrappedValue = nil }
                }.font(.caption)
            }
            HStack {
                Button(recordingID == s.id ? "⏹ Stop recording" : "🎙 Record my voice") { toggleRecord(scene) }
                Button("▶︎ Device voice") { player.playText(s.narration, language: voiceLanguage()) }
            }.font(.caption)
            Button("☁ Generate cloud voice (ElevenLabs/Fish)") { Task { await cloudVoice(scene) } }
                .font(.caption).disabled(busy)
        }
    }

    private func voiceLanguage() -> String {
        switch project.language {
        case "Spanish": return "es-ES"
        case "French": return "fr-FR"
        case "German": return "de-DE"
        case "Portuguese": return "pt-BR"
        case "Italian": return "it-IT"
        case "Hindi": return "hi-IN"
        case "Japanese": return "ja-JP"
        case "Korean": return "ko-KR"
        case "Arabic": return "ar-SA"
        default: return "en-US"
        }
    }

    private func toggleRecord(_ scene: Binding<Scene>) {
        let s = scene.wrappedValue
        if recordingID == s.id {
            if let url = recorder.stop() { scene.voicePath.wrappedValue = url.path }
            recordingID = nil; note = "Voice recording saved — it will be mixed into the final MP4."
        } else {
            let url = ReelDirs.voices.appendingPathComponent("scene-\(s.id.uuidString).m4a")
            do { try recorder.start(to: url); recordingID = s.id; note = "Recording… tap Stop when done." }
            catch { note = "Recording failed: \(error.localizedDescription)" }
        }
    }

    private func cloudVoice(_ scene: Binding<Scene>) async {
        busy = true; note = "Generating cloud voice…"
        let s = scene.wrappedValue
        let url = ReelDirs.voices.appendingPathComponent("scene-\(s.id.uuidString).mp3")
        do {
            let used = try await CloudTTS.generate(text: s.narration, config: ProviderConfig.load(), into: url)
            scene.voicePath.wrappedValue = url.path
            note = "Voice via \(used). Re-render the final MP4 to mix it in."
        } catch { note = "Cloud voice unavailable (\(error.localizedDescription)). Record your voice or add keys in Settings." }
        busy = false
    }

    private func research() async {
        busy = true
        if let (brief, used) = try? await makeChain().research(topic: project.topic, style: project.style) {
            project.researchBrief = brief; note = "Research refreshed via \(used)."
        }
        busy = false
    }

    private func polish() async {
        busy = true; note = "Deep polishing…"
        do {
            let (text, used) = try await makeChain().polish(script: project.script, style: project.style)
            var planned = Pipeline.scenes(from: text, style: project.style, topic: project.topic)
            for i in planned.indices where i < project.scenes.count { planned[i].voicePath = project.scenes[i].voicePath }
            project.script = text; project.scenes = planned
            note = "Polished via \(used). Re-render to apply."
        } catch { note = "Polish failed: \(error.localizedDescription)" }
        busy = false
    }

    private func translate() async {
        busy = true; note = "Translating to \(language)…"
        do {
            let (text, used) = try await makeChain().translate(script: project.script, to: language, style: project.style)
            var copy = project
            copy.id = UUID(); copy.language = language; copy.script = text
            copy.scenes = Pipeline.scenes(from: text, style: project.style, topic: project.topic)
            copy.silentPath = nil; copy.finalPath = nil; copy.status = ProjectStatus.drafting.rawValue
            store.projects.insert(copy, at: 0)
            note = "\(language) copy created via \(used)" + (used.contains("Offline") ? " (offline = untranslated; add a free cloud key for real translation)." : ".")
        } catch { note = "Translation failed: \(error.localizedDescription)" }
        busy = false
    }

    private func rewrite(_ scene: Binding<Scene>) async {
        busy = true
        do {
            let (line, _) = try await makeChain().rewriteLine(scene.narration.wrappedValue, style: project.style)
            scene.narration.wrappedValue = line
            scene.caption.wrappedValue = Pipeline.caption(for: line)
            if let replanned = Production.plan([scene.wrappedValue], style: project.style, topic: project.topic).first {
                scene.shotType.wrappedValue = replanned.shotType
                scene.cameraMove.wrappedValue = replanned.cameraMove
                scene.visualPrompt.wrappedValue = replanned.visualPrompt
                scene.sfxCues.wrappedValue = replanned.sfxCues
            }
            note = "Line rewritten. Re-render to apply."
        } catch { note = "Rewrite failed: \(error.localizedDescription)" }
        busy = false
    }

    private func rerender() async {
        busy = true; note = "Rendering final MP4 (slides + music + voices)…"
        do {
            let url = try await Pipeline.exportFinal(project: project, config: ProviderConfig.load())
            project.finalPath = url.path; project.status = ProjectStatus.done.rawValue
            note = "Final MP4 updated."
        } catch { note = "Render failed: \(error.localizedDescription)" }
        busy = false
    }
}

/// Original mini-lessons (written for FreeReel; the app's free "Classroom").
struct LessonsView: View {
    private let lessons: [(String, String)] = [
        ("1 · Hook in the first 3 seconds", "Open on the strangest true moment, not the explanation. If the viewer doesn't lean in by line two, no style can save the video."),
        ("2 · One idea per scene", "Every scene carries exactly one beat of narration. That is what makes shot-per-line editing, captions and voice-over line up cleanly."),
        ("3 · Numbers land on their words", "When narration says a figure, the slide should show that figure. Use the Number hero card shot in the Editor."),
        ("4 · Faces act the lines", "Characters should react to what is being said. Pick close-ups for emotion, wides for geography, inserts for evidence."),
        ("5 · Sound is half the film", "Whooshes on cuts, ticks on counters, a low bed under tension. The Editor lists an SFX cue per scene; the export adds the music bed."),
        ("6 · End on the repeatable lesson", "Finish with one sentence the viewer can repeat tomorrow. That line is what gets shared."),
        ("7 · Titles & thumbnails", "Promise one specific curiosity, show one readable face or number. If both need explaining, simplify."),
        ("8 · Publish checklist", "Captions burned in, loudness consistent, chapters in the description, pinned comment with the key source. Then post the first three videos before judging the niche."),
    ]
    var body: some View {
        NavigationStack {
            List {
                Section("Free forever — every style, unlimited exports, no membership") {
                    Text("Standard-vs-Max paywalls don't exist here: all 29 styles, 4K formats, Deep Polish, translations and the Studio queue are included for free.")
                        .font(.callout)
                }
                ForEach(lessons, id: \.0) { title, bodyText in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(title).font(.headline)
                        Text(bodyText).font(.callout).foregroundStyle(.secondary)
                    }.padding(.vertical, 4)
                }
            }.navigationTitle("Learn · Free")
        }
    }
}
