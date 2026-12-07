import Foundation

enum GloveType: String, Codable, CaseIterable, Identifiable {
    case glove, mitten, ski, leather, knit, work, kids, other
    var id: String { rawValue }
    var label: String {
        switch self {
        case .glove: "Glove"; case .mitten: "Mitten"; case .ski: "Ski glove"; case .leather: "Leather"
        case .knit: "Knitted"; case .work: "Work glove"; case .kids: "Kids'"; case .other: "Other"
        }
    }
}

enum SightingStatus: String, Codable { case pending, live, claimed, reunited, archived, hidden }
enum Kind: String, Codable { case found, lost }   // lost = APB (All Points Bulletin)

/// A row of the public `og_wall` view (location already fuzzed to ~100 m server-side).
struct Sighting: Codable, Identifiable, Hashable {
    var id: UUID
    var kind: Kind
    var reward: String?
    var photoPath: String
    var caption: String
    var gloveType: GloveType
    var colours: [String]
    var lat: Double
    var lng: Double
    var place: String?
    var city: String?
    var country: String?
    var foundAt: Date
    var status: SightingStatus
    var source: String?
    var instagramUrl: String?
    var instagramHandle: String?
    var likesCount: Int
    var isGloveOfDay: String?
    var distanceM: Int?          // only from og_search
    var poster: String?          // og_wall only: anonymous hash of who posted, so a reader can block them

    enum CodingKeys: String, CodingKey {
        case id, kind, reward, caption, colours, lat, lng, place, city, country, status, source, poster
        case photoPath = "photo_path", gloveType = "glove_type", foundAt = "found_at"
        case instagramUrl = "instagram_url", instagramHandle = "instagram_handle"
        case likesCount = "likes_count", isGloveOfDay = "is_glove_of_day", distanceM = "distance_m"
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kind = Kind(rawValue: try c.decodeIfPresent(String.self, forKey: .kind) ?? "found") ?? .found
        reward = try c.decodeIfPresent(String.self, forKey: .reward)
        photoPath = try c.decode(String.self, forKey: .photoPath)
        caption = try c.decodeIfPresent(String.self, forKey: .caption) ?? ""
        gloveType = GloveType(rawValue: try c.decodeIfPresent(String.self, forKey: .gloveType) ?? "glove") ?? .other
        colours = try c.decodeIfPresent([String].self, forKey: .colours) ?? []
        lat = try c.decode(Double.self, forKey: .lat)
        lng = try c.decode(Double.self, forKey: .lng)
        place = try c.decodeIfPresent(String.self, forKey: .place)
        city = try c.decodeIfPresent(String.self, forKey: .city)
        country = try c.decodeIfPresent(String.self, forKey: .country)
        foundAt = try c.decode(Date.self, forKey: .foundAt)
        status = SightingStatus(rawValue: try c.decodeIfPresent(String.self, forKey: .status) ?? "live") ?? .live
        source = try c.decodeIfPresent(String.self, forKey: .source)
        instagramUrl = try c.decodeIfPresent(String.self, forKey: .instagramUrl)
        instagramHandle = try c.decodeIfPresent(String.self, forKey: .instagramHandle)
        likesCount = try c.decodeIfPresent(Int.self, forKey: .likesCount) ?? 0
        isGloveOfDay = try c.decodeIfPresent(String.self, forKey: .isGloveOfDay)
        distanceM = try c.decodeIfPresent(Int.self, forKey: .distanceM)
        poster = try c.decodeIfPresent(String.self, forKey: .poster)
    }

    /// Local construction right after a successful post (no round trip).
    init(new n: NewSighting) {
        id = n.id; kind = n.kind; reward = n.reward; photoPath = n.photoPath; caption = n.caption; gloveType = n.gloveType; colours = n.colours
        lat = n.lat; lng = n.lng; place = n.place; city = n.city; country = n.country; foundAt = n.foundAt
        status = .live; source = "app"; instagramUrl = nil; instagramHandle = nil; likesCount = 0; isGloveOfDay = nil; distanceM = nil
    }

    var photoURL: URL? {
        if photoPath.hasPrefix("demo/") { return nil }   // demo rows render the placeholder art
        return try? supabase.storage.from("og-photos").getPublicURL(path: photoPath)
    }
    var demoIndex: Int? { photoPath.hasPrefix("demo/") ? Int(photoPath.dropFirst(10).prefix(2)) : nil }
    var placeLine: String { [place, city, country.map(flag)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ") }
    var shareURL: URL { URL(string: Config.shareBase + id.uuidString.lowercased())! }
}

/// Insert payload for `og_sightings`. The id is minted on the client because anon has no select policy on the table.
struct NewSighting: Encodable {
    var id = UUID()
    var kind: Kind = .found
    var reward: String?
    var photoPath: String
    var caption: String
    var gloveType: GloveType
    var colours: [String]
    var lat: Double
    var lng: Double
    var place: String?
    var city: String?
    var country: String?
    var foundAt = Date()
    var deviceId: String
    var ownerId: UUID?
    var embedding: String?
    var status = "live"
    var source = "app"
    enum CodingKeys: String, CodingKey {
        case id, kind, reward, caption, colours, lat, lng, place, city, country, embedding, status, source
        case photoPath = "photo_path", gloveType = "glove_type", foundAt = "found_at", deviceId = "device_id", ownerId = "owner_id"
    }
}

struct Stats: Codable {
    struct Country: Codable, Identifiable { var country: String; var n: Int; var id: String { country } }
    var sightings: Int
    var apbs: Int?
    var countries: Int
    var reunited: Int
    var byCountry: [Country]
    enum CodingKeys: String, CodingKey { case sightings, apbs, countries, reunited; case byCountry = "by_country" }
    static let empty = Stats(sightings: 0, apbs: 0, countries: 0, reunited: 0, byCountry: [])
}

struct Profile: Codable, Identifiable, Hashable {
    var id: UUID
    var displayName: String
    var reunionsCount: Int
    var isAdmin: Bool
    enum CodingKeys: String, CodingKey { case id; case displayName = "display_name", reunionsCount = "reunions_count", isAdmin = "is_admin" }
}

let apbIdeas = [
    "Lost its partner. Reward: my undying gratitude.", "One glove at home, crying. Have you seen its twin?", "Missing: right hand. Last seen living its best life.",
    "Lost on the mountain. The left one refuses to go out alone.", "Dropped somewhere between hot chocolate and the gondola.", "If found, please return. It has a family."
]

let colourOptions = ["black", "brown", "tan", "grey", "white", "navy", "blue", "red", "orange", "pink", "green", "yellow", "purple"]

let captionIdeas = [
    "Left behind. Waiting for my other half.", "Last seen enjoying après-ski.", "One glove. No plans. Just chilling.",
    "Relationship status: it's complicated.", "Currently looking for a new owner.", "Abandoned on the slopes. Send help.",
    "Living its best single life.", "Has seen things. Won't say what.", "Waving at strangers since this morning.",
    "Lost its better half. Open to offers.", "Five fingers, zero plans.", "Still here. Still fabulous."
]

func flag(_ iso: String) -> String {
    iso.uppercased().unicodeScalars.compactMap { UnicodeScalar(127397 + $0.value).map(String.init) }.joined()
}

func ago(_ d: Date) -> String {
    let f = RelativeDateTimeFormatter(); f.unitsStyle = .short
    return f.localizedString(for: d, relativeTo: .now)
}
