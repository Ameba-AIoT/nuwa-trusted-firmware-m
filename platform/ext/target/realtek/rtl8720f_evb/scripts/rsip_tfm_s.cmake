# Copyright (c) 2026, Realtek Semiconductor Corp.
# SPDX-License-Identifier: BSD-3-Clause
#
# RSIP-encrypt tfm_s (manifest "image3") at S_CODE_START, then sign it with
# imgtool as wrapper.py does, adding the IV and RSIPConfig TLVs. With GCM_MODE
# its GCM tag block (0x20 header + tag padded to 32) is put before the ciphertext.

file(STRINGS ${BIN_DIR}/tfm_s.raw.map pt_ro REGEX " Image\\$\\$PT_RO_START\\$\\$Base$")
if(NOT pt_ro MATCHES "^([0-9a-fA-F]+) ")
  message(FATAL_ERROR "Image$$PT_RO_START$$Base not found in ${BIN_DIR}/tfm_s.raw.map")
endif()
set(addr "0x${CMAKE_MATCH_1}")

# Slot size from the signing layout, as wrapper.py does
file(STRINGS ${LAYOUT} slot_line REGEX "RE_SIGN_BIN_SIZE *=")
if(NOT slot_line MATCHES "RE_SIGN_BIN_SIZE *= *(.*),")
  message(FATAL_ERROR "RE_SIGN_BIN_SIZE not found in ${LAYOUT}")
endif()
math(EXPR slot_size "${CMAKE_MATCH_1}")

file(COPY_FILE ${BIN_DIR}/tfm_s.bin ${PRJ_DIR}/tfm_s_plain.bin)
foreach(step
    "pad;--input-file;${PRJ_DIR}/tfm_s_plain.bin;--length;32"
    "rsip;--input-file;${PRJ_DIR}/tfm_s_plain.bin;--output-file;${PRJ_DIR}/tfm_s_rsip.bin;--address;${addr};--type;image3")
  execute_process(COMMAND ${PYTHON} ${AXF2BIN} --post-build-dir ${PRJ_DIR} ${step}
                  WORKING_DIRECTORY ${PRJ_DIR} RESULT_VARIABLE rc)
  if(NOT rc EQUAL 0)
    message(FATAL_ERROR "axf2bin ${step} failed (${rc})")
  endif()
endforeach()

set(sign_input ${PRJ_DIR}/tfm_s_rsip.bin)
if(GCM_MODE)
  foreach(step
      "pad;--input-file;${PRJ_DIR}/tfm_s_rsip_tag.bin;--length;32"
      "prepend_header;--input-file;${PRJ_DIR}/tfm_s_rsip_tag.bin;--output-file;${PRJ_DIR}/tfm_s_gcm_prep.bin"
      "helper;merge;--output-file;${PRJ_DIR}/tfm_s_payload.bin;--input-file;${PRJ_DIR}/tfm_s_gcm_prep.bin;${PRJ_DIR}/tfm_s_rsip.bin")
    execute_process(COMMAND ${PYTHON} ${AXF2BIN} --post-build-dir ${PRJ_DIR} ${step}
                    WORKING_DIRECTORY ${PRJ_DIR} RESULT_VARIABLE rc)
    if(NOT rc EQUAL 0)
      message(FATAL_ERROR "axf2bin ${step} failed (${rc})")
    endif()
  endforeach()
  set(sign_input ${PRJ_DIR}/tfm_s_payload.bin)
endif()

separate_arguments(extra UNIX_COMMAND "${EXTRA_ARGS}")
execute_process(
  COMMAND ${PYTHON} ${IMGTOOL} sign
          --version ${VERSION} --key ${KEY} --public-key-format ${PUBKEY_FORMAT}
          --align ${ALIGN} --pad --pad-header --header-size ${HEADER_SIZE}
          --slot-size ${slot_size} --security-counter ${SEC_CNT}
          --encrypt-keylen ${ENC_KEYLEN} --dependencies "(1,${DEPS_NS_MIN_VER})" ${extra}
          --custom-tlv ${IV_TLV} 0x${IV} --custom-tlv ${CFG_TLV} ${CFG}
          ${sign_input} ${OUT}
  RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
  message(FATAL_ERROR "signing the RSIP-encrypted tfm_s failed (${rc})")
endif()
message(STATUS "tfm_s: RSIP-encrypted at ${addr} (image3), IV ${IV}, RSIPConfig ${CFG}")
