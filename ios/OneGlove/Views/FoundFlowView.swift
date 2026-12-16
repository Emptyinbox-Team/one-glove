import SwiftUI
import PhotosUI
import ImageIO

/// See glove → photo → caption → post. Three taps, no account.
struct FoundFlowView: View {
    var kind: Kind = .found
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    @Environment(LocationService.self) private var location
    @Environment(WallStore.self) private var wall
    @Environment(\.openURL) private var openURL
    @AppStorage("agreedTerms") private var agreedTerms = false
    @State private var showTerms = false

    @State private var image: UIImage?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = UIImagePickerController.isSourceTypeAvailable(.camera)
    @State private var caption = ""
    @State private var hoursAgo: Int? = 0
    @State private var reward = ""
    private var apb: Bool { kind == .lost }
    private var ideas: [String] { apb ? apbIdeas : captionIdeas }
    @State private var type: GloveType? = nil
    @State private var colour: String? = nil
    @State private var place = ""
    @State private var busy = false
    @State private var error: String?
    @State private var posted: Sighting?

    var body: some View {
        NavigationStack {
            if let posted { PostedView(s: posted) { dismiss() } }
            else { form }
        }
        .presentationBackground(Theme.black)
        .onAppear { if caption.isEmpty { caption = ideas.randomElement()! } }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(apb ? "ALL POINTS BULLETIN" : "FOUND A GLOVE?").font(Theme.display(36)).tracking(2).foregroundStyle(apb ? Theme.blue : Theme.gold)
                Text(apb ? "Photograph the glove you still have, tell us where you last had both, and every spotter nearby sees it."
                         : "Photograph it where it lies. Leave it there; the owner comes to it.").font(Theme.body(14)).foregroundStyle(Theme.creamDim)

                ZStack {
                    RoundedRectangle(cornerRadius: 16).fill(Theme.card)
                    if let image { Image(uiImage: image).resizable().scaledToFill() }
                    else { VStack(spacing: 8) { Image(systemName: "camera.fill").font(.system(size: 40)); Text(apb ? "The surviving glove" : "Tap to shoot").font(Theme.body(14)) }.foregroundStyle(Theme.creamDim) }
                }
                .frame(height: 300).clipShape(RoundedRectangle(cornerRadius: 16))
                .onTapGesture { if UIImagePickerController.isSourceTypeAvailable(.camera) { showCamera = true } }
                HStack {
                    Button { showCamera = true } label: { Label("Camera", systemImage: "camera") }.disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
                    Spacer()
                    PhotosPicker(selection: $pickerItem, matching: .images) { Label("Library", systemImage: "photo") }
                }.font(Theme.body(15, weight: .medium)).foregroundStyle(Theme.gold)

                if apb {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("LAST SEEN").font(Theme.body(11, weight: .semibold)).tracking(1.5).foregroundStyle(Theme.creamDim)
                        ChipPicker(items: [0, 24, 96, 240], label: { ["Today", "Yesterday", "A few days ago", "Last week"][[0, 24, 96, 240].firstIndex(of: $0)!] }, selection: $hoursAgo)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("REWARD (OPTIONAL)").font(Theme.body(11, weight: .semibold)).tracking(1.5).foregroundStyle(Theme.creamDim)
                        TextField("A beer, a hug, eternal gratitude…", text: $reward).font(Theme.body(15)).padding(12).background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text(apb ? "THE BULLETIN" : "CAPTION").font(Theme.body(11, weight: .semibold)).tracking(1.5).foregroundStyle(Theme.creamDim); Spacer()
                        Button("Shuffle") { caption = ideas.filter { $0 != caption }.randomElement()! }.font(Theme.body(13, weight: .semibold)).foregroundStyle(Theme.gold) }
                    TextField("Give it a voice", text: $caption, axis: .vertical).lineLimit(2...3).font(Theme.body(16)).padding(12).background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 12))
                }
                ChipPicker(items: GloveType.allCases, label: { $0.label }, selection: $type)
                ChipPicker(items: colourOptions, label: { $0.capitalized }, selection: $colour)

                VStack(alignment: .leading, spacing: 6) {
                    Text("WHERE").font(Theme.body(11, weight: .semibold)).tracking(1.5).foregroundStyle(Theme.creamDim)
                    HStack { Image(systemName: "location.fill").foregroundStyle(Theme.green)
                        Text(location.current != nil ? (location.summary ?? "Located") : location.unavailable ? "Turn on Location Services or enter the place manually" : "Locating… or enter the place manually").font(Theme.body(14)) }
                    TextField(apb ? "Where you last had both, e.g. Creekside gondola" : "Add a hint, e.g. on the fence post", text: $place).font(Theme.body(15)).padding(12).background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 12))
                }

                if let error { Text(error).foregroundStyle(Theme.red).font(Theme.body(13)) }
                Button(busy ? "Posting…" : (apb ? "Put out the APB" : "Post it")) { if agreedTerms { Task { await submit() } } else { showTerms = true } }
                    .buttonStyle(PrimaryButton()).clipShape(RoundedRectangle(cornerRadius: 14))
                    .disabled(busy || image == nil || (location.current == nil && place.trimmingCharacters(in: .whitespaces).isEmpty))
                Text("Exact location is kept private. The world sees it to about 100 m.").font(Theme.body(12)).foregroundStyle(Theme.creamDim)
            }.padding(16)
        }
        .screen()
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .fullScreenCover(isPresented: $showCamera) { CameraView { image = $0 } }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                do {
                    guard let d = try await item.loadTransferable(type: Data.self) else { throw PickError.empty }
                    guard let img = UIImage.decoded(d, maxSide: 1600) else { throw PickError.format }
                    image = img
                } catch { self.error = "Couldn't load that photo (\(error.localizedDescription)). Try another, or take one with the camera." }
            }
        }
        .onAppear { location.request() }
        .alert("One rule: gloves only", isPresented: $showTerms) {
            Button("Agree and post") { agreedTerms = true; Task { await submit() } }
            Button("Read the terms") { openURL(Config.terms) }
            Button("Cancel", role: .cancel) {}
        } message: { Text("No offensive, abusive or private content, and no recognisable people without their OK. Posts that break the Terms of Use are removed and the poster is blocked.") }
    }

    private func submit() async {
        guard let image else { return }
        busy = true; error = nil
        // No GPS fix yet: fall back to the typed place.
        var fix = location.current, city = location.city, country = location.country
        if fix == nil, let p = await LocationService.place(place) { fix = p.location; city = p.locality; country = p.isoCountryCode }
        guard let loc = fix else { busy = false; error = "Couldn't find where that is. Add the town, e.g. \"Coop, Unterägeri\"."; return }
        do {
            let path = try await API.uploadPhoto(image)
            let n = NewSighting(kind: kind, reward: reward.nilIfEmpty, photoPath: path, caption: caption.trimmingCharacters(in: .whitespacesAndNewlines), gloveType: type ?? .glove,
                                colours: colour.map { [$0] } ?? [], lat: loc.coordinate.latitude, lng: loc.coordinate.longitude,
                                place: place.nilIfEmpty ?? location.placeName, city: city, country: country,
                                foundAt: Date().addingTimeInterval(-Double(hoursAgo ?? 0) * 3600),
                                deviceId: session.deviceId, ownerId: session.userId,
                                embedding: GloveVision.featurePrint(image).map(GloveVision.vectorLiteral))
            let s = try await API.submit(n)
            wall.insert(s); session.remember(s.id); posted = s
        } catch { self.error = "Couldn't post: \(error.localizedDescription)" }
        busy = false
    }
}

struct PostedView: View {
    let s: Sighting; let onDone: () -> Void
    var body: some View {
        VStack(spacing: 18) {
            GloveMark(size: 100)
            Text(s.kind == .lost ? "THE APB IS OUT" : "IT'S ON THE MAP").font(Theme.display(40)).tracking(2).foregroundStyle(Theme.gold)
            Text(s.kind == .lost ? "Every spotter nearby can see it. Now share it where you lost it: local groups, the resort, your feed."
                                 : "Now tell the world. Every share is one more chance its owner sees it.").font(Theme.body(15)).foregroundStyle(Theme.creamDim).multilineTextAlignment(.center)
            SightingPhoto(s: s).frame(width: 220, height: 220).clipShape(RoundedRectangle(cornerRadius: 16))
            Text(s.caption).font(Theme.body(16, weight: .semibold)).multilineTextAlignment(.center)
            SharePosterButton(s: s, title: "Share to Instagram & friends")
            Button("Done", action: onDone).font(Theme.body(16, weight: .semibold)).foregroundStyle(Theme.cream)
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).screen()
    }
}

enum PickError: LocalizedError {
    case empty, format
    var errorDescription: String? { self == .empty ? "the library returned nothing, it may still be downloading from iCloud" : "unsupported image format" }
}

extension UIImage {
    /// Decode via ImageIO with downsampling: handles HEIC, RAW and huge files that UIImage(data:) can choke on, and bakes in orientation.
    static func decoded(_ data: Data, maxSide: CGFloat) -> UIImage? {
        if let src = CGImageSourceCreateWithData(data as CFData, nil),
           let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: maxSide] as CFDictionary) {
            return UIImage(cgImage: cg)
        }
        return UIImage(data: data)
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
