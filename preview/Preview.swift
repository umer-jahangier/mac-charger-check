import SwiftUI
import AppKit

@MainActor
func mockMonitor() -> Monitor {
    let m = Monitor(live: false)
    var s = Snapshot()
    s.valid = true
    s.percent = 47
    s.isCharging = true
    s.external = true
    s.timeRemaining = 61
    s.temperatureC = 30.6
    s.batteryVoltageV = 11.90
    s.batteryCurrentA = 4.1
    s.designCapacity = 6249
    s.rawMaxCapacity = 5440
    s.cycleCount = 220
    s.nominalCapacity = 5592
    s.adapterPresent = true
    s.adapterWatts = 94
    s.adapterVoltageV = 20.0
    s.adapterCurrentA = 4.7
    s.adapterTier = 2
    s.systemPowerInW = 84.6
    s.systemLoadW = 22.0
    s.batteryPowerW = 61.1
    s.efficiencyLossW = 1.5
    s.systemVoltageInV = 19.6
    s.systemCurrentInA = 4.3
    m.snap = s
    m.health = Health(maxCapacityPercent: 91, condition: "Normal", cycleCount: 220, loaded: true)
    return m
}

@MainActor
func render(dark: Bool, file: String) {
    let mon = mockMonitor()
    let view = ContentView(mon: mon)
        .environment(\.colorScheme, dark ? .dark : .light)
        .background(dark ? Color(white: 0.12) : Color(white: 0.97))
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2.0
    guard let img = renderer.nsImage,
          let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        print("render failed: \(file)"); return
    }
    try? png.write(to: URL(fileURLWithPath: file))
    print("wrote \(file)")
}

// A representative slice of the macOS menu bar, showing the Charger Check
// item (same MenuLabel view the app draws) beside typical system icons.
@MainActor
func renderMenuBar(file: String) {
    let mon = mockMonitor()
    let strip = HStack(spacing: 20) {
        Image(systemName: "wifi")
        Image(systemName: "magnifyingglass")
        Image(systemName: "switch.2")
        MenuLabel(mon: mon)
        Text("Thu 9:41")
    }
    .font(.system(size: 14))
    .foregroundStyle(.white)
    .padding(.horizontal, 22)
    .frame(height: 40)
    .background(Color(white: 0.17))
    .environment(\.colorScheme, .dark)

    let renderer = ImageRenderer(content: strip)
    renderer.scale = 3.0
    guard let img = renderer.nsImage,
          let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        print("render failed: \(file)"); return
    }
    try? png.write(to: URL(fileURLWithPath: file))
    print("wrote \(file)")
}

@main
struct PreviewMain {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        DispatchQueue.main.async {
            render(dark: false, file: "preview-light.png")
            render(dark: true, file: "preview-dark.png")
            renderMenuBar(file: "menubar-icon.png")
            exit(0)
        }
        app.run()
    }
}
