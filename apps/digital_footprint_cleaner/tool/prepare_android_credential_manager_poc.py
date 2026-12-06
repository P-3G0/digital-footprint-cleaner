#!/usr/bin/env python3
"""Apply the isolated Credential Manager bridge to Flutter's generated Android host."""

from pathlib import Path
import re
import sys


APP_ROOT = Path(__file__).resolve().parents[1]
ANDROID = APP_ROOT / "android"
SOURCE = APP_ROOT / "android_poc" / "MainActivity.kt.template"

DEPENDENCIES = (
    "androidx.credentials:credentials:1.6.0",
    "androidx.credentials:credentials-play-services-auth:1.6.0",
    "com.google.android.libraries.identity.googleid:googleid:1.2.1",
)


def fail(message: str) -> None:
    print(f"Android POC setup failed: {message}", file=sys.stderr)
    raise SystemExit(1)


def main() -> None:
    if not SOURCE.is_file():
        fail(f"missing Kotlin template: {SOURCE}")

    candidates = list((ANDROID / "app" / "src" / "main").rglob("MainActivity.kt"))
    if len(candidates) != 1:
        fail(f"expected exactly one generated MainActivity.kt, found {len(candidates)}")

    activity_path = candidates[0]
    generated = activity_path.read_text(encoding="utf-8")
    package_match = re.search(r"(?m)^package\s+([A-Za-z0-9_.]+)\s*$", generated)
    if package_match is None:
        fail("could not determine the generated Android application package")

    package_name = package_match.group(1)
    template = SOURCE.read_text(encoding="utf-8")
    activity_path.write_text(
        template.replace("package __PACKAGE__", f"package {package_name}"),
        encoding="utf-8",
    )

    gradle_candidates = [
        ANDROID / "app" / "build.gradle.kts",
        ANDROID / "app" / "build.gradle",
    ]
    gradle_path = next((path for path in gradle_candidates if path.is_file()), None)
    if gradle_path is None:
        fail("generated Android app Gradle file was not found")

    gradle = gradle_path.read_text(encoding="utf-8")
    missing = [item for item in DEPENDENCIES if item not in gradle]
    if missing:
        if gradle_path.name.endswith(".kts"):
            lines = "".join(f'    implementation("{item}")\n' for item in missing)
        else:
            lines = "".join(f"    implementation '{item}'\n" for item in missing)

        dependency_block = re.search(r"(?m)^dependencies\s*\{", gradle)
        if dependency_block:
            insertion = dependency_block.end()
            gradle = gradle[:insertion] + "\n" + lines + gradle[insertion:]
        else:
            gradle = gradle.rstrip() + "\n\ndependencies {\n" + lines + "}\n"

        gradle_path.write_text(gradle, encoding="utf-8")

    print("Applied Android Credential Manager POC bridge and stable dependencies.")


if __name__ == "__main__":
    main()
