# FreeReel — free iOS video maker (inspired by madeovernight.com's workflow)

An original, free iOS app that rebuilds the *public workflow concept* of
madeovernight.com ("Overnight") — topic → script/research → voice → a shot
per line → sound/music → export — as a native SwiftUI app with **no
membership, no paywall, no IAP**.

> This is **not** a crack/bypass of the paid Overnight app and does not use
> their code, assets, style engines, branding, or Skool membership. It is a
> clean-room rebuild from the publicly described pipeline. See `REA-NOTES.md`.

## What "free" means here

| Original (paid) | FreeReel (this app) |
|---|---|
| $67–$97/mo Skool membership | **No account, no membership, no payment at all** |
| Claude Pro/Max plan required | **Free-model fallback chain** (below) — works with zero keys |
| Studio: paid per-video, human team | **Studio (free): on-device batch queue** rendered on your iPhone. No human editors, no per-video fee, no server |
| 20+ proprietary 3D style engines | **29 original themes** in 13 procedural render families (`StyleRenderer.swift`), drawn with CoreGraphics. Honest scope: generated slide-motion scenes, not 3D engines |
| Desktop Mac/Windows | **iOS (iPhone/iPad), SwiftUI + AVFoundation**, iOS 17+ |

## Feature matrix

Tabs: **Create · Projects · Overnight·Free · Studio·Free · Learn·Free · Settings**

| Public workflow step | FreeReel |
|---|---|
| Pick topic + style | Create tab: topic field, 29-style picker, Showrunner topic suggestions (`suggestTopics`), 16:9 / 9:16 + 1080p / 4K formats |
| Research / script | Provider chain (below). Optional `research` brief, `polish` ("Deep Polish"), `translate` (copy to another language), per-line `rewriteLine` in the Editor |
| Voice-over | Per scene in the Editor: **record your own** voice (`.m4a`, `SceneRecorder`), **cloud TTS** with your own key (ElevenLabs → Fish Audio, `CloudTTS`), or free on-device `AVSpeechSynthesizer` preview |
| Shot per line | `Production.plan` — deterministic, style-aware shot planner: shot type, camera move, visual prompt, keyword SFX cues per narration line |
| Sound / music | SFX cue list per scene + `MusicBed`: an original royalty-free 16-bit PCM WAV bed (Am–F–G–C arpeggio) generated in code, muxed at export |
| Export | Real MP4 (H.264, AVFoundation): silent styled slides, or `exportFinal` muxing music bed + per-scene voices. Save to Photos (helper) or Share sheet |
| Learn / coaching | **Learn·Free** tab: 8 original lessons (hook, one-idea-per-scene, numbers on their words, faces, sound, endings, titles, publish checklist) |
| Overnight (work while you sleep) | **Overnight·Free → Tonight's videos**: drop a **topic or voiceover text** before bed with style/format/run-time; research → script → shots → voice/music → MP4 renders on-device (Run-now button, or iOS `BGProcessingTask` at the scheduled time) and waits in Projects for morning review/edit/export |
| AI Agents (background workflows) | **Overnight·Free → AI Agents**: scheduled agents — **lead research** sheets, **email drafts** (never auto-sent), **news/price monitors** (URL snapshot + brief), **code-update stager** (staged proposal, never auto-applied) — via the same free provider chain, run-now or on schedule (6h/12h/daily/weekly), history saved |
| Browser | **web companion** (`web/index.html`): plan tonight's queue + agents in any browser (localStorage, JSON export). Rendering/AI runs happen in the iOS app |
| Studio service | **Studio·Free** tab: on-device batch queue that renders your queued projects one after another — free because it runs on your phone |
| Projects | Persisted on-device (`Documents/projects.json` via `Store`); scene editor with shot/camera pickers, SFX list, duration stepper (2–24 s per scene), re-render |

Formats (`VideoFormat`): `long1080` 1920×1080, `long4K` 3840×2160,
`short1080` 1080×1920, `short4K` 2160×3840. Export is H.264 MP4 at 8 Mbps.

Styles (`VideoStyle`, 29): moneyExplainer, newsRebuild, paintedMap,
dryHistoryShow, paintedScenes, cartoonHistory, cutoutStory, stickerLore,
crushWhatIf, stickman2D, textbookEmpire, markerLore, gameGuide, lineEssay,
flatScience, showdown, warMaps, inkWash, horrorRules, woodcutEssay, decoCrime,
watercolorJournal, boardExplainer, pictogramRecap, stickmanCinema,
stickmanStories, blockShort, storybookShort, avatarShort — mapped to 13
procedural families (numbers, news, map, characters, blocks, ink, print,
screen, graph, deco, watercolor, pictogram, textbook) in `StyleRenderer.swift`.
Generic names only; no third-party marks or copied assets.

## Free-model fallback chain (never hard-fails)

Script generation tries providers in order; the first success wins, and the
last one always works offline. All operations (`generateScript`, `research`,
`polish`, `translate`, `suggestTopics`, `rewriteLine`) go through the same
`ScriptGenerating` protocol, so the offline writer overrides every one of them:

1. **Your free cloud endpoint** (optional, your key in Keychain) — any
   OpenAI-compatible API: Groq free tier (default URL/model
   `llama-3.3-70b-versatile`, disabled until you enable it), OpenRouter free
   models, Gemini's OpenAI-compatible endpoint, Together, LM Studio, etc.
2. **Ollama on your LAN** (optional, disabled by default) —
   `http://<mac-ip>:11434`, e.g. `llama3.1`. Note: iOS blocks `127.0.0.1` to
   your Mac; use the Mac's LAN IP. `Info.plist` allows local networking (ATS).
3. **Built-in offline template writer** (`OfflineTemplateProvider`) —
   deterministic, no network, no key. Always available, so the app works
   out of the box.

Voice keys (ElevenLabs, Fish) and the optional music key live in the Keychain
(service `com.freereel.keys`, accounts `cloud`/`eleven`/`fish`) — never in
source, never hardcoded.

## Project layout

```
FreeReel/
  FreeReelApp.swift      @main + RootView tab bar (Create/Projects/Studio/Learn/Settings)
  Models.swift           29 VideoStyles + 13 families, VideoFormat (incl. 4K), Scene, Project, ProviderConfig
  Providers.swift        ScriptGenerating protocol + fallback chain: cloud → Ollama → offline; KeychainKey
  Production.swift       deterministic shot planner (shot/camera/visualPrompt/SFX) + MusicBed WAV generator
  VoiceStudio.swift      SceneRecorder, VoicePlayer, CloudTTS (ElevenLabs → Fish), AudioMuxer.finalMP4
  StyleRenderer.swift    procedural CoreGraphics slides per style family
  Pipeline.swift         script→planned scenes, H.264 slide export, exportFinal (music + voices)
  Views.swift            Store (persisted), Create / Projects / Studio / Settings, Photos helper
  EditorViews.swift      ProjectDetailView scene editor + LessonsView (8 lessons)
  Overnight.swift        OvernightJob/AgentWorkflow models, OvernightStore (overnight.json), engine, BGProcessingTask scheduler
  OvernightViews.swift   Overnight tab: Tonight queue (topic/voiceover drop-in) + AI Agents UI & history
web/index.html           browser companion: overnight queue + agents planner (localStorage, JSON export)
  Info.plist             mic/photos permissions, ATS local networking, audio background mode
  Assets.xcassets/       AppIcon PNG set generated (night gradient, moon + play triangle, stars)
FreeReel.xcodeproj       open in Xcode (no CocoaPods/Carthage; bundle com.freereel.app, iOS 17.0)
REA-NOTES.md             evidence + limits (read this first)
```

11 Swift files, 2,390 lines total, all referenced by `project.pbxproj` Sources;
`Assets.xcassets` is in Resources and `Info.plist` is wired via `INFOPLIST_FILE`.

## Run it

1. Open `FreeReel.xcodeproj` in Xcode 15+ (macOS).
2. Select your iPhone or a simulator (iOS 17+), hit Run.
   Signing: pick your team under Signing & Capabilities if Xcode asks.
3. No keys needed. Optionally add a free API key in **Settings → Free cloud
   model** for better scripts; optionally record/ElevenLabs/Fish per scene in
   the Editor. Keys never leave the Keychain.

## Build status (honest)

- **Not yet compiled.** This Linux host has no Swift/Xcode toolchain
  (`swift`/`xcrun`/`xcodebuild` absent), so verification so far is
  structural: all 11 Swift files pass brace/paren/bracket balance checks, the web companion's JS passes `node --check`, the
  pbxproj references every file, and a secret scan finds no hardcoded keys.
- Fixes applied during that pass: protocol-requirement dispatch for the
  offline provider overrides, `Binding<Scene>` access via `wrappedValue`,
  ForEach identity key path, retaining the speech synthesizer while speaking,
  ElevenLabs→Fish fallback on *any* ElevenLabs failure, guarded
  export-session unwrap, hoisted `CIContext` + writer-failure bail-out in the
  frame loop, and a missing `]]]` closing the cloud request body dictionary.
- First compile on macOS may still surface SwiftUI/AVFoundation type issues —
  treat that as the next step, not a guarantee.

## Honest limits / roadmap

- Styles are procedural slide-motion scenes, not the original's 3D engines.
  Exported videos are captioned styled slides with narration audio muxed in —
  there is no lip-sync, character animation, or generated B-roll footage.
  `visualPrompt` per scene is ready to hand to an image/video model you plug
  in, but no image-gen provider is wired in yet.
- `AVSpeechSynthesizer` is preview-only (Apple gives no file-render API);
  burned-in voice comes from your recordings or cloud TTS (your key).
- SFX cues are listed per scene with **synthesized tap-to-preview sounds**
  in the Editor (`SFXSynth`, generated PCM — no samples); placing those cue
  sounds into the final export mux is still pending (music bed + voices are muxed).
- "Free Studio" is a batch queue on your device, not a free human crew.
- Overnight/background timing: iOS `BGProcessingTask` wakes the app around the requested time but Apple controls exact timing (plug in overnight for best results); "Run now" always works immediately. The browser companion only plans — rendering and real agent model-runs happen in the iOS app. Agent text work uses the generic `complete(system:prompt:)` provider op (real model text on cloud/Ollama, structured templates offline); emails/code are always staged for your review, never sent/applied.
- Research step is provider-dependent; the offline writer structures the
  topic from templates instead of web research (and the original tool's
  web-grounded research is not reproduced).
- AppIcon PNGs are generated placeholders (night gradient + moon/play) — swap
  in final artwork before shipping if you want a polished brand mark.
- The original's Skool community, coaching, and member-only content are
  intentionally not reproduced (paid/membership surfaces).

## License

MIT — do whatever you want, including shipping it.
