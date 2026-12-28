# The API 9.2.0 makes the use of a deprecated function of the SDK an error (GCC and Clang), and the SDK 3.21 deprecated
# functions that it uses: there it is a warning.
set(SOURCE_PATCHES "")
if (VERSION VERSION_EQUAL "9.2.0")
    set(SOURCE_PATCHES deprecated-sdk-functions.patch)
endif ()

vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO dxFeed/dxfeed-graal-cxx-api
    REF "v${VERSION}"
    SHA512 48027ccc218bb0e065d8b7bdc05e7e51232f889361d534113d804bc7e91d09acfac4289ad1802e2c14fb7c26af705830a72bf377e54ab34a58d20443f4992598
    HEAD_REF main
    PATCHES ${SOURCE_PATCHES}
)

vcpkg_check_features(OUT_FEATURE_OPTIONS FEATURE_OPTIONS
    FEATURES
        c-api DXFCXX_BUILD_C_API
)

# One kind of library per triplet; the targets keep their names (dxfcxx::dxfcxx or dxfcxx::static, see usage).
string(COMPARE EQUAL "${VCPKG_LIBRARY_LINKAGE}" "dynamic" BUILD_SHARED)
string(COMPARE EQUAL "${VCPKG_LIBRARY_LINKAGE}" "static" BUILD_STATIC)
string(COMPARE EQUAL "${VCPKG_CRT_LINKAGE}" "static" LINK_STATIC_RUNTIME)

vcpkg_cmake_configure(
    SOURCE_PATH "${SOURCE_PATH}"
    OPTIONS
        ${FEATURE_OPTIONS}
        -DDXFCXX_USE_INSTALLED_DXFEED_GRAAL_NATIVE_SDK=ON
        -DDXFCXX_USE_SYSTEM_DEPENDENCIES=ON
        -DDXFCXX_BUILD_SHARED_LIBRARY=${BUILD_SHARED}
        -DDXFCXX_BUILD_STATIC_LIBRARY=${BUILD_STATIC}
        -DDXFCXX_LINK_STATIC_RUNTIME=${LINK_STATIC_RUNTIME}
        -DDXFCXX_NODEFAULTLIB=OFF
        -DDXFCXX_FEATURE_STACKTRACE=OFF
        -DDXFCXX_BUILD_UNIT_TESTS=OFF
        -DDXFCXX_BUILD_SAMPLES=OFF
        -DDXFCXX_BUILD_TOOLS=OFF
        -DDXFCXX_BUILD_DOC=OFF
        -DDXFCXX_INSTALL=ON
        -DDXFCXX_INSTALL_SAMPLES=OFF
        -DDXFCXX_INSTALL_TOOLS=OFF
        -DDXFCXX_INSTALL_DOCDIR=share/${PORT}
    MAYBE_UNUSED_VARIABLES
        DXFCXX_NODEFAULTLIB
)
vcpkg_cmake_install()
vcpkg_cmake_config_fixup(PACKAGE_NAME dxFeedGraalCxxApi CONFIG_PATH lib/cmake/dxFeedGraalCxxApi)
vcpkg_copy_pdbs()

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include" "${CURRENT_PACKAGES_DIR}/debug/share")

file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/LICENSE")
