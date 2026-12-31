# The prebuilt dxFeed Graal Native SDK: one archive per platform from the GitHub release of the SDK.
# The SHA-512 lines are written by scripts/update-port.py.
set(SHA512_amd64-windows "2e0e20c3df69cb2592ba376d44359e525077c2ddf48122949956fe7771f112f896d982f4e8895a14fc037e656cc2d3ec999a3c3b2d6e9cc0fc2639361c824387")
set(SHA512_amd64-windows-static-crt "a451af6d10953301bfa2b4ae82319315c379fe5834e5bd30b94f7320d3a3708bfd75e8d93b3fb95378e62d1352dad17841d8ce7a4bcfec60cd00954983d4caad")
set(SHA512_amd64-linux "3fe51b344732181bcb925d4f0543ad5d6a1223c706a76daf9a11ca54489ad6c9100f16ee0ead9dc8226b23ec50c8cbb212906165a992b028a53d88f5183a7596")
set(SHA512_aarch64-linux "8ead8b9761030a83c25597aafca992bc86478af3c6154816ded5a843a29aec67586622cee1344ed36f14145f736306ddce98be01e229f3063f565b9f8add9849")
set(SHA512_aarch64-osx "b9bbdcaba17b8f9db2122eca112937b96b09afb3000eded2fc9a56873d11a9a4df390dc278f09be1773e8a4768e02f98549b67ea4255b4517446304725a77e41")

# The archives hold release binaries only; they serve the debug configuration as well.
set(VCPKG_BUILD_TYPE release)

if(VCPKG_TARGET_IS_WINDOWS)
    # The SDK is a DLL on every Windows triplet; the static C runtime takes the DLL built with it.
    if(VCPKG_CRT_LINKAGE STREQUAL "static")
        set(archive amd64-windows-static-crt)
    else()
        set(archive amd64-windows)
    endif()
    if(VCPKG_LIBRARY_LINKAGE STREQUAL "static")
        set(VCPKG_POLICY_DLLS_IN_STATIC_LIBRARY enabled)
    endif()
elseif(VCPKG_TARGET_IS_LINUX AND VCPKG_TARGET_ARCHITECTURE STREQUAL "x64")
    set(archive amd64-linux)
elseif(VCPKG_TARGET_IS_LINUX AND VCPKG_TARGET_ARCHITECTURE STREQUAL "arm64")
    set(archive aarch64-linux)
elseif(VCPKG_TARGET_IS_OSX AND VCPKG_TARGET_ARCHITECTURE STREQUAL "x64")
    message(FATAL_ERROR "${PORT} has no library for Intel Macs since 4.0.0; the last versions with it are 3.21.x")
elseif(VCPKG_TARGET_IS_OSX AND VCPKG_TARGET_ARCHITECTURE STREQUAL "arm64")
    set(archive aarch64-osx)
else()
    message(FATAL_ERROR "${PORT} has no SDK archive for ${TARGET_TRIPLET}")
endif()

set(file "graal-native-sdk-${VERSION}-${archive}.zip")
vcpkg_download_distfile(ARCHIVE
    URLS "https://github.com/dxFeed/dxfeed-graal-native-sdk/releases/download/v${VERSION}/${file}"
    FILENAME "${file}"
    SHA512 "${SHA512_${archive}}"
)
vcpkg_extract_source_archive(SOURCE_PATH ARCHIVE "${ARCHIVE}" NO_REMOVE_ONE_LEVEL)

file(GLOB headers "${SOURCE_PATH}/*.h")
file(INSTALL ${headers} DESTINATION "${CURRENT_PACKAGES_DIR}/include/${PORT}")

if(VCPKG_TARGET_IS_WINDOWS)
    file(INSTALL "${SOURCE_PATH}/DxFeedGraalNativeSdk.dll" DESTINATION "${CURRENT_PACKAGES_DIR}/bin")
    file(INSTALL "${SOURCE_PATH}/DxFeedGraalNativeSdk.lib" DESTINATION "${CURRENT_PACKAGES_DIR}/lib")
    # vcpkg copies the DLLs of a Debug build of the application from debug/bin: the same DLL (with its import library,
    # as vcpkg checks) goes to debug/ too.
    file(INSTALL "${SOURCE_PATH}/DxFeedGraalNativeSdk.dll" DESTINATION "${CURRENT_PACKAGES_DIR}/debug/bin")
    file(INSTALL "${SOURCE_PATH}/DxFeedGraalNativeSdk.lib" DESTINATION "${CURRENT_PACKAGES_DIR}/debug/lib")
    set(DXFG_LOCATION "bin/DxFeedGraalNativeSdk.dll")
    set(DXFG_EXTRA_PROPERTIES "IMPORTED_IMPLIB \"\${_DXFG_PREFIX}/lib/DxFeedGraalNativeSdk.lib\"")
elseif(VCPKG_TARGET_IS_OSX)
    file(INSTALL "${SOURCE_PATH}/libDxFeedGraalNativeSdk.dylib" DESTINATION "${CURRENT_PACKAGES_DIR}/lib")
    set(DXFG_LOCATION "lib/libDxFeedGraalNativeSdk.dylib")
    # The install name of the library: the application finds it through its run path.
    set(DXFG_EXTRA_PROPERTIES "IMPORTED_SONAME \"@rpath/libDxFeedGraalNativeSdk.dylib\"")
else()
    file(INSTALL "${SOURCE_PATH}/libDxFeedGraalNativeSdk.so" DESTINATION "${CURRENT_PACKAGES_DIR}/lib")
    set(DXFG_LOCATION "lib/libDxFeedGraalNativeSdk.so")
    # The library has no SONAME: link it by name, so that DT_NEEDED does not hold the path of the build machine.
    set(DXFG_EXTRA_PROPERTIES "IMPORTED_NO_SONAME TRUE")
endif()
if(NOT VCPKG_TARGET_IS_WINDOWS)
    # The release library serves the Debug build of the application too (the config above has one location), and
    # nothing has to be copied next to the program: no debug/ copy.
    set(VCPKG_POLICY_MISMATCHED_NUMBER_OF_BINARIES enabled)
endif()

configure_file("${CMAKE_CURRENT_LIST_DIR}/${PORT}-config.cmake.in" "${CURRENT_PACKAGES_DIR}/share/${PORT}/${PORT}-config.cmake" @ONLY)
include(CMakePackageConfigHelpers)
write_basic_package_version_file("${CURRENT_PACKAGES_DIR}/share/${PORT}/${PORT}-config-version.cmake"
    VERSION "${VERSION}"
    COMPATIBILITY SameMajorVersion
)

file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/LICENSE")
