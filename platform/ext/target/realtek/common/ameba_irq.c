/*
 * Copyright (c) 2026, Realtek Semiconductor Corp.
 *
 * SPDX-License-Identifier: Apache-2.0
 */

/*
 * BL2 does not build fwlib ameba_arch.c (it would clash with the TF-M
 * SystemInit/SystemCoreClock), but fwlib code such as ameba_flashclk.c uses
 * these two helpers. Same semantics as the ones in ameba_arch.c.
 */

#include <stdint.h>
#include "cmsis_compiler.h"

uint32_t irq_disable_save(void)
{
	uint32_t prev = __get_PRIMASK();

	__disable_irq();
	return prev;
}

void irq_enable_restore(uint32_t prev)
{
	__set_PRIMASK(prev);
}
