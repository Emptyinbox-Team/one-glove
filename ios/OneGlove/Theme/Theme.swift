import SwiftUI

/// Good Vibrations: cream glove on black, red-gold-green rings. Bebas Neue display, Work Sans body.
enum Theme {
    static let black = Color(red: 0.067, green: 0.067, blue: 0.067)
    static let card  = Color(red: 0.11, green: 0.11, blue: 0.10)
    static let cream = Color(red: 0.965, green: 0.933, blue: 0.863)
    static let creamDim = Color(red: 0.965, green: 0.933, blue: 0.863).opacity(0.62)
    static let gold  = Color(red: 0.961, green: 0.757, blue: 0.196)
    static let red   = Color(red: 0.886, green: 0.227, blue: 0.180)
    static let green = Color(red: 0.176, green: 0.659, blue: 0.310)
    static let blue  = Color(red: 0.184, green: 0.435, blue: 0.839)   // APB pins

    static func display(_ size: CGFloat) -> Font { .custom("BebasNeue-Regular", size: size) }
    static func body(_ size: CGFloat = 16, weight: Font.Weight = .regular) -> Font { .custom("WorkSans", size: size).weight(weight) }
}

/// The three-ring glove mark, drawn in code so it scales anywhere.
struct GloveMark: View {
    var size: CGFloat = 120
    var body: some View {
        ZStack {
            Ring(color: Theme.red, inset: 0)
            Ring(color: Theme.gold, inset: 0.115)
            Ring(color: Theme.green, inset: 0.23)
            GloveShape().fill(Theme.cream)
                .frame(width: size * 0.5, height: size * 0.62)
                .offset(y: size * 0.14)
        }
        .frame(width: size, height: size)
    }
    private struct Ring: View {
        let color: Color; let inset: CGFloat
        var body: some View {
            GeometryReader { g in
                let s = g.size.width
                Path { p in p.addArc(center: CGPoint(x: s/2, y: s*0.6), radius: s*(0.46-inset), startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false) }
                    .stroke(color, style: StrokeStyle(lineWidth: s*0.07, lineCap: .round))
            }
        }
    }
}

struct GloveShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        let fingerW = w / 4.6, gap = w * 0.04
        let tops: [CGFloat] = [0.26, 0.08, 0.0, 0.12]
        for (i, t) in tops.enumerated() {
            let x = r.minX + CGFloat(i) * (fingerW + gap) + w * 0.03
            p.addRoundedRect(in: CGRect(x: x, y: r.minY + h * t, width: fingerW, height: h * (0.7 - t)), cornerSize: CGSize(width: fingerW/2, height: fingerW/2))
        }
        p.addRoundedRect(in: CGRect(x: r.minX, y: r.minY + h * 0.42, width: w, height: h * 0.58), cornerSize: CGSize(width: w*0.3, height: w*0.3))
        return p
    }
}

struct PrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.display(24)).tracking(1.5)
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(Theme.gold).foregroundStyle(Theme.black)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct Chip: View {
    let text: String; var color: Color = Theme.gold
    var body: some View {
        Text(text.uppercased()).font(Theme.body(11, weight: .semibold)).tracking(1.2)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .overlay(Rectangle().stroke(color, lineWidth: 1)).foregroundStyle(color)
    }
}

extension View {
    func screen() -> some View { self.background(Theme.black.ignoresSafeArea()).foregroundStyle(Theme.cream) }
}
