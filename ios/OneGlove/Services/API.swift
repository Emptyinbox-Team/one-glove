import Foundation
import Supabase
import AuthenticationServices
import CryptoKit
import UIKit

/// All talk to Supabase goes through here.
enum API {
    private static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { dec in
            let s = try dec.singleValueContainer().decode(String.self)
            let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = f.date(from: s) { return d }
            f.formatOptions = [.withInternetDateTime]
            if let d = f.date(from: s) { return d }
            throw DecodingError.dataCorrupted(.init(codingPath: dec.codingPath, debugDescription: "bad date \(s)"))
        }
        return d
    }

    // MARK: Wall
    static func wall(near lat: Double?, lng: Double?, kind: Kind? = nil) async throws -> [Post] {
        var q = supabase.from("wall").select()
        if let kind { q = q.eq("kind", value: kind.rawValue) }
        let posts: [Post] = try await q.order("seen_at", ascending: false).limit(200).execute(decoder: decoder).value
        guard let lat, let lng else { return posts }
        return posts.sorted { distance($0, lat, lng) < distance($1, lat, lng) }
    }

    static func distance(_ p: Post, _ lat: Double, _ lng: Double) -> Double {
        guard let plat = p.lat, let plng = p.lng else { return .greatestFiniteMagnitude }
        let dx = (plng - lng) * cos(lat * .pi / 180) * 111_320, dy = (plat - lat) * 110_540
        return (dx*dx + dy*dy).squareRoot()
    }

    static func post(_ id: UUID) async throws -> Post? {
        let rows: [Post] = try await supabase.from("wall").select().eq("id", value: id.uuidString).limit(1).execute(decoder: decoder).value
        return rows.first
    }

    static func myPosts(owner: UUID) async throws -> [Post] {
        try await supabase.from("posts").select().eq("owner_id", value: owner.uuidString).order("created_at", ascending: false).execute(decoder: decoder).value
    }

    // MARK: Create
    static func uploadPhoto(_ image: UIImage) async throws -> String {
        let data = image.resized(maxSide: 1600).jpegData(compressionQuality: 0.85)!
        let path = "photos/\(UUID().uuidString).jpg"
        try await supabase.storage.from("photos").upload(path, data: data, options: FileOptions(contentType: "image/jpeg"))
        return path
    }

    static func create(_ p: NewPost) async throws -> Post {
        let created: Post = try await supabase.from("posts").insert(p).select().single().execute(decoder: decoder).value
        return created
    }

    static func findMatches(for postId: UUID) async throws -> [Match] {
        try await supabase.rpc("find_matches", params: ["p_post_id": postId.uuidString]).execute(decoder: decoder).value
    }

    // MARK: Matches
    static func matches(forMyPosts ids: [UUID]) async throws -> [Match] {
        guard !ids.isEmpty else { return [] }
        let list = ids.map(\.uuidString)
        let a: [Match] = try await supabase.from("matches").select().in("lost_post_id", values: list).is("rejected_by", value: nil).execute(decoder: decoder).value
        let b: [Match] = try await supabase.from("matches").select().in("found_post_id", values: list).is("rejected_by", value: nil).execute(decoder: decoder).value
        return Array(Set(a + b)).sorted { $0.score > $1.score }
    }

    static func confirm(_ match: Match, yes: Bool) async throws -> Match {
        try await supabase.rpc("confirm_match", params: ["p_match_id": AnyJSON.string(match.id.uuidString), "p_yes": AnyJSON.bool(yes)]).single().execute(decoder: decoder).value
    }

    static func markReunited(_ match: Match) async throws -> Reunion {
        try await supabase.rpc("mark_reunited", params: ["p_match_id": match.id.uuidString]).single().execute(decoder: decoder).value
    }

    // MARK: Chat
    static func messages(_ matchId: UUID) async throws -> [Message] {
        try await supabase.from("messages").select().eq("match_id", value: matchId.uuidString).order("created_at").execute(decoder: decoder).value
    }
    static func send(_ body: String, matchId: UUID, sender: UUID) async throws {
        try await supabase.from("messages").insert(["match_id": matchId.uuidString, "sender_id": sender.uuidString, "body": body]).execute()
    }

    // MARK: Profile
    static func profile(_ id: UUID) async throws -> Profile? {
        let rows: [Profile] = try await supabase.from("profiles").select().eq("id", value: id.uuidString).limit(1).execute(decoder: decoder).value
        return rows.first
    }
}

// MARK: - Session (Sign in with Apple)

@Observable
final class SessionStore {
    var userId: UUID?
    var profile: Profile?
    private var nonce = ""

    var deviceId: String {
        if let s = UserDefaults.standard.string(forKey: "deviceId") { return s }
        let s = UUID().uuidString; UserDefaults.standard.set(s, forKey: "deviceId"); return s
    }

    func restore() async {
        if let s = try? await supabase.auth.session { await set(s.user.id) }
    }

    func prepareRequest(_ request: ASAuthorizationAppleIDRequest) {
        nonce = Self.randomNonce()
        request.requestedScopes = []
        request.nonce = SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    func complete(_ result: Result<ASAuthorization, Error>) async {
        guard case .success(let auth) = result,
              let cred = auth.credential as? ASAuthorizationAppleIDCredential,
              let tokenData = cred.identityToken, let token = String(data: tokenData, encoding: .utf8) else { return }
        do {
            let s = try await supabase.auth.signInWithIdToken(credentials: .init(provider: .apple, idToken: token, nonce: nonce))
            await set(s.user.id)
        } catch { print("sign-in failed", error) }
    }

    func signOut() async { try? await supabase.auth.signOut(); userId = nil; profile = nil }

    private func set(_ id: UUID) async {
        userId = id
        profile = try? await API.profile(id)
    }

    private static func randomNonce(_ n: Int = 32) -> String {
        let chars = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        return String((0..<n).map { _ in chars[Int.random(in: 0..<chars.count)] })
    }
}

extension UIImage {
    func resized(maxSide: CGFloat) -> UIImage {
        let scale = min(1, maxSide / max(size.width, size.height))
        guard scale < 1 else { return self }
        let s = CGSize(width: size.width * scale, height: size.height * scale)
        return UIGraphicsImageRenderer(size: s).image { _ in draw(in: CGRect(origin: .zero, size: s)) }
    }
}
