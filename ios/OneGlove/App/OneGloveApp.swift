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
    static let shareBase = URL(string: "https://oneglove.app/c/")!
}

let supabase = SupabaseClient(supabaseURL: Config.supabaseURL, supabaseKey: Config.supabaseKey)
