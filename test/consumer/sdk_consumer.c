// Copyright (c) 2026 Devexperts LLC.
// SPDX-License-Identifier: MPL-2.0

// Starts the Graal isolate of the SDK, sets and reads back a system property, and tears the isolate down.
#include <graal_isolate.h>
#include <dxfg_api.h>

#include <stdio.h>
#include <string.h>

int main(void) {
    graal_isolate_t *isolate = NULL;
    graal_isolatethread_t *thread = NULL;

    if (graal_create_isolate(NULL, &isolate, &thread) != 0) {
        fprintf(stderr, "graal_create_isolate failed\n");
        return 1;
    }

    int result = 1;
    const char *value = NULL;
    if (dxfg_v4_system_set_property(thread, "dxfeed.vcpkg.consumer", "ok") == 0 &&
        dxfg_v4_system_get_property(thread, "dxfeed.vcpkg.consumer", &value) == 0 && value != NULL) {
        if (strcmp(value, "ok") == 0) {
            printf("SDK: system property round trip ok\n");
            result = 0;
        }
        dxfg_v4_system_release_property(thread, value);
    }
    if (result != 0) {
        fprintf(stderr, "the system property round trip failed\n");
    }

    graal_tear_down_isolate(thread);
    return result;
}
