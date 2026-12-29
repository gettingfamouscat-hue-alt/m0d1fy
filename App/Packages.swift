import SwiftUI
import UniformTypeIdentifiers
import Compression

/// A local receipt. No path, code, entitlement or package payload is retained.
struct LocalPackage: Codable, Identifiable {
    var id: String
    var name: String
    var version: String
    var deb: Bool
    var effect: Mod?
    var demo = "Info"
    var active = true
    static let templates = ["Info", "Pixel Pad", "Counter", "Calculator"]

    static func read(_ url: URL) throws -> Self {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let end = try file.seekToEnd()
        let name = String(url.deletingPathExtension().lastPathComponent.prefix(100))
        switch url.pathExtension.lowercased() {
        case "deb":
            guard try file.chunk(0, 8) == Data("!<arch>\n".utf8) else { throw InvalidPackage() }
            var offset: UInt64 = 8
            var parts = Set<String>()
            for _ in 0..<32 where offset + 60 <= end {
                let header = try file.chunk(offset, 60)
                let label = String(decoding: header.prefix(16), as: UTF8.self)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
                let digits = String(decoding: header[48..<58], as: UTF8.self)
                guard let length = UInt64(digits.trimmingCharacters(in: .whitespaces)),
                      length <= end - offset - 60, header[58] == 96, header[59] == 10 else { throw InvalidPackage() }
                if label == "debian-binary", length == 4, try file.chunk(offset + 60,4) == Data("2.0\n".utf8) {
                    parts.insert("format")
                }
                if length > 0 && (label == "control.tar" || label.hasPrefix("control.tar.")) { parts.insert("control") }
                if length > 0 && (label == "data.tar" || label.hasPrefix("data.tar.")) { parts.insert("data") }
                offset += 60 + length + length % 2
                if parts.count == 3 { break }
            }
            guard parts.count == 3 else { throw InvalidPackage() }
            return Self(id: "deb:"+name, name: name, version: "Debian 2.0", deb: true, effect: .edge)
        case "ipa":
            let plist = try file.infoPlist(end)
            guard let id = plist["CFBundleIdentifier"] as? String, !id.isEmpty, id.count <= 255 else { throw InvalidPackage() }
            let title = plist["CFBundleDisplayName"] as? String ?? plist["CFBundleName"] as? String ?? name
            let version = plist["CFBundleShortVersionString"] as? String ?? "—"
            return Self(id: "ipa:"+id, name: String(title.prefix(90)), version: String(version.prefix(40)), deb: false)
        default:
            throw InvalidPackage()
        }
    }
}

private struct InvalidPackage: LocalizedError {
    var errorDescription: String? { "Choose a standard IPA with a readable Info.plist or a Debian 2.0 package. Encrypted and ZIP64 apps aren’t supported." }
}

private extension Data {
    func number(_ pos: Int, _ count: Int = 2) -> Int {
        var n = 0
        for i in 0..<count { n |= Int(self[pos+i]) << (8*i) }
        return n
    }
}

private extension FileHandle {
    func chunk(_ offset: UInt64, _ count: Int) throws -> Data {
        guard count > 0 && count <= 16*1024*1024 else { throw InvalidPackage() }
        try seek(toOffset: offset)
        guard let data = try read(upToCount: count), data.count == count else { throw InvalidPackage() }
        return data
    }

    // Inspect only the central directory and one bounded metadata record. No extraction.
    func infoPlist(_ end: UInt64) throws -> [String: Any] {
        let length = min(65557, Int(clamping: end))
        guard length >= 22 else { throw InvalidPackage() }
        let tail = try chunk(end-UInt64(length),length)
        guard let footer = tail.range(of: Data([80,75,5,6]),options:.backwards)?.lowerBound,
              footer <= length-22, footer + 22 + tail.number(footer+20) == length else { throw InvalidPackage() }
        let dir = try chunk(UInt64(tail.number(footer+16,4)),tail.number(footer+12,4))
        var pos = 0
        while pos+46 <= dir.count {
            guard dir.number(pos,4) == 0x02014b50 else { throw InvalidPackage() }
            let next = pos+46+dir.number(pos+28)
            guard next <= dir.count else { throw InvalidPackage() }
            let path = String(decoding:dir[(pos+46)..<next],as:UTF8.self).split(separator:"/")
            if path.count == 3 && path[0] == "Payload" && path[1].hasSuffix(".app") && path[2] == "Info.plist" {
                let method = dir.number(pos+10)
                let size = dir.number(pos+24,4)
                let packed = dir.number(pos+20,4)
                let start = UInt64(dir.number(pos+42,4))
                guard dir.number(pos+8) & 1 == 0, size > 0, size <= 1048576, packed <= 1048576 else { throw InvalidPackage() }
                let header = try chunk(start,30)
                guard header.number(0,4) == 0x04034b50 else { throw InvalidPackage() }
                let offset = start + UInt64(30+header.number(26)+header.number(28))
                let raw = try chunk(offset,packed)
                let data: Data
                if method == 0 && packed == size { data = raw }
                else if method == 8 {
                    var buffer = [UInt8](repeating:0,count:size+1)
                    let count = raw.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> Int in
                        guard let ptr = bytes.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                        return compression_decode_buffer(&buffer, size+1, ptr, packed, nil, COMPRESSION_ZLIB)
                    }
                    guard count == size else { throw InvalidPackage() }
                    data = Data(buffer.prefix(count))
                } else { throw InvalidPackage() }
                guard let info = try PropertyListSerialization.propertyList(from:data,options:[],format:nil) as? [String:Any] else { throw InvalidPackage() }
                return info
            }
            pos = next + dir.number(pos+30) + dir.number(pos+32)
        }
        throw InvalidPackage()
    }
}

struct PackageIcon: View {
    let item: LocalPackage
    let size: CGFloat
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size*0.235,style:.continuous)
                .fill(LinearGradient(colors:item.deb ? [.mint,.blue] : [.indigo,.purple],startPoint:.topLeading,endPoint:.bottomTrailing))
            if item.deb {
                Image(systemName:"shippingbox.fill").font(.system(size:size*0.52))
            } else {
                Text(String(item.name.prefix(1)).uppercased()).font(.system(size:size*0.56,weight:.bold,design:.rounded))
            }
        }.frame(width:size,height:size).foregroundColor(.white)
    }
}

struct SileoView: View {
    @EnvironmentObject var p: Prank
    @State private var picking = false
    @State private var reading = false
    @State private var draft: LocalPackage?
    @State private var failure: String?
    @State private var tab = 0

    var body: some View {
        List {
            Section {
                Picker("Library", selection:$tab) {
                    Text("Featured").tag(0)
                    Text("Installed").tag(1)
                }.pickerStyle(.segmented)
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                Button { picking = true } label: {
                    Label(reading ? "Reading package…" : "Import IPA or DEB",systemImage:"square.and.arrow.down")
                }.disabled(reading)
            } footer: {
                Text("Local simulation. Only package metadata is read. Native code and install scripts never run.")
            }
            Section(tab == 0 ? "Featured tweaks" : "Installed tweaks") {
                ForEach(Mod.packages.filter { tab == 0 || p.prefs.installed.contains($0) }) { mod in
                    HStack(spacing:12) {
                        Image(systemName:symbol(mod)).foregroundColor(.white).font(.title3)
                            .frame(width:46,height:46).background(Color.teal.gradient,in:RoundedRectangle(cornerRadius:12))
                        VStack(alignment:.leading,spacing:3) {
                            Text(mod.rawValue).font(.headline)
                            Text(mod.detail).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(p.prefs.installed.contains(mod) ? "Remove" : "Get") { p.install(mod) }
                            .buttonStyle(.bordered).buttonBorderShape(.capsule).font(.subheadline.bold())
                    }
                }
                if tab == 1 && p.prefs.installed.isEmpty {
                    Text("Get a tweak from Featured to enable it.").foregroundStyle(.secondary)
                }
            }
            if !p.prefs.imports.isEmpty {
                Section("Local packages") {
                    ForEach(p.prefs.imports) { item in
                        HStack {
                            PackageIcon(item:item,size:40)
                            VStack(alignment:.leading) {
                                Text(item.name).lineLimit(1)
                                Text(item.effect?.rawValue ?? item.demo).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(item.deb ? "Edit" : "Open") {
                                if item.deb { draft = item }
                                else { p.selectedPackage = item.id; p.open(.files) }
                            }.buttonStyle(.bordered)
                        }
                        .swipeActions { Button("Remove",role:.destructive) { remove(item) } }
                    }
                }
            }
        }
        .tint(.teal)
        .fileImporter(isPresented:$picking,allowedContentTypes:[UTType(filenameExtension:"ipa") ?? .data, UTType(filenameExtension:"deb") ?? .data, .data]) { result in
            do {
                let url = try result.get()
                reading = true
                Task {
                    defer { reading = false }
                    do {
                        let record = try await Task.detached(priority: .userInitiated) { try LocalPackage.read(url) }.value
                        draft = p.prefs.imports.first { $0.id == record.id && $0.version == record.version } ?? record
                    } catch { failure = error.localizedDescription }
                }
            } catch { failure = error.localizedDescription }
        }
        .sheet(item:$draft) { item in
            InstallSheet(item:item) { configured in
                remove(item)
                p.prefs.imports.append(configured)
                tab = 1
            }
        }
        .alert("Couldn’t import",isPresented:Binding(get:{failure != nil},set:{if !$0 {failure=nil}})) {
            Button("OK",role:.cancel) {}
        } message: { Text(failure ?? "") }
    }

    private func remove(_ item: LocalPackage) { p.prefs.imports.removeAll { $0.id == item.id } }
    private func symbol(_ m: Mod) -> String {
        switch m {
        case .edge: return "rectangle.inset.filled"
        case .drift: return "wind"
        case .mono: return "textformat"
        default: return "app.badge.fill"
        }
    }
}

private struct InstallSheet: View {
    @State var item: LocalPackage
    let install: (LocalPackage) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing:14) {
                        PackageIcon(item:item,size:58)
                        VStack(alignment:.leading) {
                            Text(item.name).font(.headline)
                            Text(item.version).foregroundStyle(.secondary)
                        }
                    }
                    Text(item.id).font(.caption.monospaced()).foregroundStyle(.secondary)
                }
                Section {
                    if item.deb {
                        Picker("Home Screen effect", selection: $item.effect) {
                            ForEach(Mod.packages) { m in Text(m.rawValue).tag(Optional(m)) }
                        }
                        Toggle("Enabled",isOn:$item.active)
                    } else {
                        Picker("Open as", selection:$item.demo) {
                            ForEach(LocalPackage.templates,id:\.self) { Text($0) }
                        }.pickerStyle(.inline)
                    }
                } header: { Text("Simulation") } footer: {
                    Text(item.deb ? "Applies the chosen built-in effect to the simulated Home Screen. The DEB itself is never executed." : "Adds a tile to the second Home Screen page. It opens the selected simulation, not the IPA’s executable.")
                }
                Button("Install in simulation") { install(item); dismiss() }
            }.navigationTitle("Confirm").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}
