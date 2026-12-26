import SwiftUI
import AVFoundation

/// The entire trick is a sequence of local presentation states.
@MainActor
final class Prank: ObservableObject {
    enum Stage: Equatable {
        case home, progress, blackout, reboot, panel, armed, prank, reveal
    }

    @Published private(set) var stage: Stage = .home
    @Published private(set) var progress: Double = 0
    @Published private(set) var selected = Set<Int>()
    @Published private(set) var beat = 0
    @Published private(set) var started = Date.distantPast
    private var laugh: AVAudioPlayer?
    private(set) var duration = 6.594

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
        stage = .progress
    }

    func change(_ index: Int, to value: Bool) {
        guard stage == .panel || stage == .armed else { return }
        if value {
            selected.insert(index)
            stage = .armed
        } else {
            selected.remove(index)
        }
    }

    func isOn(_ index: Int) -> Bool {
        guard stage == .prank else { return selected.contains(index) }
        // Alternate a cascade with the whole bank flipping in unison.
        switch beat % 8 {
        case 0, 2: return true
        case 1, 3: return false
        default: return (index + beat + index / 3).isMultiple(of: 2)
        }
    }

    func reset() {
        stopPlayback()
        selected.removeAll()
        progress = 0
        beat = 0
        stage = .home
    }

    func finish() {
        stopPlayback()
        stage = .reveal
    }

    func backgrounded() {
        if stage == .armed || stage == .prank { finish() }
        else if stage == .blackout || stage == .reboot || stage == .progress { reset() }
        else { stopPlayback() }
    }

    private func preparePlayback() {
        guard laugh == nil, let url = Bundle.main.url(forResource: "laugh", withExtension: "mp3") else { return }
        // Ambient playback respects the silent switch and mixes with other audio.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        guard let player = try? AVAudioPlayer(contentsOf: url), player.duration > 0 else { return }
        duration = player.duration
        laugh = player
    }

    private func stopPlayback() {
        laugh?.stop()
        laugh = nil
    }

    /// SwiftUI cancels this task when the stage changes, including on Cancel and Skip.
    func run(_ phase: Stage) async {
        guard stage == phase else { return }
        do {
            switch phase {
            case .home:
                #if SMOKE && targetEnvironment(simulator)
                if touring {
                    if completedTour {
                        precondition(selected.isEmpty && beat == 0 && laugh == nil)
                        try await checkpoint("reset")
                    } else {
                        try await checkpoint("home")
                        start()
                    }
                }
                #endif
            case .progress:
                // A few short stalls make the progress look less mechanical.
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
                try await Task.sleep(for: .milliseconds(850))
                stage = .reboot
            case .reboot:
                try await advance(to: 0.61, over: 1.45)
                #if SMOKE && targetEnvironment(simulator)
                try await checkpoint("reboot")
                #endif
                try await Task.sleep(for: .milliseconds(350))
                try await advance(to: 1, over: 1.1)
                try await Task.sleep(for: .milliseconds(280))
                stage = .panel
            case .panel:
                preparePlayback()
                #if SMOKE && targetEnvironment(simulator)
                if touring {
                    try await checkpoint("panel")
                    change(0, to: true)
                    precondition(stage == .armed && isOn(0))
                }
                #endif
            case .armed:
                try await Task.sleep(for: .milliseconds(1350))
                preparePlayback()
                let playing = laugh?.play() == true
                #if SMOKE && targetEnvironment(simulator)
                if touring { print("Test sound started: \(playing)") }
                #endif
                started = Date()
                stage = .prank
            case .prank:
                #if SMOKE && targetEnvironment(simulator)
                if touring {
                    try await Task.sleep(for: .milliseconds(1050))
                    try await checkpoint("prank")
                }
                #endif
                while Date().timeIntervalSince(started) < duration {
                    let elapsed = max(0, Date().timeIntervalSince(started))
                    beat = Int(elapsed / 0.225)
                    try await Task.sleep(for: .seconds(min(0.225, max(0.01, duration - elapsed))))
                }
                finish()
            case .reveal:
                #if SMOKE && targetEnvironment(simulator)
                if touring {
                    try await checkpoint("reveal")
                    completedTour = true
                    reset()
                }
                #endif
                break
            }
        } catch {
            // A cancelled stage must never start a later effect.
            return
        }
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
    private var completedTour = false

    private func checkpoint(_ name: String) async throws {
        guard touring else { return }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let ready = docs.appendingPathComponent(name + ".ready")
        let next = docs.appendingPathComponent(name + ".next")
        try Data().write(to: ready)
        while !FileManager.default.fileExists(atPath: next.path) {
            try await Task.sleep(for: .milliseconds(90))
        }
    }
    #endif
}
