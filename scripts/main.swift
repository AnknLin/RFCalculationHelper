import Foundation

let manifestURL = URL(fileURLWithPath: "RFCalculationHelper/Resources/Data/manifest.json")
let bandsURL = URL(fileURLWithPath: "RFCalculationHelper/Resources/Data/bands.json")
let testsURL = URL(fileURLWithPath: "RFCalculationHelper/Resources/Data/tests.json")
let manifestData = try Data(contentsOf: manifestURL)
let bandsData = try Data(contentsOf: bandsURL)
let testsData = try Data(contentsOf: testsURL)

do {
    _ = try JSONDecoder().decode(DataManifest.self, from: manifestData)
    _ = try JSONDecoder().decode([Band].self, from: bandsData)
    _ = try JSONDecoder().decode([TestItem].self, from: testsData)
} catch {
    print("Data decode failure: \(error)")
    throw error
}

let catalog = try CatalogRepository().decodeCatalog(
    manifestData: manifestData,
    bandsData: bandsData,
    testsData: testsData
)

guard let n78 = catalog.bands.first(where: { $0.id == "NR.n78" }) else {
    fatalError("NR.n78 missing")
}

let engine = ChannelEngine()
let result = try engine.calculate(
    band: n78,
    mode: .channel,
    rawInput: "633984",
    inputDirection: .uplink
)

guard let frequency = result.rows.first?.frequencyMHz,
      abs(frequency - 3_509.76) < 0.000_001
else {
    fatalError("Unexpected NR frequency: \(result.rows.first?.frequencyMHz ?? -1)")
}

guard let lteB3 = catalog.bands.first(where: { $0.id == "LTE.B3" }) else {
    fatalError("LTE.B3 missing")
}

let paired = try engine.calculate(
    band: lteB3,
    mode: .channel,
    rawInput: "19575",
    inputDirection: .uplink
)

guard paired.rows.count == 2,
      abs(paired.rows[0].frequencyMHz - 1_747.5) < 0.000_001,
      paired.rows[1].channel == 1_575,
      abs(paired.rows[1].frequencyMHz - 1_842.5) < 0.000_001
else {
    fatalError("Unexpected LTE pairing result: \(paired.rows)")
}

print("Catalog: \(catalog.bands.count) bands, \(catalog.tests.count) tests")
print("NR n78/633984: \(ChannelFormatting.frequency(frequency))")
print("LTE B3/19575: UL \(paired.rows[0].channel) / DL \(paired.rows[1].channel)")
print("Runtime smoke test: PASS")
