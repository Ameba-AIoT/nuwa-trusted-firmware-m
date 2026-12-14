;/*
; * Copyright (c) 2021-2024 Arm Limited. All rights reserved.
; * Copyright (c) 2026 Realtek Semiconductor Corp.
; *
; * Licensed under the Apache License, Version 2.0 (the "License");
; * you may not use this file except in compliance with the License.
; * You may obtain a copy of the License at
; *
; *     http://www.apache.org/licenses/LICENSE-2.0
; *
; * Unless required by applicable law or agreed to in writing, software
; * distributed under the License is distributed on an "AS IS" BASIS,
; * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
; * See the License for the specific language governing permissions and
; * limitations under the License.
; *
; *
; * This file is derivative of CMSIS V5.00 gcc_arm.ld
; */

/* Linker script to configure memory regions. */
/* This file will be run trough the pre-processor. */

#include "region_defs.h"

MEMORY
{
  FLASH (rx)  : ORIGIN = NS_CODE_START, LENGTH = NS_CODE_SIZE
  RAM   (rwx) : ORIGIN = NS_DATA_START, LENGTH = NS_DATA_SIZE

#if defined(CONFIG_AMEBADPLUS)
    KM4_IMG2_ENTRY_ENTRY (rw) :      ORIGIN = KM4_IMG2_ENTRY_AMEBADPLUS,   LENGTH = KM4_IMG2_ENTRY_SIZE_AMEBADPLUS    /* KM4 Img2EntryFun0: 0x20 */
#endif
}

__heap_size__  = NS_HEAP_SIZE;
__stack_size__ = NS_STACK_SIZE;

ENTRY(Reset_Handler)

/* Force the BL2 vector table object to be included from libplatform_ns.a */
EXTERN(tfm_ns_bl2_vt)

SECTIONS
{
    /* Start address of the code. */
    Image$$NS_CODE_START$$Base = ORIGIN(FLASH);
    . = Image$$NS_CODE_START$$Base;

    .text (READONLY) :
    {
        /* BL2 ARM VT at NS_CODE_START: [initial_SP, Reset_Handler|1].
         * tfm_hal_get_ns_MSP() reads +0, tfm_hal_get_ns_entry_point() reads +4. */
        KEEP(*(.vt_bl2))
        *(.text*)

        . = ALIGN(4);
        /* preinit data */
        PROVIDE_HIDDEN (__preinit_array_start = .);
        KEEP(*(.preinit_array))
        PROVIDE_HIDDEN (__preinit_array_end = .);

        . = ALIGN(4);
        /* init data */
        PROVIDE_HIDDEN (__init_array_start = .);
        KEEP(*(SORT(.init_array.*)))
        KEEP(*(.init_array))
        PROVIDE_HIDDEN (__init_array_end = .);

        . = ALIGN(4);
        /* finit data */
        PROVIDE_HIDDEN (__fini_array_start = .);
        KEEP(*(SORT(.fini_array.*)))
        KEEP(*(.fini_array))
        PROVIDE_HIDDEN (__fini_array_end = .);

        /* .copy.table */
        . = ALIGN(4);
        __copy_table_start__ = .;
        LONG (LOADADDR(.data))
        LONG (ADDR(.data))
        LONG (SIZEOF(.data) / 4)
        __copy_table_end__ = .;

        /* .zero.table */
        . = ALIGN(4);
        __zero_table_start__ = .;
        LONG (__bss_start__)
        LONG ((__bss_end__ - __bss_start__) / 4)
        LONG (DEFINED(__bss2_start__) ? __bss2_start__ : 0)
        LONG (DEFINED(__bss2_start__) ? ((__bss2_end__ - __bss2_start__) / 4) : 0)
        __zero_table_end__ = .;

        KEEP(*(.init))
        KEEP(*(.fini))

        /* .ctors */
        *crtbegin.o(.ctors)
        *crtbegin?.o(.ctors)
        *(EXCLUDE_FILE(*crtend?.o *crtend.o) .ctors)
        *(SORT(.ctors.*))
        *(.ctors)

        /* .dtors */
         *crtbegin.o(.dtors)
         *crtbegin?.o(.dtors)
         *(EXCLUDE_FILE(*crtend?.o *crtend.o) .dtors)
         *(SORT(.dtors.*))
         *(.dtors)

        *(.rodata*)

        KEEP(*(.eh_frame*))
    } > FLASH

    .ARM.extab :
    {
        *(.ARM.extab* .gnu.linkonce.armextab.*)
    } > FLASH

    __exidx_start = .;
    .ARM.exidx :
    {
        *(.ARM.exidx* .gnu.linkonce.armexidx.*)
    } > FLASH
    __exidx_end = .;

#ifndef CONFIG_AMEBADPLUS
    /* Start address of the data. */
    Image$$NS_DATA_START$$Base = ORIGIN(RAM);
    . = Image$$NS_DATA_START$$Base;
    .tfm_ns_entry ORIGIN(RAM) : ALIGN(4)
    {
        __vectors_start__ = .;
        KEEP(*(.vectors))
        . = ALIGN(4);
        __vectors_end__ = .;
        KEEP(*(.ramvectortable))
        . = ALIGN(4);
    } > RAM  AT> FLASH /* Special, need Bootlaoder Copy */
#else
    .tfm_ns_entry ORIGIN(KM4_IMG2_ENTRY_ENTRY) :
    {
        __image2_entry_func_entry__ = .;
        KEEP(*(.vectors))
        . = ORIGIN(KM4_IMG2_ENTRY_ENTRY) + LENGTH(KM4_IMG2_ENTRY_ENTRY);
        __image2_entry_func_entry_end__ = .;
    } > KM4_IMG2_ENTRY_ENTRY  AT> FLASH /* Special, need Bootlaoder Copy */

    /* Start address of the data. */
    Image$$NS_DATA_START$$Base = ORIGIN(RAM);
    . = Image$$NS_DATA_START$$Base;

    .ram_vector_table ALIGN(512) :
    {
        __ram_vector_start__ = .;
        KEEP(*(.ramvectortable))
        . = ALIGN(4);
        __ram_vector_end__ = .;
    } > RAM  AT> FLASH
#endif

    .data :
    {
        __data_start__ = .;
        *(vtable)
        *(.data*)

        KEEP(*(.jcr*))
        . = ALIGN(4);
        /* All data end */
        __data_end__ = .;

    } > RAM AT> FLASH

    .bss :
    {
        . = ALIGN(4);
        __bss_start__ = .;
        *(.bss*)
        *(COMMON)
        . = ALIGN(4);
        __bss_end__ = .;
    } > RAM

    bss_size = __bss_end__ - __bss_start__;

    .stack : ALIGN(32)
    {
        . += __stack_size__;
    } > RAM
    __StackLimit = ADDR(.stack);
    __StackTop = ADDR(.stack) + SIZEOF(.stack);

    .heap : ALIGN(8)
    {
        . = ALIGN(8);
        __end__ = .;
        PROVIDE(end = .);
        __HeapBase = .;
        . += __heap_size__;
        __HeapLimit = .;
        __heap_limit = .; /* Add for _sbrk */
    } > RAM

    PROVIDE(__stack = __StackTop);
}
