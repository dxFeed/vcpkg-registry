# The prebuilt dxFeed Graal Native SDK: one archive per platform from the GitHub release of the SDK.
# The SHA-512 lines are written by scripts/update-port.py.
set(SHA512_amd64-windows "a1a1cc8e14afa2f0d4029f8a0f8efbe2cdd9cb423091140d31aa5ba37ead25a22a18eb4eb7d8aad427f79c118422037cec73382bb6c7fb9b6a5173881b36bbe7")
set(SHA512_amd64-windows-static-crt "e4c42545730f161b240e35b1a286a3edecbe515429a78e1f2cc1f1db542db9b5934360ebb96bea561000f2ebf617d6560bc86bf1d60c9b813daf58db6e74583d")
set(SHA512_amd64-linux "a88912536c3b81640fc44901f14f3c5e2fc2136decd9434cef72406d31507a7746bba633c7494afef4f33a281bf76b4579b1653b95679b53d05f026995cb7d8b")
set(SHA512_aarch64-linux "b7fa2f3b299b63824857ad1f1541e074db6d644ef3444f65d516cf1fabd3062f45a5a9cee93c793a1376aeeb9b781c5f596505fb46d0c8d413d70ff2c66aa659")
set(SHA512_x86_64-osx "0361aa0545edd0bfaf975878894d62389432e60e30dad1c7afa9726ee7c4c1c241cea195668d8f52a137f5aa10c0b5fbb9062eda9f6d6a7c275b9c5cfd70225c")
set(SHA512_aarch64-osx "34dcab9640532e49e590cb6c5007ecb4ec59e75ca906799ade9a62a794eb99f3f4500f99d7b2e41b72003fdce5700e6d45e63d9d5f42c0b28d16a760d9ee4c42")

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
    set(archive x86_64-osx)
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
