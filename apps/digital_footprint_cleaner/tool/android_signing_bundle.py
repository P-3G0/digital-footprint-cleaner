#!/usr/bin/env python3
"""Create or decrypt the one-time encrypted Android signing bootstrap bundle."""

from __future__ import annotations

import argparse
import base64
import getpass
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
import tempfile

from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2HMAC

MAGIC = b"DFC1"
SALT_BYTES = 16
NONCE_BYTES = 12
ITERATIONS = 600_000
ALIAS = "dfc-upload"


def derive_key(password: str, salt: bytes) -> bytes:
    if len(password) < 20:
        raise ValueError("The export password must contain at least 20 characters.")
    kdf = PBKDF2HMAC(algorithm=hashes.SHA256(), length=32, salt=salt, iterations=ITERATIONS)
    return kdf.derive(password.encode("utf-8"))


def create_bundle(output: Path) -> None:
    password = os.environ.get("ANDROID_KEYSTORE_EXPORT_PASSWORD", "")
    if not password:
        raise SystemExit("Missing ANDROID_KEYSTORE_EXPORT_PASSWORD environment secret.")
    if len(password) < 20:
        raise SystemExit("ANDROID_KEYSTORE_EXPORT_PASSWORD must contain at least 20 characters.")
    keytool = shutil.which("keytool")
    if not keytool:
        raise SystemExit("keytool not found; configure a JDK in the workflow.")

    store_password = secrets.token_urlsafe(32)
    key_password = secrets.token_urlsafe(32)
    output.parent.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="dfc-signing-") as temp_dir:
        keystore = Path(temp_dir) / "upload-keystore.jks"
        command = [
            keytool, "-genkeypair", "-noprompt",
            "-keystore", str(keystore), "-storetype", "JKS",
            "-storepass", store_password, "-keypass", key_password,
            "-alias", ALIAS, "-keyalg", "RSA", "-keysize", "3072",
            "-validity", "10000", "-dname", "CN=Digital Footprint Cleaner, OU=Android, O=DFC",
        ]
        result = subprocess.run(command, capture_output=True, text=True, check=False)
        if result.returncode != 0 or not keystore.is_file():
            raise SystemExit("keytool failed to generate the signing keystore; details intentionally suppressed.")

        payload = {
            "ANDROID_KEYSTORE_BASE64": base64.b64encode(keystore.read_bytes()).decode("ascii"),
            "ANDROID_KEY_ALIAS": ALIAS,
            "ANDROID_KEY_PASSWORD": key_password,
            "ANDROID_STORE_PASSWORD": store_password,
        }
        plaintext = json.dumps(payload, separators=(",", ":")).encode("utf-8")
        salt, nonce = secrets.token_bytes(SALT_BYTES), secrets.token_bytes(NONCE_BYTES)
        ciphertext = AESGCM(derive_key(password, salt)).encrypt(nonce, plaintext, MAGIC)
        output.write_bytes(MAGIC + salt + nonce + ciphertext)
        try:
            output.chmod(0o600)
        except OSError:
            pass
    print(f"Encrypted signing bundle created: {output.name}")
    print("Only the encrypted bundle may be uploaded as a workflow artifact.")


def decrypt_bundle(source: Path, destination: Path, show_password: bool = False) -> None:
    if not source.is_file():
        raise SystemExit(f"Encrypted bundle not found: {source}")
    blob = source.read_bytes()
    minimum = len(MAGIC) + SALT_BYTES + NONCE_BYTES + 16
    if len(blob) < minimum or blob[:4] != MAGIC:
        raise SystemExit("File is not a valid DFC encrypted signing bundle.")

    if show_password:
        print("WARNING: the password will be visible on screen while you type or paste.")
        password = input("Export password (visible): ")
    else:
        password = getpass.getpass("Export password (input hidden): ")

    salt_start = len(MAGIC)
    salt = blob[salt_start:salt_start + SALT_BYTES]
    nonce_start = salt_start + SALT_BYTES
    nonce = blob[nonce_start:nonce_start + NONCE_BYTES]
    ciphertext = blob[nonce_start + NONCE_BYTES:]
    try:
        plaintext = AESGCM(derive_key(password, salt)).decrypt(nonce, ciphertext, MAGIC)
        payload = json.loads(plaintext.decode("utf-8"))
    except Exception:
        raise SystemExit("Decryption failed. Check the export password and downloaded file.")
    required = {
        "ANDROID_KEYSTORE_BASE64",
        "ANDROID_KEY_ALIAS",
        "ANDROID_KEY_PASSWORD",
        "ANDROID_STORE_PASSWORD",
    }
    if set(payload) != required:
        raise SystemExit("Decrypted bundle has an unexpected structure.")
    lines = [f"{name}={payload[name]}" for name in sorted(required)]
    destination.write_text("\n".join(lines) + "\n", encoding="utf-8")
    try:
        destination.chmod(0o600)
    except OSError:
        pass
    print(f"Secrets prepared in: {destination}")
    print("Keep this file private. Copy each value to the matching GitHub Actions secret, then securely delete this file.")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    create = sub.add_parser("create")
    create.add_argument("--output", type=Path, default=Path("dist/android-signing-bundle.dfcenc"))
    decrypt = sub.add_parser("decrypt")
    decrypt.add_argument("bundle", type=Path)
    decrypt.add_argument("--output", type=Path, default=Path("android-signing-secrets.txt"))
    decrypt.add_argument(
        "--show-password",
        action="store_true",
        help="show the export password while typing or pasting (use only on a private screen)",
    )
    args = parser.parse_args()
    if args.command == "create":
        create_bundle(args.output)
    else:
        decrypt_bundle(args.bundle, args.output, show_password=args.show_password)


if __name__ == "__main__":
    main()
