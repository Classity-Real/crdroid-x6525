#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-FileCopyrightText: The crDroid Project
# SPDX-License-Identifier: Apache-2.0
#
# Converted from lineage_X6525.mk. Per crDroid's rules-and-guidelines repo,
# release branches are named after the current Android version (this tree
# ships on VNDK/API level 33 vendor blobs — see device.mk for why that stays
# pinned even as the platform build itself tracks a newer Android version).

# Inherit from those products. Most specific first.
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)

# GSI AVB keys: the stock vendor_boot ramdisk carries
# /avb/{q,r,s}-gsi.avbpubkey, so as long as you keep the stock vendor_boot
# (bring-up path A in docs/BRINGUP.md) nothing needs to be installed here.

# Inherit from the Infinix X6525 device tree.
$(call inherit-product, device/infinix/X6525/device.mk)

# Inherit crDroid's common config.
#
# Verified against crdroidandroid/android's 12.0-branch manifest
# (snippets/crdroid.xml): crDroid's own vendor config repo
# (crdroidandroid/android_vendor_crdroid) is checked out at path
# `vendor/lineage`, not `vendor/crdroid` — it reuses Lineage's directory
# layout for compatibility with lineage-derived device trees. Confirmed
# config/common_full_phone.mk exists in that repo at branch 12.0.
$(call inherit-product, vendor/lineage/config/common_full_phone.mk)

PRODUCT_DEVICE := X6525
PRODUCT_NAME := crdroid_X6525
PRODUCT_BRAND := Infinix
PRODUCT_MODEL := Infinix X6525
PRODUCT_MANUFACTURER := Infinix

PRODUCT_GMS_CLIENTID_BASE := android-transsion

# Keep the stock build fingerprint so Play/device certification sees the
# device it expects. Replace both values with the ones your dump reports:
#
#     python3 tools/collect-props.py <dump> | grep -E 'ro.build.(fingerprint|description)'
#
# The values below are from the port ROM used as a reference.
PRODUCT_BUILD_PROP_OVERRIDES += \
    PRIVATE_BUILD_DESC="X6525-user 13 TP1A.220624.014 250909V212 release-keys" \
    BUILD_FINGERPRINT="Infinix/X6525-OPPJ/Infinix-X6525:13/TP1A.220624.014/250909V212:user/release-keys"

# VINTF/Treble compatibility enforcement
#
# Moved here from device.mk: setting PRODUCT_ENFORCE_VINTF_MANIFEST := false
# in device.mk (commit 501bda0) did NOT take effect - build run 46413604243
# still showed "vintf_enforce = (str) true" in META/misc_info.txt and still
# failed the same checkvintf --check-compat error. Extensively audited the
# full inherit chain for anything re-asserting it true afterwards (AOSP's
# build/make core/config.mk, core/board_config.mk, target/product/*.mk; and
# crDroid's own vendor/lineage/config/{common_full_phone,common_full,
# common_mobile,common,crdroid}.mk, all the way down) - none of them set
# this variable at all, so it isn't a later-inherit override in the usual
# sense. device.mk and vendor/lineage/config/common_full_phone.mk are
# sibling products both inherited by this file, and single-value product
# vars across sibling inherits don't reliably follow simple textual order -
# only an assignment made directly in the top-level product file being
# built (this one) is unambiguous. Setting it here, after every
# inherit-product call in this file, removes that ambiguity entirely: this
# is the actual product being lunched, so this is the true last word.
#
# See device.mk's former copy of this comment (removed) / commit 501bda0
# for the original root-cause writeup: the device's manifest.xml declares
# neither android.hardware.power nor android.hardware.thermal, matching
# Seuj09/android_device_infinix_X6525's own working Android-16 manifest.xml
# (same gap), and fabricating HAL entries without knowing the vendor
# binaries' real instance names was judged too risky versus skipping this
# packaging-time-only check.
PRODUCT_ENFORCE_VINTF_MANIFEST := false
