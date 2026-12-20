import Foundation

enum RadioAccessTechnology: String, Codable, CaseIterable, Identifiable, Sendable {
    case nr = "NR"
    case nrNTN = "NR_NTN"
    case nbIoTNTN = "NB_IOT_NTN"
    case lte = "LTE"
    case utra = "UTRA"
    case geran = "GERAN"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nr: "NR (Sub6 / mmWave)"
        case .nrNTN: "NR NTN（卫星）"
        case .nbIoTNTN: "NB-IoT NTN（卫星）"
        case .lte: "LTE"
        case .utra: "WCDMA / TD-SCDMA"
        case .geran: "GSM / EDGE"
        }
    }

    var shortTitle: String {
        switch self {
        case .nr: "NR"
        case .nrNTN: "NR NTN"
        case .nbIoTNTN: "NB-IoT NTN"
        case .lte: "LTE"
        case .utra: "WCDMA"
        case .geran: "GSM"
        }
    }

    var familyTitle: String {
        switch self {
        case .nr: "Sub6 / mmWave"
        case .nrNTN: "FR1 / FR2 卫星"
        case .nbIoTNTN: "E-UTRA 卫星"
        case .lte: "E-UTRA"
        case .utra: "UTRA FDD / TDD"
        case .geran: "GERAN"
        }
    }

    var usesNRSubcarrierSpacing: Bool {
        self == .nr || self == .nrNTN
    }

    var supportsNRBandFilter: Bool {
        self == .nr || self == .nrNTN
    }
}

enum NRBandGroup: String, CaseIterable, Identifiable {
    case all
    case sub6
    case mmWave

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "全部"
        case .sub6: "Sub6 · FR1"
        case .mmWave: "mmWave · FR2"
        }
    }

    func title(for rat: RadioAccessTechnology) -> String {
        guard rat == .nrNTN else { return title }
        return switch self {
        case .all: "全部"
        case .sub6: "FR1-NTN"
        case .mmWave: "FR2-NTN"
        }
    }

    func includes(_ band: Band) -> Bool {
        if band.rat == .nrNTN {
            let bandName = band.id.split(separator: ".").last.map(String.init) ?? ""
            let fr2NTNBands: Set<String> = [
                "n508", "n509", "n510", "n511", "n512"
            ]
            switch self {
            case .all:
                return true
            case .sub6:
                return fr2NTNBands.contains(bandName) == false
            case .mmWave:
                return fr2NTNBands.contains(bandName)
            }
        }

        return switch self {
        case .all:
            true
        case .sub6:
            band.frequencyRanges.allSatisfy { $0.upperMHz < 24_250 }
        case .mmWave:
            band.frequencyRanges.contains { $0.lowerMHz >= 24_250 }
        }
    }
}

enum DuplexMode: String, Codable, Sendable {
    case fdd = "fdd"
    case tdd = "tdd"
    case sdl = "sdl"
    case sul = "sul"
    case variable = "variable"

    var title: String {
        switch self {
        case .fdd: "FDD"
        case .tdd: "TDD"
        case .sdl: "SDL"
        case .sul: "SUL"
        case .variable: "动态双工"
        }
    }

    var subtitle: String {
        switch self {
        case .fdd: "上下行分开"
        case .tdd: "时分双工"
        case .sdl: "仅下行"
        case .sul: "补充上行"
        case .variable: "双工间隔可变"
        }
    }
}

enum LinkDirection: String, Codable, CaseIterable, Identifiable, Sendable {
    case uplink
    case downlink
    case uplinkDownlink

    var id: String { rawValue }

    var title: String {
        switch self {
        case .uplink: "上行"
        case .downlink: "下行"
        case .uplinkDownlink: "上下行"
        }
    }

    var shortTitle: String {
        switch self {
        case .uplink: "TX"
        case .downlink: "RX"
        case .uplinkDownlink: "TDD"
        }
    }
}

enum ReviewStatus: String, Codable, Sendable {
    case draft
    case reviewed
    case published

    var title: String {
        switch self {
        case .draft: "待复核"
        case .reviewed: "已复核"
        case .published: "已发布"
        }
    }
}

struct FrequencyBandRange: Codable, Hashable, Sendable {
    let direction: LinkDirection
    let lowerMHz: Double
    let upperMHz: Double
}

struct ChannelRange: Codable, Hashable, Sendable {
    let direction: LinkDirection
    let lower: Int64
    let upper: Int64
}

enum ChannelPlanKind: String, Codable, Sendable {
    case nrGlobal
    case lteFormula
    case linear
    case frequencyOnly
}

struct ChannelPlan: Codable, Hashable, Sendable {
    let kind: ChannelPlanKind
    let uplinkOffset: Int64?
    let downlinkOffset: Int64?
    let referenceChannel: Int64?
    let rasterMHz: Double?
    let uplinkReferenceMHz: Double?
    let downlinkReferenceMHz: Double?

    init(
        kind: ChannelPlanKind,
        uplinkOffset: Int64? = nil,
        downlinkOffset: Int64? = nil,
        referenceChannel: Int64? = nil,
        rasterMHz: Double? = nil,
        uplinkReferenceMHz: Double? = nil,
        downlinkReferenceMHz: Double? = nil
    ) {
        self.kind = kind
        self.uplinkOffset = uplinkOffset
        self.downlinkOffset = downlinkOffset
        self.referenceChannel = referenceChannel
        self.rasterMHz = rasterMHz
        self.uplinkReferenceMHz = uplinkReferenceMHz
        self.downlinkReferenceMHz = downlinkReferenceMHz
    }

    func offset(for direction: LinkDirection) -> Int64? {
        switch direction {
        case .uplink:
            uplinkOffset
        case .downlink:
            downlinkOffset
        case .uplinkDownlink:
            downlinkOffset ?? uplinkOffset
        }
    }

    func referenceFrequencyMHz(for direction: LinkDirection) -> Double? {
        switch direction {
        case .uplink:
            uplinkReferenceMHz
        case .downlink:
            downlinkReferenceMHz
        case .uplinkDownlink:
            downlinkReferenceMHz ?? uplinkReferenceMHz
        }
    }
}

struct SourceReference: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let specification: String
    let version: String
    let release: String?
    let clause: String
    let table: String?
    let anchorText: String?
    let pageIndexHint: Int?
    let checkedAt: String?
    let sourceURL: String?

    init(
        id: String,
        specification: String,
        version: String,
        release: String?,
        clause: String,
        table: String?,
        anchorText: String?,
        pageIndexHint: Int?,
        checkedAt: String?,
        sourceURL: String? = nil
    ) {
        self.id = id
        self.specification = specification
        self.version = version
        self.release = release
        self.clause = clause
        self.table = table
        self.anchorText = anchorText
        self.pageIndexHint = pageIndexHint
        self.checkedAt = checkedAt
        self.sourceURL = sourceURL
    }
}

struct Band: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let rat: RadioAccessTechnology
    let displayName: String
    let aliases: [String]
    let duplexMode: DuplexMode
    let frequencyRanges: [FrequencyBandRange]
    let channelRanges: [ChannelRange]
    let channelPlan: ChannelPlan
    let bandwidthsMHz: [Double]
    let reviewStatus: ReviewStatus
    let notes: String?
    let sources: [SourceReference]
    let pairingOffsetMHz: Double?

    init(
        id: String,
        rat: RadioAccessTechnology,
        displayName: String,
        aliases: [String],
        duplexMode: DuplexMode,
        frequencyRanges: [FrequencyBandRange],
        channelRanges: [ChannelRange],
        channelPlan: ChannelPlan,
        bandwidthsMHz: [Double],
        reviewStatus: ReviewStatus,
        notes: String?,
        sources: [SourceReference],
        pairingOffsetMHz: Double? = nil
    ) {
        self.id = id
        self.rat = rat
        self.displayName = displayName
        self.aliases = aliases
        self.duplexMode = duplexMode
        self.frequencyRanges = frequencyRanges
        self.channelRanges = channelRanges
        self.channelPlan = channelPlan
        self.bandwidthsMHz = bandwidthsMHz
        self.reviewStatus = reviewStatus
        self.notes = notes
        self.sources = sources
        self.pairingOffsetMHz = pairingOffsetMHz
    }

    var directions: [LinkDirection] {
        switch duplexMode {
        case .tdd:
            return [.uplink, .downlink]
        case .sul:
            return [.uplink]
        case .sdl:
            return [.downlink]
        case .fdd, .variable:
            var values: [LinkDirection] = []
            if frequencyRanges.contains(where: { $0.direction == .uplink }) {
                values.append(.uplink)
            }
            if frequencyRanges.contains(where: { $0.direction == .downlink }) {
                values.append(.downlink)
            }
            return values
        }
    }

    var availableInputDirections: [LinkDirection] {
        switch duplexMode {
        case .tdd:
            return [.uplinkDownlink]
        case .sul:
            return [.uplink]
        case .sdl:
            return [.downlink]
        case .fdd, .variable:
            return directions
        }
    }

    var combinedFrequencyRange: ClosedRange<Double>? {
        let lower = frequencyRanges.map(\.lowerMHz).min()
        let upper = frequencyRanges.map(\.upperMHz).max()
        guard let lower, let upper, lower < upper else { return nil }
        return lower...upper
    }

    func frequencyRange(for direction: LinkDirection) -> FrequencyBandRange? {
        if duplexMode == .tdd {
            return frequencyRanges.first { $0.direction == .uplinkDownlink }
        }
        return frequencyRanges.first { $0.direction == direction }
    }

    func channelRange(for direction: LinkDirection) -> ChannelRange? {
        if duplexMode == .tdd {
            return channelRanges.first { $0.direction == .uplinkDownlink }
        }
        return channelRanges.first { $0.direction == direction }
    }

    var hasChannelPlan: Bool {
        channelPlan.kind != .frequencyOnly
    }
}

enum TestCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case transmitter
    case receiver
    case performance
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .transmitter: "发射机"
        case .receiver: "接收机"
        case .performance: "性能"
        case .other: "其他"
        }
    }
}

struct TestCondition: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let name: String
    let value: String
}

struct TestRequirement: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let metric: String
    let comparison: String
    let value: Double?
    let unit: String?
    let note: String?
    let displayValue: String?

    var displayText: String {
        if let displayValue, displayValue.isEmpty == false {
            return displayValue
        }
        guard let value else {
            return comparison.contains("按") ? comparison : "门限待复核"
        }
        guard let unit else { return "\(comparison) \(value.formatted())" }
        return "\(comparison) \(value.formatted()) \(unit)"
    }
}

struct TestProfile: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let applicableBandIDs: [String]
    let conditions: [TestCondition]
    let requirements: [TestRequirement]
    let note: String?

    func applies(to bandID: String) -> Bool {
        applicableBandIDs.isEmpty || applicableBandIDs.contains(bandID)
    }
}

struct TestItem: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let rat: RadioAccessTechnology
    let category: TestCategory
    let title: String
    let summary: String
    let applicableBandIDs: [String]
    let conditions: [TestCondition]
    let requirements: [TestRequirement]
    let sources: [SourceReference]
    let reviewStatus: ReviewStatus
    let updatedAt: String?
    let profiles: [TestProfile]

    init(
        id: String,
        rat: RadioAccessTechnology,
        category: TestCategory,
        title: String,
        summary: String,
        applicableBandIDs: [String],
        conditions: [TestCondition],
        requirements: [TestRequirement],
        sources: [SourceReference],
        reviewStatus: ReviewStatus,
        updatedAt: String?,
        profiles: [TestProfile] = []
    ) {
        self.id = id
        self.rat = rat
        self.category = category
        self.title = title
        self.summary = summary
        self.applicableBandIDs = applicableBandIDs
        self.conditions = conditions
        self.requirements = requirements
        self.sources = sources
        self.reviewStatus = reviewStatus
        self.updatedAt = updatedAt
        self.profiles = profiles
    }

    func applies(to bandID: String) -> Bool {
        applicableBandIDs.isEmpty || applicableBandIDs.contains(bandID)
    }

    func profiles(for bandID: String) -> [TestProfile] {
        profiles.filter { $0.applies(to: bandID) }
    }
}

struct DataManifest: Codable, Hashable, Sendable {
    let schemaVersion: Int
    let dataRelease: String
    let releasedAt: String
    let reviewStatus: ReviewStatus
    let disclaimer: String

    var releaseShortTitle: String {
        dataRelease
            .split(separator: "-")
            .first
            .map(String.init) ?? dataRelease
    }
}

struct Catalog: Codable, Hashable, Sendable {
    let manifest: DataManifest
    let bands: [Band]
    let tests: [TestItem]

    static let empty = Catalog(
        manifest: DataManifest(
            schemaVersion: 1,
            dataRelease: "unavailable",
            releasedAt: "",
            reviewStatus: .draft,
            disclaimer: "数据未加载"
        ),
        bands: [],
        tests: []
    )
}

enum ChannelQueryError: LocalizedError, Equatable {
    case emptyInput
    case invalidChannel
    case invalidFrequency
    case unsupportedBand
    case bandwidthNotSupported(bandID: String, bandwidthMHz: Double)
    case bandwidthCannotFit(bandID: String, bandwidthMHz: Double)
    case channelOutOfRange(channel: Int64, lower: Int64, upper: Int64)
    case frequencyOutOfRange(frequency: Double, lower: Double, upper: Double)
    case missingChannelPlan
    case channelNotDefined

    var errorDescription: String? {
        switch self {
        case .emptyInput:
            "请输入信道号或频率"
        case .invalidChannel:
            "信道号必须是整数"
        case .invalidFrequency:
            "频率格式不正确，请使用 MHz，例如 3500.5"
        case .unsupportedBand:
            "当前频段缺少计算规则"
        case let .bandwidthNotSupported(bandID, bandwidthMHz):
            "\(bandID) 不支持 \(bandwidthMHz.formatted()) MHz 信道带宽"
        case let .bandwidthCannotFit(bandID, bandwidthMHz):
            "\(bandID) 内无法放置完整的 \(bandwidthMHz.formatted()) MHz 信道"
        case let .channelOutOfRange(channel, lower, upper):
            "信道 \(channel) 超出范围 \(lower)–\(upper)"
        case let .frequencyOutOfRange(frequency, lower, upper):
            "频率 \(frequency.formatted()) MHz 超出范围 \(lower.formatted())–\(upper.formatted()) MHz"
        case .missingChannelPlan:
            "当前频段缺少信道偏移配置"
        case .channelNotDefined:
            "该频段使用动态 ARFCN 映射，只能查看频段范围；请由网络配置确定实际信道"
        }
    }
}

