import SwiftUI

struct Dashboard: View {
    @ObservedObject var prank: Prank
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let active = prank.stage == .prank
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            ZStack {
                Wallpaper(index: prank.prefs.wallpaper).ignoresSafeArea()
                if let app = prank.app {
                    if app == .lock {
                        LockScreen()
                    } else if app == .controls {
                        Controls()
                    } else {
                        WindowView(app: app).id(app)
                            .transition(.scale(scale: 0.84).combined(with: .opacity))
                    }
                } else {
                    HomeScreen()
                }
                Color.black.opacity((1-prank.brightness) * 0.68).ignoresSafeArea().allowsHitTesting(false)
            }
            .animation(reduced ? nil : .easeOut(duration: 0.22), value: prank.app)
            .modifier(Spin(active: active, start: prank.started, reduced: reduced))
            .allowsHitTesting(!active)
            .accessibilityHidden(active)
            if active {
                StickerStorm(start: prank.started, reduced: reduced).allowsHitTesting(false)
                Button("Skip") { prank.finish() }.font(.headline).foregroundColor(.white)
                    .padding().background(.black, in: Capsule()).padding()
            }
        }
        .environmentObject(prank)
    }
}

struct HomeScreen: View {
    @EnvironmentObject var phone: Prank
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var page = 0
    private var installed: [LocalPackage] { phone.prefs.imports.filter { !$0.deb } }

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let w = geo.size.width
            let columns = phone.prefs.columns
            let size = min(w/CGFloat(columns) * 0.635, h * 0.087, 70)
            let dock = min(h*0.13, w*0.245)
            let widget = min(w*0.423, h*0.232)
            let rowHeight = min((h-widget-dock-70)/4, w*0.283)
            VStack(spacing: 0) {
                TabView(selection: $page) {
                    VStack(spacing: 0) {
                        HStack {
                            Button { phone.open(.weather) } label: { ForecastWidget(side: widget) }
                            Spacer()
                            Button { phone.open(.calendar) } label: { DateWidget(side: widget) }
                        }.padding(.horizontal,w*0.061).padding(.top,h*0.026)
                        Spacer(minLength: 6)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(),spacing:0),count:columns),spacing:0) {
                            ForEach(PhoneApp.icons) { app in
                                icon(app, size: size, labeled: true).frame(height: rowHeight)
                            }
                        }.padding(.horizontal,w*0.03)
                        Spacer(minLength: 1)
                    }.tag(0)
                    if !installed.isEmpty {
                        ScrollView {
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(),spacing:0),count:columns),spacing:18) {
                                ForEach(installed) { item in
                                    Button {
                                        phone.selectedPackage = item.id
                                        phone.open(.files)
                                    } label: {
                                        VStack(spacing: 5) {
                                            PackageIcon(item: item, size: size)
                                            if !phone.enabled(.labels) { caption(item.name) }
                                        }
                                    }.accessibilityLabel(item.name)
                                }
                            }.padding(.horizontal,w*0.03).padding(.top,20)
                        }.tag(1)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .onChange(of: installed.count) { if $0 == 0 { page = 0 } }
                HStack(spacing: 10) {
                    if !installed.isEmpty {
                        Button { withAnimation { page = 1-page } } label: {
                            HStack(spacing: 6) {
                                ForEach(0...1,id:\.self) { i in
                                    Circle().fill(.white.opacity(page == i ? 1 : 0.38)).frame(width: 7)
                                }
                            }.padding(10)
                        }.accessibilityLabel("Switch Home Screen page")
                    }
                    if !phone.enabled(.clean) {
                        Button { phone.open(.search) } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "magnifyingglass").font(.system(size: 10, weight:.bold))
                                Text("Search").font(.system(size: 12, weight:.medium))
                            }
                            .padding(.horizontal,12).padding(.vertical,7)
                            .background(.ultraThinMaterial,in:Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.16)))
                        }
                    }
                }.frame(height:44)
                HStack(spacing: 0) {
                    ForEach(phone.prefs.dock) { app in
                        icon(app, size: min(w / CGFloat(phone.prefs.dock.count)*0.64,h*0.088), labeled: false)
                            .frame(maxWidth:.infinity)
                    }
                }
                .padding(.horizontal,5).frame(height: dock)
                .background {
                    if !phone.enabled(.glass) {
                        let shape = RoundedRectangle(cornerRadius: dock * 0.40, style: .continuous)
                        shape.fill(.ultraThinMaterial)
                            .overlay(shape.fill(.white.opacity(0.15)))
                            .overlay(shape.strokeBorder(.white.opacity(0.32),lineWidth:1))
                    }
                }
                .padding(.horizontal, w*0.035)
                .padding(.bottom, 5)
            }
            .foregroundColor(.white).buttonStyle(.plain)
            .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { drag in
                if drag.translation.height > 65 && abs(drag.translation.width) < 55 && page == 0 {
                    phone.open(drag.startLocation.x > w*0.68 ? .controls : .search)
                }
            })
        }
        .overlay {
            if phone.enabled(.edge) {
                RoundedRectangle(cornerRadius:45).stroke(Ink.spectrum,lineWidth:5)
                    .shadow(color:Ink.aqua,radius:9).ignoresSafeArea().allowsHitTesting(false)
            }
        }
    }

    private func caption(_ name: String) -> some View {
        Text(name).font(.system(size: 12, weight: .medium, design: phone.enabled(.mono) ? .monospaced : .default))
            .lineLimit(1).minimumScaleFactor(0.69).shadow(color:.black.opacity(0.7), radius:2,y:1)
    }

    private func icon(_ app: PhoneApp, size: CGFloat, labeled: Bool) -> some View {
        Button { phone.open(app) } label: {
            VStack(spacing: 5) {
                Tile(app: app, size: size, prefs: phone.prefs)
                    .overlay(alignment: .topTrailing) {
                        if app == .messages && phone.unread && !phone.focus {
                            if phone.enabled(.dots) {
                                Circle().fill(.red).frame(width:12,height:12)
                            } else {
                                Text("1").font(.system(size:14,weight:.medium))
                                    .frame(width:22,height:22).background(.red,in:Circle()).offset(x:6,y:-6)
                            }
                        }
                    }
                    .modifier(FloatIcon(active: !reduced && phone.enabled(.drift), seed: app.rawValue.count))
                if labeled && !phone.enabled(.labels) { caption(app.rawValue) }
            }
        }
        .accessibilityLabel(app.rawValue).accessibilityIdentifier("app.\(app.rawValue)")
    }
}

private struct FloatIcon: ViewModifier {
    let active: Bool
    let seed: Int
    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0/24, paused: !active)) { tick in
            let t = tick.date.timeIntervalSinceReferenceDate
            content.offset(y: active ? sin(t * 2.7 + Double(seed)) * 4 : 0)
        }
    }
}

struct ForecastWidget: View {
    let side: CGFloat
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            Label { Text("Cupertino") } icon: { Image(systemName:"location.fill").font(.caption2) }
                .font(.system(size:side*0.098, weight:.semibold))
            Text("21°").font(.system(size:side*0.267,weight:.light))
            Spacer(minLength:2)
            Image(systemName:"cloud.sun.fill").symbolRenderingMode(.palette)
                .foregroundStyle(.white,.yellow).font(.system(size:side*0.145))
            Text("Partly Cloudy").font(.system(size:side*0.085,weight:.medium))
            Text("H:24°  L:13°").font(.system(size:side*0.081,weight:.medium))
        }
        .foregroundColor(.white)
        .padding(side*0.092).frame(width:side,height:side,alignment:.leading)
        .background(LinearGradient(colors:[Color(rgb:0x0753AC),Color(rgb:0x529Ce1),Color(rgb:0x83ADCF)],
                                   startPoint:.top,endPoint:.bottom))
        .clipShape(RoundedRectangle(cornerRadius:side*0.205,style:.continuous))
    }
}

struct DateWidget: View {
    let side: CGFloat
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            Text(Date.now.formatted(.dateTime.weekday(.wide)).uppercased())
                .font(.system(size:side*0.078,weight:.semibold)).foregroundColor(.red).lineLimit(1)
            Text(Date.now.formatted(.dateTime.day()))
                .font(.system(size:side*0.25,weight:.light)).foregroundColor(.black)
            Spacer(minLength:4)
            HStack(spacing:7) {
                RoundedRectangle(cornerRadius:3).fill(.purple).frame(width:3,height:side*0.23)
                VStack(alignment:.leading,spacing:3) {
                    Text("Studio time").fontWeight(.semibold).foregroundColor(.black)
                    Text("4:00 – 5:00 PM").foregroundColor(.secondary).colorScheme(.light)
                }.font(.system(size:side*0.081)).lineLimit(1).minimumScaleFactor(0.75)
            }
        }
        .padding(side*0.1).frame(width:side,height:side,alignment:.leading)
        .background(.white,in:RoundedRectangle(cornerRadius:side*0.205,style:.continuous))
    }
}

struct Reveal: View {
    @ObservedObject var prank: Prank
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Grin(accent: Ink.aqua).frame(width:170,height:154).rotationEffect(.degrees(-9))
            Text("Gotcha!").font(.largeTitle.bold())
            Text("Your tweaks are still here.").foregroundColor(Ink.muted)
            Spacer()
            Button("Home Screen") { prank.resume() }.buttonStyle(ActionStyle())
        }.padding(26)
    }
}
