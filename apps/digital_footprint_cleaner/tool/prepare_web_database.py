"""Fetch the browser SQLite assets matching resolved Dart dependencies."""
from pathlib import Path
import re
import subprocess

APP = Path(__file__).resolve().parents[1]


def resolved_version(lockfile: str, package: str) -> str:
    block = re.search(
        rf"(?m)^  {re.escape(package)}:\s*\n(.*?)(?=^  \S|\Z)",
        lockfile,
        re.DOTALL | re.MULTILINE,
    )
    if block:
        version = re.search(r'(?m)^    version: "?([0-9]+\.[0-9]+\.[0-9]+)"?\s*$', block[1])
        if version:
            return version[1]
    raise ValueError(f"Missing or unsupported resolved version for {package}")


def download(url: str, target: Path) -> None:
    temporary = target.with_suffix(target.suffix + ".tmp")
    subprocess.run(
        ["curl", "--fail", "--location", "--retry", "3", "--max-time", "180",
         "--output", str(temporary), url],
        check=True,
    )
    if not temporary.stat().st_size:
        raise ValueError(f"Empty asset: {target.name}")
    if target.suffix == ".wasm" and temporary.read_bytes()[:4] != b"\x00asm":
        raise ValueError("Invalid SQLite WASM file")
    temporary.replace(target)


def main() -> None:
    lockfile = (APP / "pubspec.lock").read_text(encoding="utf-8")
    drift = resolved_version(lockfile, "drift")
    sqlite = resolved_version(lockfile, "sqlite3")
    web = APP / "web"
    web.mkdir(exist_ok=True)
    download(
        f"https://github.com/simolus3/drift/releases/download/drift-{drift}/drift_worker.js",
        web / "drift_worker.js",
    )
    download(
        f"https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-{sqlite}/sqlite3.wasm",
        web / "sqlite3.wasm",
    )


if __name__ == "__main__":
    main()
