import SwiftUI
import PhotosUI
import CoreLocation

/// One flow for both: Report (found) is photo + location + optional line.
/// Open a Case (lost) adds last-seen date, radius and the survivor photo.
struct PostFlowView: View {
    let kind: Kind
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    @Environment(LocationService.self) private var location

    @State private var image: UIImage?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var analysis: GloveVision.Analysis?
    @State private var hand: Hand?
    @State private var type: GloveType = .glove
    @State private var colour = "black"
    @State private var material = "leather"
    @State private var isChild = false
    @State private var place = ""
    @State private var note = ""
    @State private var seenAt = Date()
    @State private var radiusKm = 5.0
    @State private var busy = false
    @State private var error: String?
    @State private var created: Post?
    @State private var matches: [Match] = []

    var body: some View {
        NavigationStack {
            if let created { AfterPostView(post: created, matches: matches, onDone: { dismiss() }) }
            else { form }
        }
        .presentationBackground(Theme.black)
    }

    private var form: some View {
        Form {
            Section {
                VStack(spacing: 8) {
                    Text(kind == .found ? "WITNESS REPORT" : "OPEN A CASE").font(Theme.display(34)).tracking(2).foregroundStyle(Theme.gold)
                    Text(kind == .found ? "Photograph the glove you found. That's it; we do the rest."
                                        : "Photograph the glove you still have. We match glove to glove.")
                        .font(Theme.body(14)).foregroundStyle(Theme.creamDim).multilineTextAlignment(.center)
                }.frame(maxWidth: .infinity)
            }.listRowBackground(Color.clear)

            Section {
                if let image {
                    Image(uiImage: analysis?.isolated ?? image).resizable().scaledToFit().frame(maxHeight: 260).frame(maxWidth: .infinity)
                    if let hand { Text("Detected: \(hand.label) hand").font(Theme.body(13)).foregroundStyle(Theme.green) }
                }
                HStack {
                    Button { showCamera = true } label: { Label("Camera", systemImage: "camera") }
                    Spacer()
                    PhotosPicker(selection: $pickerItem, matching: .images) { Label("Library", systemImage: "photo") }
                }.font(Theme.body(15, weight: .medium))
            } header: { Text("Evidence") }.listRowBackground(Theme.card)

            Section("Details") {
                Picker("Hand", selection: $hand) { Text("Not sure").tag(Hand?.none); ForEach(Hand.allCases, id: \.self) { Text($0.label).tag(Hand?.some($0)) } }
                Picker("Type", selection: $type) { ForEach(GloveType.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) } }
                Picker("Colour", selection: $colour) { ForEach(colourOptions, id: \.self) { Text($0.capitalized).tag($0) } }
                Picker("Material", selection: $material) { ForEach(materialOptions, id: \.self) { Text($0.capitalized).tag($0) } }
                Toggle("Child's", isOn: $isChild)
            }.listRowBackground(Theme.card)

            Section(kind == .found ? "Where it is now" : "Last seen") {
                TextField(kind == .found ? "e.g. left on the lift office counter" : "e.g. Village Gondola, lower terminal", text: $place)
                if kind == .lost {
                    DatePicker("When", selection: $seenAt, in: ...Date(), displayedComponents: [.date, .hourAndMinute])
                    VStack(alignment: .leading) { Text("Search radius: \(Int(radiusKm)) km"); Slider(value: $radiusKm, in: 1...50, step: 1) }
                }
                HStack { Image(systemName: "location.fill"); Text(location.placemark ?? (location.current == nil ? "Locating…" : "Located")).foregroundStyle(Theme.creamDim) }.font(Theme.body(13))
            }.listRowBackground(Theme.card)

            Section("Distinguishing features") {
                TextField("Optional. A tear, a smell, a monogram…", text: $note, axis: .vertical).lineLimit(2...4)
            }.listRowBackground(Theme.card)

            if let error { Text(error).foregroundStyle(Theme.red).font(Theme.body(13)) }
            Section {
                Button(busy ? "Filing…" : (kind == .found ? "File report" : "Open case")) { Task { await submit() } }
                    .buttonStyle(PrimaryButton()).disabled(busy || image == nil || location.current == nil)
            }.listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden).screen()
        .font(Theme.body())
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .fullScreenCover(isPresented: $showCamera) { CameraView { img in image = img; Task { await analyze(img) } } }
        .onChange(of: pickerItem) { _, item in Task { if let d = try? await item?.loadTransferable(type: Data.self), let img = UIImage(data: d) { image = img; await analyze(img) } } }
        .onAppear { location.request() }
    }

    private func analyze(_ img: UIImage) async {
        analysis = try? await GloveVision.analyze(img)
        if hand == nil { hand = analysis?.hand }
    }

    private func submit() async {
        guard let image, let loc = location.current else { return }
        busy = true; error = nil
        do {
            let path = try await API.uploadPhoto(analysis?.isolated ?? image)
            let p = NewPost(kind: kind, hand: hand, type: type, colours: [colour], material: material, isChild: isChild, photoPath: path,
                            embedding: analysis.map { GloveVision.vectorLiteral($0.embedding) },
                            lat: loc.coordinate.latitude, lng: loc.coordinate.longitude,
                            place: place.isEmpty ? nil : place, city: location.placemark,
                            seenAt: kind == .lost ? seenAt : Date(), radiusM: kind == .lost ? Int(radiusKm * 1000) : nil,
                            note: note.isEmpty ? nil : note, ownerId: session.userId, deviceId: session.deviceId)
            let post = try await API.create(p)
            matches = (try? await API.findMatches(for: post.id)) ?? []
            created = post
        } catch { self.error = "Couldn't file it: \(error.localizedDescription)" }
        busy = false
    }
}

struct AfterPostView: View {
    let post: Post; let matches: [Match]; let onDone: () -> Void
    var body: some View {
        VStack(spacing: 18) {
            GloveMark(size: 110)
            Text(post.kind == .found ? "REPORT FILED" : "CASE OPENED").font(Theme.display(40)).tracking(2).foregroundStyle(Theme.gold)
            Text(post.caseNumber ?? "").font(Theme.body(16, weight: .semibold)).tracking(2)
            Text(matches.isEmpty ? "No candidates yet. We'll keep watching the Wall and notify you the moment a possible match appears."
                                 : "\(matches.count) possible \(matches.count == 1 ? "match" : "matches") found. Check the Matches tab.")
                .font(Theme.body(15)).foregroundStyle(Theme.creamDim).multilineTextAlignment(.center).padding(.horizontal)
            if post.kind == .lost { PosterShareButton(title: "Share the missing poster") { await PosterRenderer.render(post) } }
            Button("Done", action: onDone).font(Theme.body(16, weight: .semibold))
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).screen()
    }
}

// MARK: - Camera

struct CameraView: UIViewControllerRepresentable {
    let onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController(); c.sourceType = .camera; c.delegate = context.coordinator; return c
    }
    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coord { Coord(self) }
    final class Coord: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraView
        init(_ p: CameraView) { parent = p }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage { parent.onImage(img) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
