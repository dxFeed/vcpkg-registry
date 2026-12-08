# dxFeed vcpkg registry

A [vcpkg](https://vcpkg.io) git registry with the C and C++ libraries of [dxFeed](https://dxfeed.com): the dxFeed
Graal C/C++ API and what it needs.

> [!NOTE]
> The registry is being set up: the ports below are added as they become ready. Until then, use the
> [releases of the C/C++ API](https://github.com/dxFeed/dxfeed-graal-cxx-api/releases) or build it from source.

## Ports

| Port | What it is | License |
|---|---|---|
| `dxfeed-graal-native-sdk` | [dxFeed Graal Native SDK](https://github.com/dxFeed/dxfeed-graal-native-sdk): the prebuilt native library (the dxFeed Java API compiled by GraalVM Native Image) and its C headers, downloaded from the SDK's GitHub releases and checked by SHA-512 | MPL-2.0 |
| `dxfeed-graal-cxx-api` | [dxFeed Graal C/C++ API](https://github.com/dxFeed/dxfeed-graal-cxx-api), built from source; the `c-api` feature adds the C API | MPL-2.0 |
| `config`, `bits` | header-only libraries the C++ API uses: [ttldtor/config](https://github.com/ttldtor/config), [ttldtor/bits](https://github.com/ttldtor/bits) | BSL-1.0 |

Platforms: Windows x64, Linux x64 and arm64, macOS x64 and arm64.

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
         "packages": ["dxfeed-graal-native-sdk", "dxfeed-graal-cxx-api", "config", "bits"]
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
   target_link_libraries(app PRIVATE dxfcxx::dxfcxx)
   ```

The triplet chooses the linkage: `x64-windows` gives the shared library, `x64-windows-static` the static one with the
static MSVC runtime, `x64-linux` and the other Linux and macOS triplets the static one by default.

The SDK library is large (55-70 MB per platform), so it comes as a separate port with its own version, as in the other
dxFeed Graal APIs.

## Updating

The ports follow the releases of the SDK and of the C/C++ API. To pick up a new version, move the registry baseline in
`vcpkg-configuration.json` to a newer commit of this repository, or pin a version with `overrides` in `vcpkg.json`.

## Contributing

Issues and pull requests are welcome. A port change also updates `versions/` (`vcpkg x-add-version --all` with
`--x-builtin-ports-root=ports --x-builtin-registry-versions-dir=versions`).

## License

The files of this repository are under the [Mozilla Public License 2.0](LICENSE). The packaged libraries keep their own
licenses, listed above.
