/*
 * Copyright (c) 2026 Realtek Semiconductor Corp.
 *
 * SPDX-License-Identifier: Apache-2.0
 */

#define CONFIG_RTL8720F 1
#define CONFIG_RTL8720F_A_CUT 1
#define CONFIG_IMG1_FLASH 1
#define CONFIG_IMG2_FLASH 1
#define CONFIG_ASSERTION_ENABLE 1
#define CONFIG_KERNEL 1
#define CONFIG_PLATFORM_FREERTOS 1
#define CONFIG_BACK_TRACE_DEPTH_LIMIT 8
#define CONFIG_WHC_INTF_IPC 1
#define CONFIG_WHC_HOST 1
#define CONFIG_WLAN 1
#define CONFIG_LINK_ROM_SYMB 1
#define CONFIG_CPU_HAS_FPU 1
#define CONFIG_ARM_CORE_CM55_KM55TZ 1
/* legacy core macros, still tested by fwlib and common code */
#define CONFIG_ARM_CORE_CM4_KM4TZ 1
#define CONFIG_ARM_CORE_CM4 1
#define CONFIG_SRAM_KM55NS_IMG2_KB 124
