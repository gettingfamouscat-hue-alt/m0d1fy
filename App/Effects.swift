import SwiftUI

struct Spin: ViewModifier {
    let active: Bool
    let start: Date
    let reduced: Bool

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !active || reduced)) { frame in
            let t = active && !reduced ? max(0, frame.date.timeIntervalSince(start)) : 0
            let first = smooth((t - 0.45) / 1.65)
            let reverse = smooth((t - 2.50) / 2.35)
            let finale = smooth((t - 5.05) / 1.35)
            let wobble = 8 * sin(t * 7) * smooth(t * 3)
            let angle = 360 * first - 720 * reverse + 360 * finale + wobble
            let spin = max(sin(first * .pi), sin(reverse * .pi), sin(finale * .pi))
            let scale = 1 - smooth(t * 2.9) * (0.105 + spin * 0.27)
            content
                .scaleEffect(scale)
                .rotationEffect(.degrees(angle))
                .offset(x: 10 * sin(t * 4), y: 14 * sin(t * 6))
        }
    }

    private func smooth(_ value: Double) -> Double {
        let x = min(max(value, 0), 1)
        return x * x * (3 - 2 * x)
    }
}

struct StickerStorm: View {
    let start: Date
    let reduced: Bool

    private struct Sticker {
        let x, y, size, angle: Double
        let tint: Color
        init(_ x: Double, _ y: Double, _ size: Double, _ angle: Double, _ tint: Color) {
            self.x = x
            self.y = y
            self.size = size
            self.angle = angle
            self.tint = tint
        }
    }

    private let stickers = [
        Sticker(0.15, 0.17, 0.33, -18, Ink.aqua),
        Sticker(0.83, 0.79, 0.40, 16, Ink.purple),
        Sticker(0.10, 0.63, 0.27, -10, .orange),
        Sticker(0.91, 0.30, 0.32, 27, .pink),
        Sticker(0.39, 0.90, 0.28, 7, Ink.aqua),
        Sticker(0.55, 0.10, 0.27, 12, .yellow),
        Sticker(0.80, 0.54, 0.24, -15, Ink.aqua),
        Sticker(0.30, 0.40, 0.35, -25, Ink.purple),
        Sticker(0.48, 0.65, 0.33, 11, .pink),
        Sticker(0.61, 0.34, 0.27, 10, .orange),
        Sticker(0.49, 0.49, 0.56, -9, Ink.aqua)
    ]

    var body: some View {
        GeometryReader { bounds in
            TimelineView(.animation(minimumInterval: reduced ? 0.3 : 1.0 / 30)) { frame in
                let time = max(0, frame.date.timeIntervalSince(start))
                ZStack {
                    ForEach(0..<stickers.count, id: \.self) { i in
                        let age = time - Double(i) * 0.48
                        if age >= 0 && (!reduced || i < 4) {
                            sticker(stickers[i], age: age, in: bounds.size)
                        }
                    }
                }
            }
        }
    }

    private func sticker(_ item: Sticker, age: Double, in size: CGSize) -> some View {
        let width = size.width * item.size
        let wave = reduced ? 0 : sin(age * 6)
        let pop = reduced ? 1 : min(age * 4.7, 1) + 0.14 * sin(age * 12)
        return Grin(accent: item.tint)
            .frame(width: width, height: width * 0.9)
            .shadow(color: .black.opacity(0.38), radius: 5, y: 4)
            .rotationEffect(.degrees(item.angle + 11 * wave))
            .scaleEffect(pop)
            .position(x: item.x * size.width, y: item.y * size.height + wave * 10)
    }
}

/// An original, scalable troll sticker. All paths use a 160 × 144 drawing space.
struct Grin: View {
    let accent: Color

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 160, size.height / 144)
            context.translateBy(x: (size.width - 160 * scale) / 2, y: (size.height - 144 * scale) / 2)
            context.scaleBy(x: scale, y: scale)

            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
            let outline = StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
            var face = Path()
            face.move(to: p(23, 75))
            face.addQuadCurve(to: p(6, 35), control: p(7, 63))
            face.addQuadCurve(to: p(35, 45), control: p(26, 36))
            face.addQuadCurve(to: p(65, 25), control: p(44, 30))
            face.addLine(to: p(55, 14))
            face.addQuadCurve(to: p(82, 20), control: p(73, 13))
            face.addLine(to: p(103, 7))
            face.addLine(to: p(99, 25))
            face.addQuadCurve(to: p(128, 41), control: p(119, 27))
            face.addQuadCurve(to: p(154, 29), control: p(139, 32))
            face.addQuadCurve(to: p(138, 73), control: p(155, 57))
            face.addCurve(to: p(81, 136), control1: p(151, 112), control2: p(110, 131))
            face.addCurve(to: p(23, 75), control1: p(41, 141), control2: p(6, 110))
            face.closeSubpath()

            context.stroke(face, with: .color(.white),
                           style: StrokeStyle(lineWidth: 12, lineJoin: .round))
            context.fill(face, with: .linearGradient(
                Gradient(colors: [.white, accent, accent]), startPoint: p(42, -14), endPoint: p(86, 126)))
            context.stroke(face, with: .color(.black), style: outline)
            var ears = Path()
            ears.move(to: p(16, 47))
            ears.addLine(to: p(29, 51))
            ears.addLine(to: p(24, 62))
            ears.closeSubpath()
            ears.move(to: p(143, 43))
            ears.addLine(to: p(131, 47))
            ears.addLine(to: p(136, 59))
            ears.closeSubpath()
            context.fill(ears, with: .color(.black.opacity(0.65)))

            var eyes = Path()
            eyes.move(to: p(39, 54))
            eyes.addQuadCurve(to: p(70, 62), control: p(43, 83))
            eyes.addQuadCurve(to: p(39, 54), control: p(52, 60))
            eyes.move(to: p(91, 60))
            eyes.addQuadCurve(to: p(121, 48), control: p(118, 79))
            eyes.addQuadCurve(to: p(91, 60), control: p(108, 55))
            context.fill(eyes, with: .color(.white))
            context.stroke(eyes, with: .color(.black), style: outline)
            for x in [55, 98] {
                context.fill(Path(ellipseIn: CGRect(x: x, y: x == 55 ? 59 : 56, width: 8, height: 9)),
                             with: .color(.black))
            }
            var brow = Path()
            brow.move(to: p(39, 43))
            brow.addQuadCurve(to: p(68, 51), control: p(50, 42))
            brow.move(to: p(92, 48))
            brow.addQuadCurve(to: p(119, 36), control: p(104, 37))
            brow.move(to: p(73, 72))
            brow.addQuadCurve(to: p(88, 70), control: p(78, 66))
            context.stroke(brow, with: .color(.black), style: outline)

            var teeth = Path()
            teeth.move(to: p(32, 82))
            teeth.addQuadCurve(to: p(130, 72), control: p(86, 98))
            teeth.addCurve(to: p(32, 82), control1: p(119, 131), control2: p(53, 136))
            teeth.closeSubpath()
            context.fill(teeth, with: .color(.white))
            var lines = Path()
            lines.move(to: p(36, 88))
            lines.addQuadCurve(to: p(126, 79), control: p(83, 116))
            for x in stride(from: 48, through: 112, by: 16) {
                let u = CGFloat(x)
                lines.move(to: p(u, 76))
                lines.addLine(to: p(u + (80 - u) * 0.29, 120))
            }
            var clipped = context
            clipped.clip(to: teeth)
            clipped.stroke(lines, with: .color(.black), lineWidth: 2.8)
            context.stroke(teeth, with: .color(.black), style: outline)
        }
    }
}
