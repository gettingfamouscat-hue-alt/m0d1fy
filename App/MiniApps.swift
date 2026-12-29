import SwiftUI

struct MiniApps: View {
    let app: PhoneApp
    @EnvironmentObject var p: Prank
    @State private var date = Date()
    @State private var input = ""
    @State private var started: Date?
    @State private var elapsed = 0.0
    @State private var simulatedCall = false
    var body: some View {
        switch app {
        case .search:
            List {
                ForEach(PhoneApp.allCases.filter { $0 != .search && (input.isEmpty || $0.rawValue.localizedCaseInsensitiveContains(input)) }) { item in
                    Button { p.open(item) } label: {
                        HStack { Tile(app:item,size:40); Text(item.rawValue) }
                    }.buttonStyle(.plain)
                }
                ForEach(p.prefs.imports.filter { !$0.deb && (input.isEmpty || $0.name.localizedCaseInsensitiveContains(input)) }) { item in
                    Button { p.selectedPackage = item.id; p.open(.files) } label: {
                        HStack { PackageIcon(item:item,size:40); Text(item.name) }
                    }
                }
            }.searchable(text:$input,placement:.navigationBarDrawer(displayMode:.always),prompt:"Search apps")
        case .calculator:
            Calculator()
        case .clock:
            VStack(spacing:35) {
                TimelineView(.periodic(from:.now,by:0.05)) { tick in
                    let t = max(0, elapsed + (started.map { tick.date.timeIntervalSince($0) } ?? 0))
                    Text(String(format:"%02d:%02d.%02d",Int(t)/60,Int(t)%60,Int(t*100)%100))
                        .font(.system(size:64,weight:.light)).monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                }
                HStack(spacing:32) {
                    Button("Reset") { elapsed=0; started=nil }.buttonStyle(.bordered)
                    Button(started == nil ? "Start" : "Stop") {
                        if let begin = started { elapsed += Date().timeIntervalSince(begin); started=nil }
                        else { started = Date() }
                    }.buttonStyle(.borderedProminent).tint(started == nil ? .green : .red)
                }
                Text("Stopwatch").foregroundStyle(.secondary)
            }.padding()
        case .calendar:
            List {
                DatePicker("Date",selection:$date,displayedComponents:.date).datePickerStyle(.graphical)
                Section(date.formatted(date:.long,time:.omitted)) {
                    if Calendar.current.isDateInToday(date) { Label("Studio time • 4–5 PM",systemImage:"calendar") }
                    else { Text("No events").foregroundStyle(.secondary) }
                }
            }.tint(.red)
        case .weather:
            ZStack {
                LinearGradient(colors:[.blue,.cyan.opacity(0.58)],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
                VStack(spacing:12) {
                    Text("Cupertino").font(.largeTitle)
                    Text("21°").font(.system(size:95,weight:.thin))
                    Label("Partly Cloudy",systemImage:"cloud.sun.fill")
                    Text("H:24°  L:13°")
                    HStack {
                        ForEach(0..<5,id:\.self) { i in
                            VStack(spacing:10) {
                                Text(i==0 ? "Now" : "+\(i)h")
                                Image(systemName:i == 0 ? "cloud.sun.fill" : "sun.max.fill").foregroundColor(.yellow)
                                Text("\([21,23,24,22,20][i])°")
                            }.frame(maxWidth:.infinity)
                        }
                    }.padding().background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:22))
                }.foregroundColor(.white).padding()
            }
        case .notes:
            VStack(alignment:.leading) {
                Text("Quick Note").font(.largeTitle.bold())
                TextEditor(text:$p.note)
                Text("Saved for this session").font(.caption).foregroundStyle(.secondary)
            }.padding().tint(.orange)
        case .reminders:
            List {
                ForEach(p.reminders.indices,id:\.self) { i in
                    Button {
                        if p.done.contains(i) { p.done.remove(i) } else { p.done.insert(i) }
                    } label: {
                        Label(p.reminders[i],systemImage:p.done.contains(i) ? "checkmark.circle.fill" : "circle")
                            .strikethrough(p.done.contains(i))
                    }
                }
                HStack {
                    TextField("New reminder",text:$input)
                    Button("Add") { p.reminders.append(input); input="" }.disabled(input.isEmpty)
                }
            }
        case .messages:
            VStack {
                ScrollView {
                    VStack(spacing:12) {
                        Text("m0d1fy • Local chat").font(.caption).foregroundStyle(.secondary)
                        ForEach(p.texts.indices,id:\.self) { i in
                            Text(p.texts[i]).padding(13)
                                .background(i==0 ? Color.gray.opacity(0.25) : .blue,in:RoundedRectangle(cornerRadius:18))
                                .foregroundColor(i==0 ? .primary : .white)
                                .frame(maxWidth:.infinity,alignment:i==0 ? .leading : .trailing)
                        }
                    }
                }
                HStack {
                    TextField("Local message",text:$input).textFieldStyle(.roundedBorder)
                    Button { p.texts.append(input); input="" } label: { Image(systemName:"arrow.up.circle.fill").font(.title) }
                        .disabled(input.isEmpty)
                }
            }.padding()
        case .music:
            VStack(spacing:24) {
                Grin(accent:Ink.aqua).padding(24).frame(maxWidth:260,maxHeight:260)
                    .background(Color.indigo.gradient,in:RoundedRectangle(cornerRadius:24))
                Text("Frog Laugh").font(.title.bold())
                Button { p.playMusic() } label: { Image(systemName:p.playing ? "pause.fill":"play.fill").font(.largeTitle) }
                Slider(value:$p.volume)
            }.padding(28)
        case .phone:
            VStack(spacing:12) {
                Text(input.isEmpty ? "Keypad" : input).font(.title).lineLimit(1).minimumScaleFactor(0.4)
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:10) {
                    ForEach(Array("123456789*0#"),id:\.self) { key in
                        Button { if input.count<18 { input.append(key) } } label:{
                            Text(String(key)).font(.title).frame(width:65,height:65).background(.gray.opacity(0.2),in:Circle())
                        }.buttonStyle(.plain)
                    }
                }.frame(maxWidth:275)
                HStack(spacing:24) {
                    Button("Clear") { input="" }
                    Button { simulatedCall=true } label: {
                        Image(systemName:"phone.fill").foregroundColor(.white).frame(width:60,height:60).background(.green,in:Circle())
                    }
                    Button { if !input.isEmpty { input.removeLast() } } label: { Image(systemName:"delete.left") }
                }
            }.alert("Simulation only",isPresented:$simulatedCall) { Button("OK") {} }
                message: { Text("No call was placed.") }
        case .browser:
            List {
                Section("Favorites") {
                    ForEach([PhoneApp.modify,.packages,.themes,.files]) { item in
                        Button { p.open(item) } label: { HStack { Tile(app:item,size:40); Text(item.rawValue) } }
                    }
                }
                Section("Quick guide") {
                    Text("Use Sileo to add local packages. Open m0d1fy to toggle tweaks. Swipe left for imported apps.")
                    Text("OTE returns to the launcher. Your layout will be here next time.")
                }
                Label("m0d1fy.local",systemImage:"lock.fill").font(.footnote).foregroundStyle(.secondary)
            }
        default: EmptyView()
        }
    }
}

struct FileShelf: View {
    @EnvironmentObject var p: Prank
    @State private var count = 0
    @State private var pixels = Set<Int>()
    var body: some View {
        if let item = p.prefs.imports.first(where: { $0.id == p.selectedPackage }) {
            switch item.demo {
            case "Calculator": Calculator()
            case "Counter":
                VStack(spacing:26) {
                    PackageIcon(item:item,size:80)
                    Text("\(count)").font(.system(size:92,weight:.light)).monospacedDigit()
                    Stepper("Count",value:$count).labelsHidden()
                    Button("Reset") { count = 0 }
                }
            case "Pixel Pad":
                VStack(spacing:15) {
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:12),spacing:2) {
                        ForEach(0..<144,id:\.self) { i in
                            Button {
                                if pixels.contains(i) { pixels.remove(i) } else { pixels.insert(i) }
                            } label: { Rectangle().fill(pixels.contains(i) ? .purple : Color.gray.opacity(0.18)).aspectRatio(1,contentMode:.fit) }
                        }
                    }
                    Button("Clear") { pixels.removeAll() }
                }.padding()
            default:
                List {
                    Section {
                        PackageIcon(item:item,size:70)
                        LabeledContent("App",value:item.name)
                        LabeledContent("Version",value:item.version)
                        Text(item.id).font(.caption.monospaced())
                    } footer: { Text("Metadata preview. To attach a different simulation, import this IPA again in Sileo.") }
                    Button("Open Sileo") { p.open(.packages) }
                }
            }
        } else {
            List {
                Section("On My iPhone") {
                    ForEach(p.prefs.imports) { item in
                        Button { if item.deb { p.open(.packages) } else { p.selectedPackage = item.id } } label: {
                            HStack { PackageIcon(item:item,size:38); Text(item.name) }
                        }
                    }
                    Button { p.open(.packages) } label: { Label("Add a package in Sileo",systemImage:"plus.circle") }
                }
            }
        }
    }
}

struct Calculator: View {
    @State private var entry = "0"
    @State private var left: Double?
    @State private var op = ""
    @State private var fresh = true
    private let rows = [["AC","±","%","÷"],["7","8","9","×"],["4","5","6","−"],["1","2","3","+"],["0",".","⌫","="]]
    var body: some View {
        GeometryReader { g in
            let size = min((g.size.width-50)/4,(g.size.height-120)/5,84)
            VStack(spacing:8) {
                Spacer(minLength:0)
                Text(entry).font(.system(size:62,weight:.light)).lineLimit(1).minimumScaleFactor(0.4)
                    .frame(maxWidth:4*size+18,alignment:.trailing)
                ForEach(0..<5,id:\.self) { r in
                    HStack(spacing:8) {
                        ForEach(0..<4,id:\.self) { c in
                            Button { press(rows[r][c]) } label: {
                                Text(rows[r][c]).font(.title2).frame(width:size,height:size)
                                    .background(c==3 ? Color.orange : .gray.opacity(r==0 ? 0.65 : 0.27),in:Circle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
                Spacer(minLength:4)
            }.frame(maxWidth:.infinity)
        }
    }

    private func press(_ key:String) {
        func formatted(_ n:Double) -> String { n.isFinite ? String(format:"%.10g",n) : "Error" }
        let x = Double(entry) ?? 0
        switch key {
        case "AC": entry="0"; left=nil; op=""; fresh=true
        case "±": entry=formatted(-x)
        case "%": entry=formatted(x/100)
        case "⌫": if !fresh { entry=entry.count<=1 ? "0" : String(entry.dropLast()) }
        case "+","−","×","÷","=":
            var n = x
            if let a = left, !fresh {
                switch op {
                case "+": n=a+x
                case "−": n=a-x
                case "×": n=a*x
                case "÷": n=a/x
                default: break
                }
            }
            entry=formatted(n)
            left=key=="=" ? nil : n
            op=key
            fresh=true
        default:
            if fresh || entry=="Error" { entry="0"; fresh=false }
            if key=="." && entry.contains(".") { return }
            if entry.count<12 { entry = entry=="0" && key != "." ? key : entry+key }
        }
    }
}
