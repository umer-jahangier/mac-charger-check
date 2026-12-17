import SwiftUI
import AppKit

// MARK: - Shell helpers

@discardableResult
func runCommand(_ launchPath: String, _ args: [String]) -> Data {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: launchPath)
    p.arguments = args
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = Pipe()
    do {
        try p.run()
    } catch {
        return Data()
    }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return data
}

// Value coercion from IOKit plist (values arrive as NSNumber / String / etc.)
func asDouble(_ v: Any?) -> Double? {
    if let n = v as? NSNumber { return n.doubleValue }
    if let s = v as? String { return Double(s) }
    return nil
}
func asInt(_ v: Any?) -> Int? {
    if let n = v as? NSNumber { return n.intValue }
    if let s = v as? String { return Int(s) }
    return nil
}
func asBool(_ v: Any?) -> Bool {
    if let n = v as? NSNumber { return n.boolValue }
    if let s = v as? String { return s == "Yes" || s == "true" }
    return false
}
// Reinterpret an unsigned-wrapped IOKit integer as signed (negative = discharging).
func asSigned(_ v: Any?) -> Int? {
    guard let n = v as? NSNumber else { return nil }
    return Int(Int64(bitPattern: n.uint64Value))
}

// MARK: - Model

enum Grade { case good, warn, bad, neutral
    var color: Color {
        switch self {
        case .good: return Color(red: 0.20, green: 0.72, blue: 0.40)
        case .warn: return Color(red: 0.95, green: 0.65, blue: 0.11)
        case .bad:  return Color(red: 0.90, green: 0.26, blue: 0.24)
        case .neutral: return .secondary
        }
    }
    var symbol: String {
        switch self {
        case .good: return "checkmark.seal.fill"
        case .warn: return "exclamationmark.triangle.fill"
        case .bad:  return "xmark.octagon.fill"
        case .neutral: return "powerplug.fill"
        }
    }
}

struct Snapshot {
    var percent: Int = 0
    var isCharging = false
    var fullyCharged = false
    var external = false
    var timeRemaining = 0          // minutes, 65535 = calculating
    var temperatureC: Double = 0
    var batteryVoltageV: Double = 0
    var batteryCurrentA: Double = 0  // signed, + = into battery
    var designCapacity = 0
    var nominalCapacity = 0
    var rawMaxCapacity = 0
    var cycleCount = 0

    // Adapter
    var adapterPresent = false
    var adapterWatts = 0
    var adapterVoltageV: Double = 0
    var adapterCurrentA: Double = 0
    var adapterWireless = false
    var adapterTier = 0
    var adapterName = ""

    // Telemetry (live power)
    var systemPowerInW: Double = 0   // drawn from wall
    var systemLoadW: Double = 0      // consumed by the machine
    var batteryPowerW: Double = 0    // signed, + = charging
    var efficiencyLossW: Double = 0
    var systemVoltageInV: Double = 0
    var systemCurrentInA: Double = 0

    // Charger reasons
    var notChargingReason = 0
    var slowChargingReason = 0
    var inhibitReason = 0
    var thermallyLimited = false

    var valid = false
}

struct Health {
    var maxCapacityPercent: Int = 0
    var condition: String = "—"
    var cycleCount: Int = 0
    var loaded = false
}

// MARK: - Monitor

final class Monitor: ObservableObject {
    @Published var snap = Snapshot()
    @Published var health = Health()
    @Published var chip = ""
    @Published var lastUpdated = Date()

    private var fastTimer: Timer?
    private var slowCounter = 0

    init(live: Bool = true) {
        chip = String(data: runCommand("/usr/sbin/sysctl", ["-n", "machdep.cpu.brand_string"]),
                      encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard live else { return }
        refreshFast()
        refreshHealth()
        fastTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { [weak self] _ in
            self?.refreshFast()
            self?.slowCounter += 1
            if self?.slowCounter ?? 0 >= 30 {   // ~ every 2 minutes
                self?.slowCounter = 0
                self?.refreshHealth()
            }
        }
    }

    func refreshFast() {
        DispatchQueue.global(qos: .utility).async {
            let data = runCommand("/usr/sbin/ioreg", ["-a", "-r", "-n", "AppleSmartBattery"])
            guard !data.isEmpty,
                  let arr = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [[String: Any]],
                  let d = arr.first else { return }

            var s = Snapshot()
            s.valid = true
            s.percent = asInt(d["CurrentCapacity"]) ?? 0
            s.isCharging = asBool(d["IsCharging"])
            s.fullyCharged = asBool(d["FullyCharged"])
            s.external = asBool(d["ExternalConnected"])
            s.timeRemaining = asInt(d["TimeRemaining"]) ?? 0
            s.temperatureC = (asDouble(d["Temperature"]) ?? 0) / 100.0
            s.batteryVoltageV = (asDouble(d["Voltage"]) ?? 0) / 1000.0
            s.batteryCurrentA = Double(asSigned(d["Amperage"]) ?? 0) / 1000.0
            s.designCapacity = asInt(d["DesignCapacity"]) ?? 0
            s.rawMaxCapacity = asInt(d["AppleRawMaxCapacity"]) ?? 0
            s.cycleCount = asInt(d["CycleCount"]) ?? 0
            s.nominalCapacity = asInt(d["NominalChargeCapacity"]) ?? 0

            if let ad = d["AdapterDetails"] as? [String: Any], (asInt(ad["Watts"]) ?? 0) > 0 {
                s.adapterPresent = true
                s.adapterWatts = asInt(ad["Watts"]) ?? 0
                s.adapterVoltageV = (asDouble(ad["AdapterVoltage"]) ?? 0) / 1000.0
                s.adapterCurrentA = (asDouble(ad["Current"]) ?? 0) / 1000.0
                s.adapterWireless = asBool(ad["IsWireless"])
                s.adapterTier = asInt(ad["AdapterPowerTier"]) ?? 0
                s.adapterName = (ad["Name"] as? String) ?? (ad["Description"] as? String) ?? ""
            }

            if let t = d["PowerTelemetryData"] as? [String: Any] {
                s.systemPowerInW = (asDouble(t["SystemPowerIn"]) ?? 0) / 1000.0
                s.systemLoadW = (asDouble(t["SystemLoad"]) ?? 0) / 1000.0
                s.batteryPowerW = Double(asSigned(t["BatteryPower"]) ?? 0) / 1000.0
                s.efficiencyLossW = (asDouble(t["AdapterEfficiencyLoss"]) ?? 0) / 1000.0
                s.systemVoltageInV = (asDouble(t["SystemVoltageIn"]) ?? 0) / 1000.0
                s.systemCurrentInA = (asDouble(t["SystemCurrentIn"]) ?? 0) / 1000.0
            }

            if let c = d["ChargerData"] as? [String: Any] {
                s.notChargingReason = asInt(c["NotChargingReason"]) ?? 0
                s.slowChargingReason = asInt(c["SlowChargingReason"]) ?? 0
                s.inhibitReason = asInt(c["ChargerInhibitReason"]) ?? 0
                s.thermallyLimited = (asInt(c["TimeChargingThermallyLimited"]) ?? 0) > 0
            }

            DispatchQueue.main.async {
                self.snap = s
                self.lastUpdated = Date()
            }
        }
    }

    func refreshHealth() {
        DispatchQueue.global(qos: .utility).async {
            let out = String(data: runCommand("/usr/sbin/system_profiler", ["SPPowerDataType"]),
                             encoding: .utf8) ?? ""
            var h = Health()
            for raw in out.split(separator: "\n") {
                let line = raw.trimmingCharacters(in: .whitespaces)
                if line.hasPrefix("Maximum Capacity:") {
                    h.maxCapacityPercent = Int(line.filter { $0.isNumber }) ?? 0
                } else if line.hasPrefix("Cycle Count:") {
                    h.cycleCount = Int(line.filter { $0.isNumber }) ?? 0
                } else if line.hasPrefix("Condition:") {
                    h.condition = line.replacingOccurrences(of: "Condition:", with: "").trimmingCharacters(in: .whitespaces)
                }
            }
            h.loaded = true
            DispatchQueue.main.async { self.health = h }
        }
    }

    // MARK: Derived verdicts

    // Rated full-speed wattage for a 14"/16" Apple-silicon MacBook Pro.
    // 14" ships 70–96W; full speed needs ~67W+, fast-charge ~70W+.
    var chargerVerdict: (Grade, String, String) {
        let s = snap
        if !s.external || !s.adapterPresent {
            return (.neutral, "Running on battery", "No adapter connected.")
        }
        // Adapter can't keep up with the machine's load.
        if s.systemLoadW > 0, Double(s.adapterWatts) > 0, s.systemLoadW > Double(s.adapterWatts) + 2 {
            return (.bad, "Adapter can't keep up",
                    "The machine is drawing \(Int(s.systemLoadW.rounded())) W but the adapter supplies \(s.adapterWatts) W — the battery is covering the gap.")
        }
        if s.adapterWatts >= 67 {
            var note = "\(s.adapterWatts) W adapter — enough for full-speed charging"
            if s.adapterWatts >= 70 { note += " and fast-charge." } else { note += "." }
            return (.good, "Good charger", note)
        }
        if s.adapterWatts >= 30 {
            return (.warn, "Underpowered charger",
                    "\(s.adapterWatts) W only — charges slowly and can't fast-charge an \(chipShort). Use 70 W or more.")
        }
        return (.bad, "Too weak",
                "\(s.adapterWatts) W can't reliably charge under load. Use a 70 W+ adapter.")
    }

    var chargeState: (Grade, String) {
        let s = snap
        if !s.external { return (.neutral, "On battery · discharging") }
        if s.fullyCharged || s.percent >= 100 { return (.good, "Fully charged") }
        if s.isCharging { return (.good, "Charging") }
        // Plugged in, not full, not charging → held by a limit or optimized charging.
        if s.inhibitReason != 0 || s.percent < 95 {
            return (.warn, "Plugged in · charging paused (charge limit / optimized)")
        }
        return (.neutral, "Plugged in · not charging")
    }

    var healthGrade: Grade {
        let p = health.maxCapacityPercent
        if !health.loaded || p == 0 { return .neutral }
        if p >= 85 { return .good }
        if p >= 70 { return .warn }
        return .bad
    }

    var chipShort: String {
        chip.replacingOccurrences(of: "Apple ", with: "")
    }
}

// MARK: - Views

struct StatRow: View {
    let label: String
    let value: String
    var accent: Color? = nil
    var body: some View {
        HStack {
            Text(label).font(.system(size: 12)).foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accent ?? .primary)
        }
    }
}

struct Card<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.quaternary.opacity(0.4)))
    }
}

struct ContentView: View {
    @ObservedObject var mon: Monitor

    var body: some View {
        let s = mon.snap
        let cv = mon.chargerVerdict
        let cs = mon.chargeState

        VStack(alignment: .leading, spacing: 12) {

            // Header: charge + status
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(s.percent)")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("%").font(.system(size: 20, weight: .semibold)).foregroundStyle(.secondary)
                    .offset(y: -2)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 4) {
                        Image(systemName: s.isCharging ? "bolt.fill" : (s.external ? "powerplug.fill" : "battery.50"))
                            .foregroundStyle(cs.0.color)
                        Text(cs.1).font(.system(size: 11, weight: .medium))
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(cs.0 == .neutral ? .secondary : .primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if s.timeRemaining > 0 && s.timeRemaining != 65535 && !s.fullyCharged {
                        Text(timeString(s.timeRemaining) + (s.isCharging ? " to full" : " left"))
                            .font(.system(size: 10)).foregroundStyle(.tertiary).monospacedDigit()
                    }
                }
                .frame(maxWidth: 150, alignment: .trailing)
            }

            // Verdict banner
            HStack(spacing: 10) {
                Image(systemName: cv.0.symbol)
                    .font(.system(size: 20))
                    .foregroundStyle(cv.0.color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(cv.1).font(.system(size: 13, weight: .semibold))
                    Text(cv.2).font(.system(size: 11)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(cv.0.color.opacity(0.12)))

            if s.adapterPresent {
                Card(title: "Charger", systemImage: "powerplug") {
                    StatRow(label: "Power", value: "\(s.adapterWatts) W", accent: cv.0.color)
                    StatRow(label: "Voltage", value: fmt(s.adapterVoltageV, "V"))
                    StatRow(label: "Current", value: fmt(s.adapterCurrentA, "A"))
                    StatRow(label: "PD tier", value: s.adapterTier > 0 ? "Tier \(s.adapterTier)" : "—")
                    if s.adapterWireless { StatRow(label: "Type", value: "Wireless") }
                }
            }

            Card(title: "Live power", systemImage: "waveform.path.ecg") {
                StatRow(label: "From wall", value: fmt(s.systemPowerInW, "W"))
                StatRow(label: "Into battery",
                        value: (s.batteryPowerW >= 0 ? "+" : "") + fmt(s.batteryPowerW, "W"),
                        accent: s.batteryPowerW >= 0 ? nil : Grade.warn.color)
                StatRow(label: "System load", value: fmt(s.systemLoadW, "W"))
                StatRow(label: "Conversion loss", value: fmt(s.efficiencyLossW, "W"))
            }

            Card(title: "Battery health", systemImage: "heart.text.square") {
                StatRow(label: "Maximum capacity",
                        value: mon.health.maxCapacityPercent > 0 ? "\(mon.health.maxCapacityPercent)%" : "…",
                        accent: mon.healthGrade.color)
                StatRow(label: "Condition", value: mon.health.condition)
                StatRow(label: "Cycle count", value: s.cycleCount > 0 ? "\(s.cycleCount) / 1000" : "\(mon.health.cycleCount)")
                StatRow(label: "Temperature", value: fmt(s.temperatureC, "°C"))
                StatRow(label: "Battery voltage", value: fmt(s.batteryVoltageV, "V"))
                if s.designCapacity > 0 && s.rawMaxCapacity > 0 {
                    StatRow(label: "Charge capacity", value: "\(s.rawMaxCapacity) / \(s.designCapacity) mAh")
                }
            }

            Card(title: "Charge limit", systemImage: "gauge.with.dots.needle.67percent") {
                Text("macOS \(osVersion) has a built-in charge limit (80–100% in 5% steps). Set it to 85% to protect long-term battery health.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Label("Open Battery settings → set 85%", systemImage: "arrow.up.forward.app")
                        .font(.system(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }

            // Footer
            HStack(spacing: 8) {
                Text(mon.chip).font(.system(size: 10)).foregroundStyle(.tertiary)
                Spacer()
                Button { mon.refreshFast(); mon.refreshHealth() } label: {
                    Image(systemName: "arrow.clockwise").font(.system(size: 11))
                }.buttonStyle(.plain).foregroundStyle(.secondary)
                Button("Quit") { NSApp.terminate(nil) }
                    .buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .frame(width: 320)
    }

    func timeString(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        return h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }
    func fmt(_ v: Double, _ unit: String) -> String {
        String(format: "%.1f %@", v, unit)
    }
    var osVersion: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion)"
    }
}

// MARK: - Menu bar label

struct MenuLabel: View {
    @ObservedObject var mon: Monitor
    var body: some View {
        let s = mon.snap
        HStack(spacing: 3) {
            Image(systemName: s.isCharging ? "bolt.fill" : batterySymbol(s.percent, s.external))
            Text("\(s.percent)%").font(.system(size: 12, weight: .medium)).monospacedDigit()
        }
    }
    func batterySymbol(_ p: Int, _ ext: Bool) -> String {
        switch p {
        case ..<13: return "battery.0"
        case ..<38: return "battery.25"
        case ..<63: return "battery.50"
        case ..<88: return "battery.75"
        default: return "battery.100"
        }
    }
}

// (App entry point lives in App.swift)
