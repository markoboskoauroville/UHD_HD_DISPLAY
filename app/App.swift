// UHD HD Display (Mantra): Resolve's project resolution as a word in the menu bar (HD / UHD) while Resolve runs;
// a click on it, or the shortcut, switches. Replaces MANTRA_STAR apps/display.lua and overlay/hdbadge.lua (Marko,
// 13.10.2026: "no more Lua, only Swift"). The switching is Resolve's own scripting, the script "Toggle HD UHD.py" in
// Resolve's Scripts/Utility, run with the same Python as before; it writes the new mode into ~/.config/hdbadge.json,
// which this app watches. The window: the shortcut, SWITCH NOW, READ AGAIN.
// v3 (31.10.2026, Marko: "Each needs to have the same user interface elements. On, off and top. Please build it in every
// application"): the first row ON OFF … name … TOP ✕ in the hidden title bar (TopRow, MANTRA_MANIFEST swift-apps.md).
// OFF quits the app (the menu-bar word and the shortcut go with it); TOP keeps the window above every other.
import SwiftUI
import AppKit
import Carbon.HIToolbox

let VERSION = 5
let RELEASES = "https://github.com/markoboskoauroville/UHD_HD_DISPLAY/releases/latest"
let BUNDLE = "com.blackmagic-design.DaVinciResolve"
let PYTHON = NSHomeDirectory() + "/.pyenv/versions/3.10.14/bin/python3"
let SCRIPT = NSHomeDirectory() + "/Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts/Utility/Toggle HD UHD.py"
let STATE = URL(fileURLWithPath: NSHomeDirectory() + "/.config/hdbadge.json")

let GREEN = Color(red: 0x33/255, green: 0xD1/255, blue: 0x7A/255)
let GREY = Color(red: 0x7A/255, green: 0x80/255, blue: 0x87/255)
let AMBER = Color(red: 0xE8/255, green: 0xA3/255, blue: 0x3D/255)
let INK = Color(red: 0x0B/255, green: 0x0D/255, blue: 0x10/255)

func readState() -> [String: Any] { (try? JSONSerialization.jsonObject(with: Data(contentsOf: STATE))) as? [String: Any] ?? [:] }
func writeState(_ change: (inout [String: Any]) -> Void) {
    var s = readState(); change(&s)
    try? FileManager.default.createDirectory(at: STATE.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? JSONSerialization.data(withJSONObject: s).write(to: STATE)
}
func resolveRunning() -> Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: BUNDLE).isEmpty }

// "ctrl+alt+cmd+U", "F19": Carbon modifiers and a key code
let KEYS: [String: Int] = ["a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E, "f": kVK_ANSI_F,
    "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J, "k": kVK_ANSI_K, "l": kVK_ANSI_L, "m": kVK_ANSI_M,
    "n": kVK_ANSI_N, "o": kVK_ANSI_O, "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R, "s": kVK_ANSI_S, "t": kVK_ANSI_T,
    "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X, "y": kVK_ANSI_Y, "z": kVK_ANSI_Z,
    "0": kVK_ANSI_0, "1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3, "4": kVK_ANSI_4, "5": kVK_ANSI_5, "6": kVK_ANSI_6,
    "7": kVK_ANSI_7, "8": kVK_ANSI_8, "9": kVK_ANSI_9, "f13": kVK_F13, "f14": kVK_F14, "f15": kVK_F15, "f16": kVK_F16,
    "f17": kVK_F17, "f18": kVK_F18, "f19": kVK_F19, "f20": kVK_F20, "f1": kVK_F1, "f2": kVK_F2, "f3": kVK_F3, "f4": kVK_F4,
    "f5": kVK_F5, "f6": kVK_F6, "f7": kVK_F7, "f8": kVK_F8, "f9": kVK_F9, "f10": kVK_F10, "f11": kVK_F11, "f12": kVK_F12]
func parseHotkey(_ t: String) -> (UInt32, UInt32)? {
    var mods: UInt32 = 0; var key: UInt32?
    for p in t.split(whereSeparator: { $0 == "+" || $0 == " " }).map({ $0.lowercased() }) {
        switch p {
        case "ctrl", "control": mods |= UInt32(controlKey)
        case "alt", "option", "opt": mods |= UInt32(optionKey)
        case "cmd", "command": mods |= UInt32(cmdKey)
        case "shift": mods |= UInt32(shiftKey)
        default: if let k = KEYS[p] { key = UInt32(k) }
        }
    }
    return key.map { (mods, $0) }
}

/// The menu-bar word. For tests/bar_colour_test.py it is also drawn into a bitmap: the colour of the most solid pixel.
enum BarWords {
    static let rest = NSColor(srgbRed: 0xe9 / 255.0, green: 0x85 / 255.0, blue: 0x3b / 255.0, alpha: 1)   // the kit orange (Marko, 26.12.2026)

    static func title(_ words: String) -> NSAttributedString {
        NSAttributedString(string: words, attributes: [.font: NSFont.menuBarFont(ofSize: 0), .foregroundColor: rest])
    }

    static func drawnColour() -> String {
        let t = title("UHD")
        let w = Int(t.size().width.rounded(.up)) * 4, h = Int(t.size().height.rounded(.up)) * 4
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0)?.retagging(with: .sRGB),
              let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return "no bitmap" }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        ctx.cgContext.scaleBy(x: 4, y: 4)
        t.draw(at: .zero)
        NSGraphicsContext.restoreGraphicsState()
        var best: NSColor?
        for x in 0..<w { for y in 0..<h {
            if let c = rep.colorAt(x: x, y: y), c.alphaComponent > (best?.alphaComponent ?? 0.5) { best = c }
        } }
        guard let c = best else { return "nothing drawn" }
        return String(format: "#%02x%02x%02x", Int((c.redComponent * 255).rounded()), Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded()))
    }
}

final class Display: ObservableObject {
    static var shared: Display!
    @Published var mode = readState()["mode"] as? String ?? "?"
    @Published var hotkey = readState()["hotkey"] as? String ?? ""
    @Published var said = ""
    @Published var running = resolveRunning()     // v2: the window follows Resolve starting and quitting
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    var hk: EventHotKeyRef?

    init() {
        Display.shared = self
        item.button?.target = self; item.button?.action = #selector(clicked)
        item.button?.toolTip = "the Resolve project resolution; click to switch HD / UHD"
        HoverCard.attach(to: item, autoPipe: true) { [weak self] in
            guard let self = self else { return HoverCard.Content(name: "UHD HD Display (Mantra)", what: "", state: "") }
            return HoverCard.Content(name: "UHD HD Display (Mantra)", what: "Shows and switches the Resolve project resolution", state: self.mode, stateColor: .systemTeal, lines: ["Resolve: " + (self.running ? "running" : "not running"), "Click: switch HD / UHD"])
        }
        paint()
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] n in
            if (n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier == BUNDLE {
                DispatchQueue.main.asyncAfter(deadline: .now() + 10) { self?.read() }   // the project needs a moment
                self?.paint()
            }
        }
        nc.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] n in
            if (n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier == BUNDLE { self?.paint() }
        }
        // the script writes the new mode into the state file after a switch: follow it
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self, let m = readState()["mode"] as? String, m != self.mode else { return }
            self.mode = m; self.paint()
        }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in DispatchQueue.main.async { Display.shared.toggle() }; return noErr }, 1, &spec, nil, nil)
        bind()
        if resolveRunning() { read() }
    }
    func paint() {
        running = resolveRunning()
        item.isVisible = running
        item.button?.attributedTitle = BarWords.title(mode)
    }
    @objc func clicked() { toggle() }
    func run(_ args: [String], then: @escaping (Int32, String) -> Void) {
        DispatchQueue.global().async {
            let p = Process(); p.executableURL = URL(fileURLWithPath: PYTHON); p.arguments = [SCRIPT] + args
            let pipe = Pipe(); p.standardOutput = pipe; p.standardError = pipe
            do { try p.run() } catch { DispatchQueue.main.async { then(-1, "\(error)") }; return }
            let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self); p.waitUntilExit()
            let last = out.split(separator: "\n").last.map(String.init) ?? ""
            DispatchQueue.main.async { then(p.terminationStatus, last) }
        }
    }
    func toggle() {
        guard resolveRunning() else { said = "Resolve is not running"; return }
        said = "switching…"
        run([]) { code, line in
            self.said = code == 0 ? line : "Resolve: \(line.isEmpty ? "the script failed" : line) (Workspace › Scripts › Toggle HD UHD, or External scripting: Local)"
        }
    }
    func read() {
        guard resolveRunning() else { paint(); return }
        run(["--read"]) { code, line in
            if code == 0 && (line == "HD" || line == "UHD") { self.mode = line; writeState { $0["mode"] = line } }
            self.paint()
        }
    }
    func bind() {
        if let h = hk { UnregisterEventHotKey(h); hk = nil }
        guard let (mods, key) = parseHotkey(hotkey) else { return }
        var ref: EventHotKeyRef?
        if RegisterEventHotKey(key, mods, EventHotKeyID(signature: 0x55484844, id: 1), GetApplicationEventTarget(), 0, &ref) == noErr { hk = ref }
        else { said = "cannot bind \(hotkey): another app holds it" }
    }
    func setHotkey(_ t: String) {
        let v = t.trimmingCharacters(in: .whitespaces)
        if !v.isEmpty && parseHotkey(v) == nil { said = "\"\(v)\" is not a key I know"; return }
        hotkey = v; writeState { $0["hotkey"] = v }; bind()
        said = v.isEmpty ? "no shortcut" : "\(v) switches"
    }
}

struct Word: View {
    let text: String; let on: Bool; let action: () -> Void
    var body: some View {
        Text(text).font(.system(size: 13, weight: .bold, design: .monospaced)).foregroundColor(on ? GREEN : GREY)
            .padding(.horizontal, 6).padding(.vertical, 4).contentShape(Rectangle()).onTapGesture(perform: action)
    }
}

struct DisplayView: View {
    @ObservedObject var d: Display
    @State var keyText = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TopRow().padding(.horizontal, -14).padding(.top, -14)
            HStack {
                Text("RESOLVE'S RESOLUTION").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(GREY)
                Spacer()
                Text(d.running ? d.mode : "RESOLVE IS NOT RUNNING").font(.system(size: 15, weight: .bold, design: .monospaced)).foregroundColor(AMBER)
            }
            HStack {
                Word(text: "SWITCH HD / UHD NOW", on: false) { d.toggle() }
                Word(text: "READ AGAIN", on: false) { d.read() }
            }
            HStack {
                Text("SHORTCUT").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(GREY)
                TextField("ctrl+alt+cmd+U", text: $keyText).textFieldStyle(.roundedBorder).frame(width: 170).onSubmit { d.setHotkey(keyText) }
                Word(text: "SET", on: false) { d.setHotkey(keyText) }
            }
            if !d.said.isEmpty { Text(d.said).font(.system(size: 11, design: .monospaced)).foregroundColor(GREY).fixedSize(horizontal: false, vertical: true) }
            Text("The word sits in the menu bar while Resolve runs; a click on it switches. Empty shortcut: none.")
                .font(.system(size: 11)).foregroundColor(GREY).fixedSize(horizontal: false, vertical: true)
            HStack { Spacer(); Text("v\(VERSION)").font(.system(size: 11, design: .monospaced)).foregroundColor(GREY).onTapGesture { NSWorkspace.shared.open(URL(string: RELEASES)!) } }
        }
        .padding(.horizontal, 24).padding(.top, 10).frame(width: 460)
        // v3: the first row sits in the hidden title bar, beside the traffic lights; the title bar's height left below is the bottom margin
        .ignoresSafeArea(.container, edges: .top)
        .frame(maxHeight: .infinity, alignment: .top).background(INK.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear { keyText = d.hotkey }
    }
}

/// ON OFF … name … TOP ✕ (MANTRA_MANIFEST swift-apps.md, "The first row of every app"; as MANTRA_SOUND_RECORDER's TopRow)
struct TopRow: View {
    @AppStorage("onTop") private var onTop = false
    var body: some View {
        ZStack {
            (Text("UHD HD").fontWeight(.bold) + Text(" Display").fontWeight(.regular))
                .font(.system(size: 15)).foregroundColor(.white)
            HStack(spacing: 10) {
                Spacer().frame(width: 64)                   // the traffic lights
                Text("ON").foregroundColor(GREEN)
                Text("OFF").foregroundColor(GREY)
                    .contentShape(Rectangle()).onTapGesture { NSApp.terminate(nil) }
                    .axButton("Off", id: "off") { DispatchQueue.main.async { NSApp.terminate(nil) } }
                    .help("Quits UHD HD Display: the menu-bar word and the shortcut go with it")
                Spacer()
                Text("TOP").foregroundColor(onTop ? GREEN : GREY)
                    .contentShape(Rectangle()).onTapGesture { onTop.toggle(); TopRow.float(onTop) }
                    .axButton("Top", id: "top", value: onTop ? "on" : "off") { onTop.toggle(); TopRow.float(onTop) }
                    .help("Always on top: green, the window stays above every other window")
                Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundColor(GREY)
                    .frame(width: 28, height: 28).contentShape(Rectangle())
                    .onTapGesture { NSApp.keyWindow?.performClose(nil) }
                    .axButton("Close window", id: "close") { (NSApp.keyWindow ?? NSApp.windows.first { $0.isVisible })?.performClose(nil) }
            }
            .font(.system(size: 12, weight: .bold, design: .monospaced))
        }
        .frame(height: 30)
        .onAppear { DispatchQueue.main.async { TopRow.float(onTop) } }
    }
    static func float(_ on: Bool) {
        for w in NSApp.windows where w.title.hasPrefix("UHD HD Display") { w.level = on ? .floating : .normal }
    }
}

extension View {
    func axButton(_ label: String, id: String, value: String? = nil, _ action: @escaping () -> Void) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityIdentifier(id)
            .accessibilityValue(value ?? "")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, action)
    }
}

// the status item needs a running NSApplication: the one Display is made after launch, never as the App is built
// (made in the App's init it crashed: CGSConnectionByID assertion, 13.10.2026)
let DISPLAY = Display()

final class Delegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ n: Notification) {
        _ = DISPLAY
        DispatchQueue.main.async { TopRow.float(UserDefaults.standard.bool(forKey: "onTop")) }   // v3: TOP applied at launch
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
}

@main struct UHDHDDisplay: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    init() {   // tests/bar_colour_test.py: answer and leave before any window, status item or script
        if CommandLine.arguments.contains("--print-bar-colour") { print(BarWords.drawnColour()); exit(0) }
    }
    var body: some Scene {
        WindowGroup("UHD HD Display (Mantra)") { DisplayView(d: DISPLAY) }
            .windowStyle(.hiddenTitleBar).windowResizability(.contentSize)
    }
}
