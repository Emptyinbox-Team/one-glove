import SwiftUI
import MapKit

// MARK: - Global map

struct MapScreen: View {
    @Environment(WallStore.self) private var wall
    @Binding var selected: Sighting?
    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        Map(position: $position) {
            ForEach(wall.sightings) { s in
                Annotation("", coordinate: .init(latitude: s.lat, longitude: s.lng)) {
                    Pin(status: s.status, kind: s.kind).onTapGesture { selected = s }
                }
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .ignoresSafeArea(edges: .top)
        .overlay(alignment: .bottomLeading) {
            HStack(spacing: 12) {
                Legend(color: Theme.red, text: "Unclaimed"); Legend(color: Theme.gold, text: "Claimed"); Legend(color: Theme.green, text: "Reunited"); Legend(color: Theme.blue, text: "APB")
            }.font(Theme.body(12)).padding(10).background(Theme.black.opacity(0.85)).foregroundStyle(Theme.cream).clipShape(Capsule()).padding(12)
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct Legend: View {
    let color: Color; let text: String
    var body: some View { HStack(spacing: 5) { Circle().fill(color).frame(width: 9, height: 9); Text(text) } }
}

// MARK: - Community (all gloves)

struct CommunityView: View {
    @Environment(WallStore.self) private var wall
    @Binding var selected: Sighting?
    @State private var igLink = ""
    @State private var igHint = ""
    @State private var toast: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("LONELY GLOVES OF THE WORLD").font(Theme.display(34)).tracking(1.5).foregroundStyle(Theme.gold)
                Text("Every glove has a story. Tap one. Like it. Share it. \(wall.stats.sightings) and counting.").font(Theme.body(14)).foregroundStyle(Theme.creamDim)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(wall.sightings) { s in Button { selected = s } label: { SightingCard(s: s) }.buttonStyle(.plain) }
                }
                if !wall.stats.byCountry.isEmpty {
                    SectionHeader(title: "By country")
                    let top = wall.stats.byCountry.first!.n
                    ForEach(wall.stats.byCountry.prefix(8)) { c in
                        HStack {
                            Text("\(flag(c.country)) \(c.country)").font(Theme.body(13)).frame(width: 70, alignment: .leading)
                            GeometryReader { g in Rectangle().fill(Theme.gold).frame(width: g.size.width * CGFloat(c.n) / CGFloat(top)) }.frame(height: 10)
                            Text("\(c.n)").font(Theme.body(13, weight: .semibold)).frame(width: 30, alignment: .trailing)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Seen one on Instagram?")
                    Text("Paste the post link. We'll add it to the map with credit to the poster.").font(Theme.body(13)).foregroundStyle(Theme.creamDim)
                    TextField("https://www.instagram.com/p/…", text: $igLink).textInputAutocapitalization(.never).autocorrectionDisabled().font(Theme.body(14)).padding(12).background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 12))
                    TextField("Where was it? (optional)", text: $igHint).font(Theme.body(14)).padding(12).background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 12))
                    Button("Send it in") { Task { await queue() } }.buttonStyle(PrimaryButton()).clipShape(RoundedRectangle(cornerRadius: 14)).disabled(!igLink.contains("instagram.com/"))
                }
            }.padding(16).padding(.bottom, 80)
        }
        .screen().toolbar(.hidden, for: .navigationBar)
        .refreshable { await wall.load() }
        .toast($toast)
    }

    private func queue() async {
        do { try await API.queueInstagramLink(igLink, hint: igHint); igLink = ""; igHint = ""; withAnimation { toast = "Thanks! It's in the queue." } }
        catch { withAnimation { toast = "Couldn't send: \(error.localizedDescription)" } }
    }
}
