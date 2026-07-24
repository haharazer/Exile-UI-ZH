#!/usr/bin/env python3
"""Create deterministic Exile UI Chinese preview release archives."""

from __future__ import annotations

import hashlib
import json
import subprocess
import sys
import zipfile
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / "localization"
PACKS = WORK / "packs"
REPORTS = WORK / "reports"
CONFIG = WORK / "release.json"
def read_json(path: Path) -> Any:
    return json.loads(path.read_text(encoding="utf-8-sig"))


def write_json(path: Path, value: Any) -> None:
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def release_asset_bytes(path: Path) -> bytes:
    """Normalize user-facing installer text for reproducible Windows archives."""
    text = path.read_text(encoding="utf-8-sig")
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    if path.suffix.lower() in {".cmd", ".txt"}:
        text = text.replace("\n", "\r\n")
    return text.encode("utf-8")


def add_bytes(
    archive: zipfile.ZipFile,
    name: str,
    data: bytes,
    zip_time: tuple[int, int, int, int, int, int],
) -> None:
    info = zipfile.ZipInfo(name, zip_time)
    info.compress_type = zipfile.ZIP_DEFLATED
    info.external_attr = 0o100644 << 16
    archive.writestr(info, data)


def release_source(config: dict[str, Any], locale: str, name: str) -> Path:
    compatibility = config.get("compatibility_client", {})
    if name == compatibility.get("file"):
        return ROOT / compatibility["source"]
    return PACKS / locale / name


def create_archive(
    path: Path,
    locales: list[str],
    files: list[str],
    config: dict[str, Any],
    zip_time: tuple[int, int, int, int, int, int],
) -> dict[str, str]:
    members: dict[str, str] = {}
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for locale in locales:
            for name in files:
                source = release_source(config, locale, name)
                if not source.is_file():
                    raise SystemExit(f"missing release file: {source}")
                data = source.read_bytes()
                member = (
                    f"data/{locale}/{name}"
                    if config.get("archive_layout") == "exile-ui-root"
                    else f"{locale}/{name}"
                )
                add_bytes(archive, member, data, zip_time)
                members[member] = sha256_bytes(data)

        instructions = config.get("language_package", {})
        source = ROOT / instructions.get("instructions_source", "")
        member = instructions.get("instructions_archive_name", "")
        if not source.is_file() or not member:
            raise SystemExit("missing language-package instructions")
        data = release_asset_bytes(source)
        add_bytes(archive, member, data, zip_time)
        members[member] = sha256_bytes(data)
    return members


def create_runtime_archive(
    path: Path,
    config: dict[str, Any],
    zip_time: tuple[int, int, int, int, int, int],
) -> dict[str, str]:
    members: dict[str, str] = {}
    runtime_patch = config["runtime_patch"]
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for asset in runtime_patch["assets"]:
            source = ROOT / asset["source"]
            member = asset["archive_name"]
            if not source.is_file():
                raise SystemExit(f"missing runtime release asset: {source}")
            data = release_asset_bytes(source)
            add_bytes(archive, member, data, zip_time)
            members[member] = sha256_bytes(data)
    return members


def verify_release_scope(config: dict[str, Any]) -> None:
    validate = read_json(REPORTS / "validate.json")
    if not validate.get("ok") or validate.get("errors") or validate.get("warnings"):
        raise SystemExit("localization validation is not clean")

    for locale in config["locales"]:
        report = read_json(REPORTS / f"build-{locale}.json")
        required_complete = (
            "UI.txt",
            "[leveltracker] default guide.json",
            "[leveltracker] areas.json",
        )
        for name in required_complete:
            item = report.get(name, {})
            if not item.get("built") or item.get("translated") != item.get("total"):
                raise SystemExit(f"{locale}/{name} is not complete")
            if item.get("unresolved"):
                raise SystemExit(f"{locale}/{name} has unresolved entries")

        tooltip = report.get("help tooltips.json", {})
        if not tooltip.get("built") or tooltip.get("translated", 0) < 148:
            raise SystemExit(f"{locale}/help tooltips.json is missing the reviewed PoE1 scope")

        for excluded in config["excluded_incomplete_files"]:
            if excluded in config["included_files"]:
                raise SystemExit(f"incomplete file accidentally included: {excluded}")

    compatibility = config.get("compatibility_client", {})
    compatibility_file = compatibility.get("file")
    compatibility_source = ROOT / compatibility.get("source", "")
    if compatibility_file not in config["included_files"]:
        raise SystemExit("compatibility client is not included")
    if not compatibility_source.is_file():
        raise SystemExit(f"missing compatibility client: {compatibility_source}")
    if compatibility.get("localized") is not False:
        raise SystemExit("compatibility client must be explicitly marked as non-localized")

    if config.get("archive_layout") != "exile-ui-root":
        raise SystemExit("language packages must use the Exile UI root layout")
    language_package = config.get("language_package", {})
    instructions = ROOT / language_package.get("instructions_source", "")
    if not instructions.is_file():
        raise SystemExit(f"missing language-package instructions: {instructions}")

    runtime_patch = config.get("runtime_patch", {})
    if runtime_patch.get("required") is not False:
        raise SystemExit("runtime patch must be explicitly marked as optional")
    if not runtime_patch.get("package_name") or not runtime_patch.get("assets"):
        raise SystemExit("runtime patch package is not configured")
    for asset in runtime_patch["assets"]:
        source = ROOT / asset.get("source", "")
        if not source.is_file():
            raise SystemExit(f"missing runtime release asset: {source}")


def main() -> None:
    config = read_json(CONFIG)
    subprocess.run(
        [sys.executable, str(WORK / "tools" / "localize.py"), "validate"],
        cwd=ROOT,
        check=True,
    )
    verify_release_scope(config)

    version = config["version"]
    year, month, day = (int(part) for part in config["release_date"].split("-"))
    zip_time = (year, month, day, 0, 0, 0)
    output = WORK / "releases" / version
    output.mkdir(parents=True, exist_ok=True)
    files = config["included_files"]
    locales = config["locales"]

    archives: dict[str, dict[str, Any]] = {}
    for locale in locales:
        name = f"Exile-UI-{locale}-{version}.zip"
        path = output / name
        members = create_archive(path, [locale], files, config, zip_time)
        archives[name] = {
            "sha256": sha256_bytes(path.read_bytes()),
            "size": path.stat().st_size,
            "members": members,
        }

    combined_name = f"Exile-UI-zh-CN_zh-TW-{version}.zip"
    combined_path = output / combined_name
    combined_members = create_archive(combined_path, locales, files, config, zip_time)
    archives[combined_name] = {
        "sha256": sha256_bytes(combined_path.read_bytes()),
        "size": combined_path.stat().st_size,
        "members": combined_members,
    }

    runtime_name = config["runtime_patch"]["package_name"].format(version=version)
    runtime_path = output / runtime_name
    runtime_members = create_runtime_archive(runtime_path, config, zip_time)
    archives[runtime_name] = {
        "sha256": sha256_bytes(runtime_path.read_bytes()),
        "size": runtime_path.stat().st_size,
        "members": runtime_members,
        "optional": True,
    }

    upstream_manifest = WORK / "state" / "upstream-manifest.json"
    manifest = {
        **config,
        "upstream_manifest_sha256": sha256_bytes(upstream_manifest.read_bytes()),
        "validation": read_json(REPORTS / "validate.json"),
        "archives": archives,
    }
    write_json(output / "manifest.json", manifest)
    checksums = "".join(f"{item['sha256']}  {name}\n" for name, item in sorted(archives.items()))
    (output / "SHA256SUMS.txt").write_text(checksums, encoding="utf-8")
    print(f"created {len(archives)} archives in {output}")


if __name__ == "__main__":
    main()
