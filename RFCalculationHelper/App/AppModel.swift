import Foundation
import Observation

enum AppTab: Hashable {
    case query
    case wifi
    case specifications
    case library
}

struct ChannelQueryState: Equatable {
    var mode: ChannelInputMode = .channel
    var input: String = ""
    var result: DirectionalChannelResult?
    var error: String?
}

@MainActor
@Observable
final class AppModel {
    private(set) var catalog: Catalog
    private(set) var loadError: String?

    let preferences: UserPreferences
    let protocolLibrary: ProtocolLibraryStore

    var selectedTab: AppTab = .query
    var selectedRAT: RadioAccessTechnology
    var selectedNRBandGroup: NRBandGroup = .all
    var selectedBandID: String
    var uplinkQuery = ChannelQueryState()
    var downlinkQuery = ChannelQueryState()
    var sharedQuery = ChannelQueryState()
    var selectedSpectrumModeID: String?
    var selectedBandwidthMHz: Double?
    var selectedSubcarrierSpacingKHz: Int?
    var txResourceBlocks = 0
    var rxResourceBlocks = 0
    var selectedMCSTableKind: MCSTableKind = .nr64
    var selectedMCSIndex = 0
    var specificationBandFilterID: String?
    var activeProtocolRead: ProtocolReadRequest?

    var favoriteBandIDs: Set<String> {
        didSet { saveFavorites() }
    }

    var favoriteTestIDs: Set<String> {
        didSet { saveFavorites() }
    }

    @ObservationIgnored
    private let defaults: UserDefaults

    @ObservationIgnored
    private let channelEngine = ChannelEngine()

    @ObservationIgnored
    private let transmissionEngine = TransmissionConfigurationEngine()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        do {
            let catalog = try CatalogRepository().load()
            self.catalog = catalog
            loadError = nil

            let firstBand = catalog.bands.first ?? Catalog.empty.bands.first
            selectedRAT = firstBand?.rat ?? .nr
            selectedBandID = firstBand?.id ?? ""
        } catch {
            catalog = .empty
            loadError = error.localizedDescription
            selectedRAT = .nr
            selectedBandID = ""
        }

        preferences = UserPreferences(defaults: defaults)
        protocolLibrary = ProtocolLibraryStore(defaults: defaults)
        favoriteBandIDs = Set(defaults.stringArray(forKey: Keys.favoriteBands) ?? [])
        favoriteTestIDs = Set(defaults.stringArray(forKey: Keys.favoriteTests) ?? [])
        prepareQueries()
    }

    var selectedBand: Band? {
        catalog.bands.first { $0.id == selectedBandID }
    }

    var bandsForSelectedRAT: [Band] {
        catalog.bands
            .filter {
                $0.rat == selectedRAT
                    && (
                        selectedRAT.supportsNRBandFilter == false
                            || selectedNRBandGroup.includes($0)
                    )
            }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    var favoriteBands: [Band] {
        catalog.bands.filter { favoriteBandIDs.contains($0.id) }
    }

    var favoriteTests: [TestItem] {
        catalog.tests.filter { favoriteTestIDs.contains($0.id) }
    }

    var testsForSelectedRAT: [TestItem] {
        catalog.tests.filter { $0.rat == selectedRAT }
    }

    var availableSubcarrierSpacings: [Int] {
        guard let band = selectedBand,
              let bandwidthMHz = selectedBandwidthMHz else {
            return []
        }
        return transmissionEngine.subcarrierSpacings(
            for: band,
            bandwidthMHz: bandwidthMHz
        )
    }

    var availableSpectrumModes: [SpectrumMode] {
        guard let band = selectedBand else { return [] }
        return transmissionEngine.spectrumModes(for: band)
    }

    var selectedSpectrumMode: SpectrumMode? {
        if let selectedSpectrumModeID,
           let selected = availableSpectrumModes.first(where: {
               $0.id == selectedSpectrumModeID
           }) {
            return selected
        }
        return availableSpectrumModes.first
    }

    var activeChannelBandwidthMHz: Double? {
        guard let mode = selectedSpectrumMode else {
            return selectedBandwidthMHz
        }
        if mode.isSegmented {
            return mode.aggregatedBandwidthMHz
        }
        return selectedBandwidthMHz
    }

    var availableMCSTables: [MCSTableKind] {
        guard let band = selectedBand else { return [] }
        return MCSTableKind.tables(for: band.rat)
    }

    var selectedModulation: ModulationScheme? {
        guard availableMCSTables.contains(selectedMCSTableKind) else {
            return nil
        }
        return selectedMCSTableKind.modulation(for: selectedMCSIndex)
    }

    var transmissionSummary: String {
        [
            selectedSpectrumMode.map(\.configurationName),
            activeChannelBandwidthMHz.map {
                selectedSpectrumMode?.isSegmented == true
                    ? "\($0.formatted()) MHz 聚合"
                    : "\($0.formatted()) MHz"
            },
            selectedBandwidthMHz.flatMap { bandwidth in
                selectedSpectrumMode?.isSegmented == true
                    ? "\(bandwidth.formatted()) MHz/CC"
                    : nil
            },
            selectedSubcarrierSpacingKHz.map { "SCS \($0) kHz" },
            maxResourceBlocks.map {
                "TX \(txResourceBlocks)/\($0) RB · RX \(rxResourceBlocks)/\($0) RB"
            },
            selectedModulation.map {
                "MCS \(selectedMCSIndex) · \($0.rawValue)"
            }
        ]
        .compactMap { $0 }
        .joined(separator: " · ")
    }

    var txResourceBlocksApplicable: Bool {
        guard let band = selectedBand else { return false }
        return band.directions.contains(.uplink) || band.duplexMode == .tdd
    }

    var rxResourceBlocksApplicable: Bool {
        guard let band = selectedBand else { return false }
        return band.directions.contains(.downlink) || band.duplexMode == .tdd
    }

    var maxResourceBlocks: Int? {
        guard let band = selectedBand,
              let bandwidthMHz = selectedBandwidthMHz else {
            return nil
        }
        return transmissionEngine.maxResourceBlocks(
            for: band,
            bandwidthMHz: bandwidthMHz,
            subcarrierSpacingKHz: selectedSubcarrierSpacingKHz
        )
    }

    func selectRAT(_ rat: RadioAccessTechnology) {
        guard rat != selectedRAT else { return }
        selectedRAT = rat
        selectedNRBandGroup = .all
        selectedBandID = bandsForSelectedRAT.first?.id ?? ""
        prepareQueries()
    }

    func selectNRBandGroup(_ group: NRBandGroup) {
        guard selectedRAT.supportsNRBandFilter,
              group != selectedNRBandGroup
        else {
            return
        }
        selectedNRBandGroup = group
        selectedBandID = bandsForSelectedRAT.first?.id ?? ""
        prepareQueries()
    }

    func selectBand(_ bandID: String) {
        guard bandID != selectedBandID,
              let band = catalog.bands.first(where: { $0.id == bandID })
        else {
            return
        }
        selectedBandID = bandID
        selectedRAT = band.rat
        prepareQueries()
    }

    func selectBandwidth(_ bandwidthMHz: Double) {
        guard let band = selectedBand,
              band.bandwidthsMHz.contains(where: {
                  abs($0 - bandwidthMHz) < 0.000_001
              })
        else {
            return
        }

        selectedBandwidthMHz = bandwidthMHz
        let spacings = availableSubcarrierSpacings
        if band.rat.usesNRSubcarrierSpacing {
            if let current = selectedSubcarrierSpacingKHz,
               spacings.contains(current) == false {
                selectedSubcarrierSpacingKHz = spacings.first
            } else if selectedSubcarrierSpacingKHz == nil {
                selectedSubcarrierSpacingKHz = spacings.first
            }
        } else {
            selectedSubcarrierSpacingKHz = nil
        }
        resetResourceBlockAllocations()
        prepareQueries(configureTransmission: false)
    }

    func selectSubcarrierSpacing(_ spacingKHz: Int) {
        guard availableSubcarrierSpacings.contains(spacingKHz) else { return }
        selectedSubcarrierSpacingKHz = spacingKHz
        resetResourceBlockAllocations()
        prepareQueries(configureTransmission: false)
    }

    func selectSpectrumMode(_ modeID: String) {
        guard let band = selectedBand,
              let mode = availableSpectrumModes.first(where: { $0.id == modeID })
        else {
            return
        }
        selectedSpectrumModeID = modeID

        if mode.isSegmented,
           let aggregatedBandwidth = mode.aggregatedBandwidthMHz,
           mode.componentCarrierCount > 0 {
            let maximumComponentBandwidth = aggregatedBandwidth
                / Double(mode.componentCarrierCount)
            if let componentBandwidth = band.bandwidthsMHz
                .filter({
                    $0 <= maximumComponentBandwidth + 0.000_001
                })
                .max() {
                selectedBandwidthMHz = componentBandwidth
            }
            updateSubcarrierSpacing(for: band)
        }
        resetResourceBlockAllocations()
        prepareQueries(configureTransmission: false)
    }

    func resourceBlocks(for link: LinkDirection) -> Int {
        link == .downlink ? rxResourceBlocks : txResourceBlocks
    }

    func setResourceBlocks(_ resourceBlocks: Int, for link: LinkDirection) {
        guard let maxResourceBlocks else {
            txResourceBlocks = 0
            rxResourceBlocks = 0
            return
        }
        let value = min(max(resourceBlocks, 1), maxResourceBlocks)
        switch link {
        case .uplink, .uplinkDownlink:
            txResourceBlocks = value
        case .downlink:
            rxResourceBlocks = value
        }
    }

    private func updateSubcarrierSpacing(for band: Band) {
        guard band.rat.usesNRSubcarrierSpacing else {
            selectedSubcarrierSpacingKHz = nil
            return
        }
        let spacings = availableSubcarrierSpacings
        if let current = selectedSubcarrierSpacingKHz,
           spacings.contains(current) {
            return
        }
        selectedSubcarrierSpacingKHz = spacings.first
    }

    func selectMCSTable(_ table: MCSTableKind) {
        guard availableMCSTables.contains(table) else { return }
        selectedMCSTableKind = table
        selectedMCSIndex = min(selectedMCSIndex, table.maxIndex)
    }

    func setMCSIndex(_ index: Int) {
        selectedMCSIndex = min(max(index, 0), selectedMCSTableKind.maxIndex)
    }

    func queryState(for direction: LinkDirection) -> ChannelQueryState {
        if selectedBand?.duplexMode == .tdd {
            return sharedQuery
        }
        return switch direction {
        case .uplink: uplinkQuery
        case .downlink: downlinkQuery
        case .uplinkDownlink: sharedQuery
        }
    }

    func updateQueryInput(_ input: String, for direction: LinkDirection) {
        mutateQueryState(for: direction) { state in
            state.input = input
        }
        runQuery(for: direction)
    }

    func selectQueryMode(_ mode: ChannelInputMode, for direction: LinkDirection) {
        guard mode != queryState(for: direction).mode else { return }
        guard mode != .channel || selectedBand?.hasChannelPlan == true else { return }

        let previous = queryState(for: direction)
        let convertedInput: String
        if let result = previous.result {
            switch mode {
            case .channel:
                convertedInput = result.channel.map(String.init) ?? ""
            case .frequency:
                convertedInput = String(format: "%.6f", result.frequencyMHz)
            }
        } else {
            convertedInput = suggestedInput(
                mode: mode,
                direction: direction,
                band: selectedBand
            )
        }

        mutateQueryState(for: direction) { state in
            state.mode = mode
            state.input = convertedInput
            state.result = nil
            state.error = nil
        }
        runQuery(for: direction)
    }

    func runQuery(for direction: LinkDirection) {
        guard let band = selectedBand else {
            mutateQueryState(for: direction) { state in
                state.result = nil
                state.error = nil
            }
            return
        }

        let state = queryState(for: direction)
        guard state.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
            mutateQueryState(for: direction) { state in
                state.result = nil
                state.error = nil
            }
            return
        }

        do {
            let effectiveDirection: LinkDirection = band.duplexMode == .tdd
                ? .uplinkDownlink
                : direction
            let result = try channelEngine.calculateDirection(
                band: band,
                mode: state.mode,
                rawInput: state.input,
                direction: effectiveDirection,
                bandwidthMHz: activeChannelBandwidthMHz,
                allowsAggregatedBandwidth: selectedSpectrumMode?.isSegmented == true
            )
            mutateQueryState(for: direction) { state in
                state.result = result
                state.error = nil
            }
        } catch {
            mutateQueryState(for: direction) { state in
                state.result = nil
                state.error = error.localizedDescription
            }
        }
    }

    func carrierWindow(for direction: LinkDirection) -> CarrierBandwidthWindow? {
        guard let band = selectedBand,
              let bandwidthMHz = activeChannelBandwidthMHz
        else {
            return nil
        }

        let effectiveDirection: LinkDirection = band.duplexMode == .tdd
            ? .uplinkDownlink
            : direction
        return try? channelEngine.carrierWindow(
            for: bandwidthMHz,
            in: band,
            direction: effectiveDirection,
            allowsAggregatedBandwidth: selectedSpectrumMode?.isSegmented == true
        )
    }

    func toggleFavoriteBand(_ bandID: String) {
        if favoriteBandIDs.contains(bandID) {
            favoriteBandIDs.remove(bandID)
        } else {
            favoriteBandIDs.insert(bandID)
        }
    }

    func isFavorite(_ bandID: String) -> Bool {
        favoriteBandIDs.contains(bandID)
    }

    func toggleFavoriteTest(_ testID: String) {
        if favoriteTestIDs.contains(testID) {
            favoriteTestIDs.remove(testID)
        } else {
            favoriteTestIDs.insert(testID)
        }
    }

    func isFavorite(testID: String) -> Bool {
        favoriteTestIDs.contains(testID)
    }

    func showSpecifications(for bandID: String) {
        specificationBandFilterID = bandID
        selectedTab = .specifications
    }

    func clearSpecificationFilter() {
        specificationBandFilterID = nil
    }

    @discardableResult
    func openProtocol(source: SourceReference) -> Bool {
        guard let document = protocolLibrary.bestDocument(for: source) else {
            return false
        }

        do {
            activeProtocolRead = try protocolLibrary.makeReadRequest(
                document: document,
                source: source
            )
            return true
        } catch {
            protocolLibrary.errorMessage = error.localizedDescription
            return false
        }
    }

    func openProtocolDocument(_ document: ProtocolDocument) {
        do {
            activeProtocolRead = try protocolLibrary.makeReadRequest(
                document: document,
                source: nil
            )
        } catch {
            protocolLibrary.errorMessage = error.localizedDescription
        }
    }

    func tests(for bandID: String) -> [TestItem] {
        guard let band = catalog.bands.first(where: { $0.id == bandID }) else {
            return []
        }
        return catalog.tests.filter {
            $0.rat == band.rat && $0.applies(to: bandID)
        }
    }

    private func prepareQueries(configureTransmission: Bool = true) {
        guard let band = selectedBand else {
            uplinkQuery = ChannelQueryState()
            downlinkQuery = ChannelQueryState()
            sharedQuery = ChannelQueryState()
            selectedBandwidthMHz = nil
            selectedSubcarrierSpacingKHz = nil
            selectedSpectrumModeID = nil
            txResourceBlocks = 0
            rxResourceBlocks = 0
            return
        }

        if configureTransmission {
            configureTransmissionDefaults(for: band)
        }

        if band.duplexMode == .tdd {
            sharedQuery = suggestedState(direction: .uplinkDownlink, band: band)
            runQuery(for: .uplinkDownlink)
        } else {
            sharedQuery = ChannelQueryState()
            uplinkQuery = ChannelQueryState()
            downlinkQuery = ChannelQueryState()

            if band.availableInputDirections.contains(.uplink) {
                uplinkQuery = suggestedState(direction: .uplink, band: band)
                runQuery(for: .uplink)
            }
            if band.availableInputDirections.contains(.downlink) {
                downlinkQuery = suggestedState(direction: .downlink, band: band)
                runQuery(for: .downlink)
            }
        }
    }

    private func configureTransmissionDefaults(for band: Band) {
        let bandwidth = band.bandwidthsMHz.sorted().first
        selectedBandwidthMHz = bandwidth
        selectedSpectrumModeID = transmissionEngine.spectrumModes(for: band).first?.id

        if let bandwidth, band.rat.usesNRSubcarrierSpacing {
            selectedSubcarrierSpacingKHz = transmissionEngine.defaultSubcarrierSpacing(
                for: band,
                bandwidthMHz: bandwidth
            )
        } else {
            selectedSubcarrierSpacingKHz = nil
        }

        resetResourceBlockAllocations()
        let tables = MCSTableKind.tables(for: band.rat)
        selectedMCSTableKind = tables.first ?? .nr64
        selectedMCSIndex = 0
    }

    private func resetResourceBlockAllocations() {
        let maximum = maxResourceBlocks ?? 0
        txResourceBlocks = maximum
        rxResourceBlocks = maximum
    }

    private func suggestedState(
        direction: LinkDirection,
        band: Band
    ) -> ChannelQueryState {
        let effectiveMode: ChannelInputMode = band.hasChannelPlan ? .channel : .frequency
        return ChannelQueryState(
            mode: effectiveMode,
            input: suggestedInput(mode: effectiveMode, direction: direction, band: band)
        )
    }

    private func suggestedInput(
        mode: ChannelInputMode,
        direction: LinkDirection,
        band: Band?
    ) -> String {
        guard let band else { return "" }
        let effectiveDirection: LinkDirection = band.duplexMode == .tdd
            ? .uplinkDownlink
            : direction
        switch mode {
        case .channel:
            if let window = carrierWindow(for: effectiveDirection),
               let middleChannel = window.middleChannel {
                return String(middleChannel)
            }
            guard let range = band.channelRange(for: effectiveDirection) else { return "" }
            return String(range.lower + (range.upper - range.lower) / 2)
        case .frequency:
            if let window = carrierWindow(for: effectiveDirection) {
                return String(format: "%.6f", window.centerFrequencyMHz)
            }
            guard let range = band.frequencyRange(for: effectiveDirection) else { return "" }
            return String(format: "%.6f", (range.lowerMHz + range.upperMHz) / 2)
        }
    }

    private func mutateQueryState(
        for direction: LinkDirection,
        _ mutation: (inout ChannelQueryState) -> Void
    ) {
        if selectedBand?.duplexMode == .tdd {
            mutation(&sharedQuery)
            return
        }

        switch direction {
        case .uplink:
            mutation(&uplinkQuery)
        case .downlink:
            mutation(&downlinkQuery)
        case .uplinkDownlink:
            mutation(&sharedQuery)
        }
    }

    private func saveFavorites() {
        defaults.set(Array(favoriteBandIDs).sorted(), forKey: Keys.favoriteBands)
        defaults.set(Array(favoriteTestIDs).sorted(), forKey: Keys.favoriteTests)
    }

    private enum Keys {
        static let favoriteBands = "favoriteBandIDs"
        static let favoriteTests = "favoriteTestIDs"
    }
}
