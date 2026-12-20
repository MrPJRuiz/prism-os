#!/usr/bin/env python3
"""
Generate libfprint validity data files from python-validity source.

Reads blob/key/cert data from src/ (python-validity extracts) and writes
raw .bin files with HMAC-SHA256 integrity trailers to output/.

Install the generated files to /usr/share/libfprint/validity/.

Usage:
    python3 generate_data.py [--verify output/]
"""
import hashlib
import hmac
import os
import re
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SRC_DIR = os.path.join(SCRIPT_DIR, "src")
OUT_DIR = os.path.join(SCRIPT_DIR, "output")

# HMAC-SHA256 key for integrity verification.
# This key is NOT secret — it is also compiled into the libfprint driver.
# Purpose: detect corruption and casual tampering, not authentication.
HMAC_KEY = bytes([
    0x6c, 0x69, 0x62, 0x66, 0x70, 0x72, 0x69, 0x6e,  # "libfprin"
    0x74, 0x2d, 0x76, 0x61, 0x6c, 0x69, 0x64, 0x69,  # "t-validi"
    0x74, 0x79, 0x2d, 0x64, 0x61, 0x74, 0x61, 0x2d,  # "ty-data-"
    0x69, 0x6e, 0x74, 0x65, 0x67, 0x72, 0x69, 0x74,  # "integrit"
])
# Plain text: "libfprint-validity-data-integrit" (32 bytes)

# PID mapping: python file suffix -> (vid_hex, pid_hex, dir_name[, blob_src])
# Optional 4th field names another device's blob source (src/blobs_<blob_src>.py)
# so devices that share an OEM blob set don't duplicate the .py; when omitted the
# blobs come from src/blobs_<suffix>.py.
PIDS = {
    "90": ("138a", "0090", "138a_0090"),
    "97": ("138a", "0097", "138a_0097"),
    "9a": ("06cb", "009a", "06cb_009a"),
    "9d": ("138a", "009d", "138a_009d"),
    "ab": ("138a", "00ab", "138a_00ab"),
    "cb": ("06cb", "00cb", "06cb_00cb"),
    "b7": ("06cb", "00b7", "06cb_00b7"),  # HP G6 (0xd51); HP reset_blob (== 00cb), hw-validated @gfiguero
    "d2": ("06cb", "00d2", "06cb_00d2", "cb"),  # HP ENVY 13-aq / ProBook 450 G10 (0x969); == 00cb, hw-validated @david.escob.rodr
}

# Blob name mapping: python-validity name -> output filename
BLOB_MAP = {
    "init_hardcoded":             "init.bin",
    "init_hardcoded_clean_slate": "init_clean_slate.bin",
    "reset_blob":                 "reset.bin",
    "db_write_enable":            "db_write_enable.bin",
}


def unhex(s):
    """Replicate python-validity's unhex(): strip whitespace, decode hex."""
    cleaned = re.sub(r'\s+', '', s)
    if not cleaned:
        return b''
    return bytes.fromhex(cleaned)


def compute_hmac(data):
    """Compute HMAC-SHA256 of data using the compiled-in key."""
    return hmac.new(HMAC_KEY, data, hashlib.sha256).digest()


def write_blob(filepath, data):
    """Write raw data + HMAC-SHA256 trailer to a file."""
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    trailer = compute_hmac(data)
    with open(filepath, 'wb') as f:
        f.write(data)
        f.write(trailer)
    return len(data)


def extract_blobs(filepath):
    """Extract blob data from a python-validity blobs_XX.py file."""
    with open(filepath, 'r') as f:
        content = f.read()

    blobs = {}
    pattern = r"(\w+)\s*=\s*\n?\s*unhex\(\s*'''(.*?)'''\s*\)"
    for m in re.finditer(pattern, content, re.DOTALL):
        name = m.group(1)
        hex_data = m.group(2)
        data = unhex(hex_data)
        if data:
            blobs[name] = data
    return blobs


def extract_unhex(content, name):
    """Extract a single unhex(...) value by variable name."""
    # Try triple-quoted first, then single-quoted
    pattern = rf"{name}\s*=\s*\n?\s*unhex\(\s*'''(.*?)'''\s*\)"
    m = re.search(pattern, content, re.DOTALL)
    if not m:
        pattern = rf"{name}\s*=\s*\n?\s*unhex\(\s*'(.*?)'\s*\)"
        m = re.search(pattern, content, re.DOTALL)
    if m:
        return unhex(m.group(1))
    return None


def extract_unhexlify(content, name):
    """Extract a variable assigned via unhexlify('hex') in python-validity."""
    pattern = rf"{name}\s*=\s*unhexlify\(\s*'([0-9a-fA-F]+)'\s*\)"
    m = re.search(pattern, content)
    if m:
        return bytes.fromhex(m.group(1))
    return None


def generate_per_pid_blobs():
    """Generate per-PID blob files from src/blobs_XX.py."""
    results = []

    for suffix, entry in PIDS.items():
        vid, pid, dir_name = entry[:3]
        # Optional 4th field: use another device's blob source (shared OEM blobs).
        blob_src = entry[3] if len(entry) > 3 else suffix
        src = os.path.join(SRC_DIR, f"blobs_{blob_src}.py")
        if not os.path.exists(src):
            print(f"  SKIP {src} (not found)", file=sys.stderr)
            continue

        blobs = extract_blobs(src)
        out_dir = os.path.join(OUT_DIR, dir_name)

        for py_name, out_name in BLOB_MAP.items():
            if py_name not in blobs:
                continue
            data = blobs[py_name]
            out_path = os.path.join(out_dir, out_name)
            blob_size = write_blob(out_path, data)
            results.append((f"{dir_name}/{out_name}", blob_size, blob_size + 32))

    return results


def generate_common_data():
    """Generate common data files (partition sigs, keys, CA pubkey)."""
    results = []

    # --- Partition signatures from init_flash.py ---
    init_flash_path = os.path.join(SRC_DIR, "init_flash.py")
    with open(init_flash_path, 'r') as f:
        init_content = f.read()

    sig_map = {
        "partition_signature":      "partition_sig_standard.bin",
        "partition_signature_0090": "partition_sig_0090.bin",
    }

    for py_name, out_name in sig_map.items():
        data = extract_unhex(init_content, py_name)
        if data:
            out_path = os.path.join(OUT_DIR, out_name)
            blob_size = write_blob(out_path, data)
            results.append((out_name, blob_size, blob_size + 32))
        else:
            print(f"  WARNING: {py_name} not found in init_flash.py",
                  file=sys.stderr)

    # --- TLS keys and CA pubkey from tls.py ---
    tls_path = os.path.join(SRC_DIR, "tls.py")
    with open(tls_path, 'r') as f:
        tls_content = f.read()

    # CA public key (python-validity calls it "crt_hardcoded" but it is NOT
    # an X.509 certificate — it is a Synaptics proprietary EC public key blob)
    ca_data = extract_unhex(tls_content, "crt_hardcoded")
    if ca_data:
        out_path = os.path.join(OUT_DIR, "ca_pubkey.bin")
        blob_size = write_blob(out_path, ca_data)
        results.append(("ca_pubkey.bin", blob_size, blob_size + 32))
    else:
        print("  WARNING: crt_hardcoded not found in tls.py", file=sys.stderr)

    # TLS keys: python-validity uses "name = unhexlify('hex')" format
    key_map = {
        "password_hardcoded": "tls_password.bin",
        "gwk_sign_hardcoded": "gwk_sign.bin",
    }

    for py_name, out_name in key_map.items():
        data = extract_unhexlify(tls_content, py_name)
        if data:
            out_path = os.path.join(OUT_DIR, out_name)
            blob_size = write_blob(out_path, data)
            results.append((out_name, blob_size, blob_size + 32))
        else:
            print(f"  WARNING: {py_name} not found in tls.py", file=sys.stderr)

    # Firmware ECDSA public key coordinates.
    # These are NOT named constants in python-validity's tls.py — they are
    # parsed from binary protocol data at runtime. Values taken from the
    # libfprint driver source (validity_tls.c).
    fw_pubkeys = {
        "fw_pubkey_x.bin": bytes([
            0xd3, 0xa8, 0xf6, 0x69, 0xdf, 0x1f, 0x67, 0x43,
            0xa7, 0x92, 0x12, 0x0d, 0x31, 0xbe, 0xa0, 0xd0,
            0xd7, 0x30, 0x3a, 0x7f, 0x4d, 0x89, 0xa6, 0x65,
            0x06, 0xce, 0x16, 0x4e, 0x3b, 0x65, 0x27, 0xf7,
        ]),
        "fw_pubkey_y.bin": bytes([
            0x94, 0xca, 0xa6, 0x21, 0x47, 0xa8, 0x61, 0xf7,
            0x8d, 0x94, 0x93, 0x23, 0x8b, 0xc5, 0x43, 0x62,
            0x88, 0x7a, 0xd0, 0xf4, 0xd5, 0x8b, 0xef, 0x6e,
            0x0d, 0xc5, 0xbe, 0xb6, 0xf8, 0x38, 0x55, 0xa8,
        ]),
    }

    for out_name, data in fw_pubkeys.items():
        out_path = os.path.join(OUT_DIR, out_name)
        blob_size = write_blob(out_path, data)
        results.append((out_name, blob_size, blob_size + 32))

    return results


def verify_files(directory):
    """Verify HMAC-SHA256 trailers on all .bin files in a directory tree."""
    ok = 0
    fail = 0

    for root, _dirs, files in os.walk(directory):
        for fname in sorted(files):
            if not fname.endswith('.bin'):
                continue
            fpath = os.path.join(root, fname)
            with open(fpath, 'rb') as f:
                contents = f.read()

            if len(contents) < 33:
                print(f"  FAIL {fpath}: too short ({len(contents)} bytes)")
                fail += 1
                continue

            data = contents[:-32]
            stored_hmac = contents[-32:]
            expected_hmac = compute_hmac(data)

            rel = os.path.relpath(fpath, directory)
            if hmac.compare_digest(stored_hmac, expected_hmac):
                print(f"  OK   {rel} ({len(data)} bytes)")
                ok += 1
            else:
                print(f"  FAIL {rel}: HMAC mismatch!")
                fail += 1

    print(f"\nVerified: {ok} OK, {fail} FAILED")
    return fail == 0


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--verify":
        target = sys.argv[2] if len(sys.argv) > 2 else OUT_DIR
        print(f"Verifying HMAC integrity of files in {target}/\n")
        success = verify_files(target)
        sys.exit(0 if success else 1)

    print("Generating libfprint validity data files...\n")

    all_results = []

    print("Per-PID blobs:")
    all_results.extend(generate_per_pid_blobs())

    print("\nCommon data:")
    all_results.extend(generate_common_data())

    # Print summary
    print(f"\n{'File':<45} {'Data':>8} {'Total':>8}")
    print("-" * 63)
    for name, data_size, total_size in all_results:
        print(f"  {name:<43} {data_size:>7}B {total_size:>7}B")
    print("-" * 63)
    total_data = sum(r[1] for r in all_results)
    total_disk = sum(r[2] for r in all_results)
    print(f"  {'TOTAL':<43} {total_data:>7}B {total_disk:>7}B")
    print(f"\n{len(all_results)} files generated in {OUT_DIR}/")


if __name__ == "__main__":
    main()
