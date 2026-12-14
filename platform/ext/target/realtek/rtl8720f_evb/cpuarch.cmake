#-------------------------------------------------------------------------------
# Copyright (c) 2023, Arm Limited. All rights reserved.
# Copyright (c) 2026, Realtek Semiconductor Corp.
#
# SPDX-License-Identifier: BSD-3-Clause
#
#-------------------------------------------------------------------------------

# In the new split build this file defines a platform specific parameters
# like mcpu core, arch etc and to be included by toolchain files.

# KM55TZ: Cortex-M55 with single-precision FPU and DSP, no MVE (the GNUARM
# toolchain file adds +nomve).
set(TFM_SYSTEM_PROCESSOR cortex-m55)
set(TFM_SYSTEM_ARCHITECTURE armv8.1-m.main)
set(TFM_SYSTEM_DSP ON)
set(CONFIG_TFM_FLOAT_ABI "hard")
set(CONFIG_TFM_FP_ARCH "fpv5-sp-d16")
set(CONFIG_TFM_FP_ARCH_ASM "FPv5_SP_D16")
# rtl8720f precompiled libs (lib_bootloader.a, lib_chipinfo.a) use the
# hard-float VFP ABI; BL2 must match
set(CONFIG_TFM_BL2_FLOAT_ABI "hard")

# RTK toolchain ships with newlib-nano, not picolibc
set(CONFIG_PICOLIBC FALSE)
