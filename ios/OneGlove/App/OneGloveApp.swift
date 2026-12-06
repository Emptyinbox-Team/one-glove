import SwiftUI
import Supabase

@main
struct OneGloveApp: App {
    @State private var session = SessionStore()
    @State private var location = LocationService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(location)
                .tint(Theme.gold)
                .preferredColorScheme(.dark)
                .task { await session.restore() }
        }
    }
}

enum Config {
    static var supabaseURL: URL {
        guard let s = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String, let u = URL(string: s) else {
            fatalError("SUPABASE_URL missing: copy Secrets.xcconfig.example to Secrets.xcconfig")
        }
        return u
    }
    static var supabaseKey: String {
        Bundle.main.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String ?? ""
    }
    static let shareBase = "https://emptyinbox-team.github.io/one-glove/#/g/"   // ponytail: swap for https://oneglove.app/#/g/ when the domain is live
}

let supabase: SupabaseClient = {
    let d = JSONDecoder()
    d.dateDecodingStrategy = .custom { dec in
        let s = try dec.singleValueContainer().decode(String.self)
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        if let d = f.date(from: s) { return d }
        throw DecodingError.dataCorrupted(.init(codingPath: dec.codingPath, debugDescription: "bad date \(s)"))
    }
    let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
    return SupabaseClient(supabaseURL: Config.supabaseURL, supabaseKey: Config.supabaseKey,
                          options: .init(db: .init(encoder: e, decoder: d)))
}()
