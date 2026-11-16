#!/usr/bin/env python3
"""Generate the bundled RF catalog from reviewed 3GPP source tables.

The 3GPP source documents are intentionally not checked into this repository.
Pass the extracted section documents with --spec-root (see README).
"""

from __future__ import annotations

import argparse
import json
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from extract_3gpp_docx_tables import load_tables


CHECKED_AT = "2026-11-15"
SCHEMA_VERSION = 2

SPECS = {
    "38.101-1": {
        "version": "20.1.0",
        "release": "20",
        "publishedAt": "2026-09",
        "url": "https://www.3gpp.org/ftp/Specs/archive/38_series/38.101-1/38101-1-k10.zip",
    },
    "38.101-2": {
        "version": "20.1.0",
        "release": "20",
        "publishedAt": "2026-09",
        "url": "https://www.3gpp.org/ftp/Specs/archive/38_series/38.101-2/38101-2-k10.zip",
    },
    "36.101": {
        "version": "20.1.0",
        "release": "20",
        "publishedAt": "2026-09",
        "url": "https://www.3gpp.org/ftp/Specs/archive/36_series/36.101/36101-k10.zip",
    },
    "25.101": {
        "version": "19.0.0",
        "release": "19",
        "publishedAt": "2025-09",
        "url": "https://www.3gpp.org/ftp/Specs/archive/25_series/25.101/25101-j00.zip",
    },
    "25.102": {
        "version": "19.0.0",
        "release": "19",
        "publishedAt": "2025-09",
        "url": "https://www.3gpp.org/ftp/Specs/archive/25_series/25.102/25102-j00.zip",
    },
    "45.005": {
        "version": "19.0.0",
        "release": "19",
        "publishedAt": "2025-09",
        "url": "https://www.3gpp.org/ftp/Specs/archive/45_series/45.005/45005-j00.zip",
    },
}

NR_BANDS = {
    "n1", "n2", "n3", "n5", "n7", "n8", "n12", "n13", "n14", "n18",
    "n20", "n24", "n25", "n26", "n28", "n29", "n30", "n31", "n34", "n38",
    "n39", "n40", "n41", "n46", "n47", "n48", "n50", "n51", "n53", "n54",
    "n65", "n66", "n67", "n68", "n70", "n71", "n72", "n74", "n75", "n76",
    "n77", "n78", "n79", "n80", "n81", "n82", "n83", "n84", "n85", "n86",
    "n87", "n88", "n89", "n90", "n91", "n92", "n93", "n94", "n95", "n96",
    "n97", "n98", "n99", "n100", "n101", "n102", "n104", "n105", "n106",
    "n109", "n110", "n115", "n257", "n258", "n259", "n260", "n261", "n262",
    "n263",
}


@dataclass(frozen=True)
class SourceKey:
    specification: str
    clause: str
    table: str | None = None
    anchor: str | None = None


def number(value: str) -> float | None:
    match = re.search(r"-?\d+(?:\.\d+)?", value.replace(",", "."))
    return float(match.group()) if match else None


def leading_integer(value: str) -> int | None:
    match = re.match(r"\s*(\d+)", value)
    return int(match.group(1)) if match else None


def range_values(value: str) -> tuple[float, float] | None:
    cleaned = (
        value.replace("\uf020", " ")
        .replace("\uf02d", "-")
        .replace("MHz", "")
        .replace(",", ".")
    )
    matches = re.findall(r"\d+(?:\.\d+)?", cleaned)
    if len(matches) < 2:
        return None
    return float(matches[0]), float(matches[1])


def channel_values(value: str) -> tuple[int, int] | None:
    cleaned = value.replace("\uf020", " ").replace("\uf02d", "-")
    matches = re.findall(r"\d+", cleaned)
    if len(matches) < 2:
        return None
    return int(matches[0]), int(matches[-1])


def source(key: SourceKey, suffix: str) -> dict[str, Any]:
    metadata = SPECS[key.specification]
    stable_id = re.sub(r"[^a-z0-9]+", "-", suffix.lower()).strip("-")
    stable_clause = re.sub(r"[^0-9a-z]+", "-", key.clause.lower()).strip("-")
    return {
        "id": f"src.{stable_id}.{key.specification.replace('.', '-')}.{stable_clause}",
        "specification": f"3GPP TS {key.specification}",
        "version": metadata["version"],
        "release": metadata["release"],
        "clause": key.clause,
        "table": key.table,
        "anchorText": key.anchor,
        "pageIndexHint": None,
        "checkedAt": CHECKED_AT,
        "sourceURL": metadata["url"],
    }


def frequency_range(direction: str, bounds: tuple[float, float]) -> dict[str, Any]:
    return {
        "direction": direction,
        "lowerMHz": bounds[0],
        "upperMHz": bounds[1],
    }


def channel_range(direction: str, bounds: tuple[int, int]) -> dict[str, Any]:
    return {"direction": direction, "lower": bounds[0], "upper": bounds[1]}


def plan(
    kind: str,
    *,
    uplink_offset: int | None = None,
    downlink_offset: int | None = None,
    reference_channel: int | None = None,
    raster_mhz: float | None = None,
    uplink_reference_mhz: float | None = None,
    downlink_reference_mhz: float | None = None,
) -> dict[str, Any]:
    return {
        "kind": kind,
        "uplinkOffset": uplink_offset,
        "downlinkOffset": downlink_offset,
        "referenceChannel": reference_channel,
        "rasterMHz": raster_mhz,
        "uplinkReferenceMHz": uplink_reference_mhz,
        "downlinkReferenceMHz": downlink_reference_mhz,
    }


def dedupe_sorted(values: list[float]) -> list[float]:
    return sorted({round(value, 4) for value in values})


def find_table(tables: list[tuple[str, list[list[str]]]], marker: str) -> list[list[str]]:
    matches = [rows for caption, rows in tables if marker in caption]
    if not matches:
        raise ValueError(f"Table not found: {marker}")
    return matches[0]


def nr_bandwidths(
    rows: list[list[str]],
    known_bands: set[str],
) -> dict[str, list[float]]:
    headers = [number(value) for value in rows[1][2:]]
    result: dict[str, list[float]] = {}
    current = ""
    ordered_bands = sorted(known_bands, key=len, reverse=True)

    def canonical(value: str) -> str | None:
        return next((band for band in ordered_bands if value.strip().startswith(band)), None)

    for row in rows[2:]:
        if not row:
            continue
        candidate = canonical(row[0])
        if candidate:
            current = candidate
            result.setdefault(current, [])
        if not current:
            continue
        for index, value in enumerate(row[2:]):
            if index >= len(headers) or headers[index] is None:
                continue
            if re.match(r"\d", value.strip()):
                result[current].append(headers[index])
    for key, values in result.items():
        result[key] = dedupe_sorted(values)
    return result


def parse_nr(
    band_rows: list[list[str]],
    channel_rows: list[list[str]],
    bandwidth_rows: list[list[str]],
    spec: str,
) -> list[dict[str, Any]]:
    ordered_bands = sorted(NR_BANDS, key=len, reverse=True)

    def canonical_band(value: str) -> str | None:
        cleaned = value.strip()
        return next((band for band in ordered_bands if cleaned.startswith(band)), None)

    channel_lookup: dict[str, list[list[str]]] = {}
    current_channel_band = ""
    for row in channel_rows[1:]:
        candidate = canonical_band(row[0]) if row else None
        if candidate:
            current_channel_band = candidate
        if current_channel_band:
            channel_lookup.setdefault(current_channel_band, []).append(row)

    widths = nr_bandwidths(bandwidth_rows, NR_BANDS)
    result: list[dict[str, Any]] = []

    for row in band_rows[1:]:
        if not row:
            continue
        band_name = canonical_band(row[0])
        if band_name is None:
            continue
        if len(row) >= 8:
            uplink_text = " ".join(row[1:4])
            downlink_text = " ".join(row[4:7])
            duplex_text = row[7]
        else:
            uplink_text, downlink_text, duplex_text = row[1], row[2], row[3]
        uplink = None if "N/A" in uplink_text else range_values(uplink_text)
        downlink = None if "N/A" in downlink_text else range_values(downlink_text)
        duplex = "tdd" if duplex_text.startswith("TDD") else (
            "sdl" if duplex_text.startswith("SDL") else
            "sul" if duplex_text.startswith("SUL") else
            "fdd"
        )
        if band_name in {"n91", "n92", "n93", "n94", "n109"}:
            duplex = "variable"

        ranges: list[dict[str, Any]] = []
        channel_ranges: list[dict[str, Any]] = []
        if uplink:
            ranges.append(frequency_range("uplink", uplink))
        if downlink:
            ranges.append(frequency_range("downlink", downlink))
        if duplex == "tdd" and uplink:
            ranges = [frequency_range("uplinkDownlink", uplink)]

        channel_rows_for_band = channel_lookup.get(band_name, [])
        if channel_rows_for_band:
            first_row = channel_rows_for_band[0]
            if canonical_band(first_row[0]):
                payload = first_row[2:]
            else:
                payload = first_row[1:]
            if len(payload) == 1 and "–" in payload[0] and "<" in payload[0]:
                shared_channels = channel_values(payload[0])
                if shared_channels:
                    channel_ranges.append(channel_range("uplinkDownlink", shared_channels))
            elif len(payload) >= 2:
                uplink_channels = None if "N/A" in payload[0] else channel_values(payload[0])
                downlink_channels = None if "N/A" in payload[1] else channel_values(payload[1])
                if uplink_channels:
                    channel_ranges.append(channel_range(
                        "uplinkDownlink" if duplex == "tdd" else "uplink",
                        uplink_channels,
                    ))
                if downlink_channels and not (
                    duplex == "tdd" and uplink_channels == downlink_channels
                ):
                    channel_ranges.append(channel_range("downlink", downlink_channels))

        pairing_offset = None
        if uplink and downlink and duplex == "fdd":
            pairing_offset = round(downlink[0] - uplink[0], 6)

        notes = []
        if band_name in {"n46", "n96", "n102", "n263"}:
            notes.append("该频段包含共享频谱或其他受限信道配置，请继续查看规范中的附加 NREF 表。")
        if band_name in {"n91", "n92", "n93", "n94", "n109"}:
            notes.append("上下行采用独立或可变频率关系，不自动推导另一方向的配对信道。")
        if band_name == "n78":
            notes.append("部分地区的实际可用频率范围可能小于规范总范围。")

        display = band_name.upper()
        source_key = SourceKey(
            spec,
            "5.2 / 5.4.2.3",
            "5.2-1 / 5.4.2.3-1",
            band_name,
        )
        result.append({
            "id": f"NR.{band_name}",
            "rat": "NR",
            "displayName": display,
            "aliases": [band_name, f"NR {band_name}", f"Band {band_name[1:]}"],
            "duplexMode": duplex,
            "frequencyRanges": ranges,
            "channelRanges": channel_ranges,
            "channelPlan": plan("nrGlobal" if channel_ranges else "frequencyOnly"),
            "bandwidthsMHz": widths.get(band_name, []),
            "reviewStatus": "reviewed",
            "notes": " ".join(notes) or None,
            "sources": [source(source_key, f"nr-{band_name}")],
            "pairingOffsetMHz": pairing_offset,
        })

    return result


def lte_bandwidths(rows: list[list[str]]) -> dict[int, list[float]]:
    headers = [number(value) for value in rows[1][1:]]
    result: dict[int, list[float]] = {}
    for row in rows[2:]:
        if not row:
            continue
        band = leading_integer(row[0])
        if band is None:
            continue
        values: list[float] = []
        for index, cell in enumerate(row[1:]):
            if index < len(headers) and headers[index] is not None and cell.strip().startswith("Yes"):
                values.append(headers[index])
        result[band] = dedupe_sorted(values)
    return result


def parse_lte(
    band_rows: list[list[str]],
    channel_rows: list[list[str]],
    bandwidth_rows: list[list[str]],
) -> list[dict[str, Any]]:
    known_band_codes = sorted(
        list(range(1, 6))
        + list(range(7, 15))
        + list(range(17, 23))
        + list(range(24, 55))
        + list(range(65, 77))
        + [6, 15, 16, 23, 64, 85, 87, 88, 103, 106, 111],
        key=lambda value: len(str(value)),
        reverse=True,
    )

    def band_code(value: str) -> int | None:
        digits = value.strip()
        for candidate in known_band_codes:
            if digits.startswith(str(candidate)):
                return candidate
        return None

    channel_lookup: dict[int, list[str]] = {}
    for row in channel_rows[2:]:
        if not row:
            continue
        band = band_code(row[0])
        if band is not None:
            channel_lookup[band] = row

    widths = lte_bandwidths(bandwidth_rows)
    sdl_bandwidth_fallback = {
        29: [5, 10],
        32: [5, 10, 20],
        67: [5, 10, 15, 20],
        69: [5, 10],
        75: [5, 10, 15, 20],
        76: [5, 10],
    }
    result: list[dict[str, Any]] = []
    for row in band_rows[2:]:
        if not row:
            continue
        band = band_code(row[0])
        if band is None or band in {6, 15, 16, 23, 64}:
            continue

        values = row[1:]
        if len(row) == 6 and "N/A" in row[1]:
            uplink_text = "N/A"
            downlink_text = " ".join(row[2:5])
            duplex_text = row[5]
        else:
            uplink_text = " ".join(values[:3])
            downlink_text = " ".join(values[3:6])
            duplex_text = values[6] if len(values) > 6 else "FDD"
        uplink = None if "N/A" in uplink_text else range_values(uplink_text)
        downlink = None if "N/A" in downlink_text else range_values(downlink_text)
        if downlink is None:
            continue

        if "TDD" in duplex_text:
            duplex = "tdd"
        elif uplink is None:
            duplex = "sdl"
        else:
            duplex = "fdd"

        channel_row = channel_lookup.get(band)
        if channel_row is None or len(channel_row) < 5:
            continue
        dl_offset = int(number(channel_row[2]) or 0)
        dl_channels = channel_values(channel_row[3])
        if len(channel_row) >= 7 and channel_row[5] != "N/A":
            ul_offset = int(number(channel_row[5]) or 0)
            ul_channels = channel_values(channel_row[6])
        else:
            ul_offset = None
            ul_channels = None
        if dl_channels is None:
            continue

        ranges: list[dict[str, Any]] = []
        channels: list[dict[str, Any]] = []
        if uplink:
            ranges.append(frequency_range("uplink", uplink))
        if downlink:
            ranges.append(frequency_range("downlink", downlink))
        if duplex == "tdd":
            ranges = [frequency_range("uplinkDownlink", uplink or downlink)]
            channels.append(channel_range("uplinkDownlink", ul_channels or dl_channels))
        else:
            if ul_channels and uplink:
                channels.append(channel_range("uplink", ul_channels))
            if dl_channels and downlink:
                channels.append(channel_range("downlink", dl_channels))

        pairing_offset = None
        if uplink and downlink and duplex == "fdd":
            pairing_offset = round(downlink[0] - uplink[0], 6)

        note = None
        if band in {46, 47, 48, 49, 50, 51, 52, 53, 54}:
            note = "共享频谱、V2X 或其他受限部署条件以 TS 36.101 对应注释为准。"
        elif band in {29, 32, 67, 69, 75, 76}:
            note = "仅定义下行载波，不能单独推导上行配对频率。"
        elif band == 111:
            note = "规范目标为 HD-FDD；部分大尺寸设备可采用其他实现方式。"

        result.append({
            "id": f"LTE.B{band}",
            "rat": "LTE",
            "displayName": f"B{band}",
            "aliases": [f"Band {band}", f"E-UTRA {band}"],
            "duplexMode": duplex,
            "frequencyRanges": ranges,
            "channelRanges": channels,
            "channelPlan": plan(
                "lteFormula",
                uplink_offset=ul_offset,
                downlink_offset=dl_offset,
            ),
            "bandwidthsMHz": widths.get(band, sdl_bandwidth_fallback.get(band, [])),
            "reviewStatus": "reviewed",
            "notes": note,
            "sources": [source(SourceKey(
                "36.101",
                "5.5 / 5.6.1 / 5.7.3",
                "5.5-1 / 5.6.1-1 / 5.7.3-1",
                f"Band {band}",
            ), f"lte-b{band}")],
            "pairingOffsetMHz": pairing_offset,
        })

    return result


def parse_utra_fdd(
    band_rows: list[list[str]],
    channel_rows: list[list[str]],
) -> list[dict[str, Any]]:
    result: list[dict[str, Any]] = []
    for row in band_rows[3:]:
        if not row or not re.fullmatch(r"[IVX]+", row[0].strip()):
            continue
        name = row[0].strip()
        values = [number(value) for value in row[1:]]
        if len(values) < 6 or any(value is None for value in values):
            continue
        ul_offset, ul_low, ul_high, dl_offset, dl_low, dl_high = values[:6]

        channel_row = next((r for r in channel_rows if r and r[0].strip() == name), None)
        if channel_row is None or len(channel_row) < 3:
            continue
        ul_channels = channel_values(channel_row[1])
        dl_channels = channel_values(channel_row[3] if len(channel_row) > 3 else "")
        if ul_channels is None or dl_channels is None:
            continue

        result.append({
            "id": f"UTRA.FDD.{name}",
            "rat": "UTRA",
            "displayName": f"UMTS {name}",
            "aliases": [f"UTRA Band {name}", f"UMTS Band {name}", f"WCDMA {name}"],
            "duplexMode": "fdd",
            "frequencyRanges": [
                frequency_range("uplink", (ul_low, ul_high)),
                frequency_range("downlink", (dl_low, dl_high)),
            ],
            "channelRanges": [
                channel_range("uplink", ul_channels),
                channel_range("downlink", dl_channels),
            ],
            "channelPlan": plan(
                "linear",
                reference_channel=0,
                raster_mhz=0.2,
                uplink_reference_mhz=ul_offset,
                downlink_reference_mhz=dl_offset,
            ),
            "bandwidthsMHz": [5],
            "reviewStatus": "reviewed",
            "notes": "表中为通用 UARFCN；TS 25.101 Table 5.1A/5.2 的附加信道未自动展开。",
            "sources": [source(SourceKey(
                "25.101",
                "5.2 / 5.4.4",
                "5.1 / 5.2",
                name,
            ), f"utra-fdd-{name}")],
            "pairingOffsetMHz": round(dl_low - ul_low, 6),
        })
    return result


TDD_BANDS = [
    ("A_LOW", "a · 1900", (1900, 1920), (9512, 9588), (9504, 9596), "a-1900"),
    ("A_HIGH", "a · 2010", (2010, 2025), (10062, 10113), (10054, 10121), "a-2010"),
    ("B_LOW", "b · 1850", (1850, 1910), (9262, 9538), (9254, 9546), "b-1850"),
    ("B_HIGH", "b · 1930", (1930, 1990), (9662, 9938), (9654, 9946), "b-1930"),
    ("C", "c", (1910, 1930), (9562, 9638), (9554, 9646), "c"),
    ("D", "d", (2570, 2620), (12862, 13088), (12854, 13096), "d"),
    ("E", "e", (2300, 2400), (11504, 11996), (11504, 11996), "e"),
    ("F", "f", (1880, 1920), (9404, 9596), (9404, 9596), "f"),
]


def parse_utra_tdd() -> list[dict[str, Any]]:
    result: list[dict[str, Any]] = []
    for suffix, label, frequencies, channels_384, channels_128, anchor in TDD_BANDS:
        for chip_rate, channels in (("3.84", channels_384), ("1.28", channels_128)):
            band_id = f"UTRA.TDD.{suffix}.{chip_rate.replace('.', '_')}"
            result.append({
                "id": band_id,
                "rat": "UTRA",
                "displayName": f"TDD {label} · {chip_rate}M",
                "aliases": [
                    f"UTRA TDD {label}",
                    f"TD-SCDMA {label}" if chip_rate == "1.28" else f"TDD {label}",
                ],
                "duplexMode": "tdd",
                "frequencyRanges": [frequency_range("uplinkDownlink", frequencies)],
                "channelRanges": [channel_range("uplinkDownlink", channels)],
                "channelPlan": plan(
                    "linear",
                    reference_channel=0,
                    raster_mhz=0.2,
                    uplink_reference_mhz=0,
                    downlink_reference_mhz=0,
                ),
                "bandwidthsMHz": [1.6 if chip_rate == "1.28" else 5],
                "reviewStatus": "reviewed",
                "notes": "TDD 上下行共用载波；1.28 Mcps 频段主要对应 TD-SCDMA 部署。",
                "sources": [source(SourceKey(
                    "25.102",
                    "5.2 / 5.4.4",
                    "5.1 / 5.2 / 5.3",
                    f"band {anchor}",
                ), f"utra-tdd-{anchor}-{chip_rate}")],
                "pairingOffsetMHz": None,
            })
    return result


def fixed_geran_band(
    suffix: str,
    display: str,
    aliases: list[str],
    uplink: tuple[float, float],
    downlink: tuple[float, float],
    channels: tuple[tuple[int, int], ...],
    ul_reference: float,
    dl_reference: float,
    reference_channel: int,
    note: str | None = None,
) -> dict[str, Any]:
    channel_ranges = [channel_range("uplink", value) for value in channels]
    channel_ranges += [channel_range("downlink", value) for value in channels]
    return {
        "id": f"GERAN.{suffix}",
        "rat": "GERAN",
        "displayName": display,
        "aliases": aliases,
        "duplexMode": "fdd",
        "frequencyRanges": [
            frequency_range("uplink", uplink),
            frequency_range("downlink", downlink),
        ],
        "channelRanges": channel_ranges,
        "channelPlan": plan(
            "linear",
            reference_channel=reference_channel,
            raster_mhz=0.2,
            uplink_reference_mhz=ul_reference,
            downlink_reference_mhz=dl_reference,
        ),
        "bandwidthsMHz": [0.2],
        "reviewStatus": "reviewed",
        "notes": note,
        "sources": [source(SourceKey(
            "45.005",
            "2",
            "2-2",
            display,
        ), f"geran-{suffix.lower()}")],
        "pairingOffsetMHz": round(downlink[0] - uplink[0], 6),
    }


def dynamic_geran_band(
    suffix: str,
    display: str,
    aliases: list[str],
    uplink: tuple[float, float],
    downlink: tuple[float, float],
) -> dict[str, Any]:
    return {
        "id": f"GERAN.{suffix}",
        "rat": "GERAN",
        "displayName": display,
        "aliases": aliases,
        "duplexMode": "fdd",
        "frequencyRanges": [
            frequency_range("uplink", uplink),
            frequency_range("downlink", downlink),
        ],
        "channelRanges": [],
        "channelPlan": plan("frequencyOnly"),
        "bandwidthsMHz": [0.2],
        "reviewStatus": "reviewed",
        "notes": "该 GSM 频段使用动态 ARFCN 映射，未获得网络 GSM_Band/ARFCN 参数时无法给出唯一信道号。",
        "sources": [source(SourceKey(
            "45.005",
            "2",
            "2-1",
            display,
        ), f"geran-{suffix.lower()}")],
        "pairingOffsetMHz": round(downlink[0] - uplink[0], 6),
    }


def geran_bands() -> list[dict[str, Any]]:
    bands = [
        dynamic_geran_band(
            "T_GSM_380", "T-GSM 380",
            ["GSM 380", "T-GSM380"], (380.2, 389.8), (390.2, 399.8),
        ),
        dynamic_geran_band(
            "T_GSM_410", "T-GSM 410",
            ["GSM 410", "T-GSM410"], (410.2, 419.8), (420.2, 429.8),
        ),
        fixed_geran_band(
            "GSM_450", "GSM 450", ["GSM450", "450"],
            (450.4, 457.6), (460.4, 467.6), ((259, 293),),
            450.6, 460.6, 259,
        ),
        fixed_geran_band(
            "GSM_480", "GSM 480", ["GSM480", "480"],
            (478.8, 486.0), (488.8, 496.0), ((306, 340),),
            479.0, 489.0, 306,
        ),
        dynamic_geran_band(
            "GSM_710", "GSM 710", ["GSM710", "700"],
            (698.0, 716.0), (728.0, 746.0),
        ),
        dynamic_geran_band(
            "GSM_750", "GSM 750", ["GSM750", "750"],
            (777.0, 793.0), (747.0, 763.0),
        ),
        dynamic_geran_band(
            "T_GSM_810", "T-GSM 810", ["GSM810", "T-GSM810"],
            (806.0, 821.0), (851.0, 866.0),
        ),
        fixed_geran_band(
            "GSM_850", "GSM 850", ["GSM850", "850"],
            (824.0, 849.0), (869.0, 894.0), ((128, 251),),
            824.2, 869.2, 128,
        ),
        fixed_geran_band(
            "P_GSM_900", "P-GSM 900", ["P-GSM", "Primary GSM 900"],
            (890.0, 915.0), (935.0, 960.0), ((1, 124),),
            890.2, 935.2, 1,
        ),
        fixed_geran_band(
            "E_GSM_900", "E-GSM 900 · 扩展", ["E-GSM", "Extended GSM 900"],
            (880.0, 890.0), (925.0, 935.0), ((975, 1023),),
            890.0, 935.0, 1024,
            note="E-GSM 的 880–890 MHz 扩展段；890–915 MHz 主段请使用 P-GSM 900。",
        ),
        fixed_geran_band(
            "R_GSM_900", "R-GSM 900 · 铁路扩展", ["R-GSM", "Railways GSM 900"],
            (876.0, 880.0), (921.0, 925.0), ((955, 974),),
            890.0, 935.0, 1024,
            note="R-GSM 的 876–880 MHz 铁路扩展段；采用 890 + 0.2 × (n − 1024) MHz 公式。",
        ),
        fixed_geran_band(
            "ER_GSM_900", "ER-GSM 900 · 铁路扩展", ["ER-GSM", "Extended Railways GSM 900"],
            (873.0, 876.0), (918.0, 921.0), ((940, 954),),
            890.0, 935.0, 1024,
            note="ER-GSM 的 873–876 MHz 扩展段；采用 890 + 0.2 × (n − 1024) MHz 公式。",
        ),
        fixed_geran_band(
            "DCS_1800", "DCS 1800", ["DCS1800", "GSM 1800", "1800"],
            (1710.0, 1785.0), (1805.0, 1880.0), ((512, 885),),
            1710.2, 1805.2, 512,
        ),
        fixed_geran_band(
            "PCS_1900", "PCS 1900", ["PCS1900", "GSM 1900", "1900"],
            (1850.0, 1910.0), (1930.0, 1990.0), ((512, 810),),
            1850.2, 1930.2, 512,
        ),
    ]
    return bands


def condition(identifier: str, name: str, value: str) -> dict[str, Any]:
    return {"id": identifier, "name": name, "value": value}


def requirement(
    identifier: str,
    metric: str,
    comparison: str,
    value: float | None,
    unit: str | None,
    note: str | None = None,
    display_value: str | None = None,
) -> dict[str, Any]:
    return {
        "id": identifier,
        "metric": metric,
        "comparison": comparison,
        "value": value,
        "unit": unit,
        "note": note,
        "displayValue": display_value,
    }


def test(
    identifier: str,
    rat: str,
    category: str,
    title: str,
    summary: str,
    source_keys: list[SourceKey],
    *,
    conditions: list[dict[str, Any]] | None = None,
    requirements: list[dict[str, Any]] | None = None,
    band_ids: list[str] | None = None,
    note: str | None = None,
) -> dict[str, Any]:
    return {
        "id": identifier,
        "rat": rat,
        "category": category,
        "title": title,
        "summary": summary,
        "applicableBandIDs": band_ids or [],
        "conditions": conditions or [],
        "requirements": requirements or [],
        "sources": [
            source(key, f"test-{identifier.lower()}-{index}")
            for index, key in enumerate(source_keys)
        ],
        "reviewStatus": "reviewed",
        "updatedAt": CHECKED_AT,
        "profiles": [{
            "id": f"{identifier}.profile",
            "applicableBandIDs": band_ids or [],
            "conditions": conditions or [],
            "requirements": requirements or [],
            "note": note,
        }] if note else [],
    }


def common_rf_tests(
    rat: str,
    spec: str,
    family: str,
    *,
    band_ids: list[str] | None = None,
) -> list[dict[str, Any]]:
    prefix = f"{rat}.{family}"
    source_prefix = spec
    return [
        test(
            f"{prefix}.TX.MAX_POWER", rat, "transmitter", "最大输出功率",
            "验证 UE 在目标功率等级、带宽和分配条件下的最大输出功率。",
            [SourceKey(source_prefix, "6.2.1", None, "Maximum output power")],
            conditions=[
                condition(f"{prefix}.power.1", "默认功率等级", "Power Class 3"),
                condition(f"{prefix}.power.2", "测试信道", "低 / 中 / 高"),
            ],
            requirements=[
                requirement(f"{prefix}.power.r1", "标称最大功率", "按频段/功率等级表", None, "dBm",
                            "必须按目标频段、功率等级、带宽和容差例外逐项核对。"),
            ],
            band_ids=band_ids,
        ),
        test(
            f"{prefix}.TX.FREQUENCY_ERROR", rat, "transmitter", "频率误差",
            "验证 UE 调制载波相对参考频率的长期频率误差。",
            [SourceKey(source_prefix, "6.4.1", None, "Frequency error")],
            conditions=[condition(f"{prefix}.freq.1", "观测区间", "≥1 ms 累积测量")],
            requirements=[requirement(f"{prefix}.freq.r1", "频率误差", "≤", 0.1, "ppm")],
            band_ids=band_ids,
        ),
        test(
            f"{prefix}.TX.MODULATION", rat, "transmitter", "发射调制质量",
            "记录 EVM、载波泄漏和调制相关误差；门限随调制阶数或码域配置变化。",
            [SourceKey(source_prefix, "6.4.2 / 6.5.2", None, "Modulation quality")],
            conditions=[condition(f"{prefix}.mod.1", "调制", "按测试配置")],
            requirements=[
                requirement(f"{prefix}.mod.r1", "EVM / 矢量幅度", "按调制表", None, None,
                            "QPSK、16QAM、64QAM、256QAM 等不可合并为单一门限。"),
            ],
            band_ids=band_ids,
        ),
        test(
            f"{prefix}.TX.SPECTRUM", rat, "transmitter", "发射频谱与 ACLR",
            "验证占用带宽、频谱发射模板、邻道泄漏比和杂散发射。",
            [SourceKey(source_prefix, "6.5.2 / 6.5.3", None, "ACLR")],
            conditions=[
                condition(f"{prefix}.spec.1", "信道带宽", "按频段支持范围"),
                condition(f"{prefix}.spec.2", "频谱配置", "低 / 中 / 高信道"),
            ],
            requirements=[
                requirement(f"{prefix}.spec.r1", "发射频谱", "按带宽/频段表", None, None),
            ],
            band_ids=band_ids,
        ),
        test(
            f"{prefix}.RX.REFSENS", rat, "receiver", "参考灵敏度",
            "在指定参考测量信道下验证最低接收功率和吞吐量。",
            [SourceKey(source_prefix, "7.3", None, "Reference sensitivity")],
            conditions=[
                condition(f"{prefix}.ref.1", "天线端口", "2Rx 为基线；4/6/8Rx 另加偏置"),
                condition(f"{prefix}.ref.2", "吞吐量", "≥ 95% 最大吞吐量"),
                condition(f"{prefix}.ref.3", "信道带宽", "按频段支持范围"),
            ],
            requirements=[
                requirement(f"{prefix}.ref.r1", "REFSENS", "按频段/带宽表", None, "dBm",
                            "使用规范中的 REFSENS 表和频段特例；不能跨频段复用单一数值。"),
            ],
            band_ids=band_ids,
        ),
        test(
            f"{prefix}.RX.SELECTIVITY", rat, "receiver", "邻道选择性",
            "验证存在邻道干扰时的接收机选择性和吞吐量。",
            [SourceKey(source_prefix, "7.5", None, "Adjacent channel selectivity")],
            conditions=[condition(f"{prefix}.acs.1", "信道带宽", "按频段支持范围")],
            requirements=[requirement(f"{prefix}.acs.r1", "ACS", "按带宽表", None, "dB")],
            band_ids=band_ids,
        ),
        test(
            f"{prefix}.RX.BLOCKING", rat, "receiver", "阻塞与杂散响应",
            "验证带内、带外、窄带阻塞以及接收机杂散响应。",
            [SourceKey(source_prefix, "7.6 / 7.7", None, "Blocking characteristics")],
            conditions=[condition(f"{prefix}.block.1", "干扰源", "CW / 调制干扰")],
            requirements=[requirement(f"{prefix}.block.r1", "阻塞门限", "按频段表", None, "dBm")],
            band_ids=band_ids,
        ),
        test(
            f"{prefix}.RX.INTERMOD", rat, "receiver", "接收互调",
            "验证双音干扰下互调产物对接收性能的影响。",
            [SourceKey(source_prefix, "7.8", None, "Intermodulation characteristics")],
            conditions=[condition(f"{prefix}.imd.1", "干扰", "两个 CW 干扰源")],
            requirements=[requirement(f"{prefix}.imd.r1", "互调", "按频段表", None, "dBm")],
            band_ids=band_ids,
        ),
    ]


def geran_tests() -> list[dict[str, Any]]:
    spec = SourceKey
    return [
        test(
            "GERAN.TX.MAX_POWER", "GERAN", "transmitter", "MS 最大输出功率",
            "验证 GMSK、8-PSK 等调制下各功率等级的标称最大功率与容差。",
            [spec("45.005", "4.1.1", "4.1-1", "MS maximum output power")],
            conditions=[
                condition("geran.power.1", "功率等级", "按 Small / Micro / Pico BTS 与 MS 类别"),
                condition("geran.power.2", "频段变体", "按具体 GSM 频段"),
            ],
            requirements=[requirement("geran.power.r1", "最大输出功率", "按功率等级表", None, "dBm")],
        ),
        test(
            "GERAN.TX.FREQUENCY_ERROR", "GERAN", "transmitter", "频率误差",
            "验证移动台载波频率误差。",
            [spec("45.005", "4.1.1", None, "frequency error")],
            conditions=[condition("geran.freq.1", "调制", "GMSK / 8-PSK")],
            requirements=[requirement("geran.freq.r1", "频率误差", "≤", 0.1, "ppm")],
        ),
        test(
            "GERAN.TX.PHASE_ERROR", "GERAN", "transmitter", "相位误差",
            "验证 GMSK 调制质量中的 RMS 与峰值相位误差。",
            [spec("45.005", "4.1.2", None, "phase error")],
            conditions=[condition("geran.phase.1", "测试信号", "GMSK 伪随机序列")],
            requirements=[
                requirement("geran.phase.r1", "RMS 相位误差", "≤", 5, "°"),
                requirement("geran.phase.r2", "峰值相位误差", "≤", 20, "°"),
            ],
        ),
        test(
            "GERAN.TX.RF_SPECTRUM", "GERAN", "transmitter", "输出射频频谱",
            "验证调制频谱、开关瞬态频谱和频谱包络。",
            [spec("45.005", "4.2", None, "Output RF spectrum")],
            conditions=[condition("geran.spectrum.1", "功率等级", "按目标配置")],
            requirements=[requirement("geran.spectrum.r1", "输出射频频谱", "按偏移/功率表", None, "dB")],
        ),
        test(
            "GERAN.TX.SPURIOUS", "GERAN", "transmitter", "发射杂散",
            "验证发射频段外杂散与互调产物。",
            [spec("45.005", "4.3 / 4.4", None, "Spurious emissions")],
            conditions=[condition("geran.spurious.1", "测量带宽", "按频率范围")],
            requirements=[requirement("geran.spurious.r1", "杂散峰值", "≤", None, "dBm")],
        ),
        test(
            "GERAN.RX.SENSITIVITY", "GERAN", "receiver", "参考灵敏度",
            "验证各 GSM 频段、信道和传播条件组合下的参考灵敏度。",
            [spec("45.005", "5", None, "Reference sensitivity")],
            conditions=[
                condition("geran.rx.1", "传播条件", "TU / RA / HT"),
                condition("geran.rx.2", "频段与信道", "按目标频段表"),
            ],
            requirements=[requirement("geran.rx.r1", "参考灵敏度", "按频段/传播表", None, "dBm")],
        ),
        test(
            "GERAN.RX.BLOCKING", "GERAN", "receiver", "阻塞与 AM 抑制",
            "验证接收机阻塞、AM 抑制和互调抗扰度。",
            [spec("45.005", "5", None, "Blocking and AM suppression")],
            conditions=[condition("geran.block.1", "干扰源", "CW / 调制干扰")],
            requirements=[requirement("geran.block.r1", "抗扰度", "按频段/传播表", None, "dBm")],
        ),
    ]


def parse_reference_sensitivity_value(text: str) -> float | None:
    cleaned = text.replace("\uf020", " ").replace("\uf02d", "-")
    match = re.match(r"\s*(-?\d+(?:\.\d+)?)", cleaned)
    if not match:
        return None

    raw = match.group(1)
    if "." in raw:
        value = round(float(raw), 1)
        return value if -140 <= value <= -50 else None

    value = int(raw)
    while abs(value) > 140 and abs(value) >= 1_000:
        value //= 10
    return float(value) if -140 <= value <= -50 else None


def lte_reference_sensitivity_profiles(rows: list[list[str]]) -> list[dict[str, Any]]:
    headers = [number(value) for value in rows[1][1:7]]
    profiles: list[dict[str, Any]] = []

    for row in rows[2:]:
        if not row:
            continue
        band_id = leading_integer(row[0])
        if band_id is None or band_id in {6, 15, 16, 23, 64}:
            continue

        requirements: list[dict[str, Any]] = []
        for index, value_text in enumerate(row[1:7]):
            bandwidth = headers[index] if index < len(headers) else None
            value = parse_reference_sensitivity_value(value_text)
            if bandwidth is None or value is None:
                continue
            requirements.append(requirement(
                f"LTE.B{band_id}.refsens.{bandwidth:g}".replace(".", "_"),
                f"REFSENS · {bandwidth:g} MHz",
                "=",
                value,
                "dBm",
            ))

        if requirements:
            profiles.append({
                "id": f"LTE.B{band_id}.refsens",
                "applicableBandIDs": [f"LTE.B{band_id}"],
                "conditions": [
                    condition(
                        f"LTE.B{band_id}.refsens.antenna",
                        "接收天线基线",
                        "2Rx",
                    ),
                    condition(
                        f"LTE.B{band_id}.refsens.throughput",
                        "吞吐量条件",
                        "≥95% 最大吞吐量",
                    ),
                ],
                "requirements": requirements,
                "note": "数值来自 TS 36.101 Table 7.3.1-1；4Rx/6Rx/8Rx 偏置和频段例外需继续叠加。",
            })
    return profiles


def nr_fdd_reference_sensitivity_profiles(
    rows: list[list[str]],
) -> list[dict[str, Any]]:
    headers = [number(value) for value in rows[1][2:]]
    profiles: list[dict[str, Any]] = []
    current_band = ""

    for row in rows[2:]:
        if not row:
            continue
        candidate = next(
            (band for band in sorted(NR_BANDS, key=len, reverse=True)
             if row[0].strip().startswith(band)),
            None,
        )
        if candidate:
            current_band = candidate
        if not current_band or len(row) < 3:
            continue

        scs = leading_integer(row[1])
        if scs is None:
            continue
        requirements: list[dict[str, Any]] = []
        for index, value_text in enumerate(row[2:]):
            bandwidth = headers[index] if index < len(headers) else None
            value = parse_reference_sensitivity_value(value_text)
            if bandwidth is None or value is None:
                continue
            requirements.append(requirement(
                f"NR.{current_band}.refsens.{scs}.{bandwidth:g}".replace(".", "_"),
                f"REFSENS · {bandwidth:g} MHz · SCS {scs} kHz",
                "=",
                value,
                "dBm",
            ))

        if requirements:
            profiles.append({
                "id": f"NR.{current_band}.refsens.{scs}",
                "applicableBandIDs": [f"NR.{current_band}"],
                "conditions": [
                    condition(
                        f"NR.{current_band}.refsens.{scs}.antenna",
                        "接收天线基线",
                        "2Rx",
                    ),
                    condition(
                        f"NR.{current_band}.refsens.{scs}.throughput",
                        "吞吐量条件",
                        "≥95% 最大吞吐量",
                    ),
                ],
                "requirements": requirements,
                "note": "数值来自 TS 38.101-1 Table 7.3.2-1a；4/6/8Rx 偏置和频段例外需继续叠加。",
            })
    return profiles


def nr_tdd_reference_sensitivity_profiles(
    rows: list[list[str]],
) -> list[dict[str, Any]]:
    profiles: list[dict[str, Any]] = []
    current_bands: list[str] = []
    ordered_bands = sorted(NR_BANDS, key=len, reverse=True)

    def canonical_bands(text: str) -> list[str]:
        values: list[str] = []
        for part in text.split(","):
            cleaned = part.strip()
            match = next((band for band in ordered_bands if cleaned.startswith(band)), None)
            if match and match not in values:
                values.append(match)
        return values

    for row in rows[2:]:
        if not row or len(row) < 4:
            continue
        candidates = canonical_bands(row[0])
        if candidates:
            current_bands = candidates
        if not current_bands:
            continue

        scs = leading_integer(row[1])
        bandwidths = [
            float(value)
            for value in re.findall(r"\d+(?:\.\d+)?", row[2])
        ]
        formula = row[3].replace("\uf020", " ").replace("\uf02d", "-").strip()
        if scs is None or not bandwidths or not formula:
            continue

        requirements: list[dict[str, Any]] = []
        for bandwidth in bandwidths:
            fixed_value = None
            if re.fullmatch(r"-?\d+(?:\.\d+)?", formula):
                fixed_value = float(formula)
            requirements.append(requirement(
                f"NR.{current_bands[0]}.tdd.refsens.{scs}.{bandwidth:g}".replace(".", "_"),
                f"REFSENS · {bandwidth:g} MHz · SCS {scs} kHz",
                "=" if fixed_value is not None else "公式",
                fixed_value,
                "dBm",
                display_value=f"{fixed_value:g} dBm" if fixed_value is not None else f"{formula} dBm",
            ))

        profiles.append({
            "id": f"NR.{current_bands[0]}.tdd.refsens.{scs}",
            "applicableBandIDs": [f"NR.{band}" for band in current_bands],
            "conditions": [
                condition(
                    f"NR.{current_bands[0]}.tdd.refsens.{scs}.antenna",
                    "接收天线基线",
                    "2Rx",
                ),
                condition(
                    f"NR.{current_bands[0]}.tdd.refsens.{scs}.throughput",
                    "吞吐量条件",
                    "≥95% 最大吞吐量",
                ),
            ],
            "requirements": requirements,
            "note": "公式来自 TS 38.101-1 Table 7.3.2-1b；NRB 取对应带宽的最大传输配置，并继续叠加频段例外。",
        })
    return profiles


def attach_profiles(
    tests: list[dict[str, Any]],
    test_id: str,
    profiles: list[dict[str, Any]],
) -> None:
    for item in tests:
        if item["id"] == test_id:
            item["profiles"] = profiles
            return
    raise ValueError(f"Test not found for profiles: {test_id}")


def validate_catalog(bands: list[dict[str, Any]], tests: list[dict[str, Any]]) -> None:
    band_ids = [band["id"] for band in bands]
    if len(band_ids) != len(set(band_ids)):
        duplicates = sorted({value for value in band_ids if band_ids.count(value) > 1})
        raise ValueError(f"Duplicate band IDs: {duplicates}")
    test_ids = [item["id"] for item in tests]
    if len(test_ids) != len(set(test_ids)):
        raise ValueError("Duplicate test IDs")
    known = set(band_ids)
    for item in tests:
        unknown = set(item["applicableBandIDs"]) - known
        if unknown:
            raise ValueError(f"{item['id']} references unknown bands: {sorted(unknown)}")
    for band in bands:
        if not band["frequencyRanges"]:
            raise ValueError(f"{band['id']} has no frequency ranges")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--spec-root", type=Path, required=True)
    parser.add_argument(
        "--output-root",
        type=Path,
        default=Path("RFCalculationHelper/Resources/Data"),
    )
    args = parser.parse_args()

    root = args.spec_root
    nr_fr1_tables = load_tables(root / "38101-1-k10_s00-05.docx")
    nr_receiver_tables = load_tables(root / "38101-1-k10_s07-XX.docx")
    nr_fr2_tables = load_tables(root / "38101-2-k10.docx")
    lte_tables = load_tables(root / "36101-k10_s00-07.docx")
    utra_fdd_tables = load_tables(root / "25101-j00.docx")

    nr_fr1 = parse_nr(
        find_table(nr_fr1_tables, "Table 5.2-1"),
        find_table(nr_fr1_tables, "Table 5.4.2.3-1"),
        find_table(nr_fr1_tables, "Table 5.3.5-1"),
        "38.101-1",
    )
    nr_fr2 = parse_nr(
        find_table(nr_fr2_tables, "Table 5.2-1"),
        find_table(nr_fr2_tables, "Table 5.4.2.3-1"),
        find_table(nr_fr2_tables, "Table 5.3.5-1"),
        "38.101-2",
    )
    lte = parse_lte(
        lte_tables[0][1],
        find_table(lte_tables, "Table 5.7.3-1"),
        find_table(lte_tables, "Table 5.6.1-1"),
    )
    utra_fdd = parse_utra_fdd(
        find_table(utra_fdd_tables, "Table 5.1: UARFCN definition"),
        find_table(utra_fdd_tables, "Table 5.2: UTRA Absolute"),
    )
    utra_tdd = parse_utra_tdd()
    geran = geran_bands()

    bands = nr_fr1 + nr_fr2 + lte + utra_fdd + utra_tdd + geran
    nr_fr1_ids = [band["id"] for band in nr_fr1]
    nr_fr2_ids = [band["id"] for band in nr_fr2]
    utra_fdd_ids = [band["id"] for band in utra_fdd]
    utra_tdd_ids = [band["id"] for band in utra_tdd]
    tests = (
        common_rf_tests("NR", "38.101-1", "FR1", band_ids=nr_fr1_ids)
        + common_rf_tests("NR", "38.101-2", "FR2", band_ids=nr_fr2_ids)
        + common_rf_tests("LTE", "36.101", "COMMON")
        + common_rf_tests("UTRA", "25.101", "FDD", band_ids=utra_fdd_ids)
        + common_rf_tests("UTRA", "25.102", "TDD", band_ids=utra_tdd_ids)
        + geran_tests()
    )
    attach_profiles(
        tests,
        "LTE.COMMON.RX.REFSENS",
        lte_reference_sensitivity_profiles(
            find_table(lte_tables, "Table 7.3.1-1: Reference sensitivity")
        ),
    )
    attach_profiles(
        tests,
        "NR.FR1.RX.REFSENS",
        nr_fdd_reference_sensitivity_profiles(
            find_table(nr_receiver_tables, "Table 7.3.2-1a:")
        )
        + nr_tdd_reference_sensitivity_profiles(
            find_table(nr_receiver_tables, "Table 7.3.2-1b:")
        ),
    )
    validate_catalog(bands, tests)

    manifest = {
        "schemaVersion": SCHEMA_VERSION,
        "dataRelease": "R20.1/R19-2026.11.15",
        "releasedAt": CHECKED_AT,
        "reviewStatus": "reviewed",
        "disclaimer": (
            "频段、信道和带宽已对照 3GPP Release 20.1 / Release 19 公开规范整理；"
            "测试门限仍须结合目标产品功率等级、带宽、网络信令和区域例外复核。"
        ),
    }

    args.output_root.mkdir(parents=True, exist_ok=True)
    for name, payload in (
        ("manifest.json", manifest),
        ("bands.json", bands),
        ("tests.json", tests),
    ):
        (args.output_root / name).write_text(
            json.dumps(payload, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )

    counts: dict[str, int] = {}
    for band in bands:
        counts[band["rat"]] = counts.get(band["rat"], 0) + 1
    print(f"Generated {len(bands)} bands and {len(tests)} tests")
    print(f"Counts: {counts}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
