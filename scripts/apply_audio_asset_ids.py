from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import tempfile
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_REPORT_PATH = ROOT / "artifacts" / "audio" / "trifront_audio_release_report.json"
DEFAULT_SPEC_PATH = ROOT / "src" / "shared" / "AudioSpec.luau"
MAPPING_SCHEMA_VERSION = 1
REPORT_SCHEMA_VERSION = 2
REQUIRED_SLOT_COUNT = 16
MAXIMUM_SAFE_INTEGER = 9_007_199_254_740_991
ROOT_KEYS = {"schemaVersion", "sourceCatalogSha256", "assets"}
ENTRY_KEYS = {"slot", "sourceFile", "sourceSha256", "assetId"}


class AudioAssetImportError(RuntimeError):
    def __init__(self, code: str, detail: str) -> None:
        super().__init__(detail)
        self.code = code
        self.detail = detail


def fail(code: str, detail: str) -> None:
    raise AudioAssetImportError(code, detail)


def read_json_object(path: Path, label: str) -> dict[str, Any]:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        fail(f"{label}_MISSING", str(path))
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        fail(f"{label}_UNREADABLE", f"{path}: {error}")
    if not isinstance(value, dict):
        fail(f"{label}_ROOT_INVALID", "root must be an object")
    return value


def validate_source_hash(value: Any, label: str) -> str:
    if not isinstance(value, str) or re.fullmatch(r"[0-9A-Fa-f]{64}", value) is None:
        fail("SOURCE_HASH_INVALID", label)
    return value.upper()


def source_catalog_hash(catalog: list[dict[str, str]]) -> str:
    payload = "".join(
        f"{entry['slot']}\0{entry['sourceFile']}\0{entry['sourceSha256']}\n"
        for entry in catalog
    ).encode("utf-8")
    return hashlib.sha256(payload).hexdigest().upper()


def sha256_file(path: Path, slot: str) -> str:
    try:
        return hashlib.sha256(path.read_bytes()).hexdigest().upper()
    except FileNotFoundError:
        fail("SOURCE_FILE_MISSING", f"{slot}={path}")
    except OSError as error:
        fail("SOURCE_FILE_UNREADABLE", f"{slot}={path}: {error}")


def load_release_catalog(report_path: Path) -> tuple[list[dict[str, str]], str]:
    report = read_json_object(report_path, "REPORT")
    if report.get("schemaVersion") != REPORT_SCHEMA_VERSION:
        fail("REPORT_SCHEMA_INVALID", repr(report.get("schemaVersion")))
    if report.get("masteringReady") is not True:
        fail("REPORT_MASTERING_NOT_READY", repr(report.get("masteringReady")))

    assets = report.get("assets")
    if not isinstance(assets, list) or len(assets) != REQUIRED_SLOT_COUNT:
        fail("REPORT_SLOT_COUNT_INVALID", repr(len(assets) if isinstance(assets, list) else None))

    catalog: list[dict[str, str]] = []
    seen_slots: set[str] = set()
    seen_hashes: set[str] = set()
    for index, value in enumerate(assets):
        if not isinstance(value, dict):
            fail("REPORT_ASSET_INVALID", f"index={index}")
        slot = value.get("slot")
        source_file = value.get("sourceFile")
        if not isinstance(slot, str) or re.fullmatch(r"[A-Z][A-Z0-9_]*", slot) is None:
            fail("REPORT_SLOT_INVALID", f"index={index}")
        if slot in seen_slots:
            fail("REPORT_SLOT_DUPLICATE", slot)
        if not isinstance(source_file, str) or re.fullmatch(
            r"artifacts/audio/[A-Za-z0-9_-]+\.wav",
            source_file,
        ) is None:
            fail("REPORT_SOURCE_FILE_INVALID", slot)
        source_sha = validate_source_hash(value.get("sha256"), slot)
        if source_sha in seen_hashes:
            fail("REPORT_SOURCE_HASH_DUPLICATE", slot)
        quality = value.get("quality")
        if not isinstance(quality, dict) or quality.get("status") != "PASS":
            fail("REPORT_SOURCE_QUALITY_INVALID", slot)

        seen_slots.add(slot)
        seen_hashes.add(source_sha)
        catalog.append(
            {
                "slot": slot,
                "sourceFile": source_file,
                "sourceSha256": source_sha,
            }
        )

    return catalog, source_catalog_hash(catalog)


def normalize_asset_id(value: Any, slot: str) -> str:
    if isinstance(value, bool):
        fail("ASSET_ID_INVALID", slot)
    if isinstance(value, int):
        digits = str(value)
    elif isinstance(value, str):
        raw = value.strip()
        match = re.fullmatch(r"(?:rbxassetid://)?([0-9]+)", raw)
        if match is None:
            fail("ASSET_ID_INVALID", slot)
        digits = match.group(1)
    else:
        fail("ASSET_ID_INVALID", slot)

    if len(digits) < 5 or len(digits) > 16 or digits.startswith("0"):
        fail("ASSET_ID_INVALID", slot)
    numeric_id = int(digits)
    if numeric_id <= 0 or numeric_id > MAXIMUM_SAFE_INTEGER:
        fail("ASSET_ID_INVALID", slot)
    return f"rbxassetid://{digits}"


def normalize_spec_source(raw_source: str, spec_path: Path) -> tuple[str, str]:
    crlf_count = raw_source.count("\r\n")
    bare_lf_count = raw_source.count("\n") - crlf_count
    without_crlf = raw_source.replace("\r\n", "")
    if "\r" in without_crlf:
        fail("SPEC_LINE_ENDINGS_INVALID", str(spec_path))
    if crlf_count > 0 and bare_lf_count > 0:
        fail("SPEC_LINE_ENDINGS_MIXED", str(spec_path))
    if crlf_count > 0:
        return raw_source.replace("\r\n", "\n"), "\r\n"
    return raw_source, "\n"


def slot_block_span(source: str, slot: str) -> tuple[int, int]:
    header_pattern = re.compile(
        rf"(?m)^\t\t{re.escape(slot)}\s*=\s*\{{[ \t]*$"
    )
    headers = list(header_pattern.finditer(source))
    if len(headers) != 1:
        fail("SPEC_SLOT_COUNT_INVALID", f"{slot}={len(headers)}")

    header = headers[0]
    content_start = source.find("\n", header.end())
    if content_start < 0:
        fail("SPEC_SLOT_BLOCK_INVALID", slot)
    content_start += 1
    close = re.search(r"(?m)^\t\t\},[ \t]*$", source[content_start:])
    sibling = re.search(
        r"(?m)^\t\t[A-Z][A-Z0-9_]*\s*=\s*\{[ \t]*$",
        source[content_start:],
    )
    if close is None or (sibling is not None and sibling.start() < close.start()):
        fail("SPEC_SLOT_BLOCK_INVALID", slot)
    return header.start(), content_start + close.end()


def exact_string_field(block: str, field: str, slot: str) -> tuple[str, tuple[int, int]]:
    matches = list(re.finditer(rf"\b{re.escape(field)}\s*=\s*\"([^\"]*)\"", block))
    if len(matches) != 1:
        fail("SPEC_FIELD_COUNT_INVALID", f"{slot}.{field}={len(matches)}")
    return matches[0].group(1), matches[0].span(1)


def validate_spec_catalog(
    source: str,
    catalog: list[dict[str, str]],
    source_root: Path,
) -> None:
    assignment_count = len(re.findall(r"(?m)^[ \t]*AssetId\s*=", source))
    if assignment_count != REQUIRED_SLOT_COUNT:
        fail("SPEC_ASSET_ID_COUNT_INVALID", str(assignment_count))

    resolved_root = source_root.resolve()
    for expected in catalog:
        slot = expected["slot"]
        start, end = slot_block_span(source, slot)
        block = source[start:end]
        source_file, _ = exact_string_field(block, "SourceFile", slot)
        source_sha, _ = exact_string_field(block, "SourceSha256", slot)
        exact_string_field(block, "AssetId", slot)
        if source_file != expected["sourceFile"]:
            fail("SPEC_SOURCE_FILE_MISMATCH", slot)
        if validate_source_hash(source_sha, slot) != expected["sourceSha256"]:
            fail("SPEC_SOURCE_HASH_MISMATCH", slot)

        source_path = (resolved_root / source_file.replace("/", os.sep)).resolve()
        try:
            source_path.relative_to(resolved_root)
        except ValueError:
            fail("SOURCE_PATH_OUTSIDE_PROJECT", slot)
        actual_hash = sha256_file(source_path, slot)
        if actual_hash != expected["sourceSha256"]:
            fail(
                "SOURCE_FILE_HASH_MISMATCH",
                f"{slot} expected={expected['sourceSha256']} actual={actual_hash}",
            )


def load_mapping(
    mapping_path: Path,
    catalog: list[dict[str, str]],
    expected_catalog_hash: str,
) -> dict[str, str]:
    mapping = read_json_object(mapping_path, "MAPPING")
    if set(mapping) != ROOT_KEYS:
        fail("MAPPING_FIELDS_INVALID", ",".join(sorted(set(mapping) ^ ROOT_KEYS)))
    if mapping.get("schemaVersion") != MAPPING_SCHEMA_VERSION:
        fail("MAPPING_SCHEMA_INVALID", repr(mapping.get("schemaVersion")))
    supplied_catalog_hash = validate_source_hash(
        mapping.get("sourceCatalogSha256"),
        "sourceCatalogSha256",
    )
    if supplied_catalog_hash != expected_catalog_hash:
        fail(
            "SOURCE_CATALOG_HASH_MISMATCH",
            f"expected={expected_catalog_hash} actual={supplied_catalog_hash}",
        )

    assets = mapping.get("assets")
    if not isinstance(assets, list):
        fail("MAPPING_ASSETS_INVALID", "assets must be an array")

    expected_by_slot = {entry["slot"]: entry for entry in catalog}
    supplied_by_slot: dict[str, dict[str, Any]] = {}
    normalized_ids: dict[str, str] = {}
    seen_ids: set[str] = set()
    for index, value in enumerate(assets):
        if not isinstance(value, dict):
            fail("MAPPING_ENTRY_INVALID", f"index={index}")
        if set(value) != ENTRY_KEYS:
            fail("MAPPING_ENTRY_FIELDS_INVALID", f"index={index}")
        slot = value.get("slot")
        if not isinstance(slot, str):
            fail("MAPPING_SLOT_INVALID", f"index={index}")
        if slot in supplied_by_slot:
            fail("MAPPING_SLOT_DUPLICATE", slot)
        supplied_by_slot[slot] = value

    expected_slots = set(expected_by_slot)
    supplied_slots = set(supplied_by_slot)
    if supplied_slots != expected_slots:
        missing = ",".join(sorted(expected_slots - supplied_slots)) or "-"
        extra = ",".join(sorted(supplied_slots - expected_slots)) or "-"
        fail("MAPPING_SLOT_SET_MISMATCH", f"missing={missing} extra={extra}")

    for expected in catalog:
        slot = expected["slot"]
        supplied = supplied_by_slot[slot]
        if supplied.get("sourceFile") != expected["sourceFile"]:
            fail("SOURCE_FILE_MISMATCH", slot)
        supplied_source_hash = validate_source_hash(supplied.get("sourceSha256"), slot)
        if supplied_source_hash != expected["sourceSha256"]:
            fail("SOURCE_HASH_MISMATCH", slot)
        asset_id = normalize_asset_id(supplied.get("assetId"), slot)
        if asset_id in seen_ids:
            fail("ASSET_ID_DUPLICATE", asset_id)
        seen_ids.add(asset_id)
        normalized_ids[slot] = asset_id

    return normalized_ids


def replace_slot_asset_id(
    source: str,
    slot: str,
    target_id: str,
    allow_replace: bool,
) -> tuple[str, bool]:
    block_start, block_end = slot_block_span(source, slot)
    block = source[block_start:block_end]
    current, value_span = exact_string_field(block, "AssetId", slot)
    if current == target_id:
        return source, False
    if current != "":
        try:
            normalize_asset_id(current, slot)
        except AudioAssetImportError:
            fail("EXISTING_ASSET_ID_INVALID", f"{slot}={current}")
        if not allow_replace:
            fail("EXISTING_ASSET_ID_CONFLICT", f"{slot}={current}")

    value_start = block_start + value_span[0]
    value_end = block_start + value_span[1]
    return source[:value_start] + target_id + source[value_end:], True


def validate_final_asset_ids(
    source: str,
    catalog: list[dict[str, str]],
    asset_ids: dict[str, str],
) -> None:
    assignment_count = len(re.findall(r"(?m)^[ \t]*AssetId\s*=", source))
    if assignment_count != REQUIRED_SLOT_COUNT:
        fail("SPEC_ASSET_ID_COUNT_INVALID", str(assignment_count))
    seen: set[str] = set()
    for expected in catalog:
        slot = expected["slot"]
        start, end = slot_block_span(source, slot)
        value, _ = exact_string_field(source[start:end], "AssetId", slot)
        if value != asset_ids[slot]:
            fail("FINAL_ASSET_ID_MISMATCH", slot)
        normalized = normalize_asset_id(value, slot)
        if normalized in seen:
            fail("FINAL_ASSET_ID_DUPLICATE", slot)
        seen.add(normalized)


def prepare_import(
    mapping_path: Path,
    report_path: Path = DEFAULT_REPORT_PATH,
    spec_path: Path = DEFAULT_SPEC_PATH,
    allow_replace: bool = False,
) -> dict[str, Any]:
    catalog, catalog_hash = load_release_catalog(report_path)
    try:
        raw_source = spec_path.read_bytes().decode("utf-8")
    except FileNotFoundError:
        fail("SPEC_MISSING", str(spec_path))
    except (OSError, UnicodeError) as error:
        fail("SPEC_UNREADABLE", f"{spec_path}: {error}")

    normalized_source, newline = normalize_spec_source(raw_source, spec_path)
    validate_spec_catalog(normalized_source, catalog, ROOT)
    asset_ids = load_mapping(mapping_path, catalog, catalog_hash)

    updated_source = normalized_source
    changed = 0
    for entry in catalog:
        updated_source, did_change = replace_slot_asset_id(
            updated_source,
            entry["slot"],
            asset_ids[entry["slot"]],
            allow_replace,
        )
        changed += int(did_change)
    validate_final_asset_ids(updated_source, catalog, asset_ids)

    return {
        "catalogHash": catalog_hash,
        "slotCount": len(catalog),
        "changedCount": changed,
        "unchangedCount": len(catalog) - changed,
        "source": updated_source if newline == "\n" else updated_source.replace("\n", newline),
    }


def atomic_write_text(path: Path, value: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    descriptor, temporary_name = tempfile.mkstemp(
        prefix=f".{path.name}.",
        suffix=".tmp",
        dir=path.parent,
    )
    temporary_path = Path(temporary_name)
    try:
        with os.fdopen(descriptor, "wb") as stream:
            stream.write(value.encode("utf-8"))
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary_path, path)
    finally:
        temporary_path.unlink(missing_ok=True)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Validate and safely apply Roblox audio AssetIds to TriFront AudioSpec."
    )
    parser.add_argument("--mapping", required=True, type=Path, help="Completed JSON mapping based on the committed template.")
    parser.add_argument("--report", type=Path, default=DEFAULT_REPORT_PATH, help="Verified audio release report.")
    parser.add_argument("--spec", type=Path, default=DEFAULT_SPEC_PATH, help="AudioSpec file to inspect or update.")
    parser.add_argument("--apply", action="store_true", help="Atomically update AudioSpec after all checks pass.")
    parser.add_argument(
        "--allow-replace",
        action="store_true",
        help="Permit replacement of already configured, different AssetIds.",
    )
    args = parser.parse_args()

    try:
        result = prepare_import(
            args.mapping.resolve(),
            args.report.resolve(),
            args.spec.resolve(),
            args.allow_replace,
        )
        if args.apply:
            atomic_write_text(args.spec.resolve(), result["source"])
        mode = "apply" if args.apply else "check"
        print(
            "AUDIO_ASSET_ID_IMPORT_OK "
            f"mode={mode} slots={result['slotCount']} changed={result['changedCount']} "
            f"unchanged={result['unchangedCount']} catalog={result['catalogHash']}"
        )
        return 0
    except AudioAssetImportError as error:
        print(
            f"AUDIO_ASSET_ID_IMPORT_ERROR code={error.code} detail={error.detail}",
            file=sys.stderr,
        )
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
