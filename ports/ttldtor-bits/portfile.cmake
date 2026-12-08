vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO ttldtor/bits
    REF "v${VERSION}"
    SHA512 e99837680609d42e8abb3994c66677dcaf7c964676f46ef9967e1130912db8c0fb3257b3ad435c21d764e7aeb0d6df47a90a4927ed610107e2a6cb0e8bb91ecc
    HEAD_REF main
)

# Header-only: one configuration is enough.
set(VCPKG_BUILD_TYPE release)

vcpkg_cmake_configure(
    SOURCE_PATH "${SOURCE_PATH}"
    OPTIONS
        -DORG_TTLDTOR_BITS_BUILD_UNIT_TESTS=OFF
        -DORG_TTLDTOR_BITS_BUILD_EXAMPLES=OFF
)
vcpkg_cmake_install()
vcpkg_cmake_config_fixup(PACKAGE_NAME bits CONFIG_PATH lib/cmake/bits)

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/lib")

file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/LICENSE.txt")
