import SwiftUI
import AVFoundation

enum PhoneApp: String, CaseIterable, Identifiable {
    case calendar = "Calendar", photos = "Photos", weather = "Weather", clock = "Clock"
    case notes = "Notes", reminders = "Reminders", calculator = "Calculator", files = "Files"
    case settings = "Settings", themes = "Themes", controls = "Controls", lock = "Lock"
    case modify = "m0d1fy", packages = "Sileo", terminal = "Terminal", ote = "OTE"
    case phone = "Phone", browser = "Safari", messages = "Messages", music = "Music"
    case search = "Search"
    var id: String { rawValue }
    static let icons = Array(allCases.prefix(16))
    static let dock: [Self] = [.phone, .browser, .messages, .music]
}

enum Mod: String, Codable, CaseIterable, Identifiable {
    case grid = "Five columns", labels = "Hide icon labels", square = "Square icons"
    case glass = "Transparent dock", fifth = "Add Search to dock", clean = "Hide Search pill"
    case date = "Clock seconds", glow = "Glowing clock", minimal = "Hide lock shortcuts"
    case edge = "Edge Light", drift = "Floating Icons", mono = "Mono Type", dots = "Dot Badges"
    var id: String { rawValue }
    static let packages: [Mod] = [.edge, .drift, .mono, .dots]
    var detail: String {
        switch self {
        case .edge: return "Trace the Home Screen with a neon border."
        case .drift: return "Float icons gently above the wallpaper."
        case .mono: return "Use monospaced labels on the Home Screen."
        case .dots: return "Replace notification counts with red dots."
        default: return rawValue
        }
    }
}

struct Preferences: Codable {
    var imports: [LocalPackage] = []
    var wallpaper = 0
    var style = 0
    var dark = true
    var mods = Set<Mod>()
    var installed = Set<Mod>()
    var dock: [PhoneApp] { mods.contains(.fifth) ? [.phone, .browser, .search, .messages, .music] : PhoneApp.dock }
    var columns: Int { mods.contains(.grid) ? 5 : 4 }
}

@MainActor
final class Prank: ObservableObject {
    enum Stage: Equatable { case home, progress, blackout, reboot, panel, prank, reveal }
    static let version = "27.2.1"
    private static let key = "sim.phone.v1"
    @Published private(set) var stage: Stage = .home
    @Published private(set) var booted = false
    @Published private(set) var progress = 0.0
    @Published private(set) var beat = 0
    @Published private(set) var started = Date.distantPast
    @Published private(set) var app: PhoneApp?
    @Published var prefs = Preferences() {
        didSet { if booted { save() } }
    }
    @Published var selectedPackage: String?
    @Published var brightness = 1.0
    @Published var volume = 0.7 { didSet { player?.volume = Float(volume) } }
    @Published var airplane = false
    @Published var wifi = true
    @Published var bluetooth = true
    @Published var torch = false
    @Published var focus = false
    @Published var playing = false
    @Published var unread = true
    @Published var note = ""
    @Published var reminders = ["Try a new wallpaper", "Install an icon tweak"]
    @Published var done = Set<Int>()
    @Published var texts = ["Welcome to m0d1fy! Open Sileo to install tweaks, then try them on the Home Screen. Tap OTE to exit."]
    private var player: AVAudioPlayer?
    private var duration = 6.594
    private var background = false

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key) {
            prefs = (try? JSONDecoder().decode(Preferences.self, from: data)) ?? Preferences()
            booted = true
            stage = .panel
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(prefs) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }

    var message: String {
        switch progress {
        case ..<0.16: return "Checking compatibility"
        case ..<0.34: return "Preparing environment"
        case ..<0.57: return "Loading modules"
        case ..<0.77: return "Installing tweaks"
        case ..<0.93: return "Refreshing interface"
        default: return "Restarting…"
        }
    }

    func start() {
        guard stage == .home else { return }
        progress = 0
        stage = booted ? .panel : .progress
    }

    func cancel() {
        guard stage == .progress else { return }
        stage = .home
        progress = 0
    }

    func open(_ target: PhoneApp?) {
        guard stage == .panel else { return }
        if target != .files { selectedPackage = nil }
        if target == .ote {
            stopPlayback()
            torch = false
            app = nil
            stage = .home
            return
        }
        if target == .messages { unread = false }
        app = target
    }

    func respring() {
        guard stage == .panel else { return }
        stopPlayback()
        app = nil
        progress = 0
        stage = .blackout
    }

    func install(_ mod: Mod) {
        if prefs.installed.contains(mod) {
            prefs.mods.remove(mod)
            prefs.installed.remove(mod)
        } else {
            prefs.installed.insert(mod)
            prefs.mods.insert(mod)
        }
    }

    func enabled(_ mod: Mod) -> Bool {
        guard stage == .prank else { return prefs.mods.contains(mod) || prefs.imports.contains { $0.active && $0.effect == mod } }
        let index = Mod.allCases.firstIndex(of: mod) ?? 0
        return beat % 8 < 4 ? beat.isMultiple(of: 2) : (beat + index).isMultiple(of: 2)
    }

    func toggle(_ mod: Mod, _ on: Bool) {
        guard stage == .panel else { return }
        if on { prefs.mods.insert(mod) } else { prefs.mods.remove(mod) }
    }

    func backgrounded() {
        background = true
        stopPlayback()
        if stage == .prank { finish() }
        if !booted && [.blackout, .reboot, .progress].contains(stage) {
            stage = .home
            progress = 0
        }
    }

    func activated() {
        guard background else { return }
        background = false
        if booted && stage == .home { start() }
    }

    func playMusic() {
        if playing { stopPlayback(); return }
        play(loop: true)
    }

    private func play(loop: Bool) {
        stopPlayback()
        guard let url = Bundle.main.url(forResource: "laugh", withExtension: "mp3"),
              let sound = try? AVAudioPlayer(contentsOf: url), sound.duration > 0 else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        player = sound
        sound.volume = Float(volume)
        sound.numberOfLoops = loop ? -1 : 0
        duration = sound.duration
        playing = sound.play()
    }

    private func stopPlayback() {
        player?.stop()
        player = nil
        playing = false
    }

    func prank() {
        guard stage == .panel else { return }
        app = .modify
        beat = 0
        play(loop: false)
        started = Date()
        stage = .prank
    }

    func finish() {
        stopPlayback()
        app = nil
        stage = .reveal
    }

    func resume() { stage = .panel }

    func run(_ phase: Stage) async {
        guard stage == phase else { return }
        do {
            switch phase {
            case .home:
                #if SMOKE && targetEnvironment(simulator)
                if touring {
                    try await checkpoint(booted ? "ote" : "home")
                    start()
                }
                #endif
                break
            case .progress:
                for (end, seconds) in [(0.15, 0.7), (0.32, 1.2), (0.47, 0.45),
                                       (0.53, 1.1), (0.75, 0.8), (0.92, 1.2), (1.0, 0.85)] {
                    try await advance(to: end, over: seconds)
                    #if SMOKE && targetEnvironment(simulator)
                    if end == 0.47 { try await checkpoint("progress") }
                    #endif
                }
                try await Task.sleep(for: .milliseconds(300))
                stage = .blackout
            case .blackout:
                progress = 0
                try await Task.sleep(for: .milliseconds(800))
                stage = .reboot
            case .reboot:
                try await advance(to: 0.61, over: 1.45)
                #if SMOKE && targetEnvironment(simulator)
                if !booted { try await checkpoint("reboot") }
                #endif
                try await Task.sleep(for: .milliseconds(350))
                try await advance(to: 1, over: 1.1)
                try await Task.sleep(for: .milliseconds(280))
                booted = true
                save()
                stage = .panel
            case .panel:
                #if SMOKE && targetEnvironment(simulator)
                if touring { try await tour() }
                #endif
                break
            case .prank:
                #if SMOKE && targetEnvironment(simulator)
                if touring {
                    try await Task.sleep(for: .milliseconds(1050))
                    try await checkpoint("prank")
                }
                #endif
                while Date().timeIntervalSince(started) < duration {
                    beat = Int(max(0, Date().timeIntervalSince(started)) / 0.225)
                    try await Task.sleep(for: .milliseconds(200))
                }
                finish()
            case .reveal:
                #if SMOKE && targetEnvironment(simulator)
                if touring {
                    try await checkpoint("reveal")
                    resume()
                }
                #endif
                break
            }
        } catch { return }
    }

    private func advance(to end: Double, over seconds: Double) async throws {
        let start = progress
        let count = Int(ceil(seconds * 30))
        for i in 1...count {
            try await Task.sleep(for: .seconds(seconds / Double(count)))
            progress = start + (end - start) * Double(i) / Double(count)
        }
    }

    #if SMOKE && targetEnvironment(simulator)
    private let touring = ProcessInfo.processInfo.arguments.contains("-smokeTour")
    private var step = 0

    private func tour() async throws {
        if ProcessInfo.processInfo.arguments.contains("-checkResume") {
            precondition(booted && app == nil && prefs.columns == 5 && prefs.wallpaper == 1)
            try await checkpoint("coldstart")
            return
        }
        step += 1
        switch step {
        case 1:
            try await checkpoint("desktop")
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let ipa = try LocalPackage.read(docs.appendingPathComponent("Example.ipa"))
            let deb = try LocalPackage.read(docs.appendingPathComponent("Example.deb"))
            precondition(ipa.name == "Example" && ipa.id == "ipa:test.example" && deb.deb)
            precondition((try? LocalPackage.read(docs.appendingPathComponent("invalid.ipa"))) == nil)
            prefs.imports = [ipa,deb]
            precondition(enabled(.edge))
            prefs.imports = []
            precondition(!enabled(.edge))
            open(.packages)
            install(.edge)
            try await checkpoint("packages")
            precondition(enabled(.edge))
            install(.edge)
            precondition(!enabled(.edge))
            open(.modify)
            toggle(.grid, true)
            toggle(.fifth, true)
            toggle(.square, true)
            try await checkpoint("tweaks")
            open(nil)
            prefs.wallpaper = 1
            try await checkpoint("modified")
            open(.controls)
            try await checkpoint("controls")
            open(.lock)
            try await checkpoint("lock")
            open(.settings)
            try await checkpoint("settings")
            open(.ote)
        case 2:
            precondition(app == nil && prefs.columns == 5 && prefs.dock.count == 5)
            try await checkpoint("resume")
            respring()
        case 3:
            precondition(prefs.wallpaper == 1)
            prank()
        default:
            precondition(enabled(.grid) && enabled(.square) && !playing)
            try await checkpoint("return")
        }
    }

    private func checkpoint(_ name: String) async throws {
        guard touring else { return }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try Data().write(to: docs.appendingPathComponent(name + ".ready"))
        while !FileManager.default.fileExists(atPath: docs.appendingPathComponent(name + ".next").path) {
            try await Task.sleep(for: .milliseconds(90))
        }
    }
    #endif
}
