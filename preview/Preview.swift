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

// One feature row for the social card.
@MainActor
func socialFeature(_ symbol: String, _ text: String) -> some View {
    HStack(spacing: 14) {
        Image(systemName: symbol)
            .font(.system(size: 24))
            .foregroundStyle(Color(red: 0.26, green: 0.80, blue: 0.46))
            .frame(width: 32)
        Text(text)
            .font(.system(size: 23, weight: .regular))
            .foregroundStyle(.white.opacity(0.92))
    }
}

// 1280×640 GitHub social preview (Open Graph) card.
@MainActor
func renderSocial(file: String) {
    let shot = NSImage(contentsOfFile: "preview-dark.png")
    let card = HStack(spacing: 0) {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 16) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(red: 0.20, green: 0.72, blue: 0.40))
                    .frame(width: 68, height: 68)
                    .overlay(Image(systemName: "bolt.fill")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundStyle(.white))
                Text("Charger Check")
                    .font(.system(size: 58, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            Text("Is your Mac charger good enough?")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.white.opacity(0.80))
            VStack(alignment: .leading, spacing: 16) {
                socialFeature("checkmark.seal.fill", "Charger verdict — watts, volts, USB-PD tier")
                socialFeature("waveform.path.ecg", "Live power: wall → battery → system load")
                socialFeature("heart.text.square", "Battery health, cycle count & temperature")
                socialFeature("gauge.with.dots.needle.67percent", "One-click native 85% charge limit")
            }
            Spacer()
            Text("Apple Silicon · macOS 14+ · MIT · no daemon, no root")
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
        }
        .padding(60)
        .frame(width: 760, height: 640, alignment: .leading)

        ZStack {
            if let shot {
                Image(nsImage: shot)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 580)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(.white.opacity(0.08), lineWidth: 1))
                    .shadow(color: .black.opacity(0.55), radius: 34, x: 0, y: 14)
            }
        }
        .frame(width: 520, height: 640)
    }
    .frame(width: 1280, height: 640)
    .background(
        LinearGradient(colors: [Color(red: 0.06, green: 0.08, blue: 0.11),
                                Color(red: 0.11, green: 0.14, blue: 0.18)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    )
    .environment(\.colorScheme, .dark)

    // 1280×640 is GitHub's native social-preview size; scale 1 keeps it well under the 1 MB limit.
    let renderer = ImageRenderer(content: card)
    renderer.scale = 1.0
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
            renderSocial(file: ".github/social-preview.png")
            exit(0)
        }
        app.run()
    }
}
