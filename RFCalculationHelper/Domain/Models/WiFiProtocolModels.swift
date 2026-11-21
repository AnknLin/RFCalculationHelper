import Foundation

enum WiFiProtocol: String, CaseIterable, Identifiable, Sendable {
    case be = "802.11be"
    case ax = "802.11ax"
    case ac = "802.11ac"
    case n = "802.11n"
    case g = "802.11g"
    case a = "802.11a"
    case b = "802.11b"
    case ad = "802.11ad"
    case ay = "802.11ay"

    var id: String { rawValue }

    var title: String { rawValue }

    var shortTitle: String {
        String(rawValue.dropFirst("802.11".count)).uppercased()
    }

    var generation: String {
        switch self {
        case .be: "Wi‑Fi 7"
        case .ax: "Wi‑Fi 6 / 6E"
        case .ac: "Wi‑Fi 5"
        case .n: "Wi‑Fi 4"
        case .g: "Wi‑Fi 3"
        case .a: "Wi‑Fi 2"
        case .b: "Wi‑Fi 1"
        case .ad: "WiGig"
        case .ay: "WiGig 2"
        }
    }

    var phyName: String {
        switch self {
        case .be: "EHT PHY"
        case .ax: "HE PHY"
        case .ac: "VHT PHY"
        case .n: "HT PHY"
        case .g: "ERP-OFDM"
        case .a: "OFDM PHY"
        case .b: "DSSS / CCK PHY"
        case .ad: "DMG PHY"
        case .ay: "EDMG PHY"
        }
    }

    var supportedBands: [WiFiBand] {
        switch self {
        case .be, .ax:
            [.ghz2_4, .ghz5, .ghz6]
        case .ac:
            [.ghz5]
        case .n:
            [.ghz2_4, .ghz5]
        case .g, .b:
            [.ghz2_4]
        case .a:
            [.ghz5]
        case .ad, .ay:
            [.ghz60]
        }
    }

    var supportedWidths: [WiFiChannelWidth] {
        switch self {
        case .be:
            [.mhz20, .mhz40, .mhz80, .mhz160, .mhz320]
        case .ax, .ac:
            [.mhz20, .mhz40, .mhz80, .mhz160]
        case .n:
            [.mhz20, .mhz40]
        case .g, .a, .b:
            [.mhz20]
        case .ad, .ay:
            [.mhz2160]
        }
    }

    var bandwidthDescription: String {
        switch self {
        case .b:
            "22 MHz CCK 占用 · 20 MHz 信道规划"
        case .ay:
            "2.16 GHz 基础信道 · 协议可绑定至 4.32 / 8.64 GHz"
        default:
            supportedWidths.map(\.title).joined(separator: " / ")
        }
    }

    var modulation: String {
        switch self {
        case .be: "OFDMA · 最高 4096-QAM"
        case .ax: "OFDMA · 最高 1024-QAM"
        case .ac: "OFDM · 最高 256-QAM"
        case .n: "OFDM · 最高 64-QAM"
        case .g: "ERP-OFDM · 最高 64-QAM"
        case .a: "OFDM · 最高 64-QAM"
        case .b: "DSSS / CCK"
        case .ad: "DMG OFDM / 单载波"
        case .ay: "EDMG OFDM / 单载波"
        }
    }

    var peakRate: String {
        switch self {
        case .be: "46 Gbps 级"
        case .ax: "9.6 Gbps 级"
        case .ac: "6.9 Gbps 级"
        case .n: "600 Mbps 级"
        case .g, .a: "54 Mbps"
        case .b: "11 Mbps"
        case .ad: "6.8 Gbps 级"
        case .ay: "100 Gbps 级"
        }
    }

    var features: String {
        switch self {
        case .be:
            "MLO、320 MHz、4096-QAM、Multi-RU、增强多 AP 协作"
        case .ax:
            "OFDMA、上下行 MU-MIMO、TWT、BSS Coloring；6E 扩展到 6 GHz"
        case .ac:
            "下行 MU-MIMO、256-QAM、80 / 160 MHz 连续信道"
        case .n:
            "MIMO、空间复用、40 MHz 信道绑定与帧聚合"
        case .g:
            "将 OFDM 引入 2.4 GHz，并兼容 802.11b"
        case .a:
            "5 GHz OFDM，使用 20 MHz 信道"
        case .b:
            "2.4 GHz DSSS / CCK，早期 Wi‑Fi 兼容基线"
        case .ad:
            "60 GHz 短距毫米波、2.16 GHz 信道与波束训练"
        case .ay:
            "60 GHz 信道绑定、MIMO 与更高吞吐能力"
        }
    }

    var channelizationNote: String {
        switch self {
        case .be:
            "6 GHz 可规划 320 MHz；其他频段仍受当地连续频谱约束。"
        case .ax:
            "2.4 / 5 / 6 GHz 均使用 HE PHY；6 GHz 常见 PSC 扫描。"
        case .ac:
            "仅 5 GHz，支持 20–160 MHz 连续 VHT 信道。"
        case .n:
            "2.4 / 5 GHz，支持 20 / 40 MHz HT 信道。"
        case .g, .a:
            "标准工作带宽为 20 MHz。"
        case .b:
            "使用 2.4 GHz 窄带 CCK/DSSS 信道，CH14 通常仅限日本。"
        case .ad:
            "60 GHz 基础信道宽 2.16 GHz。"
        case .ay:
            "基础信道为 2.16 GHz；协议还可定义更宽信道绑定，本工具只计算基础信道。"
        }
    }

    var sourceSpecification: String {
        switch self {
        case .be: "IEEE 802.11be-2024"
        case .ax: "IEEE 802.11ax-2021"
        case .ac: "IEEE 802.11ac-2013"
        case .n: "IEEE 802.11n-2009"
        case .ad: "IEEE 802.11ad-2012"
        case .ay: "IEEE 802.11ay-2021"
        case .a, .b, .g: "IEEE 802.11-2024"
        }
    }

    var sourceVersion: String {
        String(sourceSpecification.suffix(4))
    }

    var sourceURL: String {
        switch self {
        case .be: "https://standards.ieee.org/standard/802_11be-2024.html"
        case .ax: "https://standards.ieee.org/standard/802_11ax-2021.html"
        case .ac: "https://standards.ieee.org/standard/802_11ac-2013.html"
        case .n: "https://standards.ieee.org/standard/802_11n-2009.html"
        case .ad: "https://standards.ieee.org/standard/802_11ad-2012.html"
        case .ay: "https://standards.ieee.org/standard/802_11ay-2021.html"
        case .a, .b, .g: "https://standards.ieee.org/standard/802_11-2024.html"
        }
    }

    var highestOrderEVMReference: String? {
        switch self {
        case .a, .g: "-25 dB（64-QAM 常用参考上限）"
        case .n: "-28 dB（最高调制常用参考上限）"
        case .ac: "-32 dB（256-QAM 常用参考上限）"
        case .ax: "-35 dB（1024-QAM 常用参考上限）"
        case .be: "-38 dB（4096-QAM 常用参考上限）"
        case .b, .ad, .ay: nil
        }
    }

    func supports(_ band: WiFiBand) -> Bool {
        supportedBands.contains(band)
    }

    func supports(_ width: WiFiChannelWidth) -> Bool {
        supportedWidths.contains(width)
    }

    func supportedWidths(in band: WiFiBand) -> [WiFiChannelWidth] {
        guard supports(band) else { return [] }
        return band.supportedWidths.filter(supports)
    }

    func defaultWidth(in band: WiFiBand) -> WiFiChannelWidth {
        supportedWidths(in: band).first ?? band.defaultWidth
    }

    func sourceReference(
        id: String,
        clause: String,
        anchorText: String,
        table: String? = nil
    ) -> SourceReference {
        SourceReference(
            id: "\(rawValue).\(id)",
            specification: sourceSpecification,
            version: sourceVersion,
            release: "IEEE",
            clause: clause,
            table: table,
            anchorText: anchorText,
            pageIndexHint: nil,
            checkedAt: "2026-11-19",
            sourceURL: sourceURL
        )
    }
}

enum WiFiTestCategory: String, CaseIterable, Identifiable, Sendable {
    case transmitter
    case spectrum
    case receiver
    case performance
    case regulatory

    var id: String { rawValue }

    var title: String {
        switch self {
        case .transmitter: "发射机"
        case .spectrum: "频谱与带宽"
        case .receiver: "接收机"
        case .performance: "吞吐与性能"
        case .regulatory: "法规共存"
        }
    }

    var icon: String {
        switch self {
        case .transmitter: "arrow.up.right"
        case .spectrum: "waveform.path.ecg"
        case .receiver: "arrow.down.left"
        case .performance: "speedometer"
        case .regulatory: "checkmark.shield"
        }
    }
}

enum WiFiCalculatorKind: String, Sendable {
    case eirp
    case psd
    case evm
    case frequencyTolerance
    case sensitivity
}

struct WiFiTestCondition: Hashable, Identifiable, Sendable {
    let id: String
    let name: String
    let value: String
}

struct WiFiTestMetric: Hashable, Identifiable, Sendable {
    let id: String
    let name: String
    let value: String
    let formula: String?
    let note: String?
}

struct WiFiTestIndicator: Hashable, Identifiable, Sendable {
    let id: String
    let category: WiFiTestCategory
    let title: String
    let summary: String
    let applicableProtocols: [WiFiProtocol]
    let applicableBands: [WiFiBand]
    let conditions: [WiFiTestCondition]
    let metrics: [WiFiTestMetric]
    let note: String
    let calculator: WiFiCalculatorKind?
    let sourceClause: String
    let sourceAnchor: String
    let sourceTable: String?

    func applies(to wifiProtocol: WiFiProtocol, band: WiFiBand) -> Bool {
        applicableProtocols.contains(wifiProtocol)
            && (applicableBands.isEmpty || applicableBands.contains(band))
            && wifiProtocol.supports(band)
    }

    func source(for wifiProtocol: WiFiProtocol) -> SourceReference {
        wifiProtocol.sourceReference(
            id: id,
            clause: sourceClause,
            anchorText: sourceAnchor,
            table: sourceTable
        )
    }
}

enum WiFiTestCatalog {
    private static let ofdmProtocols: [WiFiProtocol] = [
        .a, .g, .n, .ac, .ax, .be, .ad, .ay
    ]

    static let items: [WiFiTestIndicator] = [
        WiFiTestIndicator(
            id: "tx.eirp",
            category: .transmitter,
            title: "发射功率与 EIRP",
            summary: "核对传导功率、天线增益、线损以及最终等效全向辐射功率。",
            applicableProtocols: WiFiProtocol.allCases,
            applicableBands: [],
            conditions: [
                .init(id: "power", name: "测量点", value: "天线端口传导功率或整机 EIRP"),
                .init(id: "width", name: "信道带宽", value: "按当前协议与频段选择"),
                .init(id: "region", name: "法规域", value: "决定最大 EIRP / PSD，而不是 IEEE PHY 单独决定")
            ],
            metrics: [
                .init(
                    id: "eirp",
                    name: "EIRP",
                    value: "按法规域和产品类别判定",
                    formula: "EIRP = P_cond + G_ant − L_cable",
                    note: "功率在 dBm、增益在 dBi、线损在 dB 时可直接相加。"
                ),
                .init(
                    id: "tolerance",
                    name: "功率容差",
                    value: "必须叠加测量不确定度",
                    formula: "判定余量 = 限值 − 测量值 − 不确定度",
                    note: "实验室应记录校准、线损和最大功率状态。"
                )
            ],
            note: "IEEE PHY 规定发射能力与精度；实际最大 EIRP、PSD 和室内外要求由法规域决定。",
            calculator: .eirp,
            sourceClause: "Transmit power",
            sourceAnchor: "Transmit power",
            sourceTable: nil
        ),
        WiFiTestIndicator(
            id: "tx.psd",
            category: .spectrum,
            title: "功率谱密度 PSD",
            summary: "把可用功率预算摊到信道带宽，检查 dBm/MHz 或 dBm/Hz 限值。",
            applicableProtocols: WiFiProtocol.allCases,
            applicableBands: [],
            conditions: [
                .init(id: "power", name: "总发射功率", value: "峰值或规定测量带宽内的平均功率"),
                .init(id: "bandwidth", name: "带宽", value: "按协议和当前规划信道")
            ],
            metrics: [
                .init(
                    id: "psd",
                    name: "平均 PSD",
                    value: "按目标法规域判定",
                    formula: "PSD(dBm/MHz) = P(dBm) − 10log10(BW_MHz)",
                    note: "总功率相同情况下，带宽每翻倍，PSD 约下降 3 dB。"
                )
            ],
            note: "PSD 不是简单等于总功率；测量分辨率和平均方式必须按法规与仪器设置执行。",
            calculator: .psd,
            sourceClause: "Transmit power",
            sourceAnchor: "power spectral density",
            sourceTable: nil
        ),
        WiFiTestIndicator(
            id: "tx.spectrum_mask",
            category: .spectrum,
            title: "发射频谱模板与占用带宽",
            summary: "检查带内平坦度、带外衰减、99% 占用带宽和带宽边缘泄漏。",
            applicableProtocols: WiFiProtocol.allCases,
            applicableBands: [],
            conditions: [
                .init(id: "phy", name: "PHY", value: "802.11a/b/g/n/ac/ax/be/ad/ay"),
                .init(id: "bandwidth", name: "信道带宽", value: "按协议支持范围"),
                .init(id: "modulation", name: "调制 / MCS", value: "最高功率与代表性 MCS 均需抽查")
            ],
            metrics: [
                .init(
                    id: "mask",
                    name: "频谱模板",
                    value: "按 PHY、带宽和频段读取协议",
                    formula: nil,
                    note: "不同 PHY、20/40/80/160/320 MHz 和 60 GHz 的模板不能互相套用。"
                ),
                .init(
                    id: "obw",
                    name: "占用带宽",
                    value: "通常记录 99% OBW",
                    formula: nil,
                    note: "同时核对频谱仪 RBW、检波器和积分带宽。"
                )
            ],
            note: "频谱模板测试必须固定功率、天线端口和频段，并保存失败边沿截图。",
            calculator: nil,
            sourceClause: "Transmit spectrum mask",
            sourceAnchor: "Transmit spectrum mask",
            sourceTable: nil
        ),
        WiFiTestIndicator(
            id: "tx.evm",
            category: .transmitter,
            title: "EVM 调制精度",
            summary: "测量星座误差和相位噪声，确认最高阶 QAM 是否仍有足够系统余量。",
            applicableProtocols: ofdmProtocols,
            applicableBands: [],
            conditions: [
                .init(id: "mcs", name: "MCS / 调制", value: "至少覆盖目标产品的最高 MCS"),
                .init(id: "bandwidth", name: "信道带宽", value: "每种量产带宽"),
                .init(id: "streams", name: "空间流", value: "逐流或按标准允许的合成方式")
            ],
            metrics: [
                .init(
                    id: "evm",
                    name: "RMS EVM",
                    value: "按调制与 MCS 读取协议表",
                    formula: "EVM(dB) = 20log10(EVM_rms)",
                    note: "高阶 QAM 对 EVM、IQ 不平衡和相位噪声更敏感。"
                )
            ],
            note: "页面给出的是最高阶调制的常用工程参考，正式门限仍须读取目标协议、MCS 行和空间流配置。",
            calculator: .evm,
            sourceClause: "Transmit modulation accuracy",
            sourceAnchor: "EVM",
            sourceTable: nil
        ),
        WiFiTestIndicator(
            id: "tx.frequency_tolerance",
            category: .transmitter,
            title: "中心频率与符号时钟容差",
            summary: "确认载波中心频差、符号时钟误差和收发频偏预算。",
            applicableProtocols: WiFiProtocol.allCases,
            applicableBands: [],
            conditions: [
                .init(id: "center", name: "中心频率", value: "当前信道中心"),
                .init(id: "ppm", name: "容差规范", value: "按 PHY 和协议版本")
            ],
            metrics: [
                .init(
                    id: "tolerance",
                    name: "最大频偏",
                    value: "按协议 ppm 字段判定",
                    formula: "Δf_max = f_c × ppm × 10⁻⁶",
                    note: "中心频率越高，相同的 ppm 对应更大的绝对赫兹误差。"
                )
            ],
            note: "晶振、温漂和频率合成器误差应同时计入链路预算。",
            calculator: .frequencyTolerance,
            sourceClause: "Transmit center frequency tolerance",
            sourceAnchor: "center frequency tolerance",
            sourceTable: nil
        ),
        WiFiTestIndicator(
            id: "rx.sensitivity",
            category: .receiver,
            title: "接收灵敏度与噪声预算",
            summary: "按 MCS、带宽、噪声系数和目标 SNR 检查最小接收电平。",
            applicableProtocols: WiFiProtocol.allCases,
            applicableBands: [],
            conditions: [
                .init(id: "mcs", name: "MCS / 调制", value: "目标速率对应的最低工作点"),
                .init(id: "bandwidth", name: "带宽", value: "窄带通常有更低热噪声底"),
                .init(id: "per", name: "PER", value: "按协议对应参考包长与吞吐条件")
            ],
            metrics: [
                .init(
                    id: "thermal",
                    name: "热噪声底",
                    value: "计算值",
                    formula: "N = −174 dBm/Hz + 10log10(BW_Hz)",
                    note: "20 MHz 热噪声底约为 −101 dBm。"
                ),
                .init(
                    id: "sens",
                    name: "预算灵敏度",
                    value: "N + NF + SNR",
                    formula: "P_min = −174 + 10log10(BW_Hz) + NF + SNR",
                    note: "这是链路预算估算，不替代协议规定的最小灵敏度一致性测试。"
                )
            ],
            note: "实际灵敏度还会受实现损耗、邻道阻塞、天线和 MIMO 合并影响。",
            calculator: .sensitivity,
            sourceClause: "Minimum sensitivity",
            sourceAnchor: "minimum sensitivity",
            sourceTable: nil
        ),
        WiFiTestIndicator(
            id: "rx.rejection",
            category: .receiver,
            title: "邻道与非邻道抑制",
            summary: "验证强干扰存在时的接收性能，是 Wi‑Fi 共存分析的核心测试。",
            applicableProtocols: WiFiProtocol.allCases,
            applicableBands: [],
            conditions: [
                .init(id: "wanted", name: "有用信号", value: "参考灵敏度 + 3 dB"),
                .init(id: "interferer", name: "干扰信号", value: "邻道或非邻道 OFDM/指定波形"),
                .init(id: "per", name: "判定条件", value: "按协议参考 PER")
            ],
            metrics: [
                .init(
                    id: "acr",
                    name: "Adjacent Channel Rejection",
                    value: "按调制与带宽读取协议",
                    formula: "ACR = P_interferer − P_wanted",
                    note: "邻道抑制越高，拥挤 2.4 GHz 环境中的鲁棒性通常越好。"
                )
            ],
            note: "滤波器、ADC 动态范围、时钟相噪和 AGC 策略都会影响该指标。",
            calculator: nil,
            sourceClause: "Adjacent channel rejection",
            sourceAnchor: "Adjacent channel rejection",
            sourceTable: nil
        ),
        WiFiTestIndicator(
            id: "rx.max_input",
            category: .receiver,
            title: "最大输入电平",
            summary: "确认近距场景下 LNA、混频器和 ADC 不会压缩或失锁。",
            applicableProtocols: WiFiProtocol.allCases,
            applicableBands: [],
            conditions: [
                .init(id: "input", name: "输入功率", value: "天线端口最大规定电平"),
                .init(id: "per", name: "PER", value: "按标准参考条件")
            ],
            metrics: [
                .init(
                    id: "max_input",
                    name: "Maximum input level",
                    value: "按协议与带宽读取门限",
                    formula: nil,
                    note: "应同时验证带内、带外强信号以及功率回退路径。"
                )
            ],
            note: "近距高功率和 MLO/多链路同时接收可能暴露单一连接测试看不到的问题。",
            calculator: nil,
            sourceClause: "Maximum input level",
            sourceAnchor: "Maximum input level",
            sourceTable: nil
        ),
        WiFiTestIndicator(
            id: "coex.cca",
            category: .receiver,
            title: "CCA 与空闲信道评估",
            summary: "检查能量检测、前导码检测和 OBSS 条件下的信道占用判定。",
            applicableProtocols: WiFiProtocol.allCases,
            applicableBands: [.ghz2_4, .ghz5, .ghz6],
            conditions: [
                .init(id: "band", name: "频段", value: "2.4 / 5 / 6 GHz"),
                .init(id: "width", name: "信道宽度", value: "主 20 MHz 与宽信道均需验证")
            ],
            metrics: [
                .init(
                    id: "cca",
                    name: "CCA 灵敏度",
                    value: "分别核对能量检测和信号检测门限",
                    formula: nil,
                    note: "CCA 误判会直接表现为同频干扰、退避异常或吞吐下降。"
                )
            ],
            note: "高通量测试之外还应做拥塞、隐藏节点和 2.4 GHz 重叠信道场景。",
            calculator: nil,
            sourceClause: "CCA sensitivity",
            sourceAnchor: "CCA sensitivity",
            sourceTable: nil
        ),
        WiFiTestIndicator(
            id: "performance.throughput",
            category: .performance,
            title: "吞吐、PER 与 RSSI 曲线",
            summary: "从参考灵敏度扫到强信号，记录吞吐、PER、MCS 和空间流变化。",
            applicableProtocols: WiFiProtocol.allCases,
            applicableBands: [],
            conditions: [
                .init(id: "traffic", name: "业务模型", value: "TCP / UDP、包长、并发流和方向"),
                .init(id: "environment", name: "信道模型", value: "屏蔽箱、OTA 或指定衰减环境"),
                .init(id: "capability", name: "终端能力", value: "MCS、空间流、MLO、TWT 和节能状态")
            ],
            metrics: [
                .init(
                    id: "throughput",
                    name: "归一化吞吐",
                    value: "记录每档 RSSI 的中位数与波动",
                    formula: nil,
                    note: "PHY 峰值速率不能直接当作用户吞吐门限。"
                ),
                .init(
                    id: "per",
                    name: "PER",
                    value: "配合灵敏度与干扰测试",
                    formula: "PER = 错误包数 / 总包数",
                    note: "至少记录包长、样本数和置信区间。"
                )
            ],
            note: "性能测试需要固定 AP/STA 固件、国家码、带宽、发射功率和节能配置。",
            calculator: nil,
            sourceClause: "MCS",
            sourceAnchor: "MCS",
            sourceTable: nil
        ),
        WiFiTestIndicator(
            id: "regulatory.dfs",
            category: .regulatory,
            title: "DFS 与雷达检测",
            summary: "验证 5 GHz DFS 信道的雷达检测、信道撤离和非占用周期。",
            applicableProtocols: WiFiProtocol.allCases,
            applicableBands: [.ghz5],
            conditions: [
                .init(id: "channels", name: "适用信道", value: "通常为 5 GHz CH52–64、CH100–144"),
                .init(id: "mode", name: "主从模式", value: "Master / Client 与法规域决定流程")
            ],
            metrics: [
                .init(
                    id: "detection",
                    name: "检测概率",
                    value: "按监管测试波形与功率条件",
                    formula: nil,
                    note: "需记录雷达脉冲类型、注入电平和检测时间。"
                ),
                .init(
                    id: "vacate",
                    name: "信道撤离时间",
                    value: "按当地法规和主从角色判定",
                    formula: nil,
                    note: "AP 与客户端的行为不应混用一个时间门限。"
                )
            ],
            note: "DFS 是法规与认证测试，不应只根据信道表判断产品是否合规。",
            calculator: nil,
            sourceClause: "Dynamic frequency selection",
            sourceAnchor: "dynamic frequency selection",
            sourceTable: nil
        ),
        WiFiTestIndicator(
            id: "regulatory.afc",
            category: .regulatory,
            title: "6 GHz AFC 与功率模式",
            summary: "核对低功率室内、标准功率与 AFC 信道授权之间的关系。",
            applicableProtocols: [.ax, .be],
            applicableBands: [.ghz6],
            conditions: [
                .init(id: "power_mode", name: "功率模式", value: "LPI / VLP / Standard Power"),
                .init(id: "location", name: "部署环境", value: "室内、室外和固定客户端"),
                .init(id: "afc", name: "AFC", value: "信道、频率、功率与有效期")
            ],
            metrics: [
                .init(
                    id: "authorization",
                    name: "AFC 授权",
                    value: "按当地法规与 AFC 响应",
                    formula: nil,
                    note: "标准功率室外部署通常需要 AFC；低功率室内规则另行适用。"
                ),
                .init(
                    id: "eirp",
                    name: "功率 / PSD",
                    value: "不得超过 AFC 返回值和设备等级",
                    formula: nil,
                    note: "应测试降功率、授权失效和地理定位变化。"
                )
            ],
            note: "6 GHz 可用信道数量不代表所有信道、所有功率模式都能直接使用。",
            calculator: nil,
            sourceClause: "6 GHz operation",
            sourceAnchor: "AFC",
            sourceTable: nil
        )
    ]

    static func items(
        for wifiProtocol: WiFiProtocol,
        band: WiFiBand
    ) -> [WiFiTestIndicator] {
        items.filter { $0.applies(to: wifiProtocol, band: band) }
    }
}
