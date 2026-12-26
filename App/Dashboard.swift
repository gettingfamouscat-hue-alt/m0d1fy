import SwiftUI

private struct Tweak: Identifiable {
    let id: Int
    let title: String
    let icon: String
    let color: Color

    init(_ id: Int, _ title: String, _ icon: String, _ color: Color) {
        self.id = id
        self.title = title
        self.icon = icon
        self.color = color
    }
}

private struct Category: Identifiable {
    let id: String
    let options: [Tweak]

    static let all = [
        Category(id: "Home Screen", options: [
            Tweak(0, "6 × 8 icon grid", "square.grid.3x3.fill", Ink.purple),
            Tweak(1, "Hide app labels", "textformat", .blue),
            Tweak(2, "Transparent dock", "rectangle.bottomthird.inset.filled", .teal),
            Tweak(3, "Infinite folders", "folder.fill", .orange)
        ]),
        Category(id: "Lock Screen", options: [
            Tweak(4, "Floating clock", "clock.fill", .indigo),
            Tweak(5, "Full-screen album art", "music.note", .pink),
            Tweak(6, "Hide camera shortcut", "camera.fill", .gray),
            Tweak(7, "Always-on widgets", "square.grid.2x2.fill", .blue)
        ]),
        Category(id: "System", options: [
            Tweak(8, "Compact status bar", "chart.bar.fill", .teal),
            Tweak(9, "Custom battery colors", "battery.100", .green),
            Tweak(10, "Double animation speed", "bolt.fill", .orange),
            Tweak(11, "OLED black mode", "moon.fill", Ink.purple)
        ])
    ]
}

struct Dashboard: View {
    @ObservedObject var prank: Prank
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let spinning = prank.stage == .prank
        ZStack(alignment: .topTrailing) {
            panel
                .allowsHitTesting(!spinning)
                .accessibilityHidden(spinning)
                .modifier(Spin(active: spinning, start: prank.started, reduced: reduceMotion))
            if spinning {
                StickerStorm(start: prank.started, reduced: reduceMotion)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                Button("Skip") { prank.finish() }
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 19)
                    .frame(minHeight: 44)
                    .background(.black.opacity(0.88), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.28), lineWidth: 1))
                    .padding(.trailing, 18)
                    .padding(.top, 8)
                    .accessibilityLabel("Skip prank and stop sound")
            }
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Mark(side: 33)
                Text("m0d1fy")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .tracking(-0.8)
                Spacer()
                Status(label: "Active")
                Button { prank.reset() } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Ink.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Start over")
                .padding(.trailing, -9)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Customization")
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .tracking(-1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(Category.all) { category in
                        group(category)
                    }
                }
                .padding(.top, 7)
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .background(Color.black)
    }

    private func group(_ category: Category) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(category.id.uppercased())
                .font(.system(.caption, design: .monospaced).weight(.semibold))
                .tracking(1.1)
                .foregroundStyle(Ink.muted)
                .padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(category.options) { option in
                    if option.id != category.options.first?.id {
                        Divider().padding(.leading, 58)
                    }
                    Toggle(isOn: Binding(
                        get: { prank.isOn(option.id) },
                        set: { prank.change(option.id, to: $0) }
                    )) {
                        HStack(spacing: 12) {
                            Image(systemName: option.icon)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 30, height: 30)
                                .background(option.color.gradient, in: RoundedRectangle(cornerRadius: 8))
                                .accessibilityHidden(true)
                            Text(option.title)
                                .font(.body)
                                .minimumScaleFactor(0.88)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .tint(Ink.purple)
                    .accessibilityIdentifier("tweak-\(option.id)")
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .background(Ink.panel, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        }
    }
}

struct Reveal: View {
    @ObservedObject var prank: Prank

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            Grin(accent: Ink.aqua)
                .frame(width: 170, height: 154)
                .rotationEffect(.degrees(-9))
                .shadow(color: Ink.aqua.opacity(0.22), radius: 26)
                .accessibilityHidden(true)
            Text("Gotcha!")
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .tracking(-1.5)
                .padding(.top, 28)
            Text("That was a prank.\nNothing on your iPhone changed.")
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(Ink.muted)
                .lineSpacing(4)
                .padding(.top, 12)
            Spacer()
            Button { prank.reset() } label: {
                Label("Play again", systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(ActionStyle())
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 30)
    }
}
