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
        let consultationId: String?
    }

    enum Failure: Error {
        case notConfigured, network, server
        var messageKey: String { self == .notConfigured ? "ai.unavailable" : "ai.error" }
    }

    /// Version of the AI notice shown on the advisor page; recorded with the consultation.
    static let disclaimerVersion = "2026-12-v1"

    /// Sends the conversation with the user's JWT; `consultationId` continues the stored consultation.
    static func send(api: SupabaseAPI, _ turns: [Turn], consultationId: String?) async throws -> Reply {
        // The local greeting is not part of the model's conversation.
        let conversation = turns.drop { $0.speaker == .assistant }
        var body: [String: Any] = [
            "locale": currentLanguage(),
            "disclaimerVersion": disclaimerVersion,
            "messages": conversation.map { ["role": $0.speaker.rawValue, "content": $0.text] },
        ]
        if let consultationId { body["consultationId"] = consultationId }
        let result: (status: Int, data: Data)
        do {
            result = try await api.invoke("custom-ai", body: body, timeout: 60)
        } catch SupabaseAPI.Failure.network {
            throw Failure.network
        } catch {
            throw Failure.server
        }
        if (200..<300).contains(result.status), let reply = try? JSONDecoder().decode(Reply.self, from: result.data) {
            return reply
        }
        let code = (try? JSONSerialization.jsonObject(with: result.data) as? [String: Any])?["error"] as? String
        throw code == "ai_not_configured" ? Failure.notConfigured : Failure.server
    }
}
