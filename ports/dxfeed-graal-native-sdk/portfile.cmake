# The prebuilt dxFeed Graal Native SDK: one archive per platform from the GitHub release of the SDK.
# The SHA-512 lines are written by scripts/update-port.py.
set(SHA512_amd64-windows "56ea943a6786c0365504c03bd38b87df8b0fe7885dc21593af4c765765ac418d7c4d0c7258f662ad9f88ef21e30670f287fe3c7467e01b2f4973dd4dc84a5524")
set(SHA512_amd64-windows-static-crt "eaad993b812f232281665ce1b9ad8afeee1ea559ad56534eb6da534f205904d5b4d44d39eaa8f7e9bae303393b289ce7f5b8fd45e8c994b113cef07cd8612ca1")
set(SHA512_amd64-linux "a83bd85c811509b81efb78029eec728d39263d9a6266031238072fa13db24df4788468acb21c131ba50c75b475b24b4200c0cc8bc501daeacd8444cacf53cd68")
set(SHA512_aarch64-linux "41a0b2b11273ac9d16a7487237284aa231ccb65eca1f857c33132d1868376618e83e6694ed480ddf59c15c99e29f0693339eff895b522cadd451634330c2caab")
set(SHA512_x86_64-osx "1a3a178717f298d21c03a074a8d5ab5da184b439a92ba7eef11dfd5f93a9497dbcc1f518849dee565760f7f91f7a710cdfa5b51b1ca6d71057c8e9fcef46b7f6")
set(SHA512_aarch64-osx "a404fc04b1911358056a0dffcfd7143ec8e9324c6c2e25c37a5867f04c26f87ff384336ff10d26d5f61853b7fc007e28f1fcb6cf1b9859f86375e34c26f3baef")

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
