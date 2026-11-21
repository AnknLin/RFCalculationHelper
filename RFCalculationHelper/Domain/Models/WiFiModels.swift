import Foundation

enum WiFiBand: String, CaseIterable, Identifiable, Sendable {
    case ghz2_4
    case ghz5
    case ghz6
    case ghz60

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ghz2_4: "2.4 GHz"
        case .ghz5: "5 GHz"
        case .ghz6: "6 GHz"
        case .ghz60: "60 GHz"
        }
    }

    var shortTitle: String {
        switch self {
        case .ghz2_4: "2.4G"
        case .ghz5: "5G"
        case .ghz6: "6G"
        case .ghz60: "60G"
        }
    }

    var subtitle: String {
        switch self {
        case .ghz2_4: "覆盖优先 · 20 / 40 MHz"
        case .ghz5: "容量主力 · 20–160 MHz"
        case .ghz6: "Wi-Fi 6E / 7 · 20–320 MHz"
        case .ghz60: "802.11ad / ay · 2.16 GHz 信道"
        }
    }

    var spectrumLowerMHz: Double {
        switch self {
        case .ghz2_4: 2_400
        case .ghz5: 5_150
        case .ghz6: 5_925
        case .ghz60: 57_000
        }
    }

    var spectrumUpperMHz: Double {
        switch self {
        case .ghz2_4: 2_483.5
        case .ghz5: 5_895
        case .ghz6: 7_125
        case .ghz60: 71_000
        }
    }

    var supportedWidths: [WiFiChannelWidth] {
        switch self {
        case .ghz2_4: [.mhz20, .mhz40]
        case .ghz5: [.mhz20, .mhz40, .mhz80, .mhz160]
        case .ghz6: [.mhz20, .mhz40, .mhz80, .mhz160, .mhz320]
        case .ghz60: [.mhz2160]
        }
    }

    var defaultWidth: WiFiChannelWidth {
        self == .ghz60 ? .mhz2160 : .mhz20
    }

    var primaryChannelNumbers: [Int] {
        switch self {
        case .ghz2_4:
            Array(1...14)
        case .ghz5:
            Array(stride(from: 36, through: 64, by: 4))
                + Array(stride(from: 100, through: 144, by: 4))
                + Array(stride(from: 149, through: 177, by: 4))
        case .ghz6:
            Array(stride(from: 1, through: 233, by: 4))
        case .ghz60:
            Array(1...6)
        }
    }

    var formula: String {
        switch self {
        case .ghz2_4:
            "CH 1–13：2407 + 5 × N MHz；CH 14：2484 MHz"
        case .ghz5:
            "中心频率 = 5000 + 5 × 信道号 MHz"
        case .ghz6:
            "中心频率 = 5950 + 5 × 信道号 MHz"
        case .ghz60:
            "中心频率 = 58320 + 2160 × (信道号 − 1) MHz"
        }
    }

    func centerFrequencyMHz(forChannel channel: Int) -> Double? {
        switch self {
        case .ghz2_4:
            if (1...13).contains(channel) {
                return 2_407 + 5 * Double(channel)
            }
            return channel == 14 ? 2_484 : nil
        case .ghz5:
            guard (32...196).contains(channel) else { return nil }
            return 5_000 + 5 * Double(channel)
        case .ghz6:
            guard channel >= 1, channel <= 233, channel.isMultiple(of: 2) == false else {
                return nil
            }
            return 5_950 + 5 * Double(channel)
        case .ghz60:
            guard (1...6).contains(channel) else { return nil }
            return 58_320 + 2_160 * Double(channel - 1)
        }
    }
}

enum WiFiChannelWidth: Int, CaseIterable, Identifiable, Sendable {
    case mhz20 = 20
    case mhz40 = 40
    case mhz80 = 80
    case mhz160 = 160
    case mhz320 = 320
    case mhz2160 = 2_160

    var id: Int { rawValue }

    var title: String {
        self == .mhz2160 ? "2.16 GHz" : "\(rawValue) MHz"
    }

    var compactTitle: String {
        self == .mhz2160 ? "2.16G" : "\(rawValue)M"
    }

    var generationNote: String {
        switch self {
        case .mhz20:
            "802.11a/b/g/n/ac/ax/be"
        case .mhz40:
            "Wi-Fi 4 及以上"
        case .mhz80:
            "Wi-Fi 5 及以上"
        case .mhz160:
            "802.11ac Wave 2 / ax / be"
        case .mhz320:
            "Wi-Fi 7 / 802.11be"
        case .mhz2160:
            "802.11ad / ay"
        }
    }
}

enum WiFiRegulatoryDomain: String, CaseIterable, Identifiable, Sendable {
    case global
    case china
    case unitedStates
    case europe
    case japan

    var id: String { rawValue }

    var title: String {
        switch self {
        case .global: "全球标准"
        case .china: "中国"
        case .unitedStates: "美国"
        case .europe: "欧洲"
        case .japan: "日本"
        }
    }

    var shortTitle: String {
        switch self {
        case .global: "ALL"
        case .china: "CN"
        case .unitedStates: "US"
        case .europe: "EU"
        case .japan: "JP"
        }
    }

    var disclaimer: String {
        switch self {
        case .global:
            "展示 IEEE 标准信道全集，不代表任何国家或地区均可合法发射。"
        case .china:
            "按常见 WLAN 频率规划预置；设备仍需通过 SRRC，并以现行工信部规定为准。"
        case .unitedStates:
            "按常见 FCC 频段规划预置；DFS、AFC、室内限制和功率等级仍需逐项确认。"
        case .europe:
            "按常见 ETSI 频段规划预置；DFS、SRD、室内限制和成员国差异仍需确认。"
        case .japan:
            "按常见 MIC 频段规划预置；2.4 GHz CH14、DFS 和 6 GHz 条件需逐项确认。"
        }
    }

    func allows(primaryChannel channel: Int, in band: WiFiBand) -> Bool {
        guard band.primaryChannelNumbers.contains(channel) else { return false }

        switch (self, band) {
        case (.global, _):
            return true
        case (.china, .ghz2_4):
            return (1...13).contains(channel)
        case (.unitedStates, .ghz2_4):
            return (1...11).contains(channel)
        case (.europe, .ghz2_4):
            return (1...13).contains(channel)
        case (.japan, .ghz2_4):
            return (1...14).contains(channel)
        case (.china, .ghz5):
            return (36...64).contains(channel) || (149...165).contains(channel)
        case (.unitedStates, .ghz5), (.europe, .ghz5), (.japan, .ghz5):
            return (36...64).contains(channel)
                || (100...144).contains(channel)
                || (149...165).contains(channel)
        case (.china, .ghz6):
            return (97...233).contains(channel)
        case (.unitedStates, .ghz6), (.japan, .ghz6):
            return (1...233).contains(channel)
        case (.europe, .ghz6):
            return (1...93).contains(channel)
        case (_, .ghz60):
            return (1...6).contains(channel)
        }
    }
}

enum WiFiInputMode: String, CaseIterable, Identifiable, Sendable {
    case channel
    case frequency

    var id: String { rawValue }

    var title: String {
        switch self {
        case .channel: "信道号"
        case .frequency: "中心 MHz"
        }
    }
}

enum WiFiChannelRole: String, Sendable {
    case primary20
    case center40
    case center80
    case center160
    case center320
    case center2160

    var title: String {
        switch self {
        case .primary20: "20 MHz 主信道"
        case .center40: "40 MHz 中心信道"
        case .center80: "80 MHz 中心信道"
        case .center160: "160 MHz 中心信道"
        case .center320: "320 MHz 中心信道"
        case .center2160: "2.16 GHz 信道"
        }
    }
}

struct WiFiChannel: Identifiable, Hashable, Sendable {
    let band: WiFiBand
    let number: Int
    let centerFrequencyMHz: Double

    var id: String { "\(band.rawValue).\(number)" }

    init?(band: WiFiBand, number: Int) {
        guard let frequency = band.centerFrequencyMHz(forChannel: number) else {
            return nil
        }
        self.band = band
        self.number = number
        self.centerFrequencyMHz = frequency
    }

    var lowerFrequencyMHz: Double {
        centerFrequencyMHz - (band == .ghz60 ? 1_080 : 10)
    }

    var upperFrequencyMHz: Double {
        centerFrequencyMHz + (band == .ghz60 ? 1_080 : 10)
    }

    var isPrimary20: Bool {
        band.primaryChannelNumbers.contains(number)
    }

    var requiresDFS: Bool {
        guard band == .ghz5, isPrimary20 else { return false }
        return (52...64).contains(number) || (100...144).contains(number)
    }

    var isPreferredScanningChannel: Bool {
        band == .ghz6 && isPrimary20 && number % 16 == 5
    }

    var isLegacyOnly: Bool {
        band == .ghz2_4 && number == 14
    }

    var isRegionalExtension: Bool {
        band == .ghz5 && (169...177).contains(number)
    }

    var note: String? {
        if isLegacyOnly {
            return "日本专用，通常仅 802.11b；不能用于 40 MHz。"
        }
        if requiresDFS {
            return "通常需要 DFS/雷达检测；不同地区的气象雷达与室外条件不同。"
        }
        if isRegionalExtension {
            return "地区扩展信道，并非所有法规域开放。"
        }
        if isPreferredScanningChannel {
            return "6 GHz PSC：Wi-Fi 6E 设备发现 80 MHz 宽信道的常用扫描锚点。"
        }
        if band == .ghz6 {
            return "6 GHz 室外标准功率通常涉及 AFC；低功率室内规则另行适用。"
        }
        return nil
    }
}

struct WiFiChannelConversion: Hashable, Sendable {
    let inputMode: WiFiInputMode
    let requestedValue: String
    let channel: WiFiChannel
    let requestedFrequencyMHz: Double?
    let snapErrorMHz: Double
    let role: WiFiChannelRole
    let overlappingPrimaryChannels: [WiFiChannel]
}

struct WiFiWideChannelPlan: Identifiable, Hashable, Sendable {
    let band: WiFiBand
    let width: WiFiChannelWidth
    let centerChannelNumber: Int?
    let centerFrequencyMHz: Double
    let memberChannels: [WiFiChannel]

    var id: String {
        [
            band.rawValue,
            String(width.rawValue),
            centerChannelNumber.map(String.init) ?? String(centerFrequencyMHz)
        ].joined(separator: ".")
    }

    var occupiedLowerMHz: Double {
        centerFrequencyMHz - Double(width.rawValue) / 2
    }

    var occupiedUpperMHz: Double {
        centerFrequencyMHz + Double(width.rawValue) / 2
    }

    var requiresDFS: Bool {
        memberChannels.contains { $0.requiresDFS }
    }

    var containsPreferredScanningChannel: Bool {
        memberChannels.contains(where: \.isPreferredScanningChannel)
    }

    var primaryChannelNumbers: [Int] {
        memberChannels.map(\.number)
    }
}

enum WiFiChannelError: LocalizedError, Equatable {
    case emptyInput
    case invalidChannel
    case invalidFrequency
    case channelNotStandard(channel: Int, band: String)
    case channelNotAvailable(channel: Int, region: String)
    case frequencyNotCovered(frequencyMHz: Double)
    case widthNotSupported(band: String, width: String)
    case primaryChannelRequired

    var errorDescription: String? {
        switch self {
        case .emptyInput:
            "请输入信道号或中心频率"
        case .invalidChannel:
            "信道号必须是整数"
        case .invalidFrequency:
            "频率格式不正确，请使用 MHz，例如 5210"
        case let .channelNotStandard(channel, band):
            "\(band) 没有标准中心信道 \(channel)"
        case let .channelNotAvailable(channel, region):
            "\(region) 当前规划不包含 Wi‑Fi 信道 \(channel)"
        case let .frequencyNotCovered(frequencyMHz):
            "\(ChannelFormatting.frequency(frequencyMHz)) 不在当前法规域可用的 20 MHz 主信道内"
        case let .widthNotSupported(band, width):
            "\(band) 不支持 \(width) 宽带规划"
        case .primaryChannelRequired:
            "宽带规划需要输入 20 MHz 主信道号，例如 5 GHz CH36 或 6 GHz CH1"
        }
    }
}
