#!/usr/bin/env python3
# Copyright (c) 2026 Devexperts LLC.
# SPDX-License-Identifier: MPL-2.0
"""Update a port of this registry to an upstream version.

    update-port.py <port> <version> [--tag TAG] [--vcpkg PATH] [--no-add-version]
    update-port.py --pending

Downloads the upstream archives of the tag v<version> (the tag the portfiles download), writes their SHA-512 into
the port, sets the version in vcpkg.json and records it in versions/ with `vcpkg x-add-version`. The same version
with new hashes gets a new port-version. Nothing changes when the port already has the version and the hashes.
--tag takes the archives of another tag, such as a draft tag of a trial run; a source port then builds that tag.

--pending prints "<port> <version>" for every port whose upstream has a latest release X.Y.Z that versions/ does not
list and that is not older than the versions of the port. A new major version of the SDK is not in the list: it is added
by hand, together with the version of the C/C++ API that needs it.
"""

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
USER_AGENT = "dxfeed-vcpkg-registry-update-port"

# The SHA-512 lines of a prebuilt port: set(SHA512_<archive> "<hash>")
ARCHIVE_HASH = re.compile(r'^set\(SHA512_(?P<archive>[\w.-]+) "(?P<hash>[0-9a-f]+)"\)$', re.MULTILINE)
# The SHA-512 and the REF of vcpkg_from_github
SOURCE_HASH = re.compile(r"^(?P<indent>\s*)SHA512 (?P<hash>[0-9a-f]+)$", re.MULTILINE)
SOURCE_REF = re.compile(r"^(?P<indent>\s*)REF (?P<ref>\S+)$", re.MULTILINE)
RELEASE_REF = 'REF "v${VERSION}"'


class UpdateError(Exception):
    pass


class PrebuiltReleasePort:
    """A port that downloads the release assets <prefix>-<version>-<archive>.zip of a GitHub repository."""

    def __init__(self, repo, asset_prefix, checksums_asset=None):
        self.repo = repo
        self.asset_prefix = asset_prefix
        self.checksums_asset = checksums_asset

    def compute_hashes(self, portfile_text, version, tag, download):
        archives = [m.group("archive") for m in ARCHIVE_HASH.finditer(portfile_text)]
        if not archives:
            raise UpdateError("the portfile has no set(SHA512_<archive> ...) lines")
        base = f"https://github.com/{self.repo}/releases/download/{tag}/"
        expected_sha256 = {}
        if self.checksums_asset:
            expected_sha256 = parse_sha256sums(download(base + self.checksums_asset, want_bytes=True)[2].decode())
            if not expected_sha256:
                raise UpdateError(f"{self.checksums_asset} of the release has no checksums")
        hashes = {}
        for archive in archives:
            name = f"{self.asset_prefix}-{version}-{archive}.zip"
            sha512, sha256, _ = download(base + name)
            if self.checksums_asset and name not in expected_sha256:
                raise UpdateError(f"{name} is not in {self.checksums_asset} of the release")
            if self.checksums_asset and expected_sha256[name] != sha256:
                raise UpdateError(f"{name}: SHA-256 {sha256} differs from {self.checksums_asset} of the release")
            hashes[archive] = sha512
        return hashes

    @staticmethod
    def apply_hashes(portfile_text, hashes, tag):
        return ARCHIVE_HASH.sub(lambda m: f'set(SHA512_{m.group("archive")} "{hashes[m.group("archive")]}")',
                                portfile_text)


class GitHubSourcePort:
    """A port that builds the source archive of a GitHub tag (vcpkg_from_github).

    A port without a released version yet builds a commit: its REF becomes the tag of the version.
    """

    def __init__(self, repo):
        self.repo = repo

    def compute_hashes(self, portfile_text, version, tag, download):
        if len(SOURCE_HASH.findall(portfile_text)) != 1:
            raise UpdateError("the portfile must have exactly one SHA512 line of vcpkg_from_github")
        if len(SOURCE_REF.findall(portfile_text)) != 1:
            raise UpdateError("the portfile must have exactly one REF line of vcpkg_from_github")
        sha512, _, _ = download(f"https://github.com/{self.repo}/archive/{tag}.tar.gz")
        return {"source": sha512}

    @staticmethod
    def apply_hashes(portfile_text, hashes, tag):
        # The tag of the version keeps the REF that follows the version; another tag (a trial run) is named as is.
        ref = RELEASE_REF if tag is None else f'REF "{tag}"'
        text = SOURCE_REF.sub(lambda m: f'{m.group("indent")}{ref}', portfile_text)
        return SOURCE_HASH.sub(lambda m: f'{m.group("indent")}SHA512 {hashes["source"]}', text)


API_PORT = "dxfeed-graal-cxx-api"
SDK_PORT = "dxfeed-graal-native-sdk"

PORTS = {
    API_PORT: GitHubSourcePort("dxFeed/dxfeed-graal-cxx-api"),
    SDK_PORT: PrebuiltReleasePort("dxFeed/dxfeed-graal-native-sdk", "graal-native-sdk", "SHA256SUMS"),
    "ttldtor-bits": GitHubSourcePort("ttldtor/bits"),
    "ttldtor-config": GitHubSourcePort("ttldtor/config"),
}


def parse_sha256sums(text):
    sums = {}
    for line in text.splitlines():
        parts = line.split()
        if len(parts) == 2:
            name = parts[1].lstrip("*")
            sums[name[2:] if name.startswith("./") else name] = parts[0].lower()
    return sums


def download(url, want_bytes=False):
    """Returns (sha512, sha256, bytes or None) of the file at url."""
    print(f"download {url}", flush=True)
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    sha512, sha256, chunks = hashlib.sha512(), hashlib.sha256(), []
    try:
        with urllib.request.urlopen(request, timeout=300) as response:
            while chunk := response.read(1 << 20):
                sha512.update(chunk)
                sha256.update(chunk)
                if want_bytes:
                    chunks.append(chunk)
    except urllib.error.HTTPError as e:
        raise UpdateError(f"{url}: HTTP {e.code}; is the version released?") from e
    except urllib.error.URLError as e:
        raise UpdateError(f"{url}: {e.reason}") from e
    return sha512.hexdigest(), sha256.hexdigest(), b"".join(chunks) if want_bytes else None


def set_version(manifest_text, version, bump_port_version):
    manifest = json.loads(manifest_text)
    old_version = manifest.get("version")
    if old_version is None:
        raise UpdateError('vcpkg.json must use the "version" field')
    manifest["version"] = version
    if old_version != version:
        manifest.pop("port-version", None)
    elif bump_port_version:
        manifest["port-version"] = manifest.get("port-version", 0) + 1
    # Keep the usual order: port-version right after version.
    ordered = {}
    for key, value in manifest.items():
        if key == "port-version":
            continue
        ordered[key] = value
        if key == "version" and "port-version" in manifest:
            ordered["port-version"] = manifest["port-version"]
    return json.dumps(ordered, indent=2, ensure_ascii=False) + "\n"


def published_versions(root, port):
    versions_file = root / "versions" / f"{port[0]}-" / f"{port}.json"
    if not versions_file.is_file():
        return set()
    entries = json.loads(versions_file.read_text(encoding="utf-8")).get("versions", [])
    return {entry["version"] for entry in entries if "version" in entry}


def is_published(root, port, version):
    return version in published_versions(root, port)


def latest_release(repo):
    """The tag of the latest release of a GitHub repository (not a draft or a pre-release), or None without one."""
    request = urllib.request.Request(f"https://api.github.com/repos/{repo}/releases/latest",
                                     headers={"User-Agent": USER_AGENT, "Accept": "application/vnd.github+json"})
    if os.environ.get("GITHUB_TOKEN"):
        request.add_header("Authorization", f"Bearer {os.environ['GITHUB_TOKEN']}")
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return json.load(response)["tag_name"]
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise UpdateError(f"the latest release of {repo}: HTTP {e.code}") from e
    except urllib.error.URLError as e:
        raise UpdateError(f"the latest release of {repo}: {e.reason}") from e


def version_key(version):
    return tuple(int(part) for part in version.split("."))


def pending(latest=latest_release, root=ROOT):
    """[(port, version)]: the latest upstream releases that the registry does not publish yet.

    A release older than a version of the port is not pending: a port can start at a version that is not released yet
    (a commit in REF) while the latest release is an older one it does not build. A new major version of the SDK is not
    pending either: the registry has one version of the SDK for all its ports, and the port of the C/C++ API does not
    build with another major version than its own.
    """
    result = []
    for port in sorted(PORTS):
        tag = latest(PORTS[port].repo)
        # The ports download the tag v<version>: another tag is not a version of them.
        if not tag or not re.fullmatch(r"v\d+\.\d+\.\d+", tag):
            continue
        version = tag[1:]
        published = published_versions(root, port)
        manifest = json.loads((root / "ports" / port / "vcpkg.json").read_text(encoding="utf-8"))
        known = published | {manifest["version"]}
        if port == SDK_PORT and version_key(version)[0] > version_key(manifest["version"])[0]:
            print(f"{port} {version} is a new major version: add it with the {API_PORT} that needs it", file=sys.stderr)
            continue
        if version not in published and all(version_key(version) >= version_key(v) for v in known):
            result.append((port, version))
    return result


def find_vcpkg(explicit):
    if explicit:
        return explicit
    root = os.environ.get("VCPKG_ROOT")
    if root:
        for name in ("vcpkg.exe", "vcpkg"):
            if (Path(root) / name).is_file():
                return str(Path(root) / name)
    found = shutil.which("vcpkg")
    if not found:
        raise UpdateError("vcpkg not found: pass --vcpkg or set VCPKG_ROOT")
    return found


def update(port, version, vcpkg=None, add_version=True, download_file=download, root=ROOT, tag=None):
    """Returns True when the port changed. tag: the upstream tag (v<version> by default)."""
    if port not in PORTS:
        raise UpdateError(f"unknown port {port}; known: {', '.join(sorted(PORTS))}")
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise UpdateError(f"version {version} is not X.Y.Z")
    kind = PORTS[port]
    port_dir = root / "ports" / port
    portfile_path, manifest_path = port_dir / "portfile.cmake", port_dir / "vcpkg.json"
    portfile_text = portfile_path.read_text(encoding="utf-8")
    manifest_text = manifest_path.read_text(encoding="utf-8")

    other_tag = tag if tag and tag != f"v{version}" else None
    hashes = kind.compute_hashes(portfile_text, version, other_tag or f"v{version}", download_file)
    new_portfile = kind.apply_hashes(portfile_text, hashes, other_tag)
    same_version = json.loads(manifest_text)["version"] == version
    if same_version and new_portfile == portfile_text:
        print(f"{port} {version}: up to date")
        return False

    # The same published version with other hashes (an upstream archive changed) is a new port-version.
    bump = same_version and is_published(root, port, version)
    new_manifest = set_version(manifest_text, version, bump_port_version=bump)
    portfile_path.write_text(new_portfile, encoding="utf-8", newline="\n")
    manifest_path.write_text(new_manifest, encoding="utf-8", newline="\n")
    print(f"{port} {version}: updated")

    if add_version:
        command = [find_vcpkg(vcpkg), "x-add-version", port, f"--x-builtin-ports-root={root / 'ports'}",
                   f"--x-builtin-registry-versions-dir={root / 'versions'}"]
        try:
            subprocess.run(command, cwd=root, check=True)
        except (OSError, subprocess.CalledProcessError) as e:
            raise UpdateError(f"vcpkg x-add-version failed ({e}); the port files are already updated") from e
    return True


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("port", nargs="?", choices=sorted(PORTS))
    parser.add_argument("version", nargs="?", help="upstream version X.Y.Z")
    parser.add_argument("--tag", help="the upstream tag of the archives (default: v<version>)")
    parser.add_argument("--vcpkg", help="path to the vcpkg executable (default: $VCPKG_ROOT/vcpkg or PATH)")
    parser.add_argument("--no-add-version", action="store_true", help="do not run vcpkg x-add-version")
    parser.add_argument("--pending", action="store_true", help="print the latest upstream releases to add")
    args = parser.parse_args(argv)
    other = args.port or args.version or args.tag or args.vcpkg or args.no_add_version
    if args.pending == bool(other) or (not args.pending and not args.version):
        parser.error("give <port> <version> [options], or --pending alone")
    try:
        if args.pending:
            for port, version in pending():
                print(port, version)
        else:
            update(args.port, args.version, args.vcpkg, not args.no_add_version, tag=args.tag)
    except UpdateError as e:
        print(f"error: {e}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
