import SwiftUI
import MapKit

/// Lost a glove? Where and when → gloves found nearby, nearest first.
struct LostView: View {
    @Environment(LocationService.self) private var location
    @Environment(WallStore.self) private var wall
    @Binding var selected: Sighting?

    enum When: String, CaseIterable, Identifiable { case today, yesterday, week, month
        var id: String { rawValue }
        var label: String { switch self { case .today: "Today"; case .yesterday: "Yesterday"; case .week: "This week"; case .month: "This month" } }
        var from: Date { let c = Calendar.current; switch self {
            case .today: return c.startOfDay(for: .now)
            case .yesterday: return c.date(byAdding: .day, value: -1, to: c.startOfDay(for: .now))!
            case .week: return c.date(byAdding: .day, value: -7, to: .now)!
            case .month: return c.date(byAdding: .month, value: -1, to: .now)! } }
    }

    @State private var query = ""
    @State private var center: CLLocation?
    @State private var centerLabel = ""
    @State private var when: When? = .week
    @State private var radiusKm = 10.0
    @State private var type: GloveType? = nil
    @State private var results: [Sighting]?
    @State private var busy = false
    @State private var error: String?
    @State private var showAPB = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("LOST A GLOVE?").font(Theme.display(36)).tracking(2).foregroundStyle(Theme.red)
                Text("Where did you last have both? Someone may already have posted it.").font(Theme.body(14)).foregroundStyle(Theme.creamDim)

                Button { showAPB = true } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("NOT ON THE MAP YET?").font(Theme.display(24)).tracking(1)
                        Text("Put out an All Points Bulletin. Spotters near you see what to look for, and it stays live until it comes home.").font(Theme.body(13)).opacity(0.92)
                        Text("POST AN APB →").font(Theme.body(13, weight: .semibold)).tracking(1.5)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(16).background(Theme.blue).foregroundStyle(.white).clipShape(RoundedRectangle(cornerRadius: 14))
                }.buttonStyle(.plain)

                HStack {
                    TextField("Town, resort or place", text: $query).font(Theme.body(15)).padding(12).background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 12))
                        .onSubmit { Task { await geocode() } }
                    Button { center = location.current; centerLabel = location.summary ?? "Near me"; query = ""; Task { await search() } } label: { Image(systemName: "location.fill").padding(12).background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 12)) }
                        .disabled(location.current == nil)
                }
                if !centerLabel.isEmpty { Label(centerLabel, systemImage: "mappin").font(Theme.body(13)).foregroundStyle(Theme.gold) }

                ChipPicker(items: When.allCases, label: { $0.label }, selection: $when)
                VStack(alignment: .leading) {
                    Text("Within \(Int(radiusKm)) km").font(Theme.body(13)).foregroundStyle(Theme.creamDim)
                    Slider(value: $radiusKm, in: 1...50, step: 1).tint(Theme.gold)
                }
                ChipPicker(items: GloveType.allCases, label: { $0.label }, selection: $type)

                Button(busy ? "Searching…" : "Search") { Task { if center == nil { await geocode() } else { await search() } } }
                    .buttonStyle(PrimaryButton()).clipShape(RoundedRectangle(cornerRadius: 14))
                    .disabled(busy || (center == nil && query.isEmpty))
                if let error { Text(error).foregroundStyle(Theme.red).font(Theme.body(13)) }

                if let results {
                    if results.isEmpty {
                        VStack(spacing: 8) {
                            Text("NOTHING YET").font(Theme.display(28)).foregroundStyle(Theme.gold)
                            Text("No gloves posted there in that window. Widen the radius or the dates, and check back; new sightings land all day.").font(Theme.body(14)).foregroundStyle(Theme.creamDim).multilineTextAlignment(.center)
                        }.frame(maxWidth: .infinity).padding(.vertical, 24)
                    } else {
                        Text("\(results.count) nearby").font(Theme.display(24)).tracking(1)
                        if let c = center { ResultsMap(center: c.coordinate, radiusM: radiusKm * 1000, rows: results, selected: $selected).frame(height: 220).clipShape(RoundedRectangle(cornerRadius: 14)) }
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(results) { s in Button { selected = s } label: { SightingCard(s: s) }.buttonStyle(.plain) }
                        }
                    }
                }
            }.padding(16).padding(.bottom, 40)
        }
        .screen().toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAPB) { FoundFlowView(kind: .lost) }
        .onAppear { location.request() }
    }

    private func geocode() async {
        guard !query.isEmpty else { return }
        busy = true; error = nil
        if let l = await LocationService.geocode(query) { center = l; centerLabel = query; await search() }
        else { error = "Couldn't find that place." }
        busy = false
    }

    private func search() async {
        guard let c = center else { return }
        busy = true; error = nil
        do {
            results = try await API.search(lat: c.coordinate.latitude, lng: c.coordinate.longitude, radiusM: Int(radiusKm * 1000),
                                           from: (when ?? .month).from, to: .now.addingTimeInterval(3600), type: type).filter { !wall.isHidden($0) }
        } catch { self.error = "Search failed: \(error.localizedDescription)" }
        busy = false
    }
}

struct ResultsMap: View {
    let center: CLLocationCoordinate2D; let radiusM: Double; let rows: [Sighting]; @Binding var selected: Sighting?
    var body: some View {
        Map(initialPosition: .region(MKCoordinateRegion(center: center, latitudinalMeters: radiusM * 2.4, longitudinalMeters: radiusM * 2.4))) {
            MapCircle(center: center, radius: radiusM).foregroundStyle(Theme.gold.opacity(0.12)).stroke(Theme.gold, lineWidth: 1)
            ForEach(rows) { s in
                Annotation("", coordinate: .init(latitude: s.lat, longitude: s.lng)) { Pin(status: s.status).onTapGesture { selected = s } }
            }
        }.mapStyle(.standard(pointsOfInterest: .excludingAll))
    }
}

struct Pin: View {
    let status: SightingStatus; var kind: Kind = .found
    var body: some View {
        Circle().fill(kind == .lost ? Theme.blue : status == .reunited ? Theme.green : status == .claimed ? Theme.gold : Theme.red)
            .frame(width: 18, height: 18).overlay(Circle().stroke(.white, lineWidth: 2)).shadow(radius: 2)
    }
}
