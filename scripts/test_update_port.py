#!/usr/bin/env python3
# Copyright (c) 2026 Devexperts LLC.
# SPDX-License-Identifier: MPL-2.0
"""Offline tests of update-port.py: python3 -m unittest discover -s scripts"""

import contextlib
import hashlib
import importlib.util
import io
import json
import re
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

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
        # Both forms of sha256sum output: "<hash>  <name>" and "<hash> *<name>", upper-case hex too.
        sums = (f"{hashlib.sha256(b'w').hexdigest().upper()}  graal-native-sdk-3.20.0-amd64-windows.zip\n"
                f"{hashlib.sha256(b'l').hexdigest()} *./graal-native-sdk-3.20.0-amd64-linux.zip\n").encode()
        download = fake_download({**files, "SHA256SUMS": sums})
        self.assertTrue(up.update("dxfeed-graal-native-sdk", "3.20.0", add_version=False, download_file=download,
                                  root=self.root))
        text = (port_dir / "portfile.cmake").read_text(encoding="utf-8")
        self.assertIn(f'set(SHA512_amd64-windows "{hashlib.sha512(b"w").hexdigest()}")', text)
        self.assertIn(f'set(SHA512_amd64-linux "{hashlib.sha512(b"l").hexdigest()}")', text)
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

    def test_prebuilt_archive_missing_from_checksums(self):
        make_port(self.root, "dxfeed-graal-native-sdk", SDK_PORTFILE, "3.19.0")
        sums = f"{hashlib.sha256(b'w').hexdigest()}  graal-native-sdk-3.20.0-amd64-windows.zip\n".encode()
        download = fake_download({"amd64-windows.zip": b"w", "amd64-linux.zip": b"l", "SHA256SUMS": sums})
        with self.assertRaisesRegex(up.UpdateError, "amd64-linux.zip is not in SHA256SUMS"):
            up.update("dxfeed-graal-native-sdk", "3.20.0", add_version=False, download_file=download, root=self.root)

    def test_prebuilt_empty_checksums(self):
        make_port(self.root, "dxfeed-graal-native-sdk", SDK_PORTFILE, "3.19.0")
        download = fake_download({"amd64-windows.zip": b"w", "amd64-linux.zip": b"l", "SHA256SUMS": b""})
        with self.assertRaisesRegex(up.UpdateError, "no checksums"):
            up.update("dxfeed-graal-native-sdk", "3.20.0", add_version=False, download_file=download, root=self.root)

    def test_add_version_failure_is_reported(self):
        make_port(self.root, "ttldtor-bits", SOURCE_PORTFILE, "0.9.0")
        download = fake_download({"/archive/v1.0.0.tar.gz": b"src"})
        failure = subprocess.CalledProcessError(1, ["vcpkg", "x-add-version"])
        with mock.patch.object(up.subprocess, "run", side_effect=failure) as run:
            with self.assertRaisesRegex(up.UpdateError, "x-add-version failed"):
                up.update("ttldtor-bits", "1.0.0", vcpkg="vcpkg", download_file=download, root=self.root)
        self.assertEqual(run.call_args.args[0][:3], ["vcpkg", "x-add-version", "ttldtor-bits"])

    def test_commit_ref_becomes_release_tag(self):
        commit_portfile = SOURCE_PORTFILE.replace('REF "v${VERSION}"', "REF 48d20bfe02d94d074791e0bc1cd9ddf00259e894")
        port_dir = make_port(self.root, "dxfeed-graal-cxx-api", commit_portfile, "9.2.0")
        download = fake_download({"dxfeed-graal-cxx-api/archive/v9.2.0.tar.gz": b"src"})
        self.assertTrue(up.update("dxfeed-graal-cxx-api", "9.2.0", add_version=False, download_file=download,
                                  root=self.root))
        text = (port_dir / "portfile.cmake").read_text(encoding="utf-8")
        self.assertIn('\n    REF "v${VERSION}"\n', text)
        self.assertIn(f"\n    SHA512 {hashlib.sha512(b'src').hexdigest()}\n", text)
        self.assertIn("\n    HEAD_REF main\n", text)

    def test_port_lists_agree(self):
        """The ports of the script, of ports/ and of the update workflow are the same."""
        repo = Path(__file__).resolve().parent.parent
        on_disk = {p.name for p in (repo / "ports").iterdir() if p.is_dir()}
        workflow = (repo / ".github" / "workflows" / "update.yml").read_text(encoding="utf-8")
        options = re.search(r"options:\n((?:\s+- .+\n)+)", workflow).group(1)
        in_workflow = {line.strip()[2:] for line in options.splitlines()}
        self.assertEqual(set(up.PORTS), on_disk)
        self.assertEqual(set(up.PORTS), in_workflow)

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

    def test_draft_tag_is_built_by_its_name(self):
        port_dir = make_port(self.root, "ttldtor-bits", SOURCE_PORTFILE, "1.0.0")
        download = fake_download({"ttldtor/bits/archive/v1.1.0-draft2.tar.gz": b"draft"})
        self.assertTrue(up.update("ttldtor-bits", "1.1.0", add_version=False, download_file=download,
                                  root=self.root, tag="v1.1.0-draft2"))
        text = (port_dir / "portfile.cmake").read_text(encoding="utf-8")
        self.assertIn('\n    REF "v1.1.0-draft2"\n', text)
        self.assertIn(f"\n    SHA512 {hashlib.sha512(b'draft').hexdigest()}\n", text)
        # The tag of the version itself keeps the REF that follows the version.
        download = fake_download({"ttldtor/bits/archive/v1.1.0.tar.gz": b"tag"})
        self.assertTrue(up.update("ttldtor-bits", "1.1.0", add_version=False, download_file=download,
                                  root=self.root, tag="v1.1.0"))
        self.assertIn('\n    REF "v${VERSION}"\n', (port_dir / "portfile.cmake").read_text(encoding="utf-8"))

    def test_prebuilt_draft_tag_downloads_from_its_release(self):
        make_port(self.root, "dxfeed-graal-native-sdk", SDK_PORTFILE, "3.20.0")
        base = "releases/download/v3.21.0-draft1/graal-native-sdk-3.21.0-"
        download = fake_download({base + "amd64-windows.zip": b"w", base + "amd64-linux.zip": b"l",
                                  "releases/download/v3.21.0-draft1/SHA256SUMS": (
                                      f"{hashlib.sha256(b'w').hexdigest()}  graal-native-sdk-3.21.0-amd64-windows.zip\n"
                                      f"{hashlib.sha256(b'l').hexdigest()}  graal-native-sdk-3.21.0-amd64-linux.zip\n"
                                  ).encode()})
        self.assertTrue(up.update("dxfeed-graal-native-sdk", "3.21.0", add_version=False, download_file=download,
                                  root=self.root, tag="v3.21.0-draft1"))

    def test_pending_releases(self):
        make_port(self.root, "dxfeed-graal-native-sdk", SDK_PORTFILE, "3.20.0")
        # Not published, starts at 9.2.0 from a commit.
        make_port(self.root, "dxfeed-graal-cxx-api", SOURCE_PORTFILE, "9.2.0")
        make_port(self.root, "ttldtor-config", SOURCE_PORTFILE, "1.0.3")
        make_port(self.root, "ttldtor-bits", SOURCE_PORTFILE, "1.0.0")
        for port, version in (("dxfeed-graal-native-sdk", "3.20.0"), ("ttldtor-config", "1.0.3"),
                              ("ttldtor-bits", "1.0.0")):
            versions_dir = self.root / "versions" / f"{port[0]}-"
            versions_dir.mkdir(parents=True, exist_ok=True)
            (versions_dir / f"{port}.json").write_text(
                json.dumps({"versions": [{"git-tree": "x", "version": version, "port-version": 0}]}), encoding="utf-8")
        repos = {port: kind.repo for port, kind in up.PORTS.items()}
        current = {repos["dxfeed-graal-native-sdk"]: "v3.20.0", repos["dxfeed-graal-cxx-api"]: "v9.1.0",
                   repos["ttldtor-config"]: "v1.0.3"}
        # The releases are in the registry; 9.1.0 is older than the first version of the C/C++ API port; bits has
        # no release.
        self.assertEqual(up.pending(current.get, root=self.root), [])
        newer = dict(current)
        # A tag without v is not a version of the ports: they download v<version>.
        newer.update({repos["dxfeed-graal-native-sdk"]: "v3.21.0", repos["dxfeed-graal-cxx-api"]: "v9.2.0",
                      repos["ttldtor-config"]: "v1.0.4", repos["ttldtor-bits"]: "1.0.1"})
        self.assertEqual(up.pending(newer.get, root=self.root),
                         [("dxfeed-graal-cxx-api", "9.2.0"), ("dxfeed-graal-native-sdk", "3.21.0"),
                          ("ttldtor-config", "1.0.4")])
        # A new major version of the SDK is added by hand, with the C/C++ API that needs it.
        newer[repos["dxfeed-graal-native-sdk"]] = "v4.0.0"
        stderr = io.StringIO()
        with contextlib.redirect_stderr(stderr):
            self.assertEqual(up.pending(newer.get, root=self.root),
                             [("dxfeed-graal-cxx-api", "9.2.0"), ("ttldtor-config", "1.0.4")])
        self.assertIn("dxfeed-graal-native-sdk 4.0.0 is a new major version", stderr.getvalue())

    def test_command_line(self):
        for argv in ([], ["ttldtor-bits"], ["--pending", "ttldtor-bits", "1.0.0"], ["--pending", "--tag", "v1"]):
            with self.assertRaises(SystemExit), contextlib.redirect_stderr(io.StringIO()):
                up.main(argv)


if __name__ == "__main__":
    unittest.main()
