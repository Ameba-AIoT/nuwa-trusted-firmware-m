#-------------------------------------------------------------------------------
# Copyright (c) 2025, Realtek Semiconductor Corp.
#
# SPDX-License-Identifier: BSD-3-Clause
#
#-------------------------------------------------------------------------------

cmake_policy(SET CMP0076 NEW)
set(CMAKE_CURRENT_SOURCE_DIR ${CMAKE_CURRENT_LIST_DIR})


# Add hal_realtek in build system
set(TARGET_SOC "rtl8720f" CACHE STRING "The target Realtek SOC (e.g., amebag2, amebadplus, rtl8720f)")
include(../common/hal_realtek.cmake)

#========================= Platform region defs ===============================#

target_include_directories(platform_region_defs
    INTERFACE
        partition
        cmsis_core
)

target_link_libraries(platform_region_defs
    INTERFACE
        tfm_fih_headers
)

#========================= Platform common defs ===============================#

# Specify the location of platform specific build dependencies.
target_sources(tfm_s
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/cmsis_core/startup_rtl8720f.c
        ${CMAKE_CURRENT_SOURCE_DIR}/cmsis_core/system_core_init.c
        ${HAL_REALTEK_SOC_DIR}/fwlib/ram_common/ameba_reset.c
)

# Use the common scatter file for Isolation L1 to L2
target_add_scatter_file(tfm_s
    $<$<C_COMPILER_ID:GNU>:${CMAKE_CURRENT_SOURCE_DIR}/ld/tfm_s_ameba.ld>
)

if(BL2)
        set(AUTO_GEN_SECURE_PUB_C ${CMAKE_CURRENT_BINARY_DIR}/auto_gen_secure_pub_key.c)
        set(AUTO_GEN_NONSECURE_PUB_C ${CMAKE_CURRENT_BINARY_DIR}/auto_gen_nonsecure_pub_key.c)
        set(SECURE_SIGN_PUB_PEM ${CMAKE_BINARY_DIR}/bl2/ext/mcuboot/image_s_signing_public_key.pem)
        set(NONSECURE_SIGN_PUB_PEM ${CMAKE_BINARY_DIR}/bl2/ext/mcuboot/image_ns_signing_public_key.pem)
        set(SECURE_KEY_PUB_BIN secure_key_pub.bin)
        set(NONSECURE_KEY_PUB_BIN nonsecure_key_pub.bin)
        string(REGEX REPLACE "[.]" "_" SECURE_KEY_PUB_ARRAY_NAME "${SECURE_KEY_PUB_BIN}")
        string(REGEX REPLACE "[.]" "_" NONSECURE_KEY_PUB_ARRAY_NAME "${NONSECURE_KEY_PUB_BIN}")

        add_custom_command(
        OUTPUT ${AUTO_GEN_SECURE_PUB_C} ${AUTO_GEN_NONSECURE_PUB_C}
        DEPENDS ${SECURE_SIGN_PUB_PEM} ${NONSECURE_SIGN_PUB_PEM}
        COMMAND /bin/sh -c "openssl ec -in '${SECURE_SIGN_PUB_PEM}' -pubin -outform DER | tail -c 65 > '${CMAKE_CURRENT_BINARY_DIR}/${SECURE_KEY_PUB_BIN}'"
        COMMAND /bin/sh -c "cd '${CMAKE_CURRENT_BINARY_DIR}' && xxd -i ${SECURE_KEY_PUB_BIN} > '${AUTO_GEN_SECURE_PUB_C}'"

        COMMAND /bin/sh -c "openssl ec -in '${NONSECURE_SIGN_PUB_PEM}' -pubin -outform DER | tail -c 65 > '${CMAKE_CURRENT_BINARY_DIR}/${NONSECURE_KEY_PUB_BIN}'"
        COMMAND /bin/sh -c "cd '${CMAKE_CURRENT_BINARY_DIR}' && xxd -i ${NONSECURE_KEY_PUB_BIN} > '${AUTO_GEN_NONSECURE_PUB_C}'"
        COMMENT "Generate auto_gen_secure_pub_key.c"
        VERBATIM
        )
        add_custom_target(gen_pub_key_c ALL
        DEPENDS ${AUTO_GEN_SECURE_PUB_C} ${AUTO_GEN_NONSECURE_PUB_C}
        )
endif()

#========================= Platform Secure ====================================#

target_include_directories(platform_s
    PUBLIC
        .
        ../common
        cmsis_core
        partition
        ${HAL_REALTEK_COMMON_DIR}/include
        ${HAL_REALTEK_OS_WRAPPER_DIR}/include
        ${HAL_REALTEK_SOC_DIR}/fwlib/include
        ${HAL_REALTEK_SOC_DIR}/fwlib/include/rom
        ${HAL_REALTEK_USRCFG_DIR}/include
        ${HAL_REALTEK_USRCFG_DIR}/../common
        ${PLATFORM_DIR}/ext/target/arm/drivers/mpu/armv8m
        ${PLATFORM_DIR}/..
)

target_sources(platform_s
    INTERFACE
        $<$<STREQUAL:"${TFM_FIH_PROFILE}","HIGH">:${PLATFORM_DIR}/ext/common/template/tfm_fih_rng.c>
    PRIVATE
        ../common/cmsis_drivers/Driver_Flash.c
        ${PLATFORM_DIR}/ext/target/arm/drivers/mpu/armv8m/mpu_armv8m_drv.c
        ${HAL_REALTEK_SOC_DIR}/fwlib/ram_common/ameba_flash_ram.c
        # Entropy hooks backed by the on-chip TRNG; see CRYPTO_EXT_RNG in
        # config_tfm_target.h. platform_s is the only target with an Mbed TLS config.
        ../common/ameba_trng.c
        # $<$<AND:$<NOT:$<BOOL:${TFM_PARTITION_SLIH_TEST}>>,$<NOT:$<BOOL:${TFM_PARTITION_FLIH_TEST}>>>:${CMAKE_CURRENT_SOURCE_DIR}/native_drivers/timer_cmsdk/timer_cmsdk.c>
        # $<$<OR:$<BOOL:${TFM_S_REG_TEST}>,$<BOOL:${TFM_NS_REG_TEST}>>:${CMAKE_CURRENT_SOURCE_DIR}/plat_test.c>
        $<$<BOOL:${TFM_PARTITION_PLATFORM}>:${CMAKE_CURRENT_SOURCE_DIR}/../common/services/src/tfm_platform_system.c>
        $<$<NOT:$<BOOL:${PLATFORM_DEFAULT_OTP}>>:${CMAKE_CURRENT_SOURCE_DIR}/../common/ameba_otp.c>
        $<$<NOT:$<BOOL:${PLATFORM_DEFAULT_OTP}>>:${AUTO_GEN_NONSECURE_PUB_C}>
        $<$<NOT:$<BOOL:${PLATFORM_DEFAULT_OTP}>>:${AUTO_GEN_SECURE_PUB_C}>
        # ITS authenticated-encryption HAL + HUK key derivation (shared),
        # RTL8720F HW GCM/HMAC adapter.
        $<$<AND:$<BOOL:${ITS_ENCRYPTION}>,$<BOOL:${TFM_PARTITION_INTERNAL_TRUSTED_STORAGE}>>:${CMAKE_CURRENT_SOURCE_DIR}/../common/tfm_hal_its_encryption.c>
        $<$<AND:$<BOOL:${ITS_ENCRYPTION}>,$<BOOL:${TFM_PARTITION_INTERNAL_TRUSTED_STORAGE}>>:${CMAKE_CURRENT_SOURCE_DIR}/../common/ameba_its_key.c>
        $<$<AND:$<BOOL:${ITS_ENCRYPTION}>,$<BOOL:${TFM_PARTITION_INTERNAL_TRUSTED_STORAGE}>>:${CMAKE_CURRENT_SOURCE_DIR}/ameba_hw_gcm.c>
)

if(NOT PLATFORM_DEFAULT_OTP)
    add_dependencies(platform_s gen_pub_key_c)
endif()

target_sources(tfm_sprt
    PRIVATE
        # SLIH test Partition and FLIH test Partition access the timer as ARoT Partitions.
        # Put the driver to SPRT so that both SLIH and FLIH tests can access it.
        # $<$<OR:$<BOOL:${TFM_PARTITION_SLIH_TEST}>,$<BOOL:${TFM_PARTITION_FLIH_TEST}>>:${CMAKE_CURRENT_SOURCE_DIR}/native_drivers/timer_cmsdk/timer_cmsdk.c>
)

target_compile_options(platform_s
    PUBLIC
        ${COMPILER_CMSE_FLAG}
)

target_compile_definitions(platform_s
    PUBLIC
        $<$<BOOL:${TEST_NS_FPU}>:TEST_NS_FPU>
        $<$<BOOL:${TEST_S_FPU}>:TEST_S_FPU>
        CONFIG_ARM_CORE_CM4
        CONFIG_ARM_CORE_CM4_KM4TZ
        CONFIG_ARM_CORE_CM55_KM55TZ
        SOC_RTL8720F
        SECURE_KEY_PUB_ARRAY_NAME=${SECURE_KEY_PUB_ARRAY_NAME}
        NONSECURE_KEY_PUB_ARRAY_NAME=${NONSECURE_KEY_PUB_ARRAY_NAME}
        # Define the C preprocessor macro ITS_ENCRYPTION (not just the CMake
        # cache var) so the #ifdef-gated aad/nonce/tag members of
        # its_flash_fs_file_info_t are compiled in. Matches nordic_nrf/rp2350.
        $<$<BOOL:${ITS_ENCRYPTION}>:ITS_ENCRYPTION>
)

target_compile_definitions(platform_region_defs
    INTERFACE
        $<$<BOOL:${TFM_S_REG_TEST}>:TFM_S_REG_TEST=1>
        HAL_REALTEK_TFM_XIP=1
)

# Add ROM symbol linker script for Realtek RTL8720F (A-cut secure ROM)
target_link_libraries(platform_s
    PUBLIC
        -T${HAL_REALTEK_PRJ_DIR}/ld/ameba_rom_symbol_acut_s.ld
)

if (TFM_PARTITION_CRYPTO)
    target_include_directories(platform_crypto_keys
        PUBLIC
            .
    )
endif()
#========================= Platform BL2 =======================================#

if(BL2)
    # axf2bin.py derives the SoC from the <soc>_gcc_project directory name;
    # op_firmware_package.py knows this SoC as "RTL8720F".
    set(AMEBA_RSIP_GCM_TAG_CHOICES 4 8 16)
    set(AMEBA_PRJ_DIR ${CMAKE_BINARY_DIR}/RTL8720F_gcc_project)
    set(AMEBA_MANIFEST ${HAL_REALTEK_PRJ_DIR}/manifest.json5)
    file(MAKE_DIRECTORY ${AMEBA_PRJ_DIR})
    configure_file(${AMEBA_MANIFEST} ${AMEBA_PRJ_DIR}/manifest.json5 COPYONLY)

    # RSIP is built in only when the manifest has image2.rsip_enable
    execute_process(
        COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py
                --post-build-dir ${AMEBA_PRJ_DIR} helper manifest-fmt
                --output-file ${AMEBA_PRJ_DIR}/manifest_formatted.json
        WORKING_DIRECTORY ${AMEBA_PRJ_DIR}
        RESULT_VARIABLE manifest_fmt_rc
        OUTPUT_QUIET)
    if(NOT manifest_fmt_rc EQUAL 0)
        message(FATAL_ERROR "manifest-fmt of ${AMEBA_MANIFEST} failed")
    endif()
    file(READ ${AMEBA_PRJ_DIR}/manifest_formatted.json AMEBA_MANIFEST_JSON)
    string(JSON BOOT_RSIP_SUPPORT GET "${AMEBA_MANIFEST_JSON}" "image2" "rsip_enable")
    if(BOOT_RSIP_SUPPORT)
        string(JSON AMEBA_RSIP_IV GET "${AMEBA_MANIFEST_JSON}" "image2" "rsip_iv")
        if(NOT CONFIG_AMEBA_RSIP_IV_TYPE_IN_TLV OR NOT CONFIG_AMEBA_RSIP_CFG_TYPE_IN_TLV)
            message(FATAL_ERROR "RSIP needs CONFIG_AMEBA_RSIP_IV_TYPE_IN_TLV and CONFIG_AMEBA_RSIP_CFG_TYPE_IN_TLV")
        endif()
        # tfm_s RSIPConfig, as manifest_manager.py: img3 mode in bit[7:6] (the
        # image3 section, or image1's settings when there is none), GCM tag
        # length in bit[1:0], the fields of the other images left invalid
        set(AMEBA_RSIP_SECTION "image3")
        string(JSON AMEBA_RSIP_MODE ERROR_VARIABLE rsip_mode_err
               GET "${AMEBA_MANIFEST_JSON}" "image3" "rsip_mode")
        if(rsip_mode_err)
            set(AMEBA_RSIP_SECTION "image1")
            string(JSON AMEBA_RSIP_MODE GET "${AMEBA_MANIFEST_JSON}" "image1" "rsip_mode")
        endif()
        if(AMEBA_RSIP_MODE EQUAL 2)
            string(JSON AMEBA_RSIP_TAG_LEN ERROR_VARIABLE rsip_tag_err
                   GET "${AMEBA_MANIFEST_JSON}" "${AMEBA_RSIP_SECTION}" "rsip_gcm_tag_len")
            if(rsip_tag_err OR NOT AMEBA_RSIP_TAG_LEN IN_LIST AMEBA_RSIP_GCM_TAG_CHOICES)
                message(FATAL_ERROR "rtl8720f RSIP: ${AMEBA_RSIP_SECTION} uses GCM, rsip_gcm_tag_len must be 4, 8 or 16")
            endif()
            # manifest RSIPConfig: 0/1/2 = 4/8/16-byte tag
            math(EXPR AMEBA_RSIP_TAG_FIELD "(${AMEBA_RSIP_TAG_LEN} / 4) >> 1")
            math(EXPR AMEBA_RSIP_CFG "0x3C | (${AMEBA_RSIP_MODE} << 6) | ${AMEBA_RSIP_TAG_FIELD}"
                 OUTPUT_FORMAT HEXADECIMAL)
            set(AMEBA_RSIP_GCM 1)
        else()
            math(EXPR AMEBA_RSIP_CFG "0x3F | (${AMEBA_RSIP_MODE} << 6)" OUTPUT_FORMAT HEXADECIMAL)
            set(AMEBA_RSIP_GCM 0)
        endif()
        # all GCM entries share one tag length (boot_otf.c)
        string(JSON AMEBA_IMG2_MODE ERROR_VARIABLE img2_mode_err
               GET "${AMEBA_MANIFEST_JSON}" "image2" "rsip_mode")
        if(AMEBA_RSIP_MODE EQUAL 2 AND NOT img2_mode_err AND AMEBA_IMG2_MODE EQUAL 2)
            string(JSON AMEBA_IMG2_TAG_LEN GET "${AMEBA_MANIFEST_JSON}" "image2" "rsip_gcm_tag_len")
            if(NOT AMEBA_IMG2_TAG_LEN EQUAL AMEBA_RSIP_TAG_LEN)
                message(FATAL_ERROR "rtl8720f RSIP: image2 and image3 need the same rsip_gcm_tag_len")
            endif()
        endif()
        # scripts/rsip_tfm_s.cmake signs tfm_s without these wrapper.py options
        foreach(opt MCUBOOT_MEASURED_BOOT MCUBOOT_CONFIRM_IMAGE MCUBOOT_ENC_IMAGES)
            if(${opt})
                message(FATAL_ERROR "rtl8720f RSIP: ${opt} is not supported by scripts/rsip_tfm_s.cmake")
            endif()
        endforeach()
        message(STATUS "rtl8720f: RSIP enabled by ${AMEBA_MANIFEST}")
        target_compile_definitions(bl2
            PRIVATE
                BOOT_RSIP_SUPPORT
                CONFIG_AMEBA_RSIP_IV_TYPE_IN_TLV=${CONFIG_AMEBA_RSIP_IV_TYPE_IN_TLV}
                CONFIG_AMEBA_RSIP_CFG_TYPE_IN_TLV=${CONFIG_AMEBA_RSIP_CFG_TYPE_IN_TLV}
        )
        target_sources(bl2
            PRIVATE
                # RAM BOOT_ROM_OTFCheck: RSIP mode per image from the manifest
                ${HAL_REALTEK_SOC_DIR}/loader/mcuboot/boot_otf.c
        )
    endif()

    target_compile_options(platform_bl2
        PUBLIC
            ${COMPILER_CMSE_FLAG}
    )

    target_compile_definitions(platform_bl2
        PRIVATE
            CONFIG_ARM_CORE_CM4
            CONFIG_ARM_CORE_CM4_KM4TZ
            CONFIG_ARM_CORE_CM55_KM55TZ
            CONFIG_TRUSTZONE   # enable TrustZone MPC config path in BOOT_RAM_TZCfg
    )

    target_include_directories(platform_bl2
        PUBLIC
            .
            ../common
            partition
            ${HAL_REALTEK_SOC_DIR}/fwlib/include
            ${HAL_REALTEK_SOC_DIR}/fwlib/include/rom
            ${HAL_REALTEK_SOC_DIR}/../include
            ${HAL_REALTEK_COMMON_DIR}/include
            ${HAL_REALTEK_USRCFG_DIR}/include
            ${HAL_REALTEK_USRCFG_DIR}/../common
            ${HAL_REALTEK_OS_WRAPPER_DIR}/include
    )

    target_compile_options(bl2
        PUBLIC
            ${COMPILER_CMSE_FLAG}
    )

    target_compile_definitions(bl2
        PUBLIC
            CONFIG_ARM_CORE_CM4
            CONFIG_ARM_CORE_CM4_KM4TZ
            CONFIG_ARM_CORE_CM55_KM55TZ
            SOC_RTL8720F   # startup_bl2.c: per-SoC power-gate wake path
            BLOCK_ERASE_DEFINE
            SECURE_KEY_PUB_ARRAY_NAME=${SECURE_KEY_PUB_ARRAY_NAME}
            NONSECURE_KEY_PUB_ARRAY_NAME=${NONSECURE_KEY_PUB_ARRAY_NAME}
            CONFIG_TRUSTZONE   # enable TrustZone MPC config path in BOOT_RAM_TZCfg
    )

    target_include_directories(bl2
        PUBLIC
            .
            ../common
            partition
            ${HAL_REALTEK_SOC_DIR}/fwlib/include
            ${HAL_REALTEK_SOC_DIR}/loader/bootloader
            ${HAL_REALTEK_SOC_DIR}/loader/mcuboot
            # ${HAL_REALTEK_SOC_DIR}/fwlib/include/rom
            ${HAL_REALTEK_SOC_DIR}/../include
            ${HAL_REALTEK_COMMON_DIR}/include
            ${HAL_REALTEK_USRCFG_DIR}/include
            ${HAL_REALTEK_USRCFG_DIR}/../common
            ${HAL_REALTEK_OS_WRAPPER_DIR}/include
    )

    target_sources(bl2
        PRIVATE
            ../common/cmsis_drivers/Driver_Flash.c
            ../common/tfm_hal_platform.c
            ${HAL_REALTEK_SOC_DIR}/loader/mcuboot/boot_prepare.c

            ${CMAKE_CURRENT_SOURCE_DIR}/../common/startup_bl2.c
            ${CMAKE_CURRENT_SOURCE_DIR}/cmsis_core/system_core_init.c
            ${CMAKE_CURRENT_SOURCE_DIR}/../common/ameba_otp.c
            ${CMAKE_CURRENT_SOURCE_DIR}/../common/ameba_irq.c
            ${AUTO_GEN_SECURE_PUB_C}
            ${AUTO_GEN_NONSECURE_PUB_C}

            # The SDK loader: only its clock / log / psram / flash bring-up and
            # the RamStartTable are used; BOOT_Image1 is overridden in
            # boot_prepare.c, and the SDK OTA / secure-boot flow is not built.
            ${HAL_REALTEK_SOC_DIR}/loader/bootloader/bootloader_km55tz.c
            ${HAL_REALTEK_SOC_DIR}/loader/bootloader/bootloader_clk.c
            ${HAL_REALTEK_SOC_DIR}/fwlib/ram_common/ameba_psram.c
            ${HAL_REALTEK_SOC_DIR}/fwlib/ram_common/ameba_ldo.c
            ${HAL_REALTEK_SOC_DIR}/fwlib/ram_common/ameba_pll.c
            ${HAL_REALTEK_SOC_DIR}/fwlib/ram_common/ameba_clk.c
            ${HAL_REALTEK_SOC_DIR}/fwlib/ram_common/ameba_reset.c
            ${HAL_REALTEK_SOC_DIR}/fwlib/ram_common/ameba_flash_ram.c
            ${HAL_REALTEK_SOC_DIR}/fwlib/ram_km55tz/ameba_flashclk.c
            ${HAL_REALTEK_SOC_DIR}/fwlib/ram_km55tz/ameba_nor_flash.c

            ${HAL_REALTEK_USRCFG_DIR}/ameba_bootcfg.c
            ${HAL_REALTEK_USRCFG_DIR}/ameba_flashcfg.c
            # Provides strong-symbol mpc1_config/mpc2_config/mpc3_config (4 entries
            # each on this SoC) to override the _WEAK stubs in lib_bootloader.a
            # (requires --whole-archive below).
            ${HAL_REALTEK_USRCFG_DIR}/ameba_boot_trustzonecfg.c

            $<$<NOT:$<BOOL:${DEFAULT_MCUBOOT_SECURITY_COUNTERS}>>:${HAL_REALTEK_COMMON_DIR}/loader/mcuboot/mcuboot_security_cnt.c>
            $<$<NOT:$<BOOL:${DEFAULT_MCUBOOT_SECURITY_COUNTERS}>>:${HAL_REALTEK_COMMON_DIR}/loader/mcuboot/ameba_security_counter_utils.c>
    )

    target_link_libraries(bl2
        PUBLIC
            -T${HAL_REALTEK_PRJ_DIR}/ld/ameba_rom_symbol_acut_s.ld
            ${HAL_REALTEK_LIB_DIR}/lib_chipinfo.a
            # Use --whole-archive so that weak symbols in lib_bootloader.a
            # (mpc1_config, mpc2_config, mpc3_config) can be overridden by the
            # strong definitions in ameba_boot_trustzonecfg.c.
            -Wl,--whole-archive
            ${HAL_REALTEK_LIB_DIR}/lib_bootloader.a
            -Wl,--no-whole-archive
    )
    target_add_scatter_file(bl2
            $<$<C_COMPILER_ID:GNU>:${CMAKE_CURRENT_SOURCE_DIR}/ld/tfm_common_bl2.ld>
    )
    #NOTE: Apply CMSE flags when preprocessing the BL2 scatter script so that
    # __ARM_FEATURE_CMSE and relative symbols (e.g. __StackSeal) are defined.
    # These flags must be set on bl2_scatter (the linker-script preprocessor target);
    # adding them only to bl2 would not affect this preprocessing step
    target_compile_options(bl2_scatter
        PUBLIC
            ${COMPILER_CMSE_FLAG}
    )

    add_dependencies(bl2 gen_pub_key_c)
endif()

#========================= tfm_spm ============================================#

# KM55TZ's MPU has 6 regions (mpu_config.h MPU_MAX_REGION); isolation level 2
# uses 3 of them.
target_compile_definitions(tfm_spm
    PRIVATE
        MPU_REGION_NUM=6
)

target_sources(tfm_spm
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/target_cfg.c
        ../common/tfm_hal_isolation.c
        ../common/tfm_hal_platform.c
        # The power-gate resume. Part of tfm_spm rather than platform_s: it enters
        # the NS agent thread directly, so it needs the SPM's own headers.
        ../common/ameba_pm_resume.c
        # $<$<OR:$<BOOL:${CONFIG_TFM_FLIH_API}>,$<BOOL:${CONFIG_TFM_SLIH_API}>>:${CMAKE_CURRENT_SOURCE_DIR}/tfm_interrupts.c>
)

#========================= Files for building NS side platform ================#

# The secure/non-secure PM contract, needed by both sides. Installed to the
# non-secure interface rather than the platform directory because that is what
# ends up on the non-secure build's include path.
install(FILES       ${TARGET_PLATFORM_PATH}/../common/ameba_pm_tz_ioctl.h
        DESTINATION ${INSTALL_INTERFACE_INC_DIR})

install(DIRECTORY   ${TARGET_PLATFORM_PATH}/cmsis_core
                    # ${PLATFORM_DIR}/include/
        DESTINATION ${INSTALL_PLATFORM_NS_DIR})

install(DIRECTORY   ${PLATFORM_DIR}/ext/common
        DESTINATION ${INSTALL_PLATFORM_NS_DIR}/ext)

install(FILES       ${CMAKE_CURRENT_SOURCE_DIR}/../common/tfm_hal_platform.c
        DESTINATION ${INSTALL_PLATFORM_NS_DIR})

install(FILES       ${TARGET_PLATFORM_PATH}/partition/region_defs.h
                    ${TARGET_PLATFORM_PATH}/partition/flash_layout.h
                    ${PLATFORM_DIR}/include/tfm_hal_device_header.h
                    ${TARGET_PLATFORM_PATH}/../common/device_cfg.h
                    ${CMAKE_CURRENT_SOURCE_DIR}/target_cfg.h
                    ${TARGET_PLATFORM_PATH}/../common/tfm_peripherals_def.h
                    ${PLATFORM_DIR}/../secure_fw/partitions/initial_attestation/attest.h
                    ${PLATFORM_DIR}/../secure_fw/partitions/initial_attestation/attest_token.h
                    ${PLATFORM_DIR}/../secure_fw/spm/include/boot/tfm_boot_status.h
        DESTINATION ${INSTALL_PLATFORM_NS_DIR}/include)

install(FILES       ${CMAKE_CURRENT_SOURCE_DIR}/ld/tfm_ns_ameba.ld
        DESTINATION ${INSTALL_PLATFORM_NS_DIR}/linker_scripts)

# copy all files from active platform directory
install(DIRECTORY   ${TARGET_PLATFORM_PATH}/ns/
        DESTINATION ${INSTALL_PLATFORM_NS_DIR})

install(FILES       ${TARGET_PLATFORM_PATH}/../common/hal_realtek.cmake
        DESTINATION ${INSTALL_PLATFORM_NS_DIR})

# Hand the secure build's hal_realtek to the NS build (ns/CMakeLists.txt), so a
# TF-M NS app (regression / PSA tests) links the same local HAL rather than
# fetching hal_realtek from GitHub, which lacks the rtl8720f NS ROM symbols and
# lib_rom_tz.a. It only replaces the DOWNLOAD default of config.cmake, so an
# explicit -DHAL_REALTEK_PATH given to the NS build still wins.
file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/hal_realtek_path.cmake
     "if(NOT DEFINED HAL_REALTEK_PATH OR HAL_REALTEK_PATH STREQUAL \"DOWNLOAD\")\n"
     "  set(HAL_REALTEK_PATH \"${HAL_REALTEK_PATH}\" CACHE PATH \"Path to hal_realtek (from the secure build)\" FORCE)\n"
     "endif()\n")
install(FILES       ${CMAKE_CURRENT_BINARY_DIR}/hal_realtek_path.cmake
        DESTINATION ${INSTALL_PLATFORM_NS_DIR})

install(FILES       ${TARGET_PLATFORM_PATH}/cpuarch.cmake
        DESTINATION ${INSTALL_PLATFORM_NS_DIR})

# Copy the platform specific config
install(FILES       ${TARGET_PLATFORM_PATH}/config.cmake
        DESTINATION ${INSTALL_PLATFORM_NS_DIR})

install(DIRECTORY   partition
                    tests
        DESTINATION ${INSTALL_PLATFORM_NS_DIR}
)

############################ bin handle ########################################

set(IMAGES_DIR  ${CMAKE_BINARY_DIR}/../images)
set(BIN_DIR     ${CMAKE_BINARY_DIR}/bin)
if(BL2)
    # Auto-generate disassembly file after bl2.axf is built
    file(MAKE_DIRECTORY ${BIN_DIR})
    file(MAKE_DIRECTORY ${IMAGES_DIR})
    if(NOT EXISTS ${BIN_DIR}/ram_1.bin)
        file(TOUCH ${BIN_DIR}/ram_1.bin)
    endif()
    file(COPY ${HAL_REALTEK_PRJ_DIR}/ameba_layout.ld DESTINATION ${AMEBA_PRJ_DIR}/)
    # The ROM of this SoC only honours AP_BOOT_INDEX on an SRAM sub-image
    # (sub-image 0 must be the XIP one at __km4tz_boot_text_start__ - 0x20), and
    # validates the entry table it points at. So, as on AmebaDplus, the entry
    # table is its own SRAM sub-image (ram_1) and carries the boot index; the
    # XIP sub-image carries none.
    add_custom_command(
        OUTPUT ${IMAGES_DIR}/${TARGET_SOC}_boot.bin
        BYPRODUCTS
            ${BIN_DIR}/bl2.raw.map
            ${BIN_DIR}/ram_1.bin
            ${BIN_DIR}/boot.bin
            ${BIN_DIR}/${TARGET_SOC}_boot.bin
        DEPENDS
            bl2 platform_bl2 platform_s
            ${BIN_DIR}/bl2.axf
            ${BIN_DIR}/bl2.bin
            ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py
        COMMAND ${CMAKE_NM} ${BIN_DIR}/bl2.axf | sort > ${BIN_DIR}/bl2.raw.map
        COMMAND ${CMAKE_OBJDUMP} -d ${BIN_DIR}/bl2.axf > ${BIN_DIR}/bl2.asm
        # .ram_image1.entry: RamStartTable + validate pattern, for the ROM at 0x30002020
        COMMAND ${CMAKE_OBJCOPY} -j .ram_image1.entry -Obinary ${BIN_DIR}/bl2.axf ${BIN_DIR}/ram_1.bin
        # bl2.bin holds .ram_image1.entry's load image too (at its LMA, after
        # .text): harmless, it is simply not referenced from flash.
        COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py pad
                -i ${BIN_DIR}/bl2.bin
                -o ${BIN_DIR}/xip_boot.bin  # prepend_header need this name
                -l 32
        COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py pad
                -i ${BIN_DIR}/ram_1.bin
                -l 32
        COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py prepend_header
                -o ${BIN_DIR}/xip_boot_prepend.bin
                -i ${BIN_DIR}/xip_boot.bin
                -s __km4tz_boot_text_start__ -m ${BIN_DIR}/bl2.raw.map
        COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py prepend_header
                -o ${BIN_DIR}/ram_1_prepend.bin
                -i ${BIN_DIR}/ram_1.bin
                -s __ram_image1_text_start__ -m ${BIN_DIR}/bl2.raw.map
                --boot-index 0x01010101
        COMMAND ${CMAKE_COMMAND} -E cat ${BIN_DIR}/xip_boot_prepend.bin ${BIN_DIR}/ram_1_prepend.bin
                > ${BIN_DIR}/boot.bin
        COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py
                --post-build-dir ${AMEBA_PRJ_DIR}
                fw_pack
                -o ${BIN_DIR}/${TARGET_SOC}_boot.bin
                --image1 ${BIN_DIR}/boot.bin
        COMMAND ${CMAKE_COMMAND} -E copy ${BIN_DIR}/${TARGET_SOC}_boot.bin ${IMAGES_DIR}/
        # Also copy as boot.bin: the Zephyr flashing tool (nuwa.py flash) locates
        # the boot image by this generic name regardless of SOC prefix.
        COMMAND ${CMAKE_COMMAND} -E copy ${BIN_DIR}/${TARGET_SOC}_boot.bin ${IMAGES_DIR}/boot.bin

        COMMENT "Process bl2 image"
        # VERBATIM ensures that '$$' in symbol names are passed literally to the command without shell escaping
        VERBATIM
    )

    add_custom_target(bl2_postbuild ALL
        DEPENDS ${IMAGES_DIR}/${TARGET_SOC}_boot.bin
    )

    if(BOOT_RSIP_SUPPORT)
        # Replaces images/tfm_s_signed.bin with the encrypted, re-signed tfm_s
        set(TFM_S_RSIP_COMMAND
            COMMAND ${CMAKE_COMMAND}
                -DPYTHON=${Python3_EXECUTABLE}
                -DAXF2BIN=${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py
                -DPRJ_DIR=${AMEBA_PRJ_DIR}
                -DBIN_DIR=${BIN_DIR}
                -DIMGTOOL=${MCUBOOT_PATH}/scripts/imgtool.py
                -DIV_TLV=${CONFIG_AMEBA_RSIP_IV_TYPE_IN_TLV}
                -DIV=${AMEBA_RSIP_IV}
                -DCFG_TLV=${CONFIG_AMEBA_RSIP_CFG_TYPE_IN_TLV}
                -DCFG=${AMEBA_RSIP_CFG}
                -DGCM_MODE=${AMEBA_RSIP_GCM}
                -DLAYOUT=$<TARGET_OBJECTS:signing_layout_s>
                -DKEY=${MCUBOOT_KEY_S}
                -DVERSION=${MCUBOOT_IMAGE_VERSION_S}
                -DHEADER_SIZE=${BL2_HEADER_SIZE}
                -DALIGN=${MCUBOOT_ALIGN_VAL}
                -DSEC_CNT=${MCUBOOT_SECURITY_COUNTER_S}
                -DENC_KEYLEN=${MCUBOOT_ENC_KEY_LEN}
                -DDEPS_NS_MIN_VER=${MCUBOOT_NS_IMAGE_MIN_VER}
                -DPUBKEY_FORMAT=$<IF:$<BOOL:${MCUBOOT_HW_KEY}>,full,hash>
                -DEXTRA_ARGS=$<$<STREQUAL:${MCUBOOT_UPGRADE_STRATEGY},OVERWRITE_ONLY>:--overwrite-only>
                -DOUT=${IMAGES_DIR}/tfm_s_signed.bin
                -P ${CMAKE_CURRENT_SOURCE_DIR}/scripts/rsip_tfm_s.cmake
        )
    endif()

    add_custom_command(
        OUTPUT ${BIN_DIR}/tfm_s.asm ${IMAGES_DIR}/tfm_s_signed.bin
        # NOTE: file paths (not just target names) are required as DEPENDS for
        # ninja to re-fire this rule on incremental builds. Target-name-only
        # DEPENDS are emitted as ninja "order-only" deps and do NOT trigger
        # re-runs when those targets' outputs change. See rtl872xda_evb's
        # CMakeLists.txt for the full explanation.
        DEPENDS tfm_s_signed_bin platform_s
                ${BIN_DIR}/tfm_s.axf
        BYPRODUCTS
            ${BIN_DIR}/tfm_s.raw.map
            ${BIN_DIR}/target_pure_tfm.axf
        COMMAND ${CMAKE_NM} ${BIN_DIR}/tfm_s.axf | sort > ${BIN_DIR}/tfm_s.raw.map
        COMMAND ${CMAKE_OBJDUMP} -d ${BIN_DIR}/tfm_s.axf > ${BIN_DIR}/tfm_s.asm
        COMMAND ${CMAKE_COMMAND} -E copy ${BIN_DIR}/tfm_s.axf ${BIN_DIR}/target_pure_tfm.axf
        COMMAND ${CMAKE_STRIP} ${BIN_DIR}/target_pure_tfm.axf
        COMMAND ${CMAKE_COMMAND} -E copy $<TARGET_FILE_DIR:bl2>/tfm_s_signed.bin ${IMAGES_DIR}/
        ${TFM_S_RSIP_COMMAND}
        COMMENT "Post process tfm_s target ${CMAKE_BINARY_DIR}"
        # VERBATIM ensures that '$$' in symbol names are passed literally to the command without shell escaping
        VERBATIM
    )
else()
    # Auto-generate disassembly file after tfm_s.axf is built
    add_custom_command(
        OUTPUT ${BIN_DIR}/tfm_s.asm ${BIN_DIR}/km55tz_image3_all.bin
        DEPENDS tfm_s
        COMMAND ${CMAKE_NM} ${BIN_DIR}/tfm_s.axf | sort > ${BIN_DIR}/tfm_s.raw.map
        COMMAND ${CMAKE_OBJDUMP} -d ${BIN_DIR}/tfm_s.axf > ${BIN_DIR}/tfm_s.asm
        COMMAND ${CMAKE_COMMAND} -E copy ${BIN_DIR}/tfm_s.axf ${BIN_DIR}/target_pure_tfm.axf
        COMMAND ${CMAKE_STRIP} ${BIN_DIR}/target_pure_tfm.axf
        COMMAND ${CMAKE_OBJCOPY} -j .TFM_VECTORS
                -Obinary ${BIN_DIR}/target_pure_tfm.axf ${BIN_DIR}/ram_3_s.bin
        COMMAND ${CMAKE_COMMAND} -E copy ${BIN_DIR}/tfm_s.bin ${BIN_DIR}/xip_3_s.bin
        COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py pad
                -i ${BIN_DIR}/ram_3_s.bin -l 32
        COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py pad
                -i ${BIN_DIR}/xip_3_s.bin -l 32

        COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py prepend_header
                -o ${BIN_DIR}/ram_3_s_prepend.bin
                -i ${BIN_DIR}/ram_3_s.bin
                -s __vectors_start__ -m ${BIN_DIR}/tfm_s.raw.map
        COMMAND ${Python3_EXECUTABLE} ${HAL_REALTEK_PATH}/ameba/scripts/axf2bin.py prepend_header
                -o ${BIN_DIR}/xip_3_s_prepend.bin
                -i ${BIN_DIR}/xip_3_s.bin
                -s Image$$PT_RO_START$$Base -m ${BIN_DIR}/tfm_s.raw.map

        COMMAND ${CMAKE_COMMAND} -E cat ${BIN_DIR}/xip_3_s_prepend.bin ${BIN_DIR}/ram_3_s_prepend.bin
                > ${BIN_DIR}/km55tz_image3_all.bin
        COMMENT "Generating tfm_s.asm disassembly file"
        # VERBATIM ensures that '$$' in symbol names are passed literally to the command without shell escaping
        VERBATIM
    )
endif()


add_custom_target(tfm_s_asm ALL
    DEPENDS ${BIN_DIR}/tfm_s.asm
)
