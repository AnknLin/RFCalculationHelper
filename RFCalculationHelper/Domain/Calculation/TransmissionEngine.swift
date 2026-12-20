import Foundation

enum ModulationScheme: String, CaseIterable, Identifiable, Sendable {
    case qpsk = "QPSK"
    case qam16 = "16QAM"
    case qam64 = "64QAM"
    case qam256 = "256QAM"
    case qam1024 = "1024QAM"

    var id: String { rawValue }

    var order: Int {
        switch self {
        case .qpsk: 2
        case .qam16: 4
        case .qam64: 6
        case .qam256: 8
        case .qam1024: 10
        }
    }
}

enum MCSTableKind: String, CaseIterable, Identifiable, Sendable {
    case nr64
    case nr256
    case lte64
    case lte256

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nr64: "NR 64QAM"
        case .nr256: "NR 256QAM"
        case .lte64: "LTE 64QAM"
        case .lte256: "LTE 256QAM"
        }
    }

    var detail: String {
        switch self {
        case .nr64: "PDSCH Table 1"
        case .nr256: "PDSCH Table 2"
        case .lte64: "PDSCH Table 1"
        case .lte256: "PDSCH Table 1A"
        }
    }

    var source: String {
        switch self {
        case .nr64, .nr256:
            "3GPP TS 38.214 · 5.1.3.1"
        case .lte64, .lte256:
            "3GPP TS 36.213 · 7.1.7.1"
        }
    }

    var maxIndex: Int {
        switch self {
        case .nr64, .lte64: 28
        case .nr256, .lte256: 27
        }
    }

    var modulations: [ModulationScheme] {
        switch self {
        case .nr64, .lte64:
            [.qpsk, .qam16, .qam64]
        case .nr256, .lte256:
            [.qpsk, .qam16, .qam64, .qam256]
        }
    }

    func modulation(for index: Int) -> ModulationScheme? {
        guard (0...maxIndex).contains(index) else { return nil }

        switch self {
        case .nr64, .lte64:
            switch index {
            case 0...9: return .qpsk
            case 10...16: return .qam16
            case 17...28: return .qam64
            default: return nil
            }
        case .nr256:
            switch index {
            case 0...4: return .qpsk
            case 5...10: return .qam16
            case 11...19: return .qam64
            case 20...27: return .qam256
            default: return nil
            }
        case .lte256:
            switch index {
            case 0...4: return .qpsk
            case 5...10: return .qam16
            case 11...19: return .qam64
            case 20...27: return .qam256
            default: return nil
            }
        }
    }

    func firstIndex(for modulation: ModulationScheme) -> Int? {
        switch self {
        case .nr64, .lte64:
            switch modulation {
            case .qpsk: return 0
            case .qam16: return 10
            case .qam64: return 17
            case .qam256, .qam1024: return nil
            }
        case .nr256, .lte256:
            switch modulation {
            case .qpsk: return 0
            case .qam16: return 5
            case .qam64: return 11
            case .qam256: return 20
            case .qam1024: return nil
            }
        }
    }

    static func tables(for rat: RadioAccessTechnology) -> [MCSTableKind] {
        switch rat {
        case .nr, .nrNTN:
            [.nr64, .nr256]
        case .lte:
            [.lte64, .lte256]
        case .nbIoTNTN, .utra, .geran:
            []
        }
    }
}

enum SpectrumModeKind: String, Hashable, Sendable {
    case singleCarrier
    case contiguousAggregation
}

struct SpectrumMode: Identifiable, Hashable, Sendable {
    let id: String
    let kind: SpectrumModeKind
    let classLetter: String
    let configurationName: String
    let componentCarrierCount: Int
    let aggregatedBandwidthMHz: Double?
    let source: String

    var isSegmented: Bool {
        kind == .contiguousAggregation
    }

    var title: String {
        switch kind {
        case .singleCarrier:
            "\(classLetter) · 单载波（不分段）"
        case .contiguousAggregation:
            configurationName
        }
    }

    var detail: String {
        switch kind {
        case .singleCarrier:
            return "1 CC · 独立载波"
        case .contiguousAggregation:
            let bandwidth = aggregatedBandwidthMHz?.formatted() ?? "—"
            return "\(componentCarrierCount) CC · 聚合 ≤ \(bandwidth) MHz"
        }
    }
}

struct CarrierBandwidthWindow: Hashable, Sendable {
    let bandwidthMHz: Double
    let frequencyLowerMHz: Double
    let frequencyUpperMHz: Double
    let lowerChannel: Int64?
    let middleChannel: Int64?
    let upperChannel: Int64?

    var centerFrequencyMHz: Double {
        (frequencyLowerMHz + frequencyUpperMHz) / 2
    }

    var channelRangeText: String {
        guard let lowerChannel, let upperChannel else {
            return "动态频率"
        }
        return "\(lowerChannel)–\(upperChannel)"
    }

    var frequencyRangeText: String {
        ChannelFormatting.frequencyRange(
            lowerMHz: frequencyLowerMHz,
            upperMHz: frequencyUpperMHz
        )
    }
}

struct TransmissionConfigurationEngine: Sendable {
    private struct AggregationClassSpec {
        let letter: String
        let componentCarrierCount: Int
        let maximumAggregatedBandwidthMHz: Double
    }

    private static let nrResourceBlocksBySCS: [Int: [Double: Int]] = [
        15: [
            3: 15, 5: 25, 7: 35, 10: 52, 15: 79, 20: 106,
            25: 133, 30: 160, 35: 188, 40: 216, 45: 242, 50: 270
        ],
        30: [
            5: 11, 10: 24, 15: 38, 20: 51, 25: 65, 30: 78,
            35: 92, 40: 106, 45: 119, 50: 133, 60: 162,
            70: 189, 80: 217, 90: 245, 100: 273
        ],
        60: [
            10: 11, 15: 18, 20: 24, 25: 31, 30: 38, 35: 44,
            40: 51, 45: 58, 50: 65, 60: 79, 70: 93, 80: 107,
            90: 121, 100: 135, 200: 264
        ],
        120: [
            50: 32, 100: 66, 200: 132, 400: 264
        ],
        480: [
            400: 66, 800: 124, 1600: 248
        ],
        960: [
            400: 33, 800: 62, 1600: 124, 2000: 148
        ]
    ]

    private static let lteResourceBlocks: [Double: Int] = [
        1.4: 6,
        3: 15,
        5: 25,
        10: 50,
        15: 75,
        20: 100
    ]

    // TS 38.101-1 Table 5.3.5-1: FR1 bands with at least one 60 kHz configuration.
    private static let nrBandsSupporting60KHzSCS: Set<String> = [
        "NR.n1", "NR.n2", "NR.n3", "NR.n7", "NR.n25", "NR.n34",
        "NR.n38", "NR.n39", "NR.n40", "NR.n41", "NR.n46", "NR.n47",
        "NR.n48", "NR.n50", "NR.n65", "NR.n66", "NR.n70", "NR.n74",
        "NR.n75", "NR.n77", "NR.n78", "NR.n79", "NR.n80", "NR.n84",
        "NR.n86", "NR.n90", "NR.n95", "NR.n96", "NR.n97", "NR.n98",
        "NR.n102", "NR.n104"
    ]

    // TS 38.101-5 Tables 5.3.5-1 and 5.3.5-2.
    private static let nrNTNSCSBandwidths: [String: [Int: [Double]]] = [
        "NR.NTN.n256": [
            15: [3, 5, 10, 15, 20],
            30: [10, 15, 20],
            60: [10, 15, 20]
        ],
        "NR.NTN.n255": [
            15: [3, 5, 10, 15, 20],
            30: [10, 15, 20],
            60: [10, 15, 20]
        ],
        "NR.NTN.n254": [
            15: [3, 5, 10, 15],
            30: [10, 15],
            60: [10, 15]
        ],
        "NR.NTN.n253": [
            15: [3, 5]
        ],
        "NR.NTN.n252": [
            15: [3, 5, 10, 15, 20],
            30: [10, 15, 20],
            60: [10, 15, 20]
        ],
        "NR.NTN.n251": [
            15: [3, 5, 10, 15, 20],
            30: [10, 15, 20],
            60: [10, 15, 20]
        ],
        "NR.NTN.n250": [
            15: [3, 5, 10, 15, 20],
            30: [10, 15, 20],
            60: [10, 15, 20]
        ],
        "NR.NTN.n248": [
            15: [10, 15, 25, 35, 50],
            30: [10, 20, 25, 35, 50, 70, 100]
        ],
        "NR.NTN.n247": [
            15: [10, 15, 25, 35, 50],
            30: [10, 20, 25, 35, 50, 70, 100]
        ],
        "NR.NTN.n512": [
            60: [50, 100, 200],
            120: [50, 100, 200, 400]
        ],
        "NR.NTN.n511": [
            60: [50, 100, 200],
            120: [50, 100, 200, 400]
        ],
        "NR.NTN.n510": [
            60: [50, 100, 200],
            120: [50, 100, 200, 400]
        ],
        "NR.NTN.n509": [
            120: [50, 100, 200, 400]
        ],
        "NR.NTN.n508": [
            120: [50, 100, 200, 400]
        ]
    ]

    private static let lteAggregationClasses: [String: [AggregationClassSpec]] = [
        "LTE.B40": [
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 40),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 60),
            .init(letter: "E", componentCarrierCount: 4, maximumAggregatedBandwidthMHz: 80),
            .init(letter: "F", componentCarrierCount: 5, maximumAggregatedBandwidthMHz: 100)
        ],
        "LTE.B41": [
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 40),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 60),
            .init(letter: "E", componentCarrierCount: 4, maximumAggregatedBandwidthMHz: 80),
            .init(letter: "F", componentCarrierCount: 5, maximumAggregatedBandwidthMHz: 100)
        ],
        "LTE.B42": [
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 40),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 60),
            .init(letter: "E", componentCarrierCount: 4, maximumAggregatedBandwidthMHz: 80),
            .init(letter: "F", componentCarrierCount: 5, maximumAggregatedBandwidthMHz: 100)
        ],
        "LTE.B43": [
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 40)
        ],
        "LTE.B46": [
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 40),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 60),
            .init(letter: "E", componentCarrierCount: 4, maximumAggregatedBandwidthMHz: 80)
        ],
        "LTE.B48": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 20),
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 40),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 60),
            .init(letter: "E", componentCarrierCount: 4, maximumAggregatedBandwidthMHz: 80),
            .init(letter: "F", componentCarrierCount: 5, maximumAggregatedBandwidthMHz: 100)
        ],
        "LTE.B66": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 20),
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 40),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 60)
        ]
    ]

    private static let nrAggregationClasses: [String: [AggregationClassSpec]] = [
        "NR.n40": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 100)
        ],
        "NR.n41": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 100),
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 190)
        ],
        "NR.n46": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 100),
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 160),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 240)
        ],
        "NR.n48": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 100),
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 140)
        ],
        "NR.n66": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 50)
        ],
        "NR.n71": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 35)
        ],
        "NR.n77": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 100),
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 200),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 300)
        ],
        "NR.n78": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 70),
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 200),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 300)
        ],
        "NR.n79": [
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 200),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 300)
        ],
        "NR.n96": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 100),
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 160),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 240),
            .init(letter: "E", componentCarrierCount: 4, maximumAggregatedBandwidthMHz: 320)
        ],
        "NR.n102": [
            .init(letter: "B", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 100),
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 160),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 240),
            .init(letter: "E", componentCarrierCount: 4, maximumAggregatedBandwidthMHz: 320)
        ],
        "NR.n104": [
            .init(letter: "C", componentCarrierCount: 2, maximumAggregatedBandwidthMHz: 200),
            .init(letter: "D", componentCarrierCount: 3, maximumAggregatedBandwidthMHz: 300)
        ]
    ]

    func spectrumModes(for band: Band) -> [SpectrumMode] {
        let bandNumber = band.id
            .split(separator: ".")
            .last?
            .filter(\.isNumber) ?? ""

        if band.rat == .nbIoTNTN {
            return [
                SpectrumMode(
                    id: "\(band.id).single",
                    kind: .singleCarrier,
                    classLetter: "A",
                    configurationName: "NB-IoT 200 kHz",
                    componentCarrierCount: 1,
                    aggregatedBandwidthMHz: nil,
                    source: "TS 36.102 · 5.3B / 5.4B"
                )
            ]
        }

        let usesNRBand = band.rat.usesNRSubcarrierSpacing
        let singleConfigurationName = usesNRBand
            ? "n\(bandNumber)A"
            : "B\(bandNumber)A"
        let singleSource: String
        switch band.rat {
        case .nr:
            singleSource = "TS 38.101-1 · 5.3 / 5.5A.1-1"
        case .nrNTN:
            singleSource = "TS 38.101-5 · 5.2 / 5.3.5"
        case .lte:
            singleSource = "TS 36.101 · 5.6 / 5.6A.1-1"
        case .nbIoTNTN:
            singleSource = "TS 36.102 · 5.3B / 5.4B"
        case .utra, .geran:
            singleSource = "TS 36.101 · 5.6 / 5.6A.1-1"
        }
        let single = SpectrumMode(
            id: "\(band.id).single",
            kind: .singleCarrier,
            classLetter: "A",
            configurationName: singleConfigurationName,
            componentCarrierCount: 1,
            aggregatedBandwidthMHz: nil,
            source: singleSource
        )

        let specs: [AggregationClassSpec]
        let configurationPrefix: String
        switch band.rat {
        case .nr:
            specs = Self.nrAggregationClasses[band.id] ?? []
            configurationPrefix = "CA_n\(bandNumber)"
        case .nrNTN:
            specs = []
            configurationPrefix = "CA_n\(bandNumber)"
        case .lte:
            specs = Self.lteAggregationClasses[band.id] ?? []
            configurationPrefix = "CA_\(bandNumber)"
        case .nbIoTNTN, .utra, .geran:
            specs = []
            configurationPrefix = "CA_\(bandNumber)"
        }

        let aggregated = specs.map { spec in
            SpectrumMode(
                id: "\(band.id).\(spec.letter)",
                kind: .contiguousAggregation,
                classLetter: spec.letter,
                configurationName: "\(configurationPrefix)\(spec.letter)",
                componentCarrierCount: spec.componentCarrierCount,
                aggregatedBandwidthMHz: spec.maximumAggregatedBandwidthMHz,
                source: band.rat == .nr
                    ? "TS 38.101-1 · 5.5A.1-1"
                    : band.rat == .nrNTN
                        ? "TS 38.101-5 · 5.2 / 5.3.5"
                        : "TS 36.101 · 5.6A.1-1"
            )
        }
        return [single] + aggregated
    }

    func subcarrierSpacings(for band: Band, bandwidthMHz: Double) -> [Int] {
        if band.rat == .nrNTN {
            guard let spacingTable = Self.nrNTNSCSBandwidths[band.id] else {
                return []
            }
            return spacingTable
                .filter { _, bandwidths in
                    bandwidths.contains {
                        abs($0 - bandwidthMHz) < 0.000_001
                    }
                }
                .map(\.key)
                .sorted()
        }

        guard band.rat == .nr else { return [] }

        let isFR2 = band.frequencyRanges.contains { $0.upperMHz > 24_250 }
        let allowedSpacings = isFR2 ? [60, 120, 480, 960] : [15, 30, 60]
        return allowedSpacings.filter { spacing in
            guard Self.nrResourceBlocksBySCS[spacing]?[bandwidthMHz] != nil else {
                return false
            }
            if band.id == "NR.n263", spacing == 60 {
                return false
            }
            if isFR2 == false,
               spacing == 30,
               bandwidthMHz == 5 {
                return false
            }
            if isFR2 == false,
               spacing == 60,
               Self.nrBandsSupporting60KHzSCS.contains(band.id) == false {
                return false
            }
            if spacing >= 480 {
                return band.id == "NR.n263"
            }
            return true
        }
    }

    func maxResourceBlocks(
        for band: Band,
        bandwidthMHz: Double,
        subcarrierSpacingKHz: Int?
    ) -> Int? {
        switch band.rat {
        case .nr, .nrNTN:
            guard let subcarrierSpacingKHz else { return nil }
            return Self.nrResourceBlocksBySCS[subcarrierSpacingKHz]?[bandwidthMHz]
        case .lte:
            return Self.lteResourceBlocks[bandwidthMHz]
        case .nbIoTNTN:
            return abs(bandwidthMHz - 0.2) < 0.000_001 ? 1 : nil
        case .utra, .geran:
            return nil
        }
    }

    func defaultSubcarrierSpacing(for band: Band, bandwidthMHz: Double) -> Int? {
        subcarrierSpacings(for: band, bandwidthMHz: bandwidthMHz).first
    }
}
