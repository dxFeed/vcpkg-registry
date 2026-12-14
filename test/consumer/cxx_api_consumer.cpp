// Copyright (c) 2026 Devexperts LLC.
// SPDX-License-Identifier: MPL-2.0

// Sets and reads back a system property through the C++ API, then creates and closes a LOCAL_HUB endpoint.
#include <dxfeed_graal_cpp_api/api.hpp>

#include <iostream>

int main() {
    using namespace dxfcpp;

    if (!System::setProperty("dxfeed.vcpkg.consumer", "ok") || System::getProperty("dxfeed.vcpkg.consumer") != "ok") {
        std::cerr << "C++ API: the system property round trip failed\n";

        return 1;
    }

    auto endpoint = DXEndpoint::create(DXEndpoint::Role::LOCAL_HUB);

    if (endpoint->getRole() != DXEndpoint::Role::LOCAL_HUB) {
        std::cerr << "C++ API: the endpoint is not a LOCAL_HUB\n";

        return 1;
    }

    endpoint->close();
    std::cout << "C++ API: system property and LOCAL_HUB endpoint ok\n";

    return 0;
}
