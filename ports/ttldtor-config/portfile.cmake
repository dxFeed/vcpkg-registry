vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO ttldtor/config
    REF "v${VERSION}"
    SHA512 f5a5947e7e53c7fb22e45e25bbee7fdd3966fb3968e15a72c92240e25159c926c8fbbae4def6b104e51b372607d5cc29e8c258855fc6d5705205dfed09b5bbe7
    HEAD_REF main
)

# Header-only: one configuration is enough.
set(VCPKG_BUILD_TYPE release)

vcpkg_cmake_configure(
    SOURCE_PATH "${SOURCE_PATH}"
    OPTIONS
        -DORG_TTLDTOR_CONFIG_BUILD_UNIT_TESTS=OFF
        -DORG_TTLDTOR_CONFIG_BUILD_EXAMPLES=OFF
)
vcpkg_cmake_install()
vcpkg_cmake_config_fixup(PACKAGE_NAME config CONFIG_PATH lib/cmake/config)

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/lib")

file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/LICENSE.txt")
