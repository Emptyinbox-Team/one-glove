import SwiftUI
import AuthenticationServices

struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(LocationService.self) private var location
    @State private var showReport = false
    @State private var showCase = false

    var body: some View {
        TabView {
            NavigationStack { WallView() }
                .tabItem { Label("The Wall", systemImage: "square.grid.2x2") }
            NavigationStack { MatchesView() }
                .tabItem { Label("Matches", systemImage: "hand.wave") }
            NavigationStack { MeView() }
                .tabItem { Label("Me", systemImage: "person.badge.shield.checkmark") }
        }
        .screen()
        .onAppear { location.request() }
    }
}

// MARK: - Wall

struct WallView: View {
    @Environment(LocationService.self) private var location
    @State private var posts: [Post] = []
    @State private var filter: Kind? = nil
    @State private var loading = true
    @State private var showReport = false
    @State private var showCase = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                HStack(spacing: 8) {
                    FilterPill(title: "All", on: filter == nil) { filter = nil }
                    FilterPill(title: "Lost", on: filter == .lost) { filter = .lost }
                    FilterPill(title: "Found", on: filter == .found) { filter = .found }
                    Spacer()
                    if let p = location.placemark { Text(p).font(Theme.body(12)).foregroundStyle(Theme.creamDim) }
                }
                if loading { ProgressView().tint(Theme.gold).frame(maxWidth: .infinity).padding(40) }
                else if posts.isEmpty { Text("No gloves nearby yet. Be the first witness.").font(Theme.body()).foregroundStyle(Theme.creamDim).padding(.vertical, 40) }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(posts) { p in NavigationLink(value: p) { PostCard(post: p) } }
                }
            }
            .padding(16)
        }
        .screen()
        .navigationDestination(for: Post.self) { CaseFileView(post: $0) }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 10) {
                Button("I found a glove") { showReport = true }.buttonStyle(PrimaryButton())
                Button("I lost one") { showCase = true }.buttonStyle(PrimaryButton())
            }.padding(16).background(Theme.black.opacity(0.95))
        }
        .sheet(isPresented: $showReport) { PostFlowView(kind: .found) }
        .sheet(isPresented: $showCase) { PostFlowView(kind: .lost) }
        .task(id: "\(filter?.rawValue ?? "all")-\(location.current?.coordinate.latitude ?? 0)") { await load() }
        .refreshable { await load() }
    }

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text("ONE GLOVE").font(Theme.display(44)).tracking(3).foregroundStyle(Theme.gold)
                Text("Let's get together and reunite").font(Theme.body(13, weight: .medium)).tracking(1).foregroundStyle(Theme.creamDim)
            }
            Spacer()
            GloveMark(size: 56)
        }
    }

    private func load() async {
        loading = posts.isEmpty
        posts = (try? await API.wall(near: location.current?.coordinate.latitude, lng: location.current?.coordinate.longitude, kind: filter)) ?? []
        loading = false
    }
}

struct FilterPill: View {
    let title: String; let on: Bool; let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title.uppercased()).font(Theme.body(12, weight: .semibold)).tracking(1.2)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(on ? Theme.gold : .clear).foregroundStyle(on ? Theme.black : Theme.cream)
                .overlay(Rectangle().stroke(Theme.cream.opacity(on ? 0 : 0.4), lineWidth: 1))
        }
    }
}

struct PostCard: View {
    let post: Post
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AsyncImage(url: post.photoURL) { img in img.resizable().scaledToFill() } placeholder: { Theme.card }
                .frame(height: 150).clipped()
                .overlay(alignment: .topLeading) { Chip(text: post.kind.rawValue, color: post.kind == .lost ? Theme.red : Theme.green).padding(8).background(Theme.black.opacity(0.6)) }
            Text(post.title.isEmpty ? post.type.rawValue.capitalized : post.title).font(Theme.body(14, weight: .semibold)).lineLimit(1)
            HStack {
                Text(post.city ?? "").font(Theme.body(12)).foregroundStyle(Theme.creamDim).lineLimit(1)
                Spacer()
                Text("\(post.daysSingle)d single").font(Theme.body(12, weight: .medium)).foregroundStyle(Theme.gold)
            }
        }
        .padding(8).background(Theme.card)
    }
}

// MARK: - Me

struct MeView: View {
    @Environment(SessionStore.self) private var session
    @State private var mine: [Post] = []

    var body: some View {
        List {
            if let p = session.profile {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(p.handle).font(Theme.display(30)).foregroundStyle(Theme.gold)
                        Text("\(p.rank) · \(p.reunionsCount) reunions").font(Theme.body(14)).foregroundStyle(Theme.creamDim)
                    }
                    Button("Sign out") { Task { await session.signOut() } }.font(Theme.body(14))
                }.listRowBackground(Theme.card)
                Section("My cases and reports") {
                    ForEach(mine) { p in NavigationLink(value: p) { HStack { Chip(text: p.kind.rawValue); Text(p.caseNumber ?? ""); Spacer(); Text(p.status.rawValue).foregroundStyle(Theme.creamDim) }.font(Theme.body(14)) } }
                }.listRowBackground(Theme.card)
            } else {
                Section {
                    Text("Sign in to confirm matches, chat with finders and earn your detective rank. Posting a found glove never needs an account.")
                        .font(Theme.body(14)).foregroundStyle(Theme.creamDim)
                    SignInWithAppleButton(.signIn) { session.prepareRequest($0) } onCompletion: { r in Task { await session.complete(r) } }
                        .signInWithAppleButtonStyle(.white).frame(height: 48)
                }.listRowBackground(Theme.card)
            }
        }
        .scrollContentBackground(.hidden).screen()
        .navigationTitle("Detective").navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Post.self) { CaseFileView(post: $0) }
        .task(id: session.userId) { if let u = session.userId { mine = (try? await API.myPosts(owner: u)) ?? [] } }
    }
}
