import Foundation

/// Procedural render family. Each style maps to a family; families differ in
/// motif, typography and motion language (original generative rendering).
enum StyleFamily: String, Codable {
    case numbers, news, map, characters, blocks, ink, print,
         screen, graph, deco, watercolor, pictogram, textbook
}

/// 29 original style themes — generic equivalents of the categories marketed
/// on madeovernight.com/styles (money explainer, 3D news rebuild, painted
/// maps, papercut/cutout, stickman, ink wash, horror tape, woodcut, deco,
/// watercolor, board/graph, pictogram, block-world/avatar/storybook Shorts,
/// game-lore, romance what-ifs, textbook history, glowing-line essay,
/// fight showdown, war-room maps, science explainer, hand-drawn lore…).
/// No third-party names, assets or engines are reproduced.
enum VideoStyle: String, CaseIterable, Identifiable, Codable {
    case moneyExplainer   = "Money Explainer"
    case newsRebuild      = "News Rebuild"
    case paintedMap       = "Painted Map History"
    case dryHistoryShow   = "Dry History Show"
    case paintedScenes    = "Painted Period Scenes"
    case cartoonHistory   = "Cartoon History"
    case cutoutStory      = "Cutout Storyteller"
    case stickerLore      = "Sticker Lore"
    case crushWhatIf      = "Crush What-Ifs"
    case stickman2D       = "2D Stickman"
    case textbookEmpire   = "Textbook Empire"
    case markerLore       = "Hand-Drawn Lore"
    case gameGuide        = "Game Guide Cards"
    case lineEssay        = "Glowing Line Essay"
    case flatScience      = "Flat Vector Science"
    case showdown         = "Hero Showdown"
    case warMaps          = "War Room Maps"
    case inkWash          = "Ink Wash"
    case horrorRules      = "Horror Rules Tape"
    case woodcutEssay     = "Woodcut Essay"
    case decoCrime        = "Deco Crime"
    case watercolorJournal = "Watercolor Journal"
    case boardExplainer   = "Board / Graph Explainer"
    case pictogramRecap   = "Pictogram Recap"
    case stickmanCinema   = "Stickman Cinema"
    case stickmanStories  = "Stickman Stories"
    case blockShort       = "Block World Short"
    case storybookShort   = "Storybook Short"
    case avatarShort      = "Avatar World Short"
    var id: String { rawValue }

    var family: StyleFamily {
        switch self {
        case .moneyExplainer: return .numbers
        case .newsRebuild: return .news
        case .paintedMap, .warMaps: return .map
        case .dryHistoryShow, .cartoonHistory, .stickmanCinema: return .characters
        case .paintedScenes: return .watercolor
        case .cutoutStory, .stickerLore, .crushWhatIf: return .characters
        case .stickman2D, .stickmanStories: return .characters
        case .textbookEmpire: return .textbook
        case .markerLore: return .ink
        case .gameGuide: return .screen
        case .lineEssay: return .graph
        case .flatScience: return .numbers
        case .showdown: return .characters
        case .inkWash: return .ink
        case .horrorRules: return .screen
        case .woodcutEssay: return .print
        case .decoCrime: return .deco
        case .watercolorJournal: return .watercolor
        case .boardExplainer: return .graph
        case .pictogramRecap: return .pictogram
        case .blockShort: return .blocks
        case .storybookShort: return .characters
        case .avatarShort: return .screen
        }
    }
    var suggestsVertical: Bool {
        switch self { case .blockShort, .storybookShort, .avatarShort, .stickmanStories: return true; default: return false }
    }
    var blurb: String {
        switch self {
        case .moneyExplainer: return "Company/money story: big numbers, gauges, drawn cast."
        case .newsRebuild: return "Real events rebuilt shot by shot with evidence cards."
        case .paintedMap: return "History on painted relief maps; territories fill in colour."
        case .warMaps: return "Fronts and fleets on a dark operations map."
        case .dryHistoryShow: return "What-if history, dry narrator, leaders act out lines."
        case .paintedScenes: return "Period history in painted scenes."
        case .cartoonHistory: return "Big-headed cartoon leaders, framed maps, night-desk mood."
        case .cutoutStory: return "One life/empire told fast with paper cut-outs."
        case .stickerLore: return "A game saga retold with chibi stickers on painted stages."
        case .crushWhatIf: return "School-romance what-ifs with drawn faces."
        case .stickman2D: return "Flat round-headed stick cartoons."
        case .textbookEmpire: return "An empire's history as a flat cartoon textbook."
        case .markerLore: return "Hand-drawn round-head lore cartoons."
        case .gameGuide: return "Guides over gameplay-style cards."
        case .lineEssay: return "One idea in glowing lines on black."
        case .flatScience: return "Science explainer; every number lands on its word."
        case .showdown: return "Heroes, impact bursts, slow-motion hits."
        case .inkWash: return "Rice-paper ink, inscriptions, red seal."
        case .horrorRules: return "Numbered pictogram rules over glitchy tape."
        case .woodcutEssay: return "Black and white print, one red accent."
        case .decoCrime: return "Cut paper, giant type, deco rays."
        case .watercolorJournal: return "Cotton paper, vermilion accent."
        case .boardExplainer: return "Graph paper, climbing markers, board diagrams."
        case .pictogramRecap: return "Whole stories in simple icons."
        case .stickmanCinema: return "Drawn stick characters in lit 3D-style sets."
        case .stickmanStories: return "What-if questions played by a stick-figure kid."
        case .blockShort: return "Narrated tales in a voxel block world."
        case .storybookShort: return "60-second painted story Shorts with a twist."
        case .avatarShort: return "First-person stories in a blocky avatar world."
        }
    }
    /// Accent (dark end) RGB used as the slide base colour.
    var themeRGB: (Double, Double, Double) {
        switch family {
        case .numbers: return (0.10, 0.22, 0.14)
        case .news: return (0.07, 0.09, 0.13)
        case .map: return self == .warMaps ? (0.05, 0.07, 0.10) : (0.10, 0.16, 0.18)
        case .characters: return (0.16, 0.14, 0.26)
        case .blocks: return (0.14, 0.28, 0.12)
        case .ink: return (0.36, 0.34, 0.28)
        case .print: return (0.12, 0.12, 0.12)
        case .screen: return (0.05, 0.06, 0.09)
        case .graph: return (0.06, 0.08, 0.10)
        case .deco: return (0.18, 0.10, 0.16)
        case .watercolor: return (0.42, 0.34, 0.24)
        case .pictogram: return (0.12, 0.16, 0.24)
        case .textbook: return (0.30, 0.24, 0.14)
        }
    }
}

enum VideoFormat: String, CaseIterable, Identifiable, Codable {
    case long1080  = "16:9 · 1080p"
    case long4K    = "16:9 · 4K"
    case short1080 = "9:16 · 1080p"
    case short4K   = "9:16 · 4K"
    var id: String { rawValue }
    var size: (Int, Int) {
        switch self {
        case .long1080: return (1920, 1080)
        case .long4K: return (3840, 2160)
        case .short1080: return (1080, 1920)
        case .short4K: return (2160, 3840)
        }
    }
    var isVertical: Bool { self == .short1080 || self == .short4K }
}

let cameraMoves = ["Static wide", "Slow push-in", "Pan left→right", "Pan right→left",
                   "Rise / crane up", "Dive to map", "Handheld shake", "Zoom to evidence",
                   "Orbit arc", "Snap cut punch-in"]
let shotTypes = ["Establishing wide", "Medium two-shot", "Close-up reaction", "Insert: hands/prop",
                 "Over-shoulder", "Map / chart insert", "Number hero card", "Montage beat",
                 "Silhouette tableau", "Pictogram icon row"]

struct Scene: Identifiable, Codable, Hashable {
    var id = UUID()
    var narration: String
    var caption: String
    // shot plan (filled by Production.ShotPlanner, editable in the Editor)
    var shotType: String = shotTypes[0]
    var cameraMove: String = cameraMoves[0]
    var visualPrompt: String = ""
    var sfxCues: [String] = []
    var voicePath: String? = nil          // recorded/TTS .m4a next to Exports
    var durationOverride: Double? = nil
    var seconds: Double {
        durationOverride ?? min(12, max(2.5, Double(narration.split(separator: " ").count) * 0.45))
    }
}

enum ProjectStatus: String { case drafting, rendering, done, failed }

struct Project: Identifiable, Codable, Hashable {
    var id = UUID()
    var topic: String
    var style: VideoStyle
    var format: VideoFormat
    var script: String
    var scenes: [Scene]
    var providerUsed: String
    var researchBrief: String = ""
    var language: String = "English"
    var silentPath: String? = nil         // slides-only MP4
    var finalPath: String? = nil          // slides + music + voice MP4
    var createdAt = Date()
    var status: String = ProjectStatus.done.rawValue
    var totalSeconds: Double { scenes.reduce(0) { $0 + $1.seconds } }
}

/// Shared settings (no secrets — API keys live in the Keychain).
struct ProviderConfig {
    var cloudBaseURL: String
    var cloudModel: String
    var ollamaBaseURL: String
    var ollamaModel: String
    var cloudEnabled: Bool
    var ollamaEnabled: Bool
    var elevenVoiceID: String
    var fishReferenceID: String
    var musicEnabled: Bool

    static func load() -> ProviderConfig {
        let d = UserDefaults.standard
        return ProviderConfig(
            cloudBaseURL: d.string(forKey: "cloudBaseURL") ?? "https://api.groq.com/openai/v1",
            cloudModel:   d.string(forKey: "cloudModel") ?? "llama-3.3-70b-versatile",
            ollamaBaseURL: d.string(forKey: "ollamaBaseURL") ?? "http://192.168.1.20:11434",
            ollamaModel:  d.string(forKey: "ollamaModel") ?? "llama3.1",
            cloudEnabled:  d.object(forKey: "cloudEnabled") as? Bool ?? false,
            ollamaEnabled: d.object(forKey: "ollamaEnabled") as? Bool ?? false,
            elevenVoiceID: d.string(forKey: "elevenVoiceID") ?? "",
            fishReferenceID: d.string(forKey: "fishReferenceID") ?? "",
            musicEnabled: d.object(forKey: "musicEnabled") as? Bool ?? true)
    }
    func save() {
        let d = UserDefaults.standard
        d.set(cloudBaseURL, forKey: "cloudBaseURL"); d.set(cloudModel, forKey: "cloudModel")
        d.set(ollamaBaseURL, forKey: "ollamaBaseURL"); d.set(ollamaModel, forKey: "ollamaModel")
        d.set(cloudEnabled, forKey: "cloudEnabled"); d.set(ollamaEnabled, forKey: "ollamaEnabled")
        d.set(elevenVoiceID, forKey: "elevenVoiceID"); d.set(fishReferenceID, forKey: "fishReferenceID")
        d.set(musicEnabled, forKey: "musicEnabled")
    }
}
