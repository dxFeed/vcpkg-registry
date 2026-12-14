// Copyright (c) 2026 Devexperts LLC.
// SPDX-License-Identifier: MPL-2.0

// Sets and reads back a system property through the C API, then creates, closes and frees a LOCAL_HUB endpoint.
#include <dxfeed_graal_c_api/api.h>

#include <stdio.h>
#include <string.h>

int main(void) {
    char value[8] = {0};
    dxfc_dxendpoint_t endpoint = NULL;

    if (dxfc_system_set_property("dxfeed.vcpkg.consumer", "ok") != DXFC_EC_SUCCESS ||
        dxfc_system_get_property("dxfeed.vcpkg.consumer", value, sizeof(value), NULL) != DXFC_EC_SUCCESS ||
        strcmp(value, "ok") != 0) {
        fprintf(stderr, "C API: the system property round trip failed\n");

        return 1;
    }

    if (dxfc_dxendpoint_create2(DXFC_DXENDPOINT_ROLE_LOCAL_HUB, NULL, &endpoint) != DXFC_EC_SUCCESS ||
        dxfc_dxendpoint_close(endpoint) != DXFC_EC_SUCCESS || dxfc_dxendpoint_free(endpoint) != DXFC_EC_SUCCESS) {
        fprintf(stderr, "C API: the LOCAL_HUB endpoint failed\n");

        return 1;
    }

    printf("C API: system property and LOCAL_HUB endpoint ok\n");

    return 0;
}
