import Foundation
import Supabase
import AuthenticationServices
import CryptoKit
import UIKit

/// All talk to Supabase goes through here. Public reads use the fuzzed `og_wall` view and the og_* RPCs.
enum API {
    // MARK: Read
    static func wall(limit: Int = 300) async throws -> [Sighting] {
        try await supabase.from("og_wall").select().order("found_at", ascending: false).limit(limit).execute().value
    }

    static func get(_ id: UUID) async throws -> Sighting? {
        let rows: [Sighting] = try await supabase.from("og_wall").select().eq("id", value: id.uuidString).limit(1).execute().value
        return rows.first
    }

    static func search(lat: Double, lng: Double, radiusM: Int, from: Date, to: Date, type: GloveType?, kind: Kind = .found) async throws -> [Sighting] {
        let iso = ISO8601DateFormatter()
        var p: [String: AnyJSON] = ["p_lat": .double(lat), "p_lng": .double(lng), "p_radius_m": .integer(radiusM),
                                    "p_from": .string(iso.string(from: from)), "p_to": .string(iso.string(from: to))]
        p["p_type"] = type.map { .string($0.rawValue) } ?? .null
        p["p_kind"] = .string(kind.rawValue)
        return try await supabase.rpc("og_search", params: p).execute().value
    }

    static func stats() async throws -> Stats {
        try await supabase.rpc("og_stats").execute().value
    }

    // MARK: Write
    static func uploadPhoto(_ image: UIImage) async throws -> String {
        let data = image.resized(maxSide: 1600).jpegData(compressionQuality: 0.85)!
        let path = "app/\(UUID().uuidString.lowercased()).jpg"
        try await supabase.storage.from("og-photos").upload(path, data: data, options: FileOptions(contentType: "image/jpeg"))
        return path
    }

    static func submit(_ s: NewSighting) async throws -> Sighting {
        try await supabase.from("og_sightings").insert(s).execute()
        return Sighting(new: s)
    }

    static func toggleLike(_ id: UUID, liker: String) async throws -> Int {
        try await supabase.rpc("og_toggle_like", params: ["p_sighting": id.uuidString, "p_liker": liker]).execute().value
    }

    static func deleteOwn(_ id: UUID, device: String) async throws -> Bool {
        try await supabase.rpc("og_delete_own", params: ["p_id": id.uuidString.lowercased(), "p_device": device]).execute().value
    }

    static func report(_ id: UUID, reporter: String, reason: String) async throws {
        try await supabase.rpc("og_report", params: ["p_sighting": id.uuidString, "p_reporter": reporter, "p_reason": reason]).execute()
    }

    static func claim(_ id: UUID, claimant: UUID, message: String) async throws {
        try await supabase.from("og_claims").insert(["sighting_id": id.uuidString, "claimant_id": claimant.uuidString, "message": message]).execute()
    }

    static func queueInstagramLink(_ url: String, hint: String?) async throws {
        var row = ["source": "link", "instagram_url": url]
        if let hint, !hint.isEmpty { row["place_hint"] = hint }
        try await supabase.from("og_ingest_queue").insert(row).execute()
    }

    /// Removes the auth user, profile, claims and messages server-side (og_delete_account, migration 0012).
    static func deleteAccount() async throws { try await supabase.rpc("og_delete_account").execute() }

    static func profile(_ id: UUID) async throws -> Profile? {
        let rows: [Profile] = try await supabase.from("og_profiles").select().eq("id", value: id.uuidString).limit(1).execute().value
        return rows.first
    }
}

// MARK: - Session (Sign in with Apple) + device identity + local likes

@Observable
final class SessionStore {
    var userId: UUID?
    var profile: Profile?
    var liked: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "liked") ?? [])
    var mine: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "mine") ?? [])   // posts made from this install
    private var nonce = ""

    /// Stable anonymous id: likes, reports and "my sightings" work without an account.
    let deviceId: String = {
        if let s = UserDefaults.standard.string(forKey: "deviceId") { return s }
        let s = UUID().uuidString.lowercased(); UserDefaults.standard.set(s, forKey: "deviceId"); return s
    }()

    var liker: String { userId?.uuidString.lowercased() ?? deviceId }

    func remember(_ id: UUID) { mine.insert(id.uuidString.lowercased()); UserDefaults.standard.set(Array(mine), forKey: "mine") }
    func isMine(_ id: UUID) -> Bool { mine.contains(id.uuidString.lowercased()) }

    func setLiked(_ id: UUID, _ on: Bool) {
        if on { liked.insert(id.uuidString) } else { liked.remove(id.uuidString) }
        UserDefaults.standard.set(Array(liked), forKey: "liked")
    }

    func restore() async {
        if let s = try? await supabase.auth.session { await set(s.user.id) }
    }

    func prepareRequest(_ request: ASAuthorizationAppleIDRequest) {
        nonce = Self.randomNonce()
        request.requestedScopes = [.fullName]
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

    func deleteAccount() async throws {
        try await API.deleteAccount()
        try? await supabase.auth.signOut(scope: .local); userId = nil; profile = nil   // the server session is already gone
    }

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
