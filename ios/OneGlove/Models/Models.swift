import Foundation

enum Kind: String, Codable, CaseIterable { case lost, found }
enum Hand: String, Codable, CaseIterable { case L, R
    var label: String { self == .L ? "Left" : "Right" }
}
enum GloveType: String, Codable, CaseIterable { case glove, mitten }
enum PostStatus: String, Codable { case open, matched, reunited, archived }

struct Post: Codable, Identifiable, Hashable {
    var id: UUID
    var caseNumber: String?
    var kind: Kind
    var status: PostStatus
    var hand: Hand?
    var type: GloveType
    var colours: [String]
    var material: String?
    var isChild: Bool
    var photoPath: String
    var lat: Double?
    var lng: Double?
    var place: String?
    var city: String?
    var seenAt: Date
    var radiusM: Int?
    var note: String?
    var ownerId: UUID?
    var createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, kind, status, hand, type, colours, material, lat, lng, place, city, note
        case caseNumber = "case_number", isChild = "is_child", photoPath = "photo_path"
        case seenAt = "seen_at", radiusM = "radius_m", ownerId = "owner_id", createdAt = "created_at"
    }

    var photoURL: URL { try! supabase.storage.from("photos").getPublicURL(path: photoPath) }
    var daysSingle: Int { max(0, Calendar.current.dateComponents([.day], from: seenAt, to: .now).day ?? 0) }
    var title: String { "\(colours.first?.capitalized ?? "") \(material ?? "") \(type.rawValue)".trimmingCharacters(in: .whitespaces) }
}

/// Insert payload: only what the client knows. Triggers fill case_number and geography.
struct NewPost: Encodable {
    var kind: Kind
    var hand: Hand?
    var type: GloveType
    var colours: [String]
    var material: String?
    var isChild: Bool
    var photoPath: String
    var embedding: String?          // "[0.1,0.2,...]" for pgvector
    var lat: Double
    var lng: Double
    var place: String?
    var city: String?
    var seenAt: Date
    var radiusM: Int?
    var note: String?
    var ownerId: UUID?
    var deviceId: String
    enum CodingKeys: String, CodingKey {
        case kind, hand, type, colours, material, embedding, lat, lng, place, city, note
        case isChild = "is_child", photoPath = "photo_path", seenAt = "seen_at", radiusM = "radius_m", ownerId = "owner_id", deviceId = "device_id"
    }
}

struct Match: Codable, Identifiable, Hashable {
    var id: UUID
    var lostPostId: UUID
    var foundPostId: UUID
    var score: Double
    var lostConfirmed: Bool
    var foundConfirmed: Bool
    var rejectedBy: UUID?
    var createdAt: Date
    enum CodingKeys: String, CodingKey {
        case id, score
        case lostPostId = "lost_post_id", foundPostId = "found_post_id"
        case lostConfirmed = "lost_confirmed", foundConfirmed = "found_confirmed", rejectedBy = "rejected_by", createdAt = "created_at"
    }
    var bothConfirmed: Bool { lostConfirmed && foundConfirmed }
}

struct Message: Codable, Identifiable, Hashable {
    var id: UUID
    var matchId: UUID
    var senderId: UUID
    var body: String
    var createdAt: Date
    enum CodingKeys: String, CodingKey { case id, body; case matchId = "match_id", senderId = "sender_id", createdAt = "created_at" }
}

struct Reunion: Codable, Identifiable, Hashable {
    var id: UUID
    var matchId: UUID
    var daysApart: Int
    var distanceM: Int
    var reunitedAt: Date
    enum CodingKeys: String, CodingKey { case id; case matchId = "match_id", daysApart = "days_apart", distanceM = "distance_m", reunitedAt = "reunited_at" }
}

struct Profile: Codable, Identifiable, Hashable {
    var id: UUID
    var handle: String
    var rank: String
    var reunionsCount: Int
    enum CodingKeys: String, CodingKey { case id, handle, rank; case reunionsCount = "reunions_count" }
}

let colourOptions = ["black", "brown", "tan", "grey", "white", "cream", "navy", "blue", "red", "orange", "pink", "green", "yellow", "purple"]
let materialOptions = ["leather", "wool", "synthetic", "fleece", "knit"]
