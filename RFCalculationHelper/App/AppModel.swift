import Foundation
import Observation

enum AppTab: Hashable {
    case query
    case specifications
    case protocols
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
    var specificationBandFilterID: String?
    var activeProtocolRead: ProtocolReadRequest?
    var protocolImportPrompt = false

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
                    && (selectedRAT != .nr || selectedNRBandGroup.includes($0))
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

    func selectRAT(_ rat: RadioAccessTechnology) {
        guard rat != selectedRAT else { return }
        selectedRAT = rat
        selectedNRBandGroup = .all
        selectedBandID = bandsForSelectedRAT.first?.id ?? ""
        prepareQueries()
    }

    func selectNRBandGroup(_ group: NRBandGroup) {
        guard selectedRAT == .nr, group != selectedNRBandGroup else {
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
                direction: effectiveDirection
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
            protocolImportPrompt = true
            selectedTab = .protocols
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
            selectedTab = .protocols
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

    private func prepareQueries() {
        guard let band = selectedBand else {
            uplinkQuery = ChannelQueryState()
            downlinkQuery = ChannelQueryState()
            sharedQuery = ChannelQueryState()
            return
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
            guard let range = band.channelRange(for: effectiveDirection) else { return "" }
            return String(range.lower + (range.upper - range.lower) / 2)
        case .frequency:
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
