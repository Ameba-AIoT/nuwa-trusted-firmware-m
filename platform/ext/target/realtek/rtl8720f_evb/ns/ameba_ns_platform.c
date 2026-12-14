/*
 * Copyright (c) 2026, Realtek Semiconductor Corp.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

/* DiagPrintf() in lib_rom_tz.a outputs through the PutChar hook; set it. */

#include <ameba_soc.h>

#include "Driver_Common.h"

extern void stdio_init(void);

int32_t tfm_ns_platform_init(void)
{
    PutChar = (void (*)(char))LOGUART_PutChar;

    stdio_init();

    return ARM_DRIVER_OK;
}
