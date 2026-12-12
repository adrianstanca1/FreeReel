# REA notes — madeovernight.com → FreeReel (clean-room)

## Method & limits (evidence discipline)
- REA (`tools.rea.*`) web inspection needs a loopback CDP endpoint/Chromium.
  At first pass none was installed, so browser capture could not launch and
  the fallback used was `websearch` + `webfetch` of the public homepage
  (2026-12-12). Conclusions below are from that public page only.
- **Update 2026-12-12:** Chromium 159.0.8154.58 (Snap, `/snap/bin/chromium`)
  installed and verified — headless `--dump-dom` passes and REA
  `capture_browser_scenario` launch mode against example.com completed
  (`cleanup: terminated-owned-process`). REA CDP captures of the public
  homepage (~2,819 DOM nodes, 6 scripts) and /styles (20+ named styles
  inventoried as accessibility-tree text) then ran against
  https://www.madeovernight.com/; browsers were cleaned up afterward.
  Inspection was structure/text only — no script-source export.
- No paywall bypass, no membership cracking, no proprietary code/assets were
  obtained or copied. Only the publicly marketed *workflow* was rebuilt.
  "Craft anything" was treated as "build whatever it takes" after no such
  tool existed in the catalog.

## Public workflow observed on madeovernight.com
1. Pick topic + style → 2. Research/script (user's Claude) → 3. Voice-over
   (recorded, ElevenLabs/Fish, or built-in) → 4. A shot per spoken line →
   5. Sound effects/music per shot → 6. Export (1080p Standard / 4K Max).
- Formats: 16:9 long films + 9:16 Shorts; named style families (money
  explainer, 3D news documentary, painted-map history, papercut story,
  Minecraft/Roblox/storybook Shorts).
- Monetisation observed: Skool membership $67/$97/mo, 350-member cap,
  paid "Studio" done-for-you per video, coaching $497/mo. The original is a
  Mac/Windows app using the user's own Claude plan. None of the paid or
  membership surfaces were reproduced.

## Rebuild decisions (FreeReel) — feature matrix

| Public workflow step | FreeReel implementation | Status |
|---|---|---|
| Pick topic + style | Create tab: topic, 29-style picker (`Models.swift`), formats `long1080`/`long4K` 16:9 and `short1080`/`short4K` 9:16, Showrunner `suggestTopics` | Done (code) |
| Research / script | `Providers.swift` chain: user-key OpenAI-compatible cloud → LAN Ollama → built-in offline template writer; ops: `generateScript`, `research`, `polish` (Deep Polish), `translate`, `suggestTopics`, `rewriteLine` | Done (code); offline writer is templated, no web research |
| Voice-over | `VoiceStudio.swift`: per-scene recording (`.m4a`, `SceneRecorder`), cloud TTS ElevenLabs → Fish with user's key (`CloudTTS`, falls through to Fish on any ElevenLabs failure), free on-device `AVSpeechSynthesizer` preview (`VoicePlayer`, synthesizer retained while speaking) | Done (code); device voice is preview-only — Apple exposes no TTS-to-file API |
| Shot per line | `Production.swift`: deterministic shot planner — shot type, camera move, `visualPrompt`, keyword SFX cues, style-aware | Done (code) |
| Sound / music | Per-scene SFX cue list in Editor; `MusicBed` generates an original royalty-free 16-bit PCM WAV bed (Am–F–G–C arpeggio) in code | Done (code); individual SFX files not yet synthesized |
| Export (1080p / 4K) | `Pipeline.swift` + `AudioMuxer.finalMP4`: AVAssetWriter H.264 styled slides (8 Mbps), `exportFinal` muxes music bed + per-scene voices; Save to Photos / Share sheet | Done (code) |
| Style engines (20+ proprietary 3D) | 29 original generic themes → 13 procedural CoreGraphics families (numbers, news, map, characters, blocks, ink, print, screen, graph, deco, watercolor, pictogram, textbook) in `StyleRenderer.swift`; no copied assets, engines, or third-party marks | Done as slide-motion equivalent; **not** 3D engines, no lip-sync/B-roll |
| Studio (paid done-for-you) | Studio·Free tab: free on-device batch render queue on the user's iPhone | Done as honest redefinition — not a free human team |
| Overnight mode (work while you sleep) | Overnight·Free → Tonight: drop a topic **or voiceover text** + style/format/run-time before bed; research→script→shots→voice/music→MP4 renders on-device (Run-now, or `BGProcessingTask` `com.freereel.overnight` at the scheduled time, registered in `AppDelegate`) and waits in Projects for morning review/edit/export (`Overnight.swift`/`OvernightViews.swift`, persisted `overnight.json`) | Done (code); Apple controls exact BG wake timing — not compiler/device verified |
| AI Agents (background workflows) | Overnight·Free → AI Agents: Lead Research, Email Drafts (drafts only, never sent), News/Price Monitors (URL fetch excerpt + provider brief), Code Update Stager (staged proposal, never auto-applied); schedules 6h/12h/daily/weekly/manual, run-now, 20-run history; same free provider chain as scripts | Done (code); text via generic `complete(system:prompt:)` op — real model text on cloud/Ollama, structured templates offline |
| Browser version | `web/index.html` companion: tonight queue + agent planner in localStorage with JSON export (29 styles, 5 agent kinds) | Done as planner; JS syntax-checked. Rendering/real agent runs are iOS-app-side by design |
| Membership / coaching | No account, no paywall, no IAP. Learn·Free tab carries 8 original lessons (`EditorViews.swift`) | Membership removed entirely; coaching/community not reproduced |

- Membership: removed entirely (no account/IAP). "Studio" = free on-device
  batch queue (honestly labelled; not a free human team).
- Models: provider chain cloud (OpenAI-compatible, user's free key; defaults
  Groq `llama-3.3-70b-versatile`, disabled until enabled) → Ollama on LAN
  (`192.168.1.20:11434`, `llama3.1`, disabled by default; iOS needs the LAN
  IP, not `127.0.0.1` — `Info.plist` sets `NSAllowsLocalNetworking`) →
  offline template writer. Keys in Keychain (`com.freereel.keys`).
- Styles: 29 original themes using generic names; no third-party marks
  (Minecraft/Roblox/Paper Billions/Retraced not reproduced) and no assets.
- App shell: 6 tabs (Create/Projects/Overnight·Free/Studio·Free/Learn·Free/Settings);
  `Info.plist` with mic/photos permissions + audio & processing background modes + `BGTaskSchedulerPermittedIdentifiers`;
  `Assets.xcassets` generated AppIcon PNG set wired in `Contents.json`.

## Verification status
- **Not compiled.** No Swift/Xcode toolchain on this Linux host
  (`swift`/`xcrun`/`xcodebuild` absent); verification is structural only:
  all 11 Swift files (2,390 lines) pass brace/paren/bracket balance checks,
  `web/index.html` JS passes `node --check`,
  `project.pbxproj` references all 11 files in Sources plus
  `Assets.xcassets` in Resources and `Info.plist` via `INFOPLIST_FILE`,
  and a secret scan finds no hardcoded keys.
- Bugs found and fixed in that pass: `ScriptGenerating` extension methods
  promoted to protocol requirements (so offline overrides dispatch through
  the existential chain), `Binding<Scene>` member access → `wrappedValue`
  in `EditorViews.swift`, ForEach identity key path, temporary
  `AVSpeechSynthesizer` retention in `VoicePlayer`, ElevenLabs→Fish fallback
  broadened to any failure, guarded `AVAssetExportSession` unwrap, hoisted
  `CIContext` and writer-failure bail-out in `Pipeline.swift`, missing `]]]`
  closing the cloud request body in `Providers.swift`, unreachable
  `LessonsView` wired into the tab bar, stale style-count comment (29).

## Open questions / next steps
- First macOS/Xcode compile (iOS 17+, bundle `com.freereel.app`) — expect
  possible SwiftUI/AVFoundation type refinements; not yet compiler-verified.
- Image/video generation per scene from `visualPrompt` (plug-in provider not
  wired), per-cue synthesized SFX playback, TTS-to-file via recording the
  device voice or cloud rendering, AppIcon image files.
- Device-verify `BGProcessingTask` overnight wake timing + agent schedules
  (background execution cannot be validated without a physical iPhone);
  place synthesized SFX cues (`SFXSynth` preview exists in the Editor) into
  the final export mux timeline.
- REA re-inspection of public pages with the verified Chromium capture is
  unblocked if the public workflow changes; proprietary/member surfaces
  remain out of scope by design.
