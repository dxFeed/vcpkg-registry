# Until the first release with the packaged build, the port builds a commit of main and has no published version (the
# CMake package has the version of that commit): the update script puts the tag and its hash here and adds the version
# to versions/.
vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO dxFeed/dxfeed-graal-cxx-api
    REF 48d20bfe02d94d074791e0bc1cd9ddf00259e894
    SHA512 0db683e2d8a5e28e6988d1fa8c0de8882be9f600507845c49ce11a5e51be6c9ecc786f9650c1be8307d4905bda53590e5e603eee21d09f71e47a937e27fc7828
    HEAD_REF main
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
