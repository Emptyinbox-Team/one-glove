import SwiftUI

/// One in-memory copy of the public wall, shared by every tab.
@Observable
final class WallStore {
    var sightings: [Sighting] = []
    var stats: Stats = .empty
    var loaded = false
    var error: String?

    func load() async {
        do {
            async let w = API.wall()
            async let s = API.stats()
            sightings = try await w; stats = (try? await s) ?? stats; error = nil
        } catch { self.error = "Can't reach the glove network. \(error.localizedDescription)" }
        loaded = true
    }
    func insert(_ s: Sighting) { sightings.insert(s, at: 0); stats.sightings += 1 }
    func update(_ s: Sighting) { if let i = sightings.firstIndex(where: { $0.id == s.id }) { sightings[i] = s } }
    var gloveOfDay: Sighting? { sightings.first { $0.isGloveOfDay != nil } ?? sightings.first }
}

enum Tab: Hashable { case home, map, gloves, lost }

struct RootView: View {
    @Environment(LocationService.self) private var location
    @State private var wall = WallStore()
    @State private var tab: Tab = .home
    @State private var showFound = false
    @State private var selected: Sighting?

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { HomeView(tab: $tab, showFound: $showFound, selected: $selected) }
                .tabItem { Label("Home", systemImage: "house") }.tag(Tab.home)
            NavigationStack { MapScreen(selected: $selected) }
                .tabItem { Label("Map", systemImage: "map") }.tag(Tab.map)
            NavigationStack { CommunityView(selected: $selected) }
                .tabItem { Label("Gloves", systemImage: "hand.wave") }.tag(Tab.gloves)
            NavigationStack { LostView(selected: $selected) }
                .tabItem { Label("Lost?", systemImage: "magnifyingglass") }.tag(Tab.lost)
        }
        .screen()
        .overlay(alignment: .bottomTrailing) {
            if tab != .lost {
                Button { showFound = true } label: {
                    Label("Found a glove", systemImage: "plus").font(Theme.display(20)).tracking(1)
                        .padding(.horizontal, 18).padding(.vertical, 12)
                        .background(Theme.gold).foregroundStyle(Theme.black).clipShape(Capsule())
                        .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
                }
                .padding(.trailing, 16).padding(.bottom, 62)
            }
        }
        .sheet(isPresented: $showFound) { FoundFlowView() }
        .sheet(item: $selected) { s in DetailView(sighting: s) }
        .environment(wall)   // after the sheets: sheet content only inherits environment set outside the .sheet modifier
        .task { await wall.load() }
        .onAppear { location.request() }
    }
}

// MARK: - Home

struct HomeView: View {
    @Environment(WallStore.self) private var wall
    @Binding var tab: Tab
    @Binding var showFound: Bool
    @Binding var selected: Sighting?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                hero
                if let god = wall.gloveOfDay {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Glove of the day", link: "All gloves") { tab = .gloves }
                        Button { selected = god } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                SightingPhoto(s: god).frame(height: 240).clipped()
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(god.caption).font(Theme.body(17, weight: .semibold))
                                    Text("\(god.placeLine) · \(ago(god.foundAt))").font(Theme.body(13)).foregroundStyle(Theme.creamDim)
                                    Text("SPONSOR SLOT AVAILABLE").font(Theme.body(10, weight: .semibold)).tracking(1.5).foregroundStyle(Theme.gold)
                                }.padding(14)
                            }.background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 16))
                        }.buttonStyle(.plain)
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Latest sightings", link: "See all") { tab = .gloves }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(wall.sightings.prefix(8)) { s in
                                Button { selected = s } label: { SightingCard(s: s).frame(width: 170) }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "The world", link: "Open map") { tab = .map }
                    HStack(spacing: 10) {
                        Stat(n: wall.stats.sightings, label: "Gloves"); Stat(n: wall.stats.countries, label: "Countries"); Stat(n: wall.stats.reunited, label: "Reunited")
                    }
                }
                if let e = wall.error { Text(e).font(Theme.body(13)).foregroundStyle(Theme.red) }
            }
            .padding(16).padding(.bottom, 80)
        }
        .screen()
        .refreshable { await wall.load() }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var hero: some View {
        VStack(spacing: 14) {
            HStack { GloveMark(size: 44); Text("ONE GLOVE").font(Theme.display(40)).tracking(3).foregroundStyle(Theme.gold); Spacer() }
            Text("LET'S GET TOGETHER AND REUNITE").font(Theme.display(20)).tracking(3).foregroundStyle(Theme.gold).frame(maxWidth: .infinity)
            HStack(spacing: 10) {
                BigButton(title: "FOUND A GLOVE?", sub: "Photograph it where it lies", color: Theme.green) { showFound = true }
                BigButton(title: "LOST A GLOVE?", sub: "Find it here", color: Theme.red) { tab = .lost }
            }
        }
    }
}

struct BigButton: View {
    let title: String; let sub: String; let color: Color; let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(title).font(Theme.display(26)).tracking(1)
                Text(sub).font(Theme.body(12)).opacity(0.9)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 18).padding(.horizontal, 8)
            .background(color).foregroundStyle(.white).clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}

struct Stat: View {
    let n: Int; let label: String
    var body: some View {
        VStack(spacing: 2) {
            Text("\(n)").font(Theme.display(34)).foregroundStyle(Theme.gold)
            Text(label.uppercased()).font(Theme.body(10, weight: .semibold)).tracking(1.5).foregroundStyle(Theme.creamDim)
        }.frame(maxWidth: .infinity).padding(.vertical, 12).background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
