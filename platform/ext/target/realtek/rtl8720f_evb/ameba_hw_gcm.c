/*
 * Copyright (c) 2026, Realtek Semiconductor Corp.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

/*
 * AES-GCM / HMAC-SHA256 adapter over the RTL8720F secure-ROM crypto API.
 * AES and SHA share the single secure SW key slot KM_KEY_S_SW1: each operation
 * loads its key right before use and clears the slot afterwards.
 */

#include <ameba_soc.h>
#include <string.h>

#include "ameba_hw_gcm.h"

#define AMEBA_GCM_IV_LEN         12u
#define AMEBA_GCM_TAG_LEN        16u

/* The only secure software key slot; never shared with NS (KM_SHARE_SEC_S_SW1
 * is left clear). */
#define AMEBA_SW_KEY_ID          KM_KEY_S_SW1

static const uint8_t s_zero_key[32];

static int key_len_to_bits(size_t key_len, u32 *key_len_bits)
{
    switch (key_len) {
    case 16u:
        *key_len_bits = KEY_BIT_128;
        break;
    case 24u:
        *key_len_bits = KEY_BIT_192;
        break;
    case 32u:
        *key_len_bits = KEY_BIT_256;
        break;
    default:
        return -1;
    }

    return 0;
}

static int sw_key_load(const uint8_t *key, size_t key_len, u32 *key_len_bits)
{
    if (key == NULL || key_len_to_bits(key_len, key_len_bits) != 0) {
        return -1;
    }

    return (crypto_km_set_sw_key(AMEBA_SW_KEY_ID, *key_len_bits, key) == RTK_SUCCESS) ? 0 : -1;
}

static void sw_key_clear(void)
{
    (void)crypto_km_set_sw_key(AMEBA_SW_KEY_ID, KEY_BIT_256, s_zero_key);
}

static int gcm_check_args(const uint8_t *iv, size_t iv_len, const uint8_t *aad, size_t aad_len,
                          const uint8_t *in, const uint8_t *out, size_t len,
                          const uint8_t *tag, size_t tag_len)
{
    if (iv == NULL || tag == NULL || (len != 0 && (in == NULL || out == NULL)) ||
        (aad_len != 0 && aad == NULL)) {
        return -1;
    }
    if (iv_len != AMEBA_GCM_IV_LEN || tag_len != AMEBA_GCM_TAG_LEN) {
        return -1;
    }

    return 0;
}

int ameba_hw_gcm_encrypt(const uint8_t *key, size_t key_len,
                         const uint8_t *iv, size_t iv_len,
                         const uint8_t *aad, size_t aad_len,
                         const uint8_t *pt, size_t len,
                         uint8_t *ct,
                         uint8_t *tag, size_t tag_len)
{
    u32 key_len_bits;
    int ret;

    if (gcm_check_args(iv, iv_len, aad, aad_len, pt, ct, len, tag, tag_len) != 0) {
        return -1;
    }

    /* Enable/prepare the crypto engines (idempotent). */
    CRYPTO_Init();

    if (sw_key_load(key, key_len, &key_len_bits) != 0) {
        return -1;
    }

    ret = crypto_aes_gcm_encrypt_and_tag(AMEBA_SW_KEY_ID, key_len_bits, (u32)len,
                                         (u8 *)iv, (u32)iv_len,
                                         (u8 *)aad, (u32)aad_len,
                                         pt, ct, (u32)tag_len, tag);
    sw_key_clear();

    return (ret == RTK_SUCCESS) ? 0 : -1;
}

int ameba_hw_gcm_decrypt(const uint8_t *key, size_t key_len,
                         const uint8_t *iv, size_t iv_len,
                         const uint8_t *aad, size_t aad_len,
                         const uint8_t *ct, size_t len,
                         const uint8_t *tag, size_t tag_len,
                         uint8_t *pt)
{
    u32 key_len_bits;
    int ret;

    if (gcm_check_args(iv, iv_len, aad, aad_len, ct, pt, len, tag, tag_len) != 0) {
        return -1;
    }

    CRYPTO_Init();

    if (sw_key_load(key, key_len, &key_len_bits) != 0) {
        return -1;
    }

    /* Verifies the tag; on a mismatch returns an error and zeroes pt. */
    ret = crypto_aes_gcm_authenticated_decrypt(AMEBA_SW_KEY_ID, key_len_bits, (u32)len,
                                               (u8 *)iv, (u32)iv_len,
                                               (u8 *)aad, (u32)aad_len,
                                               ct, pt, (u32)tag_len, (u8 *)tag);
    sw_key_clear();

    return (ret == RTK_SUCCESS) ? 0 : -1;
}

/* HMAC-SHA256, read-only DMA mode, key from the KM software slot. */
int ameba_hw_hmac_sha256(const uint8_t *key, size_t key_len,
                         const uint8_t *msg, size_t msg_len,
                         uint8_t digest[AMEBA_HW_SHA256_LEN])
{
    SHA_context ctx;
    u32 key_len_bits;
    int ret = -1;

    if (msg == NULL || digest == NULL || msg_len == 0) {
        return -1;
    }

    CRYPTO_Init();

    if (sw_key_load(key, key_len, &key_len_bits) != 0) {
        return -1;
    }

    if (crypto_hmac_sha2_init(&ctx, SHA_256, AMEBA_SW_KEY_ID, key_len_bits) != RTK_SUCCESS) {
        goto out;
    }
    if (crypto_hmac_sha2_update(&ctx, msg, NULL, msg_len) != RTK_SUCCESS) {
        goto out;
    }
    if (crypto_hmac_sha2_final(&ctx, digest) != RTK_SUCCESS) {
        goto out;
    }
    ret = 0;

out:
    sw_key_clear();
    (void)memset(&ctx, 0, sizeof(ctx));

    return ret;
}

int ameba_hw_random(uint8_t *buf, size_t len)
{
    if (buf == NULL) {
        return -1;
    }

    return (TRNG_get_random_bytes(buf, (u32)len) == 0) ? 0 : -1;
}
