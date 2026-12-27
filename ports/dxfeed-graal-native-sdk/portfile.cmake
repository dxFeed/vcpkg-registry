# The prebuilt dxFeed Graal Native SDK: one archive per platform from the GitHub release of the SDK.
# The SHA-512 lines are written by scripts/update-port.py.
set(SHA512_amd64-windows "f69f8072e718715d8a4ae83e16d1f8e0b0b2151eb6e31b148109cdc63b69de5ae32fcc24711c3cc496b1305d247145f678565307a1f15824c185c785bc19138a")
set(SHA512_amd64-windows-static-crt "a43a96c528d3d93d4c5257aa3ad2e0197bb211a112a532c10e9f48546c388ba5027b70027fe8448ffecbaa9761408d197d0af4aac45f05dbd48dc76ea3146186")
set(SHA512_amd64-linux "a149120c86d2fa21d17975ffd75d20a0c6bf3ad329ea6224d059a76be2cfbfda53c26c8168e3a2eeac8f7567dcda6089bc4abb5105cdb024d6e4c1d3353b215e")
set(SHA512_aarch64-linux "cfaa675bf5f770807219fb67d2e09cebfccd90a2ff3ea07b2bdc2d3dd6bab3bef56d3c8e7728cae906a91c67d0261471b68c130dc00fb36b89b177b4bdcb6a31")
set(SHA512_x86_64-osx "63f63c240e819e0a8d2470a35569fb7f7fc7c478b868ec35f368d2565179cfafb25b5edc4bc477c2ac3879f21df1e5338112fba93e0f0eaec7c474d73663b091")
set(SHA512_aarch64-osx "4a233df8ec12b7834d1941dae5165b25efd605ae5c20be74f6d0995173367ec749d71ee7b0ba94f75a862508e4ee64f76c72934493a6fd779cc9cb51b35146d6")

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
