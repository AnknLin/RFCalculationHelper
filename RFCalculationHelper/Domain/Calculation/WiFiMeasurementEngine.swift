import Foundation

struct WiFiMeasurementEngine: Sendable {
    func eirpDbm(
        conductedPowerDbm: Double,
        antennaGainDbi: Double,
        cableLossDb: Double
    ) -> Double {
        conductedPowerDbm + antennaGainDbi - cableLossDb
    }

    func powerSpectralDensityDbmPerMHz(
        powerDbm: Double,
        bandwidthMHz: Double
    ) throws -> Double {
        guard bandwidthMHz.isFinite, bandwidthMHz > 0 else {
            throw WiFiMeasurementError.invalidBandwidth
        }
        return powerDbm - 10 * log10(bandwidthMHz)
    }

    func thermalNoiseDbm(bandwidthMHz: Double) throws -> Double {
        guard bandwidthMHz.isFinite, bandwidthMHz > 0 else {
            throw WiFiMeasurementError.invalidBandwidth
        }
        return -174 + 10 * log10(bandwidthMHz * 1_000_000)
    }

    func sensitivityDbm(
        bandwidthMHz: Double,
        noiseFigureDb: Double,
        requiredSNRDb: Double
    ) throws -> Double {
        try thermalNoiseDbm(bandwidthMHz: bandwidthMHz)
            + noiseFigureDb
            + requiredSNRDb
    }

    func evmDb(percentRMS: Double) throws -> Double {
        guard percentRMS.isFinite, percentRMS > 0 else {
            throw WiFiMeasurementError.invalidEVM
        }
        return 20 * log10(percentRMS / 100)
    }

    func frequencyTolerance(
        centerFrequencyMHz: Double,
        ppm: Double
    ) -> (hz: Double, lowerMHz: Double, upperMHz: Double) {
        let toleranceMHz = centerFrequencyMHz * ppm * 0.000_001
        return (
            hz: toleranceMHz * 1_000_000,
            lowerMHz: centerFrequencyMHz - toleranceMHz,
            upperMHz: centerFrequencyMHz + toleranceMHz
        )
    }
}

enum WiFiMeasurementError: LocalizedError, Equatable {
    case invalidBandwidth
    case invalidEVM

    var errorDescription: String? {
        switch self {
        case .invalidBandwidth:
            "带宽必须大于 0 MHz"
        case .invalidEVM:
            "EVM 百分比必须大于 0"
        }
    }
}
