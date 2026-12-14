#-------------------------------------------------------------------------------
# Copyright (c) 2026, Realtek Semiconductor Corp.
#
# SPDX-License-Identifier: BSD-3-Clause
#
#-------------------------------------------------------------------------------

# This file is exported to NS side during CMake installation phase and renamed
# to CMakeLists.txt. It instructs how to build a platform on non-secure side.
# The structure and sources list are fully platform specific.
set(CMAKE_CURRENT_SOURCE_DIR ${CMAKE_CURRENT_LIST_DIR})
list(APPEND CMAKE_MODULE_PATH ${CMAKE_SOURCE_DIR}/../../trusted-firmware-m/cmake)
include(remote_library)

add_library(platform_ns)

# Add hal_realtek in build system: the secure build's copy (see the
# hal_realtek_path.cmake install rule in the platform CMakeLists.txt).
set(TARGET_SOC "rtl8720f" CACHE STRING "The target Realtek SOC (e.g., amebag2, amebadplus, rtl8720f)")
include(${CMAKE_CURRENT_LIST_DIR}/hal_realtek_path.cmake)
include(hal_realtek.cmake)

#========================= Platform common defs ===============================#

# Specify the location of platform specific build dependencies.
target_sources(platform_ns
    PRIVATE
        cmsis_core/startup_rtl8720f.c
        cmsis_core/system_core_init.c
        tfm_hal_platform.c
        $<$<BOOL:${BL2}>:tfm_ns_vt_bl2.S>
)

# Overrides the __WEAK tfm_ns_platform_init() of the app's main_ns.c. As an
# archive member it would never be pulled in (the weak definition already
# satisfies the reference), so it is compiled into the consuming executable.
target_sources(platform_ns
    INTERFACE
        ${CMAKE_CURRENT_SOURCE_DIR}/ameba_ns_platform.c
)

# Include region_defs.h and flash_layout.h
target_include_directories(platform_region_defs
    INTERFACE
        partition
)

#========================= Platform Secure ====================================#

target_include_directories(platform_ns
    PUBLIC
        ${HAL_REALTEK_COMMON_DIR}/include
        ${HAL_REALTEK_OS_WRAPPER_DIR}/include
        ${HAL_REALTEK_SOC_DIR}/fwlib/include
        ${HAL_REALTEK_SOC_DIR}/fwlib/include/rom
        ${HAL_REALTEK_USRCFG_DIR}/include
        ${HAL_REALTEK_USRCFG_DIR}/../common
        .
        include
        ext/cmsis/Include
        ext/cmsis/Include/m-profile
        cmsis_core
        ext/common
)

# target_sources(platform_ns
#     INTERFACE
#         $<$<STREQUAL:"${TFM_FIH_PROFILE}","HIGH">:${PLATFORM_DIR}/ext/common/template/tfm_fih_rng.c>
#     PRIVATE
#         cmsis_drivers/Driver_Flash.c
#         ${PLATFORM_DIR}/ext/target/arm/drivers/mpu/armv8m/mpu_armv8m_drv.c
#         # $<$<AND:$<NOT:$<BOOL:${TFM_PARTITION_SLIH_TEST}>>,$<NOT:$<BOOL:${TFM_PARTITION_FLIH_TEST}>>>:${CMAKE_CURRENT_SOURCE_DIR}/native_drivers/timer_cmsdk/timer_cmsdk.c>
#         # $<$<OR:$<BOOL:${TFM_S_REG_TEST}>,$<BOOL:${TFM_NS_REG_TEST}>>:${CMAKE_CURRENT_SOURCE_DIR}/plat_test.c>
#         $<$<BOOL:${TFM_PARTITION_PLATFORM}>:${CMAKE_CURRENT_SOURCE_DIR}/services/src/tfm_platform_system.c>
# )

# target_sources(tfm_sprt
#     PRIVATE
#         # SLIH test Partition and FLIH test Partition access the timer as ARoT Partitions.
#         # Put the driver to SPRT so that both SLIH and FLIH tests can access it.
#         # $<$<OR:$<BOOL:${TFM_PARTITION_SLIH_TEST}>,$<BOOL:${TFM_PARTITION_FLIH_TEST}>>:${CMAKE_CURRENT_SOURCE_DIR}/native_drivers/timer_cmsdk/timer_cmsdk.c>
# )

target_compile_options(platform_ns
    PUBLIC
        ${COMPILER_CMSE_FLAG}
)

target_compile_definitions(platform_ns
    PUBLIC
        $<$<BOOL:${TEST_NS_FPU}>:TEST_NS_FPU>
        $<$<BOOL:${TEST_S_FPU}>:TEST_S_FPU>
        CONFIG_ARM_CORE_CM4
        CONFIG_ARM_CORE_CM4_KM4TZ
        CONFIG_ARM_CORE_CM55_KM55TZ
)

target_compile_definitions(platform_region_defs
    INTERFACE
        $<$<BOOL:${TFM_NS_REG_TEST}>:TFM_NS_REG_TEST=1>
)

# The non-secure world cannot execute the secure ROM: link the 5 KB NS ROM
# and the RAM copy of the ROM drivers (lib_rom_tz.a), as the SDK does with
# CONFIG_TRUSTZONE.
target_link_libraries(platform_ns
    PUBLIC
        -T${HAL_REALTEK_PRJ_DIR}/ld/ameba_rom_symbol_acut.ld
        ${HAL_REALTEK_LIB_DIR}/lib_rom_tz.a
)


############################ bin handle ########################################
# Auto-generate disassembly and map files
add_custom_command(
    OUTPUT ${CMAKE_BINARY_DIR}/bin/tfm_ns.asm ${CMAKE_BINARY_DIR}/bin/km55tz_image2_all.bin
           ${CMAKE_BINARY_DIR}/bin/xip_2_ns_bl2.bin
    DEPENDS tfm_ns

    # 1. Generate map and asm
    COMMAND ${CMAKE_NM} ${CMAKE_BINARY_DIR}/bin/tfm_ns.axf | sort > ${CMAKE_BINARY_DIR}/bin/tfm_ns.raw.map
    COMMAND ${CMAKE_OBJDUMP} -d ${CMAKE_BINARY_DIR}/bin/tfm_ns.axf > ${CMAKE_BINARY_DIR}/bin/tfm_ns.asm

    # 2. Copy and strip
    COMMAND ${CMAKE_COMMAND} -E copy ${CMAKE_BINARY_DIR}/bin/tfm_ns.axf ${CMAKE_BINARY_DIR}/bin/target_pure_tfm.axf
    COMMAND ${CMAKE_STRIP} ${CMAKE_BINARY_DIR}/bin/target_pure_tfm.axf

    # 3. Extract sections (Excluding .bss to prevent file bloat)
    # SRAM: Extract using your specific data/ram sections
    COMMAND ${CMAKE_OBJCOPY} -j .data -j .tfm_ns_entry
            -Obinary ${CMAKE_BINARY_DIR}/bin/target_pure_tfm.axf ${CMAKE_BINARY_DIR}/bin/ram_2_ns.bin

    # PSRAM: Extract PSRAM section (Replace '.psram_data' with your actual section name)
    COMMAND ${CMAKE_OBJCOPY} -j .psram_data
            -Obinary ${CMAKE_BINARY_DIR}/bin/target_pure_tfm.axf ${CMAKE_BINARY_DIR}/bin/psram_2_ns.bin

    # XIP: Exclude RAM/PSRAM and uninitialized sections
    COMMAND ${CMAKE_OBJCOPY} -R .data -R .tfm_ns_entry -R .psram_data
            -Obinary ${CMAKE_BINARY_DIR}/bin/target_pure_tfm.axf ${CMAKE_BINARY_DIR}/bin/xip_2_ns.bin

    # 4. Create BL2-compatible NS binary (xip_2_ns_bl2.bin) BEFORE padding.
    #    .vt_bl2 is placed first in .text (FLASH) at NS_CODE_START, so
    #    xip_2_ns.bin naturally starts with [initial_SP, Reset_Handler, ...]:
    #      [NS_CODE_START = NS_AP_LOGIC_BASE + BL2_HEADER_SIZE]
    #        -> [initial_SP, Reset_Handler, ...]  <- tfm_hal_get_ns_MSP/entry_point read here
    #        -> .text code ...
    #      [after .ARM.exidx]: .tfm_ns_entry LMA + .data LMA  <- copy-table copies .data to RAM
    #    Must run before the in-place pad step below.
    COMMAND ${CMAKE_COMMAND} -E cat
            ${CMAKE_BINARY_DIR}/bin/xip_2_ns.bin
            ${CMAKE_BINARY_DIR}/bin/ram_2_ns.bin
            > ${CMAKE_BINARY_DIR}/bin/xip_2_ns_bl2.bin

    # 5. Pad 32 bytes for alignment (for non-BL2 Realtek format use)
    COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py pad
            -i ${CMAKE_BINARY_DIR}/bin/xip_2_ns.bin -l 32
    COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py pad
            -i ${CMAKE_BINARY_DIR}/bin/ram_2_ns.bin -l 32
    COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py pad
            -i ${CMAKE_BINARY_DIR}/bin/psram_2_ns.bin -l 32

    # 6. Prepend headers (Using your custom symbols)
    COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py prepend_header
            -o ${CMAKE_BINARY_DIR}/bin/xip_2_ns_prepend.bin
            -i ${CMAKE_BINARY_DIR}/bin/xip_2_ns.bin
            -s Image$$NS_CODE_START$$Base -m ${CMAKE_BINARY_DIR}/bin/tfm_ns.raw.map

    COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py prepend_header
            -o ${CMAKE_BINARY_DIR}/bin/ram_2_ns_prepend.bin
            -i ${CMAKE_BINARY_DIR}/bin/ram_2_ns.bin
            -s Image$$NS_DATA_START$$Base -m ${CMAKE_BINARY_DIR}/bin/tfm_ns.raw.map

    # PSRAM Header: Replace '__psram_start__' with your actual symbol from tfm_ns.raw.map
    COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py prepend_header
            -o ${CMAKE_BINARY_DIR}/bin/psram_2_ns_prepend.bin
            -i ${CMAKE_BINARY_DIR}/bin/psram_2_ns.bin
            -s Image$$NS_CODE_START$$Base -m ${CMAKE_BINARY_DIR}/bin/tfm_ns.raw.map

    # 7. Concat: Merging strict order -> XIP + SRAM + PSRAM
    COMMAND ${CMAKE_COMMAND} -E cat ${CMAKE_BINARY_DIR}/bin/xip_2_ns_prepend.bin ${CMAKE_BINARY_DIR}/bin/ram_2_ns_prepend.bin ${CMAKE_BINARY_DIR}/bin/psram_2_ns_prepend.bin
            > ${CMAKE_BINARY_DIR}/bin/km55tz_image2_all.bin

    COMMENT "Generating tfm_ns.asm and km55tz_image2_all.bin"
    VERBATIM
)

add_custom_target(tfm_ns_asm ALL
    DEPENDS ${CMAKE_BINARY_DIR}/bin/tfm_ns.asm
)
