import SwiftUI
import MapKit
import AuthenticationServices

struct DetailView: View {
    @State var sighting: Sighting
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    @Environment(WallStore.self) private var wall
    @State private var showClaim = false
    @State private var claimMessage = "I think that's mine! I lost it around there."
    @State private var toast: String?
    @State private var showFound = false
    @State private var showReport = false
    @State private var showDelete = false
    private var apb: Bool { sighting.kind == .lost }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SightingPhoto(s: sighting).frame(height: 340).clipped().clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(alignment: .topLeading) { statusChip.padding(10) }
                    Text(sighting.caption).font(Theme.display(30)).tracking(0.5)
                    VStack(alignment: .leading, spacing: 4) {
                        Label(sighting.placeLine, systemImage: "mappin.and.ellipse")
                        Label("\(apb ? "Last seen" : "Found") \(ago(sighting.foundAt)) · \(sighting.gloveType.label)\(sighting.colours.isEmpty ? "" : " · " + sighting.colours.joined(separator: ", "))", systemImage: "clock")
                        if apb, let r = sighting.reward { Label("Reward: \(r)", systemImage: "gift") }
                        if let h = sighting.instagramHandle { Label("Spotted by @\(h) on Instagram", systemImage: "camera") }
                    }.font(Theme.body(14)).foregroundStyle(Theme.creamDim)

                    Map(initialPosition: .region(.init(center: coord, latitudinalMeters: 700, longitudinalMeters: 700)), interactionModes: []) {
                        MapCircle(center: coord, radius: 120).foregroundStyle(Theme.gold.opacity(0.2)).stroke(Theme.gold, lineWidth: 1.5)
                    }.mapStyle(.standard(pointsOfInterest: .excludingAll)).frame(height: 160).clipShape(RoundedRectangle(cornerRadius: 14))
                    Text(apb ? "Roughly where it went missing. If you spot it, post a sighting and the owner is notified."
                             : "Location shown to about 100 m. If it's yours, go have a look; it was left where it was found.").font(Theme.body(12)).foregroundStyle(Theme.creamDim)

                    if apb {
                        Button("I'VE SEEN IT") { showFound = true }.buttonStyle(PrimaryButton()).clipShape(RoundedRectangle(cornerRadius: 14))
                    } else if sighting.status == .live || sighting.status == .claimed {
                        Button("THAT'S MY GLOVE") { showClaim = true }.buttonStyle(PrimaryButton()).clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    HStack(spacing: 10) {
                        ActionButton(icon: session.liked.contains(sighting.id.uuidString) ? "heart.fill" : "heart", text: "\(sighting.likesCount)") { Task { await like() } }
                        SharePosterButton(s: sighting, title: "Share", compact: true)
                        ActionButton(icon: "arrow.triangle.turn.up.right.diamond", text: "Directions") { directions() }
                        ActionButton(icon: "flag", text: "Report") { showReport = true }
                    }
                    if session.isMine(sighting.id) {
                        Button("Delete my post", role: .destructive) { showDelete = true }.font(Theme.body(14, weight: .semibold)).frame(maxWidth: .infinity).padding(.top, 4)
                    }
                }.padding(16)
            }
            .screen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            .sheet(isPresented: $showClaim) { ClaimSheet(sighting: sighting, message: $claimMessage) { toast = $0 } }
            .sheet(isPresented: $showFound) { FoundFlowView() }
            .toast($toast)
            .confirmationDialog("Take this post off the map?", isPresented: $showDelete, titleVisibility: .visible) {
                Button("Delete my post", role: .destructive) { Task { await deleteOwn() } }
            } message: { Text("This cannot be undone.") }
            .confirmationDialog("Something wrong with this post?", isPresented: $showReport, titleVisibility: .visible) {
                Button("Report this post", role: .destructive) { Task { await report() } }
                Button("Block this poster", role: .destructive) { wall.hide(sighting, poster: true); dismiss() }
            } message: { Text("A reported post is hidden from you straight away and reviewed. Blocking hides everything this poster shares.") }
        }
        .presentationBackground(Theme.black)
    }

    private var coord: CLLocationCoordinate2D { .init(latitude: sighting.lat, longitude: sighting.lng) }
    private var statusChip: some View {
        Chip(text: apb ? "APB · Still missing" : sighting.status == .live ? "Waiting for owner" : sighting.status.rawValue,
             color: apb ? Theme.blue : sighting.status == .reunited ? Theme.green : sighting.status == .claimed ? Theme.gold : Theme.red)
            .padding(.horizontal, 4).background(Theme.black.opacity(0.7))
    }

    private func like() async {
        do {
            let n = try await API.toggleLike(sighting.id, liker: session.liker)
            session.setLiked(sighting.id, n > sighting.likesCount)
            sighting.likesCount = n; wall.update(sighting)
        } catch { withAnimation { toast = "Couldn't like it: \(error.localizedDescription)" } }
    }
    private func report() async {
        // ponytail: hide and dismiss first; the server call finishes in the background (free-tier cold starts take seconds)
        let id = sighting.id, liker = session.liker
        wall.hide(sighting); dismiss()
        Task.detached { try? await API.report(id, reporter: liker, reason: "inappropriate") }
    }
    private func deleteOwn() async {
        do {
            if try await API.deleteOwn(sighting.id, device: session.deviceId) { wall.hide(sighting); dismiss() }
            else { withAnimation { toast = "Couldn't remove it: not posted from this phone." } }
        } catch { withAnimation { toast = "Couldn't remove it: \(error.localizedDescription)" } }
    }
    private func directions() {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: coord)); item.name = "Glove"
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }
}

struct ActionButton: View {
    let icon: String; let text: String; let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) { Image(systemName: icon).font(.system(size: 18)); Text(text).font(Theme.body(11)) }
                .frame(maxWidth: .infinity).padding(.vertical, 10).background(Theme.card).foregroundStyle(Theme.cream).clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}

/// Claiming needs an account so the finder-side chat has a real person on it.
struct ClaimSheet: View {
    let sighting: Sighting
    @Binding var message: String
    let done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    @State private var busy = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("THAT'S MY GLOVE").font(Theme.display(34)).foregroundStyle(Theme.gold)
                if session.userId == nil {
                    Text("Sign in so we can connect you with the spotter and mark the reunion. Takes one tap.").font(Theme.body(14)).foregroundStyle(Theme.creamDim)
                    SignInWithAppleButton(.signIn) { session.prepareRequest($0) } onCompletion: { r in Task { await session.complete(r) } }
                        .signInWithAppleButtonStyle(.white).frame(height: 48)
                } else {
                    Text("Tell the spotter something only the owner would know.").font(Theme.body(14)).foregroundStyle(Theme.creamDim)
                    TextField("Message", text: $message, axis: .vertical).lineLimit(3...6).font(Theme.body(15)).padding(12).background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 12))
                    Button(busy ? "Sending…" : "Send claim") { Task { await send() } }.buttonStyle(PrimaryButton()).clipShape(RoundedRectangle(cornerRadius: 14)).disabled(busy || message.isEmpty)
                }
                Spacer()
            }.padding(20).screen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium]).presentationBackground(Theme.black)
    }

    private func send() async {
        guard let u = session.userId else { return }
        busy = true
        do { try await API.claim(sighting.id, claimant: u, message: message); done("Claim sent. We'll let you know."); dismiss() }
        catch { done("Couldn't send: \(error.localizedDescription)") }
        busy = false
    }
}

// MARK: - Share poster (1080×1350, Instagram portrait)

struct SharePosterButton: View {
    let s: Sighting; let title: String; var compact = false
    @State private var image: UIImage?
    @State private var rendering = false

    var body: some View {
        Group {
            if compact { ActionButton(icon: "square.and.arrow.up", text: "Share") { Task { await render() } } }
            else { Button(rendering ? "Preparing…" : title) { Task { await render() } }.buttonStyle(PrimaryButton()).clipShape(RoundedRectangle(cornerRadius: 14)).disabled(rendering) }
        }
        .sheet(item: $image) { img in ShareSheet(items: [img, "\(s.kind == .lost ? "APB: " : "")\(s.caption) #OneGlove @oneglove \(s.shareURL.absoluteString)"]) }
    }

    @MainActor private func render() async {
        rendering = true
        let photo = await loadPhoto()
        let r = ImageRenderer(content: Poster(s: s, photo: photo)); r.scale = 1
        image = r.uiImage
        rendering = false
    }
    private func loadPhoto() async -> UIImage? {
        guard let url = s.photoURL, let (d, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return UIImage(data: d)
    }
}

struct Poster: View {
    let s: Sighting; let photo: UIImage?
    var body: some View {
        VStack(spacing: 0) {
            HStack { GloveMark(size: 90); Text("ONE GLOVE").font(Theme.display(84)).tracking(5).foregroundStyle(Theme.gold); Spacer()
                if s.kind == .lost { Text("ALL POINTS BULLETIN").font(Theme.display(40)).tracking(3).padding(.horizontal, 20).padding(.vertical, 10).background(Theme.blue).foregroundStyle(.white) } }.padding(40)
            Group { if let photo { Image(uiImage: photo).resizable().scaledToFill() } else { GloveArt(s: s) } }
                .frame(width: 1000, height: 760).clipped().clipShape(RoundedRectangle(cornerRadius: 28))
            VStack(alignment: .leading, spacing: 14) {
                Text(s.caption).font(Theme.display(64)).foregroundStyle(Theme.cream).lineLimit(2).minimumScaleFactor(0.6)
                Text(s.placeLine.uppercased()).font(Theme.body(30, weight: .semibold)).tracking(2).foregroundStyle(Theme.creamDim)
                Text(s.kind == .lost ? "SEEN IT? POST A SIGHTING AT ONEGLOVE.APP  ·  #ONEGLOVE" : "IS THIS YOURS? CLAIM IT AT ONEGLOVE.APP  ·  #ONEGLOVE").font(Theme.body(26, weight: .semibold)).tracking(2).foregroundStyle(Theme.gold)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(40)
        }
        .frame(width: 1080, height: 1350).background(Theme.black)
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

extension UIImage: @retroactive Identifiable { public var id: ObjectIdentifier { ObjectIdentifier(self) } }
