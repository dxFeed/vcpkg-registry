#!/usr/bin/env python3
# Copyright (c) 2026 Devexperts LLC.
# SPDX-License-Identifier: MPL-2.0
"""Offline tests of update-port.py: python3 -m unittest discover -s scripts"""

import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

_spec = importlib.util.spec_from_file_location("update_port", Path(__file__).with_name("update-port.py"))
up = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(up)

SDK_PORTFILE = """set(SHA512_amd64-windows "0")
set(SHA512_amd64-linux "aa")
vcpkg_download_distfile(ARCHIVE SHA512 "${SHA512_${archive}}")
"""

SOURCE_PORTFILE = """vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO ttldtor/bits
    REF "v${VERSION}"
    SHA512 0
    HEAD_REF main
)
"""


def fake_download(files):
    """files: url suffix -> bytes"""

    def download(url, want_bytes=False):
        for suffix, data in files.items():
            if url.endswith(suffix):
                import hashlib
                return hashlib.sha512(data).hexdigest(), hashlib.sha256(data).hexdigest(), data
        raise up.UpdateError(f"{url}: HTTP 404; is the version released?")

    return download


def make_port(root, name, portfile, version):
    port_dir = root / "ports" / name
    port_dir.mkdir(parents=True)
    (port_dir / "portfile.cmake").write_text(portfile, encoding="utf-8")
    (port_dir / "vcpkg.json").write_text(json.dumps({"name": name, "version": version}, indent=2) + "\n",
                                         encoding="utf-8")
    return port_dir


class UpdatePortTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def test_prebuilt_hashes_and_version(self):
        port_dir = make_port(self.root, "dxfeed-graal-native-sdk", SDK_PORTFILE, "3.19.0")
        files = {"graal-native-sdk-3.20.0-amd64-windows.zip": b"w", "graal-native-sdk-3.20.0-amd64-linux.zip": b"l"}
        download = fake_download({**files, "SHA256SUMS": b""})
        self.assertTrue(up.update("dxfeed-graal-native-sdk", "3.20.0", add_version=False, download_file=download,
                                  root=self.root))
        text = (port_dir / "portfile.cmake").read_text(encoding="utf-8")
        self.assertIn(f'set(SHA512_amd64-windows "{download("x/" + next(iter(files)))[0]}")', text)
        self.assertNotIn('"0"', text)
        self.assertEqual(json.loads((port_dir / "vcpkg.json").read_text())["version"], "3.20.0")
        # A second run changes nothing.
        self.assertFalse(up.update("dxfeed-graal-native-sdk", "3.20.0", add_version=False, download_file=download,
                                   root=self.root))

    def test_prebuilt_checksum_mismatch(self):
        make_port(self.root, "dxfeed-graal-native-sdk", SDK_PORTFILE, "3.19.0")
        sums = b"0000  graal-native-sdk-3.20.0-amd64-windows.zip\n"
        download = fake_download({"amd64-windows.zip": b"w", "amd64-linux.zip": b"l", "SHA256SUMS": sums})
        with self.assertRaisesRegex(up.UpdateError, "SHA-256"):
            up.update("dxfeed-graal-native-sdk", "3.20.0", add_version=False, download_file=download, root=self.root)

    def test_missing_version_fails_clearly(self):
        make_port(self.root, "dxfeed-graal-native-sdk", SDK_PORTFILE, "3.19.0")
        with self.assertRaisesRegex(up.UpdateError, "HTTP 404"):
            up.update("dxfeed-graal-native-sdk", "99.0.0", add_version=False, download_file=fake_download({}),
                      root=self.root)

    def test_unpublished_port_keeps_port_version(self):
        port_dir = make_port(self.root, "ttldtor-bits", SOURCE_PORTFILE, "1.0.0")
        download = fake_download({"/archive/v1.0.0.tar.gz": b"src"})
        self.assertTrue(up.update("ttldtor-bits", "1.0.0", add_version=False, download_file=download,
                                  root=self.root))
        self.assertNotIn("port-version", json.loads((port_dir / "vcpkg.json").read_text()))

    def test_published_version_new_hash_bumps_port_version(self):
        port_dir = make_port(self.root, "ttldtor-bits", SOURCE_PORTFILE, "1.0.0")
        versions_dir = self.root / "versions" / "t-"
        versions_dir.mkdir(parents=True)
        (versions_dir / "ttldtor-bits.json").write_text(
            json.dumps({"versions": [{"git-tree": "x", "version": "1.0.0", "port-version": 0}]}), encoding="utf-8")
        download = fake_download({"/archive/v1.0.0.tar.gz": b"src"})
        self.assertTrue(up.update("ttldtor-bits", "1.0.0", add_version=False, download_file=download,
                                  root=self.root))
        manifest = json.loads((port_dir / "vcpkg.json").read_text())
        self.assertEqual(manifest["port-version"], 1)
        self.assertEqual(list(manifest)[:3], ["name", "version", "port-version"])
        self.assertRegex((port_dir / "portfile.cmake").read_text(), r"\n    SHA512 [0-9a-f]{128}\n")

    def test_new_version_drops_port_version(self):
        manifest = up.set_version('{"name": "x", "version": "1.0.0", "port-version": 2}', "1.1.0", False)
        self.assertNotIn("port-version", json.loads(manifest))

    def test_bad_version(self):
        with self.assertRaisesRegex(up.UpdateError, "X.Y.Z"):
            up.update("ttldtor-bits", "v1.0", add_version=False, download_file=fake_download({}), root=self.root)


if __name__ == "__main__":
    unittest.main()
