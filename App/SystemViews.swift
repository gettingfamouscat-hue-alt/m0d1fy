import SwiftUI

struct WindowView: View {
    let app: PhoneApp
    @EnvironmentObject var p: Prank
    var body: some View {
        NavigationStack {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(app == .packages || app == .settings ? .large : .inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button { p.open(nil) } label: {
                            Image(systemName:"house.fill").font(.body).frame(width:36,height:36)
                        }.accessibilityLabel("Home Screen")
                    }
                }
        }
        .safeAreaInset(edge:.bottom,spacing:0) {
            Button { p.open(nil) } label: {
                Capsule().fill(.primary.opacity(0.8)).frame(width:125,height:5)
                    .frame(maxWidth:.infinity).frame(height:26).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Return home")
            .simultaneousGesture(DragGesture(minimumDistance:8).onEnded { if $0.translation.height < -8 { p.open(nil) } })
            .background(Color(uiColor:.systemGroupedBackground))
        }
        .environment(\.colorScheme,p.prefs.dark ? .dark : .light)
    }

    private var title: String {
        if app == .files, let item = p.prefs.imports.first(where: { $0.id == p.selectedPackage }) { return item.name }
        return app.rawValue
    }

    @ViewBuilder private var content: some View {
        switch app {
        case .modify: TweakCenter()
        case .settings: SettingsPanel()
        case .themes, .photos: ThemePanel(photos:app == .photos)
        case .packages: SileoView()
        case .terminal: ConsoleView()
        case .files: FileShelf()
        default: MiniApps(app:app)
        }
    }
}

private struct TweakCenter: View {
    @EnvironmentObject var p: Prank
    private func group(_ title:String, _ items:[Mod]) -> some View {
        Section(title) {
            ForEach(items) { m in
                Toggle(m.rawValue,isOn:Binding(get:{p.enabled(m)},set:{p.toggle(m,$0)}))
            }
        }
    }

    var body: some View {
        List {
            Section {
                HStack(spacing:14) {
                    Tile(app:.modify,size:55)
                    VStack(alignment:.leading,spacing:5) {
                        Text("Jailbreak active").font(.headline)
                        Text("iOS \(Prank.version)  •  \(p.prefs.mods.count) tweaks enabled").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName:"checkmark.circle.fill").foregroundColor(.green).font(.title2)
                }
                Button { p.respring() } label: { Label("Respring",systemImage:"arrow.triangle.2.circlepath") }
            } footer: { Text("Changes are live. Return Home to see them, or open OTE to exit.") }
            group("Home Screen",[.grid,.labels,.square,.glass,.fifth,.clean])
            group("Lock Screen",[.date,.glow,.minimal])
            if !p.prefs.installed.isEmpty {
                group("Sileo",Mod.packages.filter { p.prefs.installed.contains($0) })
            }
            Section {
                Button { p.open(.packages) } label: { Label("Open Sileo",systemImage:"shippingbox") }
                Button { p.open(.themes) } label: { Label("Wallpaper & icons",systemImage:"paintbrush") }
                Button { p.open(.lock) } label: { Label("View Lock Screen",systemImage:"lock") }
            }
            Section("Extras") {
                Button { p.prank() } label: { Label("Frog mode",systemImage:"face.smiling.inverse") }
                Button("Reset appearance",role:.destructive) {
                    let installed = p.prefs.installed
                    var saved = p.prefs.imports
                    for i in saved.indices where saved[i].deb { saved[i].active = false }
                    p.prefs = Preferences(imports:saved, installed:installed)
                }
            }
        }.tint(.purple)
    }
}

struct ThemePanel: View {
    let photos: Bool
    @EnvironmentObject var p: Prank
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                if !photos {
                    Picker("Icons",selection:$p.prefs.style) {
                        Text("Original").tag(0)
                        Text("Dark").tag(1)
                        Text("Tinted").tag(2)
                    }.pickerStyle(.segmented)
                    HStack {
                        ForEach(PhoneApp.dock) { app in
                            Tile(app:app,size:52,prefs:p.prefs).frame(maxWidth:.infinity)
                        }
                    }
                    .padding(14).background(Wallpaper(index:p.prefs.wallpaper))
                    .clipShape(RoundedRectangle(cornerRadius:22))
                }
                Text("Wallpapers").font(.title2.bold())
                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:18) {
                    ForEach(Wallpaper.names.indices,id:\.self) { index in
                        Button { p.prefs.wallpaper = index } label: {
                            VStack {
                                Wallpaper(index:index).aspectRatio(0.72, contentMode:.fit)
                                    .clipShape(RoundedRectangle(cornerRadius:17))
                                    .overlay(alignment:.bottomTrailing) {
                                        if p.prefs.wallpaper == index {
                                            Image(systemName:"checkmark.circle.fill")
                                                .font(.title).foregroundStyle(.white,.blue).padding(10)
                                        }
                                    }
                                Text(Wallpaper.names[index]).font(.subheadline)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(20)
        }
    }
}

struct SettingsPanel: View {
    @EnvironmentObject var p: Prank
    var body: some View {
        List {
            Section {
                NavigationLink {
                    List {
                        LabeledContent("Name",value:"m0d1fy")
                        LabeledContent("iOS Version",value:Prank.version)
                        LabeledContent("Model Name",value:"iPhone")
                        LabeledContent("Environment",value:"Simulation")
                        LabeledContent("Jailbreak",value:"Active")
                        LabeledContent("Packages",value:"\(p.prefs.installed.count+p.prefs.imports.count)")
                    }.navigationTitle("About")
                } label: {
                    HStack(spacing:14) {
                        Image(systemName:"iphone").font(.largeTitle)
                            .frame(width:56,height:56).background(.gray.opacity(0.15),in:Circle())
                        VStack(alignment:.leading,spacing:4) {
                            Text("iPhone").font(.title2.weight(.medium))
                            Text("iOS \(Prank.version)").foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Section {
                Toggle(isOn:$p.airplane) { label("Airplane Mode","airplane",.orange) }
                Toggle(isOn:$p.wifi) { label("Wi-Fi","wifi",.blue) }
                Toggle(isOn:$p.bluetooth) { label("Bluetooth","wave.3.right",.blue) }
            }
            Section {
                Toggle(isOn:$p.prefs.dark) { label("Dark appearance","circle.lefthalf.filled",.indigo) }
                Toggle(isOn:$p.focus) { label("Focus","moon.fill",.purple) }
                jump(.themes)
                jump(.modify)
                jump(.packages)
            }
            Section { jump(.ote) } footer: { Text("OTE exits to the launcher. Your Home Screen is saved.") }
        }
    }
    private func label(_ title:String,_ icon:String,_ color:Color) -> some View {
        HStack {
            Image(systemName:icon).font(.subheadline).foregroundStyle(.white)
                .frame(width:29,height:29).background(color.gradient,in:RoundedRectangle(cornerRadius:7))
            Text(title)
        }
    }
    private func jump(_ app:PhoneApp) -> some View {
        Button { p.open(app) } label: {
            HStack {
                Tile(app:app,size:29)
                Text(app.rawValue).foregroundStyle(.primary)
                Spacer()
                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
            }
        }.buttonStyle(.plain)
    }
}

struct LockScreen: View {
    @EnvironmentObject var p: Prank
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName:"lock.open.fill").font(.title3).padding(.top,25)
            Text(Date.now.formatted(.dateTime.weekday(.wide).month().day())).font(.title3.weight(.medium))
            TimelineView(.periodic(from:.now,by:1)) { tick in
                let time = p.enabled(.date) ? tick.date.formatted(date:.omitted,time:.standard) : tick.date.formatted(date:.omitted,time:.shortened)
                Text(time).font(.system(size:102,weight:.semibold,design:.rounded))
                    .tracking(-4).monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
                    .shadow(color:p.enabled(.glow) ? Ink.aqua : .clear, radius:12)
                    .shadow(color:p.enabled(.glow) ? Ink.purple : .clear, radius:20)
                    .padding(.horizontal,16)
            }
            Spacer()
            if !p.enabled(.minimal) {
                HStack {
                    Button { p.torch.toggle() } label: {
                        Image(systemName:p.torch ? "flashlight.on.fill":"flashlight.off.fill")
                            .foregroundColor(p.torch ? .yellow : .white)
                    }
                    Spacer()
                    Button { p.open(.photos) } label: { Image(systemName:"photo.fill") }
                }.buttonStyle(.bordered).buttonBorderShape(.capsule).font(.title2).padding(.horizontal,32)
            }
            Button { p.open(nil) } label: {
                VStack(spacing:10) {
                    Text("Swipe up to open").font(.subheadline.bold())
                    Capsule().frame(width:120,height:5)
                }.padding()
            }
        }.foregroundColor(.white).frame(maxWidth:.infinity)
        .background(Color.white.opacity(p.torch ? 0.20 : 0))
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture().onEnded { if $0.translation.height < -38 { p.open(nil) } })
    }
}

struct Controls: View {
    @EnvironmentObject var p: Prank
    var body: some View {
        VStack(spacing:16) {
            HStack {
                Label(p.airplane ? "Airplane Mode" : "m0d1fy",systemImage:p.airplane ? "airplane" : "cellularbars")
                Spacer()
                Button { p.open(nil) } label: { Image(systemName:"xmark.circle.fill").font(.title) }
            }.padding(.vertical,12)
            HStack(spacing:14) {
                VStack(spacing:12) {
                    HStack(spacing:12) {
                        circle("airplane",.orange,$p.airplane)
                        circle("wifi",.blue,$p.wifi)
                    }
                    HStack(spacing:12) {
                        circle("wave.3.right",.blue,$p.bluetooth)
                        circle("moon.fill",.purple,$p.focus)
                    }
                }.frame(maxWidth:.infinity,minHeight:155).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:32))
                VStack(spacing:12) {
                    Tile(app:.music,size:46)
                    Text(p.playing ? "Frog Laugh" : "Not Playing").font(.subheadline.bold())
                    Button { p.playMusic() } label: { Image(systemName:p.playing ? "pause.fill" : "play.fill").font(.title2) }
                }.frame(maxWidth:.infinity,minHeight:155).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:32))
            }
            VStack(spacing:20) {
                HStack { Image(systemName:"sun.max.fill"); Slider(value:$p.brightness) }
                HStack { Image(systemName:"speaker.wave.2.fill"); Slider(value:$p.volume) }
            }.tint(.white).padding(24).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:32))
            HStack {
                circle("flashlight.on.fill",.orange,$p.torch)
                Spacer()
                circle("circle.lefthalf.filled",.indigo,$p.prefs.dark)
                Spacer()
                Button { p.open(.lock) } label: {
                    Image(systemName:"lock.fill").frame(width:54,height:54).background(.thinMaterial,in:Circle())
                }
                Spacer()
                Button { p.open(.calculator) } label: {
                    Image(systemName:"plus.forwardslash.minus").frame(width:54,height:54).background(.thinMaterial,in:Circle())
                }
            }
            Spacer(minLength:0)
            Button("Home Screen") { p.open(nil) }.font(.headline)
        }
        .padding(.horizontal,24).padding(.bottom,12).foregroundColor(.white)
        .background(.thinMaterial).environment(\.colorScheme,.dark)
        .simultaneousGesture(DragGesture().onEnded { if $0.translation.height < -65 { p.open(nil) } })
    }

    private func circle(_ icon:String,_ color:Color,_ state:Binding<Bool>) -> some View {
        Button { state.wrappedValue.toggle() } label: {
            Image(systemName:icon).font(.title3).frame(width:54,height:54)
                .background(state.wrappedValue ? color : .white.opacity(0.18),in:Circle())
        }.accessibilityValue(state.wrappedValue ? "On" : "Off")
    }
}

struct ConsoleView: View {
    @EnvironmentObject var p: Prank
    @State private var output = ["m0d1fy • iOS 27.2.1", "Local simulation ready."]
    var body: some View {
        VStack(alignment:.leading) {
            ScrollView {
                Text(output.joined(separator:"\n")).frame(maxWidth:.infinity,alignment:.leading)
                    .font(.system(.subheadline,design:.monospaced)).foregroundColor(.mint)
            }
            HStack {
                Button("Status") { output.append("› status\nJailbroken • \(p.prefs.mods.count) enabled tweaks") }
                Button("List") { output.append("› packages\n" + (p.prefs.installed.map(\.rawValue) + p.prefs.imports.map(\.name)).sorted().joined(separator:"\n")) }
                Button("Clear") { output = [] }
            }.buttonStyle(.bordered)
            Button("Respring") { p.respring() }.buttonStyle(.borderedProminent)
        }.padding().background(.black)
    }
}
