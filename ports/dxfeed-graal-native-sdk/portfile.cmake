# The prebuilt dxFeed Graal Native SDK: one archive per platform from the GitHub release of the SDK.
# The SHA-512 lines are written by scripts/update-port.py.
set(SHA512_amd64-windows "099afde4822b9b07485615f6e1801fc33b4e577f77c6e0b241f04671295e7f25fdd2400ebf82888f84a5ad907f9983232d97a45ad2d097043c5c660e7a444077")
set(SHA512_amd64-windows-static-crt "468c8ac1cf37fb404d6f6690447cbc87d1d9c832c68470ef167d146bf901ffbc2d1f7e7a57d89acbce65960489d178a298dcba15771cb4130fcebf24dfc16066")
set(SHA512_amd64-linux "a56ceb267d1875ca3aadd049ca0f1057677a4f8698fb7576b7b00e8f96852cf868476536704c785a448f351c79f8ac2fd0ea8abb5b6a23d8fbe3f52fe2d72fa3")
set(SHA512_aarch64-linux "083b5a8f89ef1c786ca459b4c27dd9a9395b692606e0b8313d475bf5cacc9bd463d407d7b18b65ff6ebdbe7e1a57d6c2c17d503b25e1523a0aee6f29b3b0112d")
set(SHA512_x86_64-osx "eb70d9220c712509c6d579e2a51501d9b07bce2b7a70bae15a0aa6254389dab6e3db25e01f400d84caf5124bd5c79f19d34e252eafeca64fb2661ef301ecee0a")
set(SHA512_aarch64-osx "eb750b8790a44ff526414b85edb4fa5012d4ecb4e3efa8f5d0a0c1b9ddc903b99202f2615ecb4056eac4f7f0ca1c80b464a1a2adb32bf55fc9a116dd5d0b8dde")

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
