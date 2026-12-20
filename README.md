# RF计算小助手

![Platform](https://img.shields.io/badge/platform-iOS%2018%2B-111111?style=flat-square&logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-5-F05138?style=flat-square&logo=swift&logoColor=white)
![Offline](https://img.shields.io/badge/core-offline-2EA44F?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-2EA44F?style=flat-square)

这是我做的一个 iPhone 本地 RF 速查工具。

平时查频段、换信道、对测试门限、翻协议，经常要在几份表格和标准之间来回切。我就把这些常用步骤收进一个 App：选制式和频段就能看信道与频率，选 Wi-Fi 协议就能算主信道和宽信道，查测试项时能看到条件和出处；导入自己有权使用的 PDF 后，还能跳到对应条款和关键词。

当前版本 [`1.0.0`](https://github.com/AnknLin/RFCalculationHelper/releases/tag/v1.0.0)，最低 iOS 18.0，只做 iPhone。项目和数据都还在继续改，开源出来是希望有类似需求的人少重复造一遍，也欢迎同行一起挑错、补测试、复核数据。

> 这个 App 用于工程查询和辅助计算，不替代授权标准原文、实验室 SOP、校准证书或正式合规判定。协议正文不随仓库分发，具体边界见[协议与使用边界](#协议与使用边界)。

## 图标与角色：小频

![小频 App 图标](RFCalculationHelper/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png)

App 图标里的樱花粉短发少女叫**小频（Pin）**，是《RF计算小助手》的官方角色，也是住在 iPhone 里的无线频谱向导。她的头顶有一根珊瑚粉频谱信标天线，怀里抱着显示波形的便携频谱仪；樱花粉短发、琥珀金眼、奶白工程师外套、灰紫背带和珊瑚粉“已复核”胸章，构成了她的固定识别特征。

| 设定 | 内容 |
| --- | --- |
| 身份 | 频谱向导、工程查询小助手、复核记录员 |
| 性格 | 认真、耐心、有点较真，安静陪伴但不主动打扰 |
| 口头禅 | “这个门限，要看出处哦。” / “已复核，放心。” / “先查频段，再对信道～” |
| 原则 | 只做工程辅助，最终以授权标准原文和实验室 SOP 为准 |

小频的性格对应着 App 本身的产品原则：本地离线、不打扰、重证据、只做辅助。她不会主动弹通知，也不会把一套门限套到所有配置；超出内置数据或需要正式判定时，会提醒你回到授权标准原文。

## 功能

### 蜂窝：频段、信道和频率

- 支持 NR（FR1 / FR2）、NR NTN（FR1-NTN / FR2-NTN）、NB-IoT NTN、LTE、WCDMA / TD-SCDMA 和 GSM / EDGE。
- 内置 217 个频段或频段变体：NR 79 个、NR NTN 14 个、LTE 68 个、NB-IoT NTN 6 个、UTRA 36 个、GERAN 14 个。
- 信道号和频率双向换算，覆盖 NR-ARFCN、EARFCN、UARFCN 和 ARFCN。输入频率会自动吸附到最近的合法信道，并显示偏差。
- NR NTN 支持 FR1-NTN / FR2-NTN 筛选、NR-ARFCN 和逐频段带宽 / SCS 组合。NB-IoT NTN 保留 EARFCN 范围展示，但因实际频点还依赖网络配置的 5 kHz 偏移 `M`，当前查询使用频率模式。
- FDD 的上下行分开查，TDD 共用一张卡。结果会给出低、中、高信道和频段位置，可以直接点选另一个信道，也可以复制结果。
- 对支持对应配置的制式，带宽、载波模式（含连续 CA）、NR 子载波间隔、RB 分配、MCS 和调制方式可以联动选择；配置改变后，合法信道窗口会跟着收窄。
- 每个频段有独立档案，汇总双工方式、频率和信道范围、支持带宽、数据来源，以及该频段相关的测试项。

### NTN：NR NTN 与 NB-IoT NTN

NTN 不是只有一种频段。项目现在按规范把卫星接入拆成独立制式，不和地面 NR / LTE 混在一起：

- **NR NTN** 依据 3GPP TS 38.101-5 V20.1.0，内置 14 个频段：`n247`、`n248`、`n250`–`n256`、`n508`–`n512`。其中 `n508`–`n512` 归在 FR2-NTN。
- **NB-IoT NTN** 依据 3GPP TS 36.102 V20.0.0，内置 6 个频段：`B249`、`B252`–`B256`。`B249` 是 NB-IoT 专用 TDD 频段，`B252`–`B256` 在规范里按 HD-FDD 定义。
- NB-IoT NTN 统一使用 200 kHz 信道。App 会显示完整频率、信道范围和 0.2 MHz 带宽下的可用中心频率，但不会替网络假定 `M_DL` / `M_UL` 偏移，所以不自动换算信道号。
- TS 36.102 里还写有 Cat M1（eMTC NTN）和 BOG。当前版本只单独收录 NR NTN 与 NB-IoT NTN，避免把用途不同的卫星频段混进同一组测试条件。
- NR NTN 的 NR-ARFCN 步进、FR2 不对称带宽、Tx–Rx 间隔范围及地区注记保存在频段说明和规范出处里，实际测试时仍要按轨道场景和目标网络复核。

### Wi-Fi：协议、信道和指标

- 按 IEEE 802.11 PHY 选协议，覆盖 802.11be、ax、ac、n、g、a、b、ad 和 ay，以及 2.4 / 5 / 6 / 60 GHz。
- 区分 20 MHz 主信道和宽信道中心信道，支持 20 / 40 / 80 / 160 / 320 MHz，也包含 60 GHz 的 2.16 GHz 基础信道。
- 做宽信道规划时，会列出中心信道、实际占用范围、包含的 20 MHz 成员信道和频率；2.4 GHz 还会提示同频重叠。
- 内置全球标准、中国、美国、欧洲、日本五个规划视图，并标出 DFS、6 GHz PSC、AFC 规则、日本 CH14 和地区扩展信道。
- 内置 12 类 Wi-Fi 测试指标，覆盖 EIRP、PSD、频谱模板、EVM、频偏、灵敏度、邻道抑制、CCA、PER / 吞吐、DFS 和 AFC 等。
- 提供 EIRP、PSD、EVM、频偏和接收灵敏度预算计算器。
- 另有完整信道表和 802.11 协议能力表，方便横向比较不同 PHY 的频段、频宽和调制能力。

### 测试规范

- 内置 64 个发射机、接收机测试条目，可按制式、分类、关键词和适用频段筛选；其中 NR NTN 8 项、NB-IoT NTN 9 项。
- 详情包含测试条件、指标或门限、适用频段、规范版本、Release、条款和表号。
- LTE、NR、NR NTN 和 NB-IoT NTN 的部分参考灵敏度按具体频段、带宽或 SCS 保存，不会把一个门限直接套到所有配置。
- 常用频段和测试项可以收藏。

### 协议索引与本地 PDF

- 内置 15 份规范索引，包括 8 份 3GPP 规范和 7 份 IEEE 802.11 标准。
- 3GPP：TS 38.101-1、TS 38.101-2、TS 38.101-5、TS 36.101、TS 36.102、TS 25.101、TS 25.102、TS 45.005。
- IEEE：802.11-2024、802.11n-2009、802.11ac-2013、802.11ax-2021、802.11be-2024、802.11ad-2012、802.11ay-2021。
- 仓库和 App 不附带标准正文，只保留版本、条款、表号、定位关键词和官方入口。
- 可以从“文件”导入自己有权使用的 PDF。App 会把文件复制到自己的私有目录，原文件不动；前几页识别出的 3GPP TS 编号或 IEEE 802.11 版本会自动匹配，也可以手动补充元数据。
- 打开测试来源时，会依次按条款、表号、关键词和页码提示定位。若本地 PDF 与测试条目记录的版本不一致，会明确提醒。
- 删除文档只会删掉 App 内的副本。

### 本地与隐私

- 核心查询和计算不联网，不需要账号，也没有后端、广告、统计 SDK 或云同步。
- 频段、测试目录和规范索引随 App 内置；收藏、外观设置、文档元数据和导入的 PDF 只保存在设备本地。
- 只有你主动点官方链接时，才会交给系统浏览器打开。
- 支持跟随系统、浅色和深色外观，并做了基础的无障碍标签适配。

## 我会怎么用

- **查信道或频率**：进入“蜂窝”，选制式和频段。地面 NR / LTE、UTRA、GERAN 和 NR NTN 可在信道号与频率之间切换；NB-IoT NTN 直接按频率查询。结果区的基础信道点一下就会带回去继续换算。
- **规划 Wi-Fi**：进入“Wi-Fi”，先选协议和法规域，再选频段、信宽与主信道；下方会同时给出宽信道规划和对应测试指标。
- **查测试项**：进入“规范”，按制式、分类或关键词筛选。打开条目后可以查看条件与门限，再打开官方来源，或导入自己的 PDF 直接定位。
- **从频段找测试**：在“蜂窝”打开“频段档案与专属测试”，当前频段会带过去，只显示适用的条目。
- **收藏和外观**：在“收藏”页管理收藏的频段、测试项，切换外观，并查看当前数据版本。

## 下载与安装

- **源码**：克隆本仓库后，用 Xcode 打开 `RFCalculationHelper.xcodeproj`。
- **IPA**：从 [GitHub Releases](https://github.com/AnknLin/RFCalculationHelper/releases/latest) 下载 `RFCalculationHelper-V1.0.0-unsigned.ipa`。发布包是未签名的 Release 构建，不包含个人开发证书或描述文件；请使用自己的 Apple ID / 证书配合 Xcode、AltStore、Sideloadly 等工具重签后安装。
- **真机调试**：在 Xcode 的 Signing & Capabilities 中选择自己的 Team，必要时修改 Bundle Identifier。请不要把个人证书、描述文件或签名后的 IPA 提交到仓库。

## 运行工程

需要 macOS 和带 iOS 18 SDK 的 Xcode。工程没有第三方依赖。

用 Xcode 打开：

```bash
open RFCalculationHelper.xcodeproj
```

选择 `RFCalculationHelper` Scheme 和一个 iPhone 模拟器，按 `Command + R` 运行，`Command + U` 跑测试。

真机运行前需要在 Xcode 的 Signing & Capabilities 中选择自己的 Team；仓库不包含个人开发团队信息。模拟器构建和命令行测试可以不签名运行。

命令行构建：

```bash
xcodebuild \
  -project RFCalculationHelper.xcodeproj \
  -scheme RFCalculationHelper \
  -destination 'generic/platform=iOS Simulator' \
  build CODE_SIGNING_ALLOWED=NO
```

命令行测试：

```bash
xcodebuild \
  -project RFCalculationHelper.xcodeproj \
  -scheme RFCalculationHelper \
  -destination 'platform=iOS Simulator,name=<Simulator>' \
  test
```

新增 Swift 文件时，需要在 `RFCalculationHelper.xcodeproj` 里加入对应 Target；这个工程没有用目录自动同步。

## 工程结构

```text
RFCalculationHelper/
├── App/            入口、全局状态和底部页签
├── Domain/         数据模型与纯计算逻辑
├── Data/           目录加载/校验、偏好、协议库和 PDF 定位
├── Features/       蜂窝、Wi-Fi、规范、收藏页面
├── DesignSystem/   颜色、卡片和通用组件
└── Resources/      本地 JSON、隐私清单、图标

RFCalculationHelperTests/  XCTest 单元测试
scripts/                   目录生成与 3GPP 表格提取脚本
```

整体就是一层很薄的本地架构：`CatalogRepository` 启动时读取并校验 `manifest.json`、`bands.json`、`tests.json`，`AppModel` 管理当前选择和页面状态，`Domain` 里的引擎负责纯计算，SwiftUI 只负责展示。`Domain` 不依赖 SwiftUI。导入的 PDF 放在 Application Support，由 `ProtocolLibraryStore` 管理，`ProtocolLocator` 在本机完成页面定位。

蜂窝目录可以用 `scripts/generate_catalog.py` 重新生成。脚本不会下载标准，使用前需要自己准备有权使用的对应版本分节 DOCX：

```bash
python3 scripts/generate_catalog.py --spec-root /path/to/extracted-sections
```

## 数据版本

- 蜂窝与 NTN 目录基线：3GPP Release 20.1 / Release 20 / Release 19。NR NTN 按 TS 38.101-5 V20.1.0，NB-IoT NTN 按 TS 36.102 V20.0.0；数据标识 `R20.1/R20/R19-2026.12.20`，核对日期 2026-12-20。
- Wi-Fi 信道与协议能力：按 IEEE 802.11 的信道编号公式和 PHY 定义整理，核对日期 2026-11-19。
- 数据用于工程参考。实际测试还要结合目标产品的功率等级、带宽、CA/DC、天线配置、网络信令、测量不确定度、轨道场景和地区例外复核。

---

## 协议与使用边界

### 为什么协议要自己导入

3GPP、ETSI 和 IEEE 的标准正文受版权保护，规范文件通常会在版权页写明版权归属、允许的使用方式，以及未经许可不得复制、摘录或再分发等限制；部分场景还需要事先取得授权。把标准 PDF 打进 App、提交到公开仓库或提供给其他人下载，可能构成超出许可范围的再分发，带来侵权投诉、应用下架、授权纠纷等风险。

因此，这个项目只保留频段、信道、公式、部分测试字段和规范索引，协议正文不随源码和安装包分发。你需要自己从官方或授权渠道取得副本，再通过 App 的“导入 PDF”使用。

这一步看起来像“上传协议”，实际只是在本地把 PDF 复制到 App 的私有目录，不会上传到服务器，也不会同步给别人。删除文档时也只删 App 内的副本，原文件不会改变。

### 仓库里有什么，没有什么

仓库提交的是源码、计算逻辑、整理后的频段和信道字段、部分测试条件与门限、规范索引和出处信息。仓库不包含 3GPP、ETSI 或 IEEE 标准正文，也不包含受版权保护的 PDF、Word、整页截图或大段原文摘录。

`ImportedProtocols/` 和 `output/` 已在 `.gitignore` 中排除。Fork、PR 或打包发布时也请不要提交本地导入、导出的标准文件。内置整理数据在你的使用场景里能否再分发，不同地区可能有不同判断；项目保留来源和核对记录，但不构成法律意见。准备商用或再发布时，建议按实际数据范围单独确认授权。

### 协议正文从哪里获取

| 标准 | 获取渠道 | 注意 |
| --- | --- | --- |
| 3GPP TS | [3GPP 规范归档](https://www.3gpp.org/ftp/Specs/archive/)、[ETSI](https://www.etsi.org/standards) 等官方渠道 | 按对应文件的版权与使用条款执行。自行转换的 PDF 只供自身合法使用，不要再上传或转发。 |
| 3GPP TS 38.101-5（NR NTN） | [3GPP 官方归档](https://www.3gpp.org/ftp/Specs/archive/38_series/38.101-5/38101-5-k10.zip) | V20.1.0 对应本项目 NR NTN 的频段、带宽、NR-ARFCN 和射频测试来源。 |
| 3GPP TS 36.102（NB-IoT NTN） | [3GPP 官方归档](https://www.3gpp.org/ftp/Specs/archive/36_series/36.102/36102-k00.zip) | V20.0.0 对应 E-UTRA 卫星接入和 Cat NB1/NB2 的频段、200 kHz 信道与射频要求。 |
| IEEE 802.11 | [IEEE SA](https://standards.ieee.org/)、IEEE Xplore 或机构授权渠道 | 部分标准可能可以免费阅读或下载，但免费获取不等于可以再分发；以具体版本的许可为准。 |

3GPP 归档中有不少 ZIP / Word 文件，需要 PDF 时请按许可自行转换。不要从来源不明的网盘、论坛或第三方打包站获取正文，也不要绕过付费、登录或下载限制。商业项目或需要正式举证的场景，应保留授权副本和获取记录。

### App 怎么用才合适

- 适合做频段、信道、带宽初查，测试项定位，协议原文跳转和实验前复核。
- 不要用 App 结果直接替代授权协议、实验室 SOP、仪表校准或正式测试报告。3GPP 门限会随功率等级、带宽、CA/DC、SCS、天线数量、网络信令和测量不确定度变化；NTN 还要叠加 GSO / NGSO 轨道场景、Tx–Rx 间隔和地区限制，最终要按目标配置查原文。
- NR NTN 和 NB-IoT NTN 的门限不能互相套用；NB-IoT NTN 还要区分 Cat NB1/NB2、网络信令和 EARFCN 偏移 `M`。
- Wi-Fi 页面中的中国、美国、欧洲、日本视图只是工程规划过滤器，不是无线电发射许可。DFS / 雷达检测、6 GHz AFC、EIRP / PSD、室内外限制、SRD 和产品认证，都要按当地现行法规和主管部门要求执行。
- 项目与 3GPP、ETSI、IEEE、FCC、工信部、MIC 等机构没有隶属、合作或背书关系；相关名称和商标归各自权利人所有。

### 责任范围

仓库里的数据、公式和界面按现状提供，不保证完整、准确或适用于你的产品。因使用或误用造成的测试、认证、合规或商业风险，由使用者自行承担。正式项目请自行交叉核对并完成合规评审。

## 参与修改

欢迎提 issue 和 PR。改计算逻辑时请补对应的 XCTest；改蜂窝或 NTN 数据时，请在 PR 里写明规范号、版本 / Release、条款或表号以及核对日期。NB-IoT NTN 的 `M` 偏移如果没有明确网络配置，请保持“不自动假定”的边界。请不要附标准原文、受版权保护的 PDF / Word，或大段表格截图。

## 开源许可

除另有说明外，本项目源码、文档和原创素材采用 [MIT License](LICENSE) 发布。

3GPP、ETSI、IEEE、FCC 等机构的名称及其标准正文归各自权利人所有，不属于本项目 MIT 许可的授权范围。本仓库和发布包均不包含标准正文；请只导入或分发自己有权使用的文件。
