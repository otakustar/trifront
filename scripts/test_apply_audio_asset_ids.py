from __future__ import annotations

import importlib.util
import json
import re
import tempfile
from pathlib import Path
from typing import Any, Callable


ROOT = Path(__file__).resolve().parents[1]
MODULE_PATH = ROOT / "scripts" / "apply_audio_asset_ids.py"
REPORT_PATH = ROOT / "artifacts" / "audio" / "trifront_audio_release_report.json"
SPEC_PATH = ROOT / "src" / "shared" / "AudioSpec.luau"
TEMPLATE_PATH = ROOT / "config" / "roblox_audio_asset_ids.template.json"

module_spec = importlib.util.spec_from_file_location("apply_audio_asset_ids", MODULE_PATH)
assert module_spec is not None and module_spec.loader is not None
importer = importlib.util.module_from_spec(module_spec)
module_spec.loader.exec_module(importer)


def write_json(path: Path, value: Any) -> None:
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def expect_error(code: str, callback: Callable[[], Any]) -> None:
    try:
        callback()
    except importer.AudioAssetImportError as error:
        assert error.code == code, f"expected {code}, got {error.code}: {error.detail}"
    else:
        raise AssertionError(f"expected {code}")


def redact_asset_ids(source: str) -> str:
    redacted, count = re.subn(
        r'(?m)^([ \t]*AssetId\s*=\s*")[^"]*(")',
        r"\1<ASSET_ID>\2",
        source,
    )
    assert count == 16
    return redacted


catalog, catalog_hash = importer.load_release_catalog(REPORT_PATH)
assert len(catalog) == 16
mapping = {
    "schemaVersion": 1,
    "sourceCatalogSha256": catalog_hash,
    "assets": [
        {
            "slot": entry["slot"],
            "sourceFile": entry["sourceFile"],
            "sourceSha256": entry["sourceSha256"],
            "assetId": str(100_000 + index),
        }
        for index, entry in enumerate(catalog, start=1)
    ],
}

template = json.loads(TEMPLATE_PATH.read_text(encoding="utf-8"))
assert template["schemaVersion"] == 1
assert template["sourceCatalogSha256"] == catalog_hash
assert [
    {
        "slot": entry["slot"],
        "sourceFile": entry["sourceFile"],
        "sourceSha256": entry["sourceSha256"],
    }
    for entry in template["assets"]
] == catalog
assert all(entry["assetId"] == "" for entry in template["assets"])
case_count = 1
with tempfile.TemporaryDirectory(prefix="trifront-audio-id-test-") as temporary:
    temporary_root = Path(temporary)
    mapping_path = temporary_root / "mapping.json"
    spec_path = temporary_root / "AudioSpec.luau"
    original_source = SPEC_PATH.read_bytes().decode("utf-8").replace("\r\n", "\n")
    spec_path.write_bytes(original_source.encode("utf-8"))
    write_json(mapping_path, mapping)

    dry_run = importer.prepare_import(mapping_path, REPORT_PATH, spec_path)
    assert dry_run["slotCount"] == 16 and dry_run["changedCount"] == 16
    assert spec_path.read_bytes().decode("utf-8") == original_source
    assert "\r" not in dry_run["source"]
    for index, entry in enumerate(catalog, start=1):
        assert f'AssetId = "rbxassetid://{100_000 + index}"' in dry_run["source"]
    assert redact_asset_ids(dry_run["source"]) == redact_asset_ids(original_source)
    case_count += 1

    importer.atomic_write_text(spec_path, dry_run["source"])
    repeated = importer.prepare_import(mapping_path, REPORT_PATH, spec_path)
    assert repeated["changedCount"] == 0 and repeated["unchangedCount"] == 16
    case_count += 1

    missing_slot = json.loads(json.dumps(mapping))
    missing_slot["assets"].pop()
    write_json(mapping_path, missing_slot)
    expect_error(
        "MAPPING_SLOT_SET_MISMATCH",
        lambda: importer.prepare_import(mapping_path, REPORT_PATH, spec_path),
    )
    case_count += 1

    duplicate_id = json.loads(json.dumps(mapping))
    duplicate_id["assets"][1]["assetId"] = duplicate_id["assets"][0]["assetId"]
    write_json(mapping_path, duplicate_id)
    expect_error(
        "ASSET_ID_DUPLICATE",
        lambda: importer.prepare_import(mapping_path, REPORT_PATH, spec_path),
    )
    case_count += 1

    wrong_source_hash = json.loads(json.dumps(mapping))
    wrong_source_hash["assets"][0]["sourceSha256"] = "0" * 64
    write_json(mapping_path, wrong_source_hash)
    expect_error(
        "SOURCE_HASH_MISMATCH",
        lambda: importer.prepare_import(mapping_path, REPORT_PATH, spec_path),
    )
    case_count += 1

    wrong_catalog_hash = json.loads(json.dumps(mapping))
    wrong_catalog_hash["sourceCatalogSha256"] = "0" * 64
    write_json(mapping_path, wrong_catalog_hash)
    expect_error(
        "SOURCE_CATALOG_HASH_MISMATCH",
        lambda: importer.prepare_import(mapping_path, REPORT_PATH, spec_path),
    )
    case_count += 1

    invalid_id = json.loads(json.dumps(mapping))
    invalid_id["assets"][0]["assetId"] = ""
    write_json(mapping_path, invalid_id)
    expect_error(
        "ASSET_ID_INVALID",
        lambda: importer.prepare_import(mapping_path, REPORT_PATH, spec_path),
    )
    case_count += 1

    conflict_spec = temporary_root / "ConflictAudioSpec.luau"
    conflict_spec.write_text(
        original_source.replace('AssetId = ""', 'AssetId = "rbxassetid://99999"', 1),
        encoding="utf-8",
    )
    write_json(mapping_path, mapping)
    expect_error(
        "EXISTING_ASSET_ID_CONFLICT",
        lambda: importer.prepare_import(mapping_path, REPORT_PATH, conflict_spec),
    )
    replacement = importer.prepare_import(
        mapping_path,
        REPORT_PATH,
        conflict_spec,
        allow_replace=True,
    )
    assert replacement["changedCount"] == 16
    case_count += 1

    crlf_spec = temporary_root / "CrlfAudioSpec.luau"
    crlf_spec.write_bytes(original_source.replace("\n", "\r\n").encode("utf-8"))
    crlf_result = importer.prepare_import(mapping_path, REPORT_PATH, crlf_spec)
    assert "\r\n" in crlf_result["source"]
    assert "\n" not in crlf_result["source"].replace("\r\n", "")
    assert "\r" not in crlf_result["source"].replace("\r\n", "")
    case_count += 1

    mixed_spec = temporary_root / "MixedAudioSpec.luau"
    mixed_spec.write_bytes(original_source.replace("\n", "\r\n", 1).encode("utf-8"))
    expect_error(
        "SPEC_LINE_ENDINGS_MIXED",
        lambda: importer.prepare_import(mapping_path, REPORT_PATH, mixed_spec),
    )
    case_count += 1

    missing_field_spec = temporary_root / "MissingFieldAudioSpec.luau"
    missing_field_spec.write_bytes(
        original_source.replace('AssetId = "", ', "", 1).encode("utf-8")
    )
    expect_error(
        "SPEC_ASSET_ID_COUNT_INVALID",
        lambda: importer.prepare_import(mapping_path, REPORT_PATH, missing_field_spec),
    )
    case_count += 1

    stale_spec = temporary_root / "StaleAudioSpec.luau"
    stale_spec.write_bytes(
        original_source.replace(catalog[0]["sourceSha256"], "0" * 64, 1).encode("utf-8")
    )
    expect_error(
        "SPEC_SOURCE_HASH_MISMATCH",
        lambda: importer.prepare_import(mapping_path, REPORT_PATH, stale_spec),
    )
    case_count += 1

print(
    "AUDIO_ASSET_ID_IMPORT_TEST_OK "
    f"cases={case_count} slots={len(catalog)} catalog={catalog_hash}"
)
