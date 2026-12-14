# Copyright (c) 2026 Devexperts LLC.
# SPDX-License-Identifier: MPL-2.0

# A program that uses the installed ports through their CMake packages and runs.
cmake_minimum_required(VERSION 3.21)
project(dxfeed-vcpkg-registry-consumer LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

enable_testing()

find_package(dxfeed-graal-native-sdk 3.20 CONFIG REQUIRED)
add_executable(sdk_consumer sdk_consumer.c)
target_link_libraries(sdk_consumer PRIVATE DxFeedGraalNativeSdk)
add_test(NAME sdk_consumer COMMAND sdk_consumer)

find_package(config CONFIG REQUIRED)
find_package(bits CONFIG REQUIRED)
add_executable(headers_consumer headers_consumer.cpp)
target_link_libraries(headers_consumer PRIVATE config::config bits::bits)
add_test(NAME headers_consumer COMMAND headers_consumer)

# The C++ API, installed with the c-api feature: a dynamic triplet has the shared libraries, a static one the static.
find_package(dxFeedGraalCxxApi CONFIG REQUIRED)
if (TARGET dxfcxx::dxfcxx)
    set(cxx_api_library dxfcxx::dxfcxx)
    set(c_api_library dxfcxx::dxfc)
else ()
    set(cxx_api_library dxfcxx::static)
    set(c_api_library dxfcxx::dxfc_static)
endif ()
add_executable(cxx_api_consumer cxx_api_consumer.cpp)
target_link_libraries(cxx_api_consumer PRIVATE ${cxx_api_library})
add_test(NAME cxx_api_consumer COMMAND cxx_api_consumer)
add_executable(c_api_consumer c_api_consumer.c)
target_link_libraries(c_api_consumer PRIVATE ${c_api_library})
add_test(NAME c_api_consumer COMMAND c_api_consumer)
