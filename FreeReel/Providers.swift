import Foundation
import Security
import AVFoundation

protocol ScriptGenerating {
    var name: String { get }
    func generateScript(topic: String, style: VideoStyle, sceneCount: Int) async throws -> String
    // Requirements (not just extension defaults) so the offline writer's
    // overrides dispatch dynamically through `any ScriptGenerating`.
    func research(topic: String, style: VideoStyle) async throws -> String
    func polish(script: String, style: VideoStyle) async throws -> String
    func translate(script: String, to language: String, style: VideoStyle) async throws -> String
    func suggestTopics(seed: String, style: VideoStyle) async throws -> String
    func rewriteLine(_ line: String, style: VideoStyle) async throws -> String
    /// Generic free-text completion (AI Agents, summaries…). Requirement so
    /// the offline writer's structured-template version dispatches too.
    func complete(system: String, prompt: String) async throws -> String
}

extension ScriptGenerating {
    /// Default ops ride on generateScript (works for cloud + Ollama).
    /// The offline writer overrides these with deterministic local versions.
    func research(topic: String, style: VideoStyle) async throws -> String {
        try await generateScript(
            topic: "Research brief for a \(style.rawValue) video about: \(topic). Numbered lines only: 1-sentence hook, key facts to verify (with what to check), timeline beats, human stakes, ending payoff. Max 8 lines.",
            style: style, sceneCount: 8)
    }
    func polish(script: String, style: VideoStyle) async throws -> String {
        try await generateScript(
            topic: "Rewrite this narration tighter, punchier, same meaning, keep numbered one-sentence lines:\n\(script)",
            style: style, sceneCount: 12)
    }
    func translate(script: String, to language: String, style: VideoStyle) async throws -> String {
        try await generateScript(
            topic: "Translate this narration into \(language). Keep the numbering and one sentence per line:\n\(script)",
            style: style, sceneCount: 12)
    }
    func suggestTopics(seed: String, style: VideoStyle) async throws -> String {
        try await generateScript(
            topic: "Suggest 8 specific, curiosity-driven video topics related to: \(seed.isEmpty ? "history, money and science" : seed). Numbered plain lines, no preamble.",
            style: style, sceneCount: 8)
    }
    func rewriteLine(_ line: String, style: VideoStyle) async throws -> String {
        let s = try await generateScript(
            topic: "Rewrite this single narration line in a \(style.rawValue) voice. One sentence only:\n\(line)",
            style: style, sceneCount: 1)
        return s.split(separator: "\n").first.map(String.init) ?? line
    }
}

enum ProviderError: LocalizedError {
    case http(Int), badResponse, empty
    var errorDescription: String? {
        switch self {
        case .http(let c): return "HTTP \(c)"
        case .badResponse: return "Bad response shape"
        case .empty: return "Empty script"
        }
    }
}

/// Strip numbering/bullets and return clean lines (shared).
func cleanLines(_ text: String) -> [String] {
    text.split(separator: "\n", omittingEmptySubsequences: true)
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .map { line -> String in
            var s = line
            if let r = s.range(of: #"^\d+[\.\)]\s*"#, options: .regularExpression) { s.removeSubrange(r) }
            if s.hasPrefix("- ") || s.hasPrefix("• ") { s = String(s.dropFirst(2)) }
            return s.trimmingCharacters(in: .whitespaces)
        }.filter { !$0.isEmpty }
}

/// Any free OpenAI-compatible cloud endpoint (Groq, OpenRouter free,
/// Gemini compat, Together, LM Studio…). Key comes from the Keychain.
struct OpenAICompatibleProvider: ScriptGenerating {
    var name: String { "Free cloud · \(model)" }
    let baseURL: String, model: String, apiKey: String
    func generateScript(topic: String, style: VideoStyle, sceneCount: Int) async throws -> String {
        var req = URLRequest(url: URL(string: "\(baseURL)/chat/completions")!)
        req.httpMethod = "POST"; req.timeoutInterval = 60
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["model": model, "temperature": 0.7, "messages": [
            ["role": "system", "content": "Write a numbered, one-sentence-per-line video narration script. Plain text only."],
            ["role": "user", "content": "Topic: \(topic). Style: \(style.rawValue). Write exactly \(sceneCount) numbered lines."]]]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 { throw ProviderError.http(h.statusCode) }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = obj["choices"] as? [[String: Any]],
              let msg = choices.first?["message"] as? [String: Any],
              let text = msg["content"] as? String, !text.isEmpty else { throw ProviderError.badResponse }
        return text
    }
    func complete(system: String, prompt: String) async throws -> String {
        var req = URLRequest(url: URL(string: "\(baseURL)/chat/completions")!)
        req.httpMethod = "POST"; req.timeoutInterval = 60
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["model": model, "temperature": 0.7, "messages": [
            ["role": "system", "content": system],
            ["role": "user", "content": prompt]]]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 { throw ProviderError.http(h.statusCode) }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = obj["choices"] as? [[String: Any]],
              let msg = choices.first?["message"] as? [String: Any],
              let text = msg["content"] as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ProviderError.badResponse }
        return text
    }
}

/// Local Ollama on your Mac/PC (same Wi-Fi). Use the machine's LAN IP —
/// iOS cannot reach your Mac via 127.0.0.1.
struct OllamaProvider: ScriptGenerating {
    var name: String { "Ollama (LAN) · \(model)" }
    let baseURL: String, model: String
    func generateScript(topic: String, style: VideoStyle, sceneCount: Int) async throws -> String {
        var req = URLRequest(url: URL(string: "\(baseURL)/api/generate")!)
        req.httpMethod = "POST"; req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["model": model, "stream": false, "prompt":
            "Write exactly \(sceneCount) numbered one-sentence narration lines about \"\(topic)\" in a \(style.rawValue) style. Plain text only."]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 { throw ProviderError.http(h.statusCode) }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let text = obj["response"] as? String, !text.isEmpty else { throw ProviderError.badResponse }
        return text
    }
    func complete(system: String, prompt: String) async throws -> String {
        var req = URLRequest(url: URL(string: "\(baseURL)/api/generate")!)
        req.httpMethod = "POST"; req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["model": model, "stream": false, "prompt": "\(system)\n\n\(prompt)"]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 { throw ProviderError.http(h.statusCode) }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let text = obj["response"] as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ProviderError.badResponse }
        return text
    }
}

/// Deterministic offline writer/polisher/researcher — the guaranteed
/// fallback. No network, no key, never fails.
struct OfflineTemplateProvider: ScriptGenerating {
    var name = "Offline writer (built-in)"

    func generateScript(topic: String, style: VideoStyle, sceneCount: Int) async throws -> String {
        let t = topic.isEmpty ? "an untold story" : topic
        let stems = [
            "Here is the story of \(t) — and why it matters more than you think.",
            "It starts somewhere ordinary, with one decision nobody noticed.",
            "Then the numbers begin to move, and the pattern gets hard to ignore.",
            "Behind the scenes, people were arguing about exactly this moment.",
            "What happened next surprised almost everyone watching.",
            "The turning point came when the pressure finally broke through.",
            "By now, the consequences were spreading far beyond the first room.",
            "Experts looking back can see the warning signs clearly.",
            "But on the ground, nobody had the full picture yet.",
            "That gap between what happened and what people believed changed everything.",
            "Soon after, the story reached a much wider audience.",
            "And once it did, there was no going back.",
            "The real lesson is hiding in the details most people skipped.",
            "So remember \(t): small moments, repeated, become history.",
            "Thanks for watching — tell us what we should cover next."]
        return (0..<max(1, sceneCount)).map { "\($0 + 1). \(stems[$0 % stems.count])" }.joined(separator: "\n")
    }

    func research(topic: String, style: VideoStyle) async throws -> String {
        let t = topic.isEmpty ? "this topic" : topic
        let lines = [
            "Hook: the surprising true claim about \(t), in one sentence.",
            "Key fact to verify: primary numbers/dates (cross-check two independent sources).",
            "Key fact to verify: who benefited, who paid, timeline of decisions.",
            "Stakes: what changes for an ordinary viewer if this is true.",
            "Beat 1: cold open on the strangest moment, before any explanation.",
            "Beat 2: how it happened, step by step, one idea per scene.",
            "Beat 3: the twist most coverage missed.",
            "Payoff: end on the one lesson the viewer will repeat tomorrow."]
        return lines.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
    }

    func polish(script: String, style: VideoStyle) async throws -> String {
        let filler = ["really", "actually", "basically", "just", "very", "quite", "simply", "literally", "um", "uh"]
        let out = cleanLines(script).map { line -> String in
            var words = line.split(separator: " ").map(String.init)
                .filter { !filler.contains($0.lowercased().trimmingCharacters(in: .punctuationCharacters)) }
            if !words.isEmpty { words[0] = words[0].prefix(1).uppercased() + String(words[0].dropFirst()) }
            return words.joined(separator: " ")
        }
        return out.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
    }

    func translate(script: String, to language: String, style: VideoStyle) async throws -> String {
        script // honest offline behaviour: unchanged (UI labels it unverified)
    }

    func suggestTopics(seed: String, style: VideoStyle) async throws -> String {
        let s = seed.isEmpty ? "history" : seed
        let angles = [
            "The untold story behind \(s) — and the receipt nobody shows",
            "Why everyone gets \(s) wrong in exactly one way",
            "The $400 billion morning: what \(s) looked like before the crash",
            "What the experts on \(s) knew early — and ignored",
            "7 minutes on \(s) that change how you see the next headline",
            "The decision that quietly rewired \(s)",
            "If \(s) had gone the other way: the counterfactual nobody films",
            "The smallest moment in \(s) with the biggest consequences"]
        return angles.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
    }

    func rewriteLine(_ line: String, style: VideoStyle) async throws -> String {
        if line.hasSuffix(".") { return String(line.dropLast()) + " — and that changed everything." }
        return line + " And that changed everything."
    }

    /// Offline completion: structured template shaped by the system prompt
    /// (email / code / leads / generic brief). Honest placeholder output —
    /// connect a free cloud key or LAN Ollama for real model text.
    func complete(system: String, prompt: String) async throws -> String {
        let sys = system.lowercased()
        let lines = cleanLines(prompt)
        let head = lines.first ?? "your request"
        let bullets = lines.prefix(6).map { "- \($0)" }.joined(separator: "\n")
        let note = "[Offline template — add a free cloud key or LAN Ollama in Settings for model-written output.]"
        if sys.contains("email") {
            return """
            \(note)
            Subject: Re: \(String(head.prefix(60)))
            Hi [Name],
            \(bullets)
            One clear ask: [reply with a time / yes-no on the above].
            Thanks,
            [Your name]
            """
        }
        if sys.contains("code") {
            return """
            \(note)
            STAGED PROPOSAL (nothing applied)
            Goal: \(head)
            Plan:
            \(bullets)
            Diff sketch:
            --- a/Target.swift
            +++ b/Target.swift
            @@ -1,1 +1,1 @@ placeholder
            - // before: \(String(head.prefix(48)))
            + // after: implement the plan above, then run tests
            Risks: keep the diff small; verify build + existing behaviour before merging.
            """
        }
        if sys.contains("lead") {
            return """
            \(note)
            Lead sheet (verify every row before outreach):
            \(bullets)
            Columns to fill per lead: name · type · why it fits · evidence seen · personalisation hook · best contact route.
            Next step: fill one row fully, then repeat — quality over quantity.
            """
        }
        return """
        \(note)
        Objective: \(head)
        Inputs received:
        \(bullets)
        Output checklist:
        - Supported by the inputs above (mark anything unverified)
        - Short enough to act on in under two minutes
        - One clear next action at the end
        """
    }
}

/// Ordered fallback: cloud (your free key) → Ollama (LAN) → offline writer.
/// Every operation returns (text, providerName) and never hard-fails while
/// the offline writer is in the chain.
struct FallbackChain {
    let providers: [any ScriptGenerating]

    static func make(config: ProviderConfig, cloudKey: String) -> FallbackChain {
        var list: [any ScriptGenerating] = []
        if config.cloudEnabled, !cloudKey.isEmpty {
            list.append(OpenAICompatibleProvider(baseURL: config.cloudBaseURL, model: config.cloudModel, apiKey: cloudKey))
        }
        if config.ollamaEnabled { list.append(OllamaProvider(baseURL: config.ollamaBaseURL, model: config.ollamaModel)) }
        list.append(OfflineTemplateProvider())
        return FallbackChain(providers: list)
    }

    private func run(_ op: (any ScriptGenerating) async throws -> String) async throws -> (String, String) {
        var last: Error = ProviderError.empty
        for p in providers {
            do { let t = try await op(p); if !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return (t, p.name) } }
            catch { last = error }
        }
        throw last
    }
    func script(topic: String, style: VideoStyle, count: Int) async throws -> (String, String) {
        try await run { try await $0.generateScript(topic: topic, style: style, sceneCount: count) }
    }
    func research(topic: String, style: VideoStyle) async throws -> (String, String) {
        try await run { try await $0.research(topic: topic, style: style) }
    }
    func polish(script: String, style: VideoStyle) async throws -> (String, String) {
        try await run { try await $0.polish(script: script, style: style) }
    }
    func translate(script: String, to language: String, style: VideoStyle) async throws -> (String, String) {
        try await run { try await $0.translate(script: script, to: language, style: style) }
    }
    func suggestTopics(seed: String, style: VideoStyle) async throws -> (String, String) {
        try await run { try await $0.suggestTopics(seed: seed, style: style) }
    }
    func rewriteLine(_ line: String, style: VideoStyle) async throws -> (String, String) {
        try await run { try await $0.rewriteLine(line, style: style) }
    }
    func complete(system: String, prompt: String) async throws -> (String, String) {
        try await run { try await $0.complete(system: system, prompt: prompt) }
    }
}

/// Free on-device voice preview (AVSpeechSynthesizer).
final class VoiceService {
    private let synth = AVSpeechSynthesizer()
    func speak(_ text: String, language: String = "en-US") {
        synth.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: language)
        u.rate = AVSpeechUtteranceDefaultSpeechRate; synth.speak(u)
    }
    func stop() { synth.stopSpeaking(at: .immediate) }
}

/// Keychain wrapper for the user's own free keys (cloud / ElevenLabs / Fish).
enum KeychainKey {
    private static let service = "com.freereel.keys"
    static func save(_ value: String, account: String) {
        let q: [String: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: account]
        SecItemDelete(q as CFDictionary)
        var add = q; add[kSecValueData] = Data(value.utf8)
        add[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }
    static func load(account: String) -> String {
        var q: [String: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service,
                                kSecAttrAccount: account, kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]
        var out: Any?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data, let s = String(data: data, encoding: .utf8) else { return "" }
        return s
    }
    static func cloud() -> String { load(account: "cloud") }
    static func eleven() -> String { load(account: "eleven") }
    static func fish() -> String { load(account: "fish") }
}
