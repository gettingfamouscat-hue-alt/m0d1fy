import SwiftUI
import UIKit

@main
struct M0d1fyApp: App {
    @StateObject private var prank = Prank()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootScreen(prank: prank)
                .preferredColorScheme(.dark)
                .onChange(of: scenePhase) { next in
                    if next == .background { prank.backgrounded() }
                    if next == .active { prank.activated() }
                }
        }
    }
}

enum Ink {
    static let purple = Color(red: 0.70, green: 0.52, blue: 1)
    static let aqua = Color(red: 0.35, green: 0.95, blue: 0.97)
    static let muted = Color(white: 0.66)
    static let panel = Color(red: 0.091, green: 0.091, blue: 0.109)
    static let spectrum = LinearGradient(colors: [purple, .white, aqua],
                                        startPoint: .leading, endPoint: .trailing)
}

struct RootScreen: View {
    @ObservedObject var prank: Prank

    var body: some View {
        let stage = prank.stage
        ZStack {
            Color.black.ignoresSafeArea()
            switch stage {
            case .home, .progress:
                LaunchScreen(prank: prank)
            case .blackout:
                Color.black.ignoresSafeArea()
            case .reboot:
                RestartScreen(progress: prank.progress)
            case .panel, .prank:
                Dashboard(prank: prank)
            case .reveal:
                Reveal(prank: prank)
            }
        }
        .statusBarHidden(stage == .blackout || stage == .reboot)
        .persistentSystemOverlays((stage == .blackout || stage == .reboot) ? .hidden : .automatic)
        .task(id: stage) { await prank.run(stage) }
    }
}

struct Mark: View {
    let side: CGFloat

    var body: some View {
        Group {
            #if SMOKE && targetEnvironment(simulator)
            // CI runs without the user's artwork.
            Text("M")
                .font(.system(size: side * 0.82, weight: .black))
                .foregroundStyle(Ink.spectrum)
            #else
            Image("Mark").resizable().scaledToFit()
            #endif
        }
        .frame(width: side, height: side)
        .blendMode(.plusLighter)
        .accessibilityHidden(true)
    }
}

struct ActionStyle: ButtonStyle {
    var secondary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.bold))
            .foregroundStyle(secondary ? Color.white : Color.black)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background {
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .fill(secondary ? AnyShapeStyle(Ink.panel) : AnyShapeStyle(
                        LinearGradient(colors: [Color(red: 0.85, green: 0.78, blue: 1),
                                                Color(white: 0.98),
                                                Color(red: 0.69, green: 0.97, blue: 1)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)))
            }
            .opacity(configuration.isPressed ? 0.78 : 1)
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct Status: View {
    let label: String

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(Ink.aqua).frame(width: 6, height: 6)
                .shadow(color: Ink.aqua.opacity(0.48), radius: 5)
            Text(label.uppercased())
                .font(.system(.caption, design: .monospaced).weight(.medium))
                .tracking(1.6)
                .foregroundStyle(Color(white: 0.80))
        }
    }
}

private struct LaunchScreen: View {
    @ObservedObject var prank: Prank
    @State private var showInfo = false
    private var running: Bool { prank.stage == .progress }

    var body: some View {
        GeometryReader { bounds in
            let narrow = bounds.size.height < 650
            let side = min(bounds.size.width * 0.74, bounds.size.height * 0.42, 328)
            VStack(spacing: 0) {
                HStack {
                    Status(label: running ? "In progress" : "Ready")
                    Spacer()
                    Button { showInfo = true } label: {
                        Image(systemName: "info.circle")
                            .font(.system(size: 21, weight: .regular))
                            .foregroundStyle(Ink.muted)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("About m0d1fy")
                    .opacity(running ? 0 : 1)
                    .disabled(running)
                }
                .padding(.trailing, -10)
                Spacer(minLength: 10)
                Dial(side: side, progress: prank.progress, running: running)
                VStack(spacing: 10) {
                    Text(running ? "\(Int(prank.progress * 100))%" : "m0d1fy")
                        .font(.system(size: narrow ? 42 : 50, weight: .bold, design: .rounded))
                        .tracking(-1.8)
                        .monospacedDigit()
                        .lineLimit(1)
                    Text(running ? prank.message : "iPhone  ·  iOS \(Prank.version)")
                        .font(.system(.subheadline, design: .monospaced))
                        .foregroundStyle(Ink.muted)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                }
                .padding(.top, narrow ? 24 : 36)
                Spacer(minLength: 20)
                Button {
                    if running { prank.cancel() }
                    else { prank.start() }
                } label: {
                    HStack(spacing: 10) {
                        if !running && !prank.booted {
                            Image(systemName: "lock.open.fill").font(.system(size: 17))
                        }
                        Text(running ? "Cancel" : (prank.booted ? "Open m0d1fy" : "Jailbreak"))
                    }
                }
                .buttonStyle(ActionStyle(secondary: running))
                .accessibilityIdentifier(running ? "cancel" : (prank.booted ? "enter" : "jailbreak"))
            }
            .padding(.horizontal, 26)
            .padding(.top, 10)
            .padding(.bottom, narrow ? 22 : 32)
        }
        .sheet(isPresented: $showInfo) {
            VStack(spacing: 18) {
                Mark(side: 85)
                Text("m0d1fy").font(.title.bold())
                let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
                Text("Version \(version)")
                    .font(.system(.subheadline, design: .monospaced))
                    .foregroundStyle(.secondary)
                Button("Done") { showInfo = false }.buttonStyle(ActionStyle())
            }
            .padding(26)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }
}

private struct Dial: View {
    let side: CGFloat
    let progress: Double
    let running: Bool

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.10), lineWidth: 1)
            Circle().fill(RadialGradient(colors: [Ink.purple.opacity(0.075), .clear],
                                         center: .center, startRadius: 0, endRadius: side * 0.51))
            Canvas { context, size in
                let radius = size.width / 2
                context.translateBy(x: radius, y: radius)
                for index in 0..<96 {
                    let major = index.isMultiple(of: 8)
                    let tick = CGRect(x: major ? -0.8 : -0.5, y: -radius + 9,
                                      width: major ? 1.6 : 1, height: major ? 10 : 4)
                    context.fill(Path(tick), with: .color(.white.opacity(major ? 0.50 : 0.21)))
                    context.rotate(by: .degrees(360 / 96.0))
                }
            }
            if running {
                Circle().trim(from: 0, to: progress)
                    .stroke(AngularGradient(colors: [Ink.purple, Ink.aqua, Ink.purple],
                                            center: .center),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: Ink.aqua.opacity(0.32), radius: 6)
            } else {
                ForEach(0..<2, id: \.self) { i in
                    let accent = i == 0 ? Ink.aqua : Ink.purple
                    Circle().trim(from: 0, to: 0.11)
                        .stroke(accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(i == 0 ? -50 : 130))
                        .shadow(color: accent.opacity(0.75), radius: 6)
                }
            }
            Mark(side: side * 0.73)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

private struct RestartScreen: View {
    let progress: Double

    var body: some View {
        ZStack {
            Mark(side: 107)
            ZStack(alignment: .leading) {
                Capsule().fill(Color(white: 0.20))
                Capsule().fill(.white).frame(width: 144 * progress)
            }
            .frame(width: 144, height: 4)
            .offset(y: 120)
            .accessibilityLabel("Starting m0d1fy")
            .accessibilityValue("\(Int(progress * 100)) percent")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }
}
