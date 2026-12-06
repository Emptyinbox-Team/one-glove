import SwiftUI
import MapKit

struct CaseFileView: View {
    let post: Post
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AsyncImage(url: post.photoURL) { $0.resizable().scaledToFit() } placeholder: { Theme.card.frame(height: 260) }
                    .frame(maxWidth: .infinity).background(Theme.card)
                    .overlay(alignment: .bottomTrailing) { Text(post.seenAt.formatted(date: .abbreviated, time: .shortened)).font(Theme.body(11, weight: .medium)).padding(6).background(Theme.black.opacity(0.7)).padding(8) }
                HStack { Chip(text: post.kind == .lost ? "Case" : "Witness report", color: post.kind == .lost ? Theme.red : Theme.green); Chip(text: post.status.rawValue); Spacer(); Text("\(post.daysSingle) days single").font(Theme.body(13, weight: .medium)).foregroundStyle(Theme.gold) }
                Text(post.caseNumber ?? "").font(Theme.display(40)).tracking(2).foregroundStyle(Theme.gold)
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                    row("Hand", post.hand?.label ?? "Unknown")
                    row("Type", "\(post.colours.joined(separator: ", ").capitalized) \(post.material ?? "") \(post.type.rawValue)\(post.isChild ? ", child's" : "")")
                    row(post.kind == .lost ? "Last seen" : "Found at", [post.place, post.city].compactMap { $0 }.joined(separator: ", "))
                    if let r = post.radiusM { row("Radius", "\(r / 1000) km") }
                    if let n = post.note { row("Features", n) }
                }.font(Theme.body(14))
                if let lat = post.lat, let lng = post.lng {
                    Map(initialPosition: .region(MKCoordinateRegion(center: .init(latitude: lat, longitude: lng), latitudinalMeters: 1500, longitudinalMeters: 1500)), interactionModes: []) {
                        MapCircle(center: .init(latitude: lat, longitude: lng), radius: 200).foregroundStyle(Theme.gold.opacity(0.3)).stroke(Theme.gold, lineWidth: 2)
                    }.frame(height: 180).clipped()
                    Text("Location shown fuzzed to about 200 m.").font(Theme.body(11)).foregroundStyle(Theme.creamDim)
                }
                if post.kind == .lost {
                    PosterShareButton(title: "Share the missing poster") { await PosterRenderer.render(post) }
                }
                ShareLink(item: Config.shareBase.appending(path: post.id.uuidString)) { Label("Share link", systemImage: "link") }.font(Theme.body(14, weight: .medium))
            }.padding(16)
        }
        .screen().navigationTitle("Case file").navigationBarTitleDisplayMode(.inline)
    }
    private func row(_ k: String, _ v: String) -> some View {
        GridRow { Text(k.uppercased()).font(Theme.body(11, weight: .semibold)).tracking(1).foregroundStyle(Theme.creamDim).gridColumnAlignment(.leading); Text(v) }
    }
}

// MARK: - Matches

struct MatchesView: View {
    @Environment(SessionStore.self) private var session
    @State private var mine: [Post] = []
    @State private var matches: [Match] = []
    @State private var posts: [UUID: Post] = [:]
    @State private var loading = false

    var body: some View {
        Group {
            if session.userId == nil {
                VStack(spacing: 12) { GloveMark(size: 90); Text("Sign in on the Me tab to see matches for your cases and reports.").font(Theme.body()).foregroundStyle(Theme.creamDim).multilineTextAlignment(.center) }.padding(32)
            } else if matches.isEmpty && !loading {
                VStack(spacing: 12) { GloveMark(size: 90); Text("No candidates yet. The Wall is being watched.").font(Theme.body()).foregroundStyle(Theme.creamDim) }.padding(32)
            } else {
                List(matches) { m in
                    if let l = posts[m.lostPostId], let f = posts[m.foundPostId] {
                        NavigationLink(value: m) { MatchRow(match: m, lost: l, found: f, mine: mine) }.listRowBackground(Theme.card)
                    }
                }.scrollContentBackground(.hidden)
            }
        }
        .screen().navigationTitle("Matches").navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Match.self) { m in
            if let l = posts[m.lostPostId], let f = posts[m.foundPostId] { MatchDetailView(match: m, lost: l, found: f, mine: mine) { await load() } }
        }
        .task(id: session.userId) { await load() }.refreshable { await load() }
    }

    private func load() async {
        guard let u = session.userId else { return }
        loading = true
        mine = (try? await API.myPosts(owner: u)) ?? []
        matches = (try? await API.matches(forMyPosts: mine.map(\.id))) ?? []
        for id in Set(matches.flatMap { [$0.lostPostId, $0.foundPostId] }) where posts[id] == nil {
            if let p = mine.first(where: { $0.id == id }) ?? (try? await API.post(id)) { posts[id] = p }
        }
        loading = false
    }
}

struct MatchRow: View {
    let match: Match; let lost: Post; let found: Post; let mine: [Post]
    var body: some View {
        HStack(spacing: 10) {
            thumb(lost); Image(systemName: "arrow.left.arrow.right").foregroundStyle(Theme.gold); thumb(found)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(Int(match.score * 100))% match").font(Theme.body(15, weight: .semibold))
                Text(match.bothConfirmed ? "Both confirmed" : (match.lostConfirmed || match.foundConfirmed ? "Waiting on the other side" : "Awaiting review")).font(Theme.body(12)).foregroundStyle(Theme.creamDim)
            }
        }
    }
    private func thumb(_ p: Post) -> some View {
        AsyncImage(url: p.photoURL) { $0.resizable().scaledToFill() } placeholder: { Theme.black }.frame(width: 56, height: 56).clipped()
    }
}

struct MatchDetailView: View {
    @State var match: Match
    let lost: Post; let found: Post; let mine: [Post]
    let onChange: () async -> Void
    @Environment(SessionStore.self) private var session
    @State private var messages: [Message] = []
    @State private var draft = ""
    @State private var reunion: Reunion?

    private var iAmLost: Bool { mine.contains { $0.id == lost.id } }
    private var iConfirmed: Bool { iAmLost ? match.lostConfirmed : match.foundConfirmed }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 10) { side("Case", lost); side("Report", found) }
                Text("\(Int(match.score * 100))% match").font(Theme.display(36)).foregroundStyle(Theme.gold)
                Text("Distance \(distanceText) · \(abs(Calendar.current.dateComponents([.day], from: lost.seenAt, to: found.seenAt).day ?? 0)) days apart").font(Theme.body(13)).foregroundStyle(Theme.creamDim)

                if let reunion { ReunionCardView(lost: lost, found: found, reunion: reunion) }
                else if !iConfirmed && match.rejectedBy == nil {
                    HStack(spacing: 10) {
                        Button("That's it") { Task { match = (try? await API.confirm(match, yes: true)) ?? match; await onChange() } }.buttonStyle(PrimaryButton())
                        Button("Not mine") { Task { match = (try? await API.confirm(match, yes: false)) ?? match; await onChange() } }
                            .font(Theme.display(24)).tracking(1.5).frame(maxWidth: .infinity).padding(.vertical, 14).overlay(Rectangle().stroke(Theme.cream, lineWidth: 2))
                    }
                } else if !match.bothConfirmed {
                    Text("You've confirmed. Waiting for the other side.").font(Theme.body(14)).foregroundStyle(Theme.green)
                }

                if match.bothConfirmed && reunion == nil {
                    chat
                    Button("Mark reunited") { Task { reunion = try? await API.markReunited(match); await onChange() } }.buttonStyle(PrimaryButton())
                }
            }.padding(16)
        }
        .screen().navigationTitle("Match").navigationBarTitleDisplayMode(.inline)
        .task { messages = (try? await API.messages(match.id)) ?? [] }
    }

    private var distanceText: String {
        guard let a = lost.lat, let b = lost.lng, let c = found.lat, let d = found.lng else { return "?" }
        let m = API.distance(Post(id: found.id, kind: .found, status: .open, type: .glove, colours: [], isChild: false, photoPath: "", lat: c, lng: d, seenAt: .now), a, b)
        return m < 1000 ? "\(Int(m)) m" : String(format: "%.1f km", m / 1000)
    }

    private func side(_ label: String, _ p: Post) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            AsyncImage(url: p.photoURL) { $0.resizable().scaledToFill() } placeholder: { Theme.card }.frame(height: 160).clipped()
            Chip(text: label); Text(p.caseNumber ?? "").font(Theme.body(12)).foregroundStyle(Theme.creamDim)
        }.frame(maxWidth: .infinity)
    }

    private var chat: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("HANDOFF").font(Theme.display(22)).tracking(2).foregroundStyle(Theme.gold)
            Text(found.place.map { "Finder's note: \($0)" } ?? "Agree a public spot: a lift office, a café counter, a fence post.").font(Theme.body(13)).foregroundStyle(Theme.creamDim)
            ForEach(messages) { m in
                Text(m.body).font(Theme.body(14)).padding(10).background(m.senderId == session.userId ? Theme.gold.opacity(0.2) : Theme.card)
                    .frame(maxWidth: .infinity, alignment: m.senderId == session.userId ? .trailing : .leading)
            }
            HStack {
                TextField("Message", text: $draft).textFieldStyle(.roundedBorder)
                Button("Send") { Task { guard let u = session.userId, !draft.isEmpty else { return }; try? await API.send(draft, matchId: match.id, sender: u); draft = ""; messages = (try? await API.messages(match.id)) ?? [] } }
            }
        }.padding(12).background(Theme.card)
    }
}

// MARK: - Reunion card + poster

struct ReunionCardView: View {
    let lost: Post; let found: Post; let reunion: Reunion
    var body: some View {
        VStack(spacing: 12) {
            ReunionCard(lost: lost, found: found, reunion: reunion).frame(height: 360)
            PosterShareButton(title: "Share the reunion") { await PosterRenderer.renderReunion(lost: lost, found: found, reunion: reunion) }
        }
    }
}

struct ReunionCard: View {
    let lost: Post; let found: Post; let reunion: Reunion
    var photos: [UIImage?] = [nil, nil]
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(0..<2, id: \.self) { i in
                    Group { if let u = photos[i] { Image(uiImage: u).resizable().scaledToFill() } else { AsyncImage(url: [lost, found][i].photoURL) { $0.resizable().scaledToFill() } placeholder: { Theme.card } } }
                        .frame(maxWidth: .infinity).frame(height: 180).clipped()
                }
            }
            Text("REUNITED").font(Theme.display(54)).tracking(4).foregroundStyle(Theme.gold)
            Text("after \(reunion.daysApart) days, \(reunion.distanceM < 1000 ? "\(reunion.distanceM) m" : String(format: "%.1f km", Double(reunion.distanceM)/1000)) apart").font(Theme.body(15, weight: .medium))
            HStack { GloveMark(size: 28); Text("ONE GLOVE").font(Theme.display(18)).tracking(2).foregroundStyle(Theme.gold) }
        }.padding(16).background(Theme.black).foregroundStyle(Theme.cream)
    }
}

struct MissingPoster: View {
    let post: Post; let photo: UIImage?
    var body: some View {
        VStack(spacing: 14) {
            Text("MISSING").font(Theme.display(110)).tracking(8).foregroundStyle(Theme.gold)
            Group { if let photo { Image(uiImage: photo).resizable().scaledToFill() } else { Theme.card } }.frame(width: 640, height: 640).clipped()
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 6) {
                GridRow { label("Case"); Text(post.caseNumber ?? "") }
                GridRow { label("Hand"); Text(post.hand?.label ?? "Unknown") }
                GridRow { label("Last seen"); Text([post.place, post.city].compactMap { $0 }.joined(separator: ", ")) }
                if let n = post.note { GridRow { label("Features"); Text(n).lineLimit(2) } }
                GridRow { label("Reward"); Text("One firm handshake") }
            }.font(Theme.body(26)).frame(maxWidth: .infinity, alignment: .leading)
            Spacer()
            HStack { GloveMark(size: 60); VStack(alignment: .leading) { Text("ONE GLOVE").font(Theme.display(40)).tracking(3).foregroundStyle(Theme.gold); Text("Seen it? oneglove.app").font(Theme.body(22)) } }
        }
        .padding(48).frame(width: 1080, height: 1920).background(Theme.black).foregroundStyle(Theme.cream)
    }
    private func label(_ s: String) -> some View { Text(s.uppercased()).font(Theme.body(18, weight: .semibold)).tracking(2).foregroundStyle(Theme.creamDim) }
}

enum PosterRenderer {
    static func load(_ url: URL) async -> UIImage? { (try? await URLSession.shared.data(from: url)).flatMap { UIImage(data: $0.0) } }

    @MainActor static func render(_ post: Post) async -> Image {
        let photo = await load(post.photoURL)
        let r = ImageRenderer(content: MissingPoster(post: post, photo: photo)); r.scale = 1
        return r.uiImage.map { Image(uiImage: $0) } ?? Image("Lockup")
    }
    @MainActor static func renderReunion(lost: Post, found: Post, reunion: Reunion) async -> Image {
        let a = await load(lost.photoURL), b = await load(found.photoURL)
        let r = ImageRenderer(content: ReunionCard(lost: lost, found: found, reunion: reunion, photos: [a, b]).frame(width: 1080, height: 1080)); r.scale = 1
        return r.uiImage.map { Image(uiImage: $0) } ?? Image("Lockup")
    }
}

/// Renders the shareable image off-screen first, then offers the share sheet.
struct PosterShareButton: View {
    let title: String
    let make: () async -> Image
    @State private var image: Image?
    var body: some View {
        Group {
            if let image { ShareLink(item: image, preview: SharePreview(title, image: image)) { Label(title, systemImage: "square.and.arrow.up") } }
            else { Label("Preparing \(title.lowercased())…", systemImage: "hourglass") }
        }
        .buttonStyle(PrimaryButton())
        .task { image = await make() }
    }
}
