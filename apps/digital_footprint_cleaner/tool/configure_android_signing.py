#!/usr/bin/env python3
"""Configure a generated Flutter Android host for a CI-provided release keystore.

Secrets are read only from the process environment. The keystore and key.properties
are written into the generated android/ directory, which must stay untracked.
"""

from __future__ import annotations

import base64
import binascii
import os
from pathlib import Path
import re
import sys


APP_ROOT = Path(__file__).resolve().parents[1]
ANDROID_ROOT = APP_ROOT / "android"
APP_ANDROID = ANDROID_ROOT / "app"
SECRET_NAMES = (
    "ANDROID_KEYSTORE_BASE64",
    "ANDROID_KEY_ALIAS",
    "ANDROID_KEY_PASSWORD",
    "ANDROID_STORE_PASSWORD",
)


def fail(message: str) -> None:
    print(f"Android signing setup failed: {message}", file=sys.stderr)
    raise SystemExit(1)


def set_github_output(name: str, value: str) -> None:
    output_path = os.environ.get("GITHUB_OUTPUT")
    if output_path:
        with open(output_path, "a", encoding="utf-8") as output:
            output.write(f"{name}={value}\n")


def configure() -> bool:
    values = {name: os.environ.get(name, "") for name in SECRET_NAMES}
    present = {name: bool(value) for name, value in values.items()}

    if not any(present.values()):
        print("Android signing secrets are not configured; this run may validate compilation but must not publish an installable APK.")
        set_github_output("stable_signing", "false")
        return False
    if not all(present.values()):
        missing = ", ".join(name for name, exists in present.items() if not exists)
        fail(f"incomplete GitHub Actions signing secrets; missing: {missing}")

    try:
        keystore_bytes = base64.b64decode(values["ANDROID_KEYSTORE_BASE64"], validate=True)
    except (binascii.Error, ValueError):
        fail("ANDROID_KEYSTORE_BASE64 is not valid base64")
    if len(keystore_bytes) < 1024:
        fail("decoded keystore is unexpectedly small")

    if not APP_ANDROID.is_dir():
        fail(f"generated Android app directory not found: {APP_ANDROID}")

    keystore_path = APP_ANDROID / "upload-keystore.jks"
    properties_path = ANDROID_ROOT / "key.properties"
    keystore_path.write_bytes(keystore_bytes)
    properties_path.write_text(
        "\n".join(
            (
                f"storePassword={values['ANDROID_STORE_PASSWORD']}",
                f"keyPassword={values['ANDROID_KEY_PASSWORD']}",
                f"keyAlias={values['ANDROID_KEY_ALIAS']}",
                "storeFile=upload-keystore.jks",
                "",
            )
        ),
        encoding="utf-8",
    )

    gradle_candidates = (APP_ANDROID / "build.gradle.kts", APP_ANDROID / "build.gradle")
    gradle_path = next((path for path in gradle_candidates if path.is_file()), None)
    if gradle_path is None:
        fail("generated app Gradle file was not found")

    gradle = gradle_path.read_text(encoding="utf-8")
    if "signingConfigs" in gradle and "keystoreProperties" in gradle:
        print("Android release signing is already configured.")
        set_github_output("stable_signing", "true")
        return True

    if gradle_path.name.endswith(".kts"):
        imports = "import java.io.FileInputStream\nimport java.util.Properties\n\n"
        if "import java.util.Properties" not in gradle:
            gradle = imports + gradle

        plugins_end = re.search(r"(?ms)^plugins\s*\{.*?^\}", gradle)
        if plugins_end is None:
            fail("could not locate the generated Kotlin Gradle plugins block")
        properties_block = (
            "\n\nval keystoreProperties = Properties()\n"
            'val keystorePropertiesFile = rootProject.file("key.properties")\n'
            "if (keystorePropertiesFile.exists()) {\n"
            "    keystoreProperties.load(FileInputStream(keystorePropertiesFile))\n"
            "}\n"
        )
        gradle = gradle[:plugins_end.end()] + properties_block + gradle[plugins_end.end():]

        android_start = re.search(r"(?m)^android\s*\{", gradle)
        build_types = re.search(r"(?m)^\s*buildTypes\s*\{", gradle)
        if android_start is None or build_types is None:
            fail("could not locate Android buildTypes in Kotlin Gradle file")
        signing_block = (
            "    signingConfigs {\n"
            '        create("release") {\n'
            '            keyAlias = keystoreProperties["keyAlias"] as String\n'
            '            keyPassword = keystoreProperties["keyPassword"] as String\n'
            '            storeFile = file(keystoreProperties["storeFile"] as String)\n'
            '            storePassword = keystoreProperties["storePassword"] as String\n'
            "        }\n"
            "    }\n\n"
        )
        gradle = gradle[:build_types.start()] + signing_block + gradle[build_types.start():]
        release_block = re.search(r"(?m)^\s*release\s*\{", gradle)
        if release_block is None:
            fail("could not locate release buildType in Kotlin Gradle file")
        line_end = gradle.find("\n", release_block.end())
        if line_end < 0:
            fail("malformed release buildType block")
        gradle = (
            gradle[: line_end + 1]
            + '            signingConfig = signingConfigs.getByName("release")\n'
            + gradle[line_end + 1 :]
        )
    else:
        properties_block = (
            "\ndef keystoreProperties = new Properties()\n"
            "def keystorePropertiesFile = rootProject.file('key.properties')\n"
            "if (keystorePropertiesFile.exists()) {\n"
            "    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))\n"
            "}\n"
        )
        plugins_end = re.search(r"(?ms)^plugins\s*\{.*?^\}", gradle)
        if plugins_end is None:
            fail("could not locate the generated Groovy Gradle plugins block")
        gradle = gradle[:plugins_end.end()] + properties_block + gradle[plugins_end.end():]

        build_types = re.search(r"(?m)^\s*buildTypes\s*\{", gradle)
        if build_types is None:
            fail("could not locate buildTypes in Groovy Gradle file")
        signing_block = (
            "    signingConfigs {\n"
            "        release {\n"
            "            keyAlias keystoreProperties['keyAlias']\n"
            "            keyPassword keystoreProperties['keyPassword']\n"
            "            storeFile file(keystoreProperties['storeFile'])\n"
            "            storePassword keystoreProperties['storePassword']\n"
            "        }\n"
            "    }\n\n"
        )
        gradle = gradle[:build_types.start()] + signing_block + gradle[build_types.start():]
        release_block = re.search(r"(?m)^\s*release\s*\{", gradle)
        if release_block is None:
            fail("could not locate release buildType in Groovy Gradle file")
        line_end = gradle.find("\n", release_block.end())
        if line_end < 0:
            fail("malformed release buildType block")
        gradle = gradle[: line_end + 1] + "            signingConfig signingConfigs.release\n" + gradle[line_end + 1 :]

    gradle_path.write_text(gradle, encoding="utf-8")
    print("Configured Android release signing from GitHub Actions secrets.")
    set_github_output("stable_signing", "true")
    return True


if __name__ == "__main__":
    configure()
