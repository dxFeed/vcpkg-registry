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
