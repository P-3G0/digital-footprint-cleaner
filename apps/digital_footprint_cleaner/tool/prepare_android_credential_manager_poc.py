#!/usr/bin/env python3
"""Apply the isolated Credential Manager bridge and Gmail JVM tests to Flutter's generated Android host."""

from pathlib import Path
import re
import sys


APP_ROOT = Path(__file__).resolve().parents[1]
ANDROID = APP_ROOT / "android"
SOURCE = APP_ROOT / "android_poc" / "MainActivity.kt.template"
GMAIL_READER_SOURCE = APP_ROOT / "android_poc" / "GmailSenderMetadataReader.kt.template"
GMAIL_SEMANTIC_SOURCE = APP_ROOT / "android_poc" / "GmailMessageSemanticAnalyzer.kt.template"
GMAIL_SEMANTIC_TEST_SOURCE = APP_ROOT / "android_poc" / "GmailMessageSemanticAnalyzerTest.kt.template"

DEPENDENCIES = (
    "androidx.credentials:credentials:1.6.0",
    "androidx.credentials:credentials-play-services-auth:1.6.0",
    "com.google.android.libraries.identity.googleid:googleid:1.2.1",
    "com.google.android.gms:play-services-auth:22.0.0",
)
TEST_DEPENDENCIES = ("junit:junit:4.13.2", "org.json:json:20240303")


def fail(message: str) -> None:
    print(f"Android POC setup failed: {message}", file=sys.stderr)
    raise SystemExit(1)


def ensure_internet_permission(manifest_path: Path) -> None:
    """Allow release builds to fetch Google's OIDC discovery document and JWKS."""
    if not manifest_path.is_file():
        fail(f"missing Android main manifest: {manifest_path}")

    manifest = manifest_path.read_text(encoding="utf-8")
    permission = "android.permission.INTERNET"
    existing = re.search(
        r'<uses-permission\b[^>]*android:name\s*=\s*["\']'
        + re.escape(permission)
        + r'["\'][^>]*/?>',
        manifest,
    )
    if existing:
        return

    application = re.search(r'(?m)^\s*<application\b', manifest)
    if application is None:
        fail("Android main manifest has no application element")

    indent = re.match(r'\s*', application.group(0)).group(0)
    permission_line = (
        f'{indent}<uses-permission android:name="{permission}" />\n'
    )
    manifest_path.write_text(
        manifest[:application.start()] + permission_line + manifest[application.start():],
        encoding="utf-8",
    )


def main() -> None:
    for source in (SOURCE, GMAIL_READER_SOURCE, GMAIL_SEMANTIC_SOURCE, GMAIL_SEMANTIC_TEST_SOURCE):
        if not source.is_file():
            fail(f"missing Kotlin template: {source}")

    candidates = list((ANDROID / "app" / "src" / "main").rglob("MainActivity.kt"))
    if len(candidates) != 1:
        fail(f"expected exactly one generated MainActivity.kt, found {len(candidates)}")

    activity_path = candidates[0]
    generated = activity_path.read_text(encoding="utf-8")
    package_match = re.search(r"(?m)^package\s+([A-Za-z0-9_.]+)\s*$", generated)
    if package_match is None:
        fail("could not determine the generated Android application package")

    ensure_internet_permission(ANDROID / "app" / "src" / "main" / "AndroidManifest.xml")

    package_name = package_match.group(1)
    package_path = Path(*package_name.split("."))
    template = SOURCE.read_text(encoding="utf-8")
    activity_path.write_text(
        template.replace("package __PACKAGE__", f"package {package_name}"),
        encoding="utf-8",
    )

    reader_path = activity_path.parent / "GmailSenderMetadataReader.kt"
    reader_template = GMAIL_READER_SOURCE.read_text(encoding="utf-8")
    reader_path.write_text(
        reader_template.replace("package __PACKAGE__", f"package {package_name}"),
        encoding="utf-8",
    )

    semantic_path = activity_path.parent / "GmailMessageSemanticAnalyzer.kt"
    semantic_template = GMAIL_SEMANTIC_SOURCE.read_text(encoding="utf-8")
    semantic_path.write_text(
        semantic_template.replace("package __PACKAGE__", f"package {package_name}"),
        encoding="utf-8",
    )

    test_directory = ANDROID / "app" / "src" / "test" / "java" / package_path
    test_directory.mkdir(parents=True, exist_ok=True)
    test_path = test_directory / "GmailMessageSemanticAnalyzerTest.kt"
    test_template = GMAIL_SEMANTIC_TEST_SOURCE.read_text(encoding="utf-8")
    test_path.write_text(
        test_template.replace("package __PACKAGE__", f"package {package_name}"),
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
    missing_implementation = [item for item in DEPENDENCIES if item not in gradle]
    missing_test = [item for item in TEST_DEPENDENCIES if item not in gradle]
    if missing_implementation or missing_test:
        if gradle_path.name.endswith(".kts"):
            lines = "".join(f'    implementation("{item}")\n' for item in missing_implementation)
            lines += "".join(f'    testImplementation("{item}")\n' for item in missing_test)
        else:
            lines = "".join(f"    implementation '{item}'\n" for item in missing_implementation)
            lines += "".join(f"    testImplementation '{item}'\n" for item in missing_test)

        dependency_block = re.search(r"(?m)^dependencies\s*\{", gradle)
        if dependency_block:
            insertion = dependency_block.end()
            gradle = gradle[:insertion] + "\n" + lines + gradle[insertion:]
        else:
            gradle = gradle.rstrip() + "\n\ndependencies {\n" + lines + "}\n"

        gradle_path.write_text(gradle, encoding="utf-8")

    print("Applied Android Credential Manager POC bridge, Gmail semantic analyzer, and JVM test dependencies.")


if __name__ == "__main__":
    main()
