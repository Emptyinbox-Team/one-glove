import SwiftUI

/// Photo for a sighting: real upload, or drawn placeholder art for the demo seed.
struct SightingPhoto: View {
    let s: Sighting
    var body: some View {
        if let url = s.photoURL {
            AsyncImage(url: url) { img in img.resizable().scaledToFill() } placeholder: { Theme.card }
        } else {
            GloveArt(s: s)
        }
    }
}

/// Flat placeholder glove in the sighting's colour, same idea as the web OG_ART.
struct GloveArt: View {
    let s: Sighting
    private static let grounds: [Color] = [Color(red: 0.87, green: 0.91, blue: 0.93), Color(red: 0.91, green: 0.89, blue: 0.83), Color(red: 0.81, green: 0.85, blue: 0.76), Color(red: 0.85, green: 0.82, blue: 0.90), Color(red: 0.94, green: 0.87, blue: 0.79)]
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            ZStack {
                Self.grounds[(s.demoIndex ?? 0) % Self.grounds.count]
                Ellipse().fill(.black.opacity(0.07)).frame(width: w * 0.85, height: w * 0.32).offset(y: w * 0.18)
                GloveShape().fill(colour(s.colours.first))
                    .frame(width: w * 0.42, height: w * 0.52)
                    .rotationEffect(.degrees(Double((s.demoIndex ?? 0) * 37 % 70) - 35))
            }
        }
        .clipped()
    }
    private func colour(_ n: String?) -> Color {
        switch n {
        case "black": .init(white: 0.11); case "red": .init(red: 0.85, green: 0.22, blue: 0.17); case "orange": .init(red: 0.95, green: 0.55, blue: 0.16)
        case "brown": .init(red: 0.48, green: 0.29, blue: 0.16); case "tan": .init(red: 0.79, green: 0.64, blue: 0.45); case "grey": .init(white: 0.54)
        case "white": .init(white: 0.95); case "navy": .init(red: 0.12, green: 0.18, blue: 0.36); case "blue": .init(red: 0.18, green: 0.44, blue: 0.84)
        case "green": .init(red: 0.18, green: 0.62, blue: 0.31); case "pink": .init(red: 0.94, green: 0.50, blue: 0.69); case "yellow": .init(red: 0.95, green: 0.79, blue: 0.30)
        case "purple": .init(red: 0.48, green: 0.30, blue: 0.68); default: .init(white: 0.4)
        }
    }
}

struct SightingCard: View {
    let s: Sighting
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SightingPhoto(s: s).frame(height: 150).clipped()
                .overlay(alignment: .topLeading) {
                    if s.kind == .lost { Text("APB").font(Theme.body(10, weight: .bold)).tracking(1.5).padding(.horizontal, 7).padding(.vertical, 4).background(Theme.blue).foregroundStyle(.white).clipShape(RoundedRectangle(cornerRadius: 6)).padding(8) }
                    else if s.status != .live { Chip(text: s.status.rawValue, color: s.status == .reunited ? Theme.green : Theme.gold).padding(8) }
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(s.caption).font(Theme.body(13, weight: .medium)).lineLimit(2).foregroundStyle(Theme.cream)
                HStack {
                    Text([s.city, s.country.map(flag)].compactMap { $0 }.joined(separator: " ")).font(Theme.body(12)).foregroundStyle(Theme.creamDim).lineLimit(1)
                    Spacer()
                    Label("\(s.likesCount)", systemImage: "heart").font(Theme.body(12)).foregroundStyle(Theme.creamDim)
                    if let d = s.distanceM { Text(km(d)).font(Theme.body(12, weight: .medium)).foregroundStyle(Theme.gold) }
                }
            }.padding(10)
        }
        .background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

func km(_ m: Int) -> String { m < 1000 ? "\(m) m" : String(format: "%.1f km", Double(m) / 1000) }

struct SectionHeader: View {
    let title: String; var link: String? = nil; var action: (() -> Void)? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.uppercased()).font(Theme.display(28)).tracking(1.5)
            Spacer()
            if let link, let action { Button(link, action: action).font(Theme.body(14, weight: .semibold)).foregroundStyle(Theme.gold) }
        }
    }
}

struct ChipPicker<T: Hashable>: View {
    let items: [T]; let label: (T) -> String; @Binding var selection: T?
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.self) { it in
                    let on = selection == it
                    Button { selection = on ? nil : it } label: {
                        Text(label(it)).font(Theme.body(13, weight: .medium))
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(on ? Theme.gold : Theme.card).foregroundStyle(on ? Theme.black : Theme.cream)
                            .clipShape(Capsule())
                    }
                }
            }
        }
    }
}

struct Toast: ViewModifier {
    @Binding var message: String?
    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message {
                Text(message).font(Theme.body(14, weight: .medium)).padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Theme.cream).foregroundStyle(Theme.black).clipShape(Capsule()).padding(.bottom, 90)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task { try? await Task.sleep(for: .seconds(2.5)); withAnimation { self.message = nil } }
            }
        }
    }
}
extension View { func toast(_ m: Binding<String?>) -> some View { modifier(Toast(message: m)) } }
