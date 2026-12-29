import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

struct Wallpaper: View {
    let index: Int
    static let names = ["Glacier", "Solar", "Lagoon", "Violet", "Graphite", "Midnight"]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: w*x, y: h*y) }
            func gradient(_ colors: [Int], _ a: CGPoint, _ b: CGPoint) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors: colors.map { Color(rgb: $0) }), startPoint: a, endPoint: b)
            }
            let rect = Path(CGRect(origin: .zero, size: size))
            ctx.fill(rect, with: gradient([0x071652,0x3A64EE,0x74E5FF,0x9677FF,0x341C89],pt(0.24,0),pt(0.8,1)))
            var sky = Path()
            sky.move(to: pt(0,0))
            sky.addLine(to: pt(0.99,0))
            sky.addCurve(to: pt(-0.04,0.52), control1: pt(0.08,0.19), control2: pt(0.83,0.27))
            sky.closeSubpath()
            ctx.fill(sky, with: gradient([0x040E3A,0x385ED7,0x828AFF,0xC9F7FF],pt(0,0),pt(0.55,0.34)))
            var wave = Path()
            wave.move(to: pt(-0.1,0.64))
            wave.addCurve(to: pt(1.1,0.12), control1: pt(0.76,0.48), control2: pt(0.24,0.23))
            wave.addLine(to: pt(1.1,1.1))
            wave.addLine(to: pt(-0.1,1.1))
            wave.closeSubpath()
            ctx.fill(wave, with: gradient([0x78FBFF,0x3CC0FB,0x2762EE,0x171579,0x120737],pt(0.48,0.21),pt(1,0.74)))
            ctx.stroke(wave, with: .color(.white.opacity(0.48)), lineWidth: w*0.004)
            var ribbon = Path()
            ribbon.move(to: pt(-0.05,0.84))
            ribbon.addCurve(to: pt(1.08,0.30), control1: pt(0.86,0.68), control2: pt(0.33,0.51))
            ribbon.addLine(to: pt(1.08,1.03))
            ribbon.addLine(to: pt(-0.05,1.03))
            ribbon.closeSubpath()
            ctx.fill(ribbon, with: gradient([0xBABFFF,0x836DFF,0x4627C8,0x170E55],pt(0.5,0.53),pt(0.8,0.86)))
            ctx.stroke(ribbon, with: .color(.white.opacity(0.55)), lineWidth: w*0.003)
            var fold = Path()
            fold.move(to: pt(-0.1,0.97))
            fold.addCurve(to: pt(1.1,0.56),control1:pt(0.44,0.75),control2:pt(0.97,0.9))
            fold.addLine(to: pt(1.1,1.1))
            fold.addLine(to: pt(-0.1,1.1))
            fold.closeSubpath()
            ctx.fill(fold, with: gradient([0xF99DFF,0x9D6EFF,0x3331B7],pt(0.2,0.82),pt(0.44,1.03)))
        }
        .hueRotation(.degrees([0, 154, -57, 53, 0, 0][index]))
        .saturation(index == 4 ? 0 : 1)
        .brightness(index == 5 ? -0.52 : -0.07)
        .accessibilityHidden(true)
    }
}

extension PhoneApp {
    var icon: (String, Int, Int) {
        switch self {
        case .modify: return ("m.circle",0x030306,0x000000)
        case .packages: return ("cube.box.fill",0x30E9DD,0x087BB2)
        case .settings: return ("gearshape.fill",0xBCBFC7,0x545965)
        case .themes: return ("paintbrush.pointed.fill",0xFF73A8,0x7E24ED)
        case .phone: return ("phone.fill",0x68FE79,0x08B335)
        case .browser: return ("safari.fill",0xFAFDFF,0xD4EFFF)
        case .notes: return ("note.text",0xFFFFFF,0xF2F2F2)
        case .reminders: return ("list.bullet",0xFFFFFF,0xF6F6FB)
        case .clock: return ("clock.fill",0x141419,0x020203)
        case .weather: return ("cloud.sun.fill",0x0876E8,0x65CBFF)
        case .calendar: return ("calendar",0xFFFFFF,0xF6F6F6)
        case .messages: return ("message.fill",0x73FF73,0x06B836)
        case .calculator: return ("plus.forwardslash.minus",0x55585F,0x111117)
        case .music: return ("music.note",0xFF6579,0xEB082F)
        case .photos: return ("camera.macro",0xFFFFFF,0xF5F5F9)
        case .files: return ("folder.fill",0xFFFFFF,0xECEFF9)
        case .controls: return ("switch.2",0x586782,0x0C1724)
        case .lock: return ("lock.fill",0x625DFB,0x322696)
        case .terminal: return ("terminal.fill",0x31333A,0x070808)
        case .ote: return ("rectangle.portrait.and.arrow.right",0xFFAD57,0xF34418)
        case .search: return ("magnifyingglass",0x94A5C5,0x30364F)
        }
    }
}

struct Tile: View {
    let app: PhoneApp
    let size: CGFloat
    var prefs = Preferences()
    private var dark: Bool { prefs.style == 1 }
    private var tint: Bool { prefs.style == 2 }
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * (prefs.mods.contains(.square) ? 0.07 : 0.235), style: .continuous)
        ZStack {
            if tint || dark {
                LinearGradient(colors: [Color(rgb: 0x363643), Color(rgb: 0x090914)], startPoint: .top, endPoint: .bottom)
            } else {
                LinearGradient(colors: [Color(rgb: app.icon.1), Color(rgb: app.icon.2)], startPoint: .top, endPoint: .bottom)
            }
            glyph
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.48),.clear,.white.opacity(0.2)],
                                            startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .shadow(color: .black.opacity(0.18),radius: 3,y: 2)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var glyph: some View {
        if app == .modify {
            Mark(side: size * 1.04)
        } else if app == .calendar {
            VStack(spacing: -size*0.06) {
                Text(Date.now.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                    .font(.system(size: size*0.18, weight: .semibold)).foregroundColor(tint ? Ink.aqua : .red)
                Text(Date.now.formatted(.dateTime.day()))
                    .font(.system(size: size*0.58, weight: .light)).foregroundColor(dark || tint ? .white : .black)
            }
        } else if app == .clock {
            ClockFace(side: size)
        } else if tint || dark {
            Image(systemName: app.icon.0).font(.system(size: size*0.56,weight: .medium))
                .foregroundStyle(tint ? Ink.aqua : Color(rgb: app.icon.1))
        } else {
            original
        }
    }

    @ViewBuilder private var original: some View {
        switch app {
        case .photos:
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    Capsule().fill(Color(hue: Double(i)/8, saturation: 0.94, brightness: 0.98).opacity(0.8))
                        .frame(width: size*0.225,height: size*0.40)
                        .offset(y: -size*0.237)
                        .rotationEffect(.degrees(Double(i)*45-45))
                }
            }.compositingGroup()
        case .notes:
            VStack(spacing: size*0.115) {
                Rectangle().fill(Color.yellow.gradient).frame(height: size*0.285)
                ForEach(0..<3,id: \.self) { _ in Rectangle().fill(.gray.opacity(0.55)).frame(height: 0.7) }
                Spacer(minLength: 0)
            }
        case .reminders:
            VStack(spacing: size*0.085) {
                ForEach(0..<3,id: \.self) { i in
                    HStack(spacing: size*0.07) {
                        Circle().strokeBorder([Color.blue,.red,.orange][i],lineWidth: size*0.032)
                            .background(Circle().fill([Color.blue,.red,.orange][i]).padding(size*0.048))
                            .frame(width: size*0.19,height: size*0.19)
                        Rectangle().fill(.gray.opacity(0.6)).frame(height: 1)
                    }
                }
            }.padding(.leading,size*0.10)
        case .browser:
            Circle().fill(Color.blue.gradient).frame(width: size*0.88)
            Circle().strokeBorder(.white,style: StrokeStyle(lineWidth: size*0.05,dash: [1, size*0.053])).frame(width:size*0.83)
            Image(systemName: "location.north.fill").foregroundStyle(.white).font(.system(size: size*0.63)).rotationEffect(.degrees(-135))
            Image(systemName: "location.north.fill").foregroundStyle(.red).font(.system(size: size*0.63)).rotationEffect(.degrees(45))
        case .calculator:
            VStack(spacing: size*0.06) {
                ForEach(0..<3,id: \.self) { i in
                    HStack(spacing: size*0.06) {
                        ForEach(0..<3,id: \.self) { j in
                            Circle().fill(j == 2 ? Color.orange : .white.opacity(i == 0 ? 0.92 : 0.48)).frame(width: size*0.197)
                        }
                    }
                }
            }
        case .weather:
            Image(systemName: "cloud.sun.fill").symbolRenderingMode(.palette)
                .foregroundStyle(.white,.yellow).font(.system(size:size*0.56))
        default:
            Image(systemName: app.icon.0)
                .font(.system(size:size*(app == .settings ? 0.84 : 0.57),weight:.medium))
                .foregroundStyle(app == .files ? Color.blue : .white)
                .shadow(color:.black.opacity(0.15),radius:1,y:1)
        }
    }
}

private struct ClockFace: View {
    let side: CGFloat
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tick in
            let c = Calendar.current.dateComponents([.hour,.minute,.second], from: tick.date)
            let minutes = Double(c.minute ?? 0)
            ZStack {
                Circle().fill(.white).frame(width:side*0.88)
                ForEach(1...12,id: \.self) { hour in
                    let angle = Double(hour) * Double.pi/6
                    Text("\(hour)").font(.system(size:side*0.112,weight:.medium)).foregroundColor(.black)
                        .offset(x:sin(angle)*side*0.35,y:-cos(angle)*side*0.35)
                }
                hand(0.21, 0.045, 30*Double(c.hour ?? 0)+minutes/2, .black)
                hand(0.30, 0.03, minutes*6, .black)
                hand(0.36, 0.018, Double(c.second ?? 0)*6, .orange)
                Circle().fill(.orange).frame(width: side*0.062)
            }
        }
    }

    private func hand(_ length: CGFloat, _ width: CGFloat, _ angle: Double, _ color: Color) -> some View {
        Capsule().fill(color).frame(width:side*width,height:side*length)
            .offset(y:-side*length/2).rotationEffect(.degrees(angle))
    }
}
