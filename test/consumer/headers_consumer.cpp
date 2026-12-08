// Copyright (c) 2026 Devexperts LLC.
// SPDX-License-Identifier: MPL-2.0

// Uses the header-only ports ttldtor-bits and ttldtor-config.
#include <bits/bits.hpp>
#include <config/config.hpp>

#include <cstdio>

int main() {
    using namespace org::ttldtor;

    static_assert(bits::sal(1, 3) == 8);

    const config::Config config{};
    (void)config;

    if (bits::sar(-8, 1) != -4) {
        std::puts("bits::sar failed");
        return 1;
    }
    std::puts("bits and config: ok");
    return 0;
}
