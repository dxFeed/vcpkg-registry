# dxFeed vcpkg registry

A [vcpkg](https://vcpkg.io) git registry with the packages of [dxFeed](https://dxfeed.com), such as the dxFeed Graal
C/C++ API and its dependencies.

## Ports

| Port | What it is | License |
|---|---|---|
| `dxfeed-graal-native-sdk` | [dxFeed Graal Native SDK](https://github.com/dxFeed/dxfeed-graal-native-sdk): the prebuilt native library (the dxFeed Java API compiled by GraalVM Native Image) and its C headers, downloaded from the SDK's GitHub releases and checked by SHA-512 | MPL-2.0 |
| `dxfeed-graal-cxx-api` | [dxFeed Graal C/C++ API](https://github.com/dxFeed/dxfeed-graal-cxx-api), built from source; the `c-api` feature adds the C API | MPL-2.0 |
| `ttldtor-config`, `ttldtor-bits` | header-only libraries the C++ API uses: [ttldtor/config](https://github.com/ttldtor/config) (CMake target `config::config`), [ttldtor/bits](https://github.com/ttldtor/bits) (`bits::bits`) | BSL-1.0 |

Platforms: Windows x64, Linux x64 and arm64, macOS arm64. The last versions for macOS x64 (Intel Macs) are the SDK 3.21.x.

## Using the registry

1. Add the registry to `vcpkg-configuration.json` next to your `vcpkg.json`. Take the baseline from the latest commit
   of this repository (`git ls-remote https://github.com/dxFeed/vcpkg-registry HEAD`):

   ```json
   {
     "default-registry": {
       "kind": "git",
       "repository": "https://github.com/microsoft/vcpkg",
       "baseline": "<a commit of microsoft/vcpkg>"
     },
     "registries": [
       {
         "kind": "git",
         "repository": "https://github.com/dxFeed/vcpkg-registry",
         "baseline": "<a commit of dxFeed/vcpkg-registry>",
         "packages": ["dxfeed-*", "ttldtor-*"]
       }
     ]
   }
   ```

2. Add the dependency to `vcpkg.json`:

   ```json
   {
     "dependencies": [
       "dxfeed-graal-cxx-api"
     ]
   }
   ```

   For the C API as well: `{ "name": "dxfeed-graal-cxx-api", "features": ["c-api"] }`.

3. Use the package in CMake:

   ```cmake
   find_package(dxFeedGraalCxxApi CONFIG REQUIRED)
   target_link_libraries(app PRIVATE dxfcxx::dxfcxx)  # dxfcxx::static on a static triplet
   ```

The triplet chooses the linkage, and the target name follows it:

| Triplet | Library | C++ target | C target (`c-api`) |
|---|---|---|---|
| `x64-windows` | shared | `dxfcxx::dxfcxx` | `dxfcxx::dxfc` |
| `x64-windows-static` (static MSVC runtime), `x64-windows-static-md` | static | `dxfcxx::static` | `dxfcxx::dxfc_static` |
| `x64-linux`, `arm64-linux`, `x64-osx`, `arm64-osx` | static | `dxfcxx::static` | `dxfcxx::dxfc_static` |

With `x64-windows-static`, your project needs the static runtime too: set `CMAKE_MSVC_RUNTIME_LIBRARY` to
`MultiThreaded$<$<CONFIG:Debug>:Debug>`.

The SDK (`dxfeed-graal-native-sdk`, CMake package of the same name, target `DxFeedGraalNativeSdk`) is a shared library
on every triplet; on Windows the vcpkg toolchain copies the DLL next to the executable (Release and Debug), elsewhere
the application finds it through its run path. It is
large (55-96 MB, by platform and version), so it comes as a separate port with its own version, as in the other dxFeed
Graal APIs.

## Updating

The ports follow the releases of the SDK and of the C/C++ API. To pick up a new version, move the registry baseline in
`vcpkg-configuration.json` to a newer commit of this repository (`vcpkg x-update-baseline` moves all the baselines to
the latest commits), or pin a version with `overrides` in `vcpkg.json`.

## Contributing

Issues and pull requests are welcome. A port change also updates `versions/`: run
`vcpkg x-add-version <port> --x-builtin-ports-root=ports --x-builtin-registry-versions-dir=versions` for the changed
port (not `--all`: a port may sit in `ports/` before its first version is published). `scripts/update-port.py <port>
<version>` moves a port to an upstream version (downloads, hashes, `versions/`); the "Update a port" workflow runs it
and opens the pull request, by hand or every day for the latest upstream releases the registry does not have yet. CI
checks `versions/`, installs the ports with `--overlay-ports` and runs the programs in `test/consumer`. GitHub does not
list the checks of CI in a pull request of the workflow: merge it after the comment "CI passed". The workflow does not
propose a new major version of the SDK: the registry has one version of the SDK for all its ports, so that version is
added by hand, in one pull request with the version of the C/C++ API that needs it.

## License

The files of this repository are under the [Mozilla Public License 2.0](LICENSE). The packaged libraries keep their own
licenses, listed above.
