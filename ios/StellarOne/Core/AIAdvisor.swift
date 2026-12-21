import Foundation

/// Structured brief the AI advisor keeps up to date while chatting.
struct AIBrief: Codable, Equatable {
    struct Feature: Codable, Hashable {
        let name: String
        let priority: String
        var isMust: Bool { priority == "must" }
    }

    let title: String
    let service: String
    let budget: String
    let timeline: String
    let features: [Feature]
    let summary: String

    var serviceType: ServiceType { ServiceType(rawValue: service) ?? .app }
    var timelineValue: Timeline { Timeline(rawValue: timeline) ?? .threeMonths }

    /// Text for the request form's "Project details" field.
    var details: String {
        var lines = [title, "", summary]
        let must = features.filter(\.isMust).map(\.name)
        let nice = features.filter { !$0.isMust }.map(\.name)
        if !must.isEmpty { lines += ["", "\(L("ai.must")): " + must.joined(separator: ", ")] }
        if !nice.isEmpty { lines.append("\(L("ai.nice")): " + nice.joined(separator: ", ")) }
        return lines.joined(separator: "\n")
    }
}

/// Client for the `custom-ai` Supabase Edge Function (Claude behind it).
enum AIAdvisor {
    struct Turn: Identifiable, Equatable {
        enum Speaker: String { case user, assistant }
        let id = UUID()
        let speaker: Speaker
        let text: String
    }

    struct Reply: Decodable {
        let reply: String
        let ready: Bool
        let brief: AIBrief
    }

    enum Failure: Error {
        case notConfigured, network, server
        var messageKey: String { self == .notConfigured ? "ai.unavailable" : "ai.error" }
    }

    static func send(_ turns: [Turn]) async throws -> Reply {
        // The local greeting is not part of the model's conversation.
        let conversation = turns.drop { $0.speaker == .assistant }
        var request = URLRequest(url: AppConfig.supabaseURL.appending(path: "functions/v1/custom-ai"))
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(AppConfig.supabaseAnonKey)", forHTTPHeaderField: "Authorization")
        let body: [String: Any] = [
            "locale": Bundle.main.preferredLocalizations.first ?? "en",
            "messages": conversation.map { ["role": $0.speaker.rawValue, "content": $0.text] },
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw Failure.network
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if (200..<300).contains(status), let reply = try? JSONDecoder().decode(Reply.self, from: data) {
            return reply
        }
        let code = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
        throw code == "ai_not_configured" ? Failure.notConfigured : Failure.server
    }
}
