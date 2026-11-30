#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

# Ported from Seuj09/android_device_infinix_X6525@51c6c77: replace the stock
# Android 13 Go 128m/256m Dalvik heap profile with AOSP's standard 4GB
# profile, since this tree now targets a non-Go platform build.
$(call inherit-product, frameworks/native/build/phone-xhdpi-4096-dalvik-heap.mk)

# APEX updates
$(call inherit-product, $(SRC_TARGET_DIR)/product/updatable_apex.mk)

# Virtual A/B
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/launch_with_vendor_ramdisk.mk)
PRODUCT_VIRTUAL_AB_COMPRESSION := true

# API level
#
# PRODUCT_SHIPPING_API_LEVEL is the Treble vendor-interface contract the
# vendor blobs below were built against (VNDK 33 / Android 13), not the
# platform version this tree builds against. It must stay pinned here even
# if the platform build ever moves to a newer Android version than this
# manifest branch, or VINTF will reject these (unchanged) vendor blobs on
# every boot/OTA check.
PRODUCT_SHIPPING_API_LEVEL := 33
#
# PRODUCT_EXTRA_VNDK_VERSIONS deliberately NOT set here. It names an OLDER
# VNDK snapshot (prebuilts/vndk/vNN) a NEWER platform build wants to stay
# binary-compatible with. On crDroid's 13.0 manifest branch the platform
# itself already IS API 33 (android-13.0.0_r75 / lineage-20.0) — there is no
# newer-platform-over-older-vendor gap to bridge, and that manifest doesn't
# even ship a prebuilts/vndk/v33 snapshot (confirmed: only v28–v32 are
# listed in default.xml), so build/make/core/board_config.mk fails dumpvars
# with "VNDK version 33 not found" if this is set. This line would only be
# needed if this tree were ever built against a crDroid manifest branch
# targeting Android 14+ while keeping these Android-13 vendor blobs — and
# only once that branch's manifest actually includes a v33 snapshot.

# VINTF/Treble compatibility enforcement
#
# Build run 46407473221's OTA-packaging step failed ota_from_target_files's
# checkvintf --check-compat with: framework compatibility_matrix level 7
# requires android.hardware.power (IPower AIDL) and android.hardware.thermal
# (IThermal@2.0), but this device's manifest.xml declares neither HAL.
#
# This is a real, pre-existing gap in the device tree, not something this
# conversion introduced: checked Seuj09/android_device_infinix_X6525's own
# working Android-16 (LunarisOS) manifest.xml directly - same target-level
# 7, same absence of power/thermal HAL entries. The vendor blobs do ship
# Unisoc/Sprd-specific power and thermal binaries (vendor/bin/hw/
# vendor.unisoc.hardware.power-service, vendor/lib64/hw/
# vendor.sprd.hardware.thermal@2.0-impl.so - see proprietary-files.txt),
# but their actual registered HAL instance names weren't verifiable from
# here, and fabricating <hal> manifest entries with a guessed interface
# name risks a device that fails to boot or has broken power/thermal
# management - worse than the status quo. Per explicit decision: skip the
# strict OTA-packaging VINTF check instead of guessing manifest entries.
#
# PRODUCT_ENFORCE_VINTF_MANIFEST controls exactly this check: it's written
# into META/misc_info.txt as the "vintf_enforce" key, which
# check_target_files_vintf.py's CheckVintfFromExtractedTargetFiles reads
# before running checkvintf at all. This is the standard, non-invasive
# lever for this - it does not touch core build Makefiles/scripts, and is
# the documented way device trees with incomplete Treble/VINTF compliance
# (common on older/incomplete Unisoc Treble ports) skip this exact
# packaging-time check. It does not affect what actually boots on-device;
# it only controls whether `mka bacon`'s OTA zip generation enforces this
# matrix check at build time.
PRODUCT_ENFORCE_VINTF_MANIFEST := false

# Dynamic partitions
PRODUCT_USE_DYNAMIC_PARTITIONS := true
PRODUCT_BUILD_CACHE_IMAGE := false

# Boot control HAL
#
# The stock vendor image already ships
# vendor/bin/hw/vendor.sprd.hardware.boot@1.2-service, which registers
# android.hardware.boot@1.2::IBootControl/default and knows the Unisoc
# bootloader/misc format. Do NOT install AOSP's
# android.hardware.boot@1.2-service here: that would be a second service for the
# same HAL instance and whichever starts first wins, with the AOSP one using
# the wrong bootloader protocol.
#
# The .recovery variant is the passthrough implementation library, not a
# service. Normal system operation talks to the stock service over HIDL, but no
# vendor service runs in recovery, so update_engine_sideload's
# IBootControl::getService() falls back to dlopen()ing
# android.hardware.boot@1.0-impl-1.2.so. Soong installs the recovery variant to
# recovery/root/system/lib64/hw, which is on recovery's linker search path.
# Without it, sideloading an OTA fails when update_engine tries to set the
# active boot slot.
PRODUCT_PACKAGES += \
    android.hardware.boot@1.2-impl.recovery

# OTA / virtual A/B
PRODUCT_PACKAGES += \
    checkpoint_gc \
    otapreopt_script \
    snapuserd \
    snapuserd.recovery \
    snapuserd.vendor_ramdisk \
    update_engine \
    update_engine_sideload \
    update_verifier

AB_OTA_POSTINSTALL_CONFIG += \
    RUN_POSTINSTALL_system=true \
    POSTINSTALL_PATH_system=system/bin/otapreopt_script \
    FILESYSTEM_TYPE_system=erofs \
    POSTINSTALL_OPTIONAL_system=true

AB_OTA_POSTINSTALL_CONFIG += \
    RUN_POSTINSTALL_vendor=true \
    POSTINSTALL_PATH_vendor=bin/checkpoint_gc \
    FILESYSTEM_TYPE_vendor=erofs \
    POSTINSTALL_OPTIONAL_vendor=true

# fastbootd
PRODUCT_PACKAGES += \
    android.hardware.fastboot@1.1-impl-mock \
    fastbootd

# Health HAL
#
# The stock vendor image ships android.hardware.health-service.example together
# with its init script and VINTF fragment (listed in proprietary-files.txt).
# That binary is built against Unisoc's healthd configuration, so keep it and do
# not install android.hardware.health@2.1-service next to it: both would
# register android.hardware.health@2.1::IHealth/default. If the stock binary is
# ever dropped from the blob list, replace this comment with
#
#     PRODUCT_PACKAGES += \
#         android.hardware.health@2.1-impl \
#         android.hardware.health@2.1-service

# First- and second-stage fstab. Named after ro.hardware, which the bootloader
# reports as "X6525" on this device. Install to $(TARGET_COPY_OUT_VENDOR)/etc
# before inheriting X6525-vendor.mk so it wins first-copy priority over the dump
# copy and keeps second-stage mount flags in sync.
#
# Use TARGET_COPY_OUT_VENDOR_RAMDISK ("vendor_ramdisk"), not
# TARGET_VENDOR_RAMDISK_OUT: product makefiles are parsed before envsetup.mk
# defines the _OUT variables, so _OUT would expand to an empty string here.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/fstab.X6525:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/first_stage_ramdisk/fstab.X6525 \
    $(LOCAL_PATH)/rootdir/etc/fstab.X6525:$(TARGET_COPY_OUT_RECOVERY)/root/first_stage_ramdisk/fstab.X6525 \
    $(LOCAL_PATH)/rootdir/etc/fstab.X6525:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.X6525 \
    $(LOCAL_PATH)/rootdir/etc/modules.load:$(TARGET_COPY_OUT_RECOVERY)/root/lib/modules/modules.load \
    $(LOCAL_PATH)/rootdir/etc/init.recovery.X6525.rc:$(TARGET_COPY_OUT_RECOVERY)/root/init.recovery.X6525.rc \
    $(LOCAL_PATH)/rootdir/etc/ueventd.X6525.rc:$(TARGET_COPY_OUT_RECOVERY)/root/ueventd.X6525.rc \
    $(LOCAL_PATH)/rootdir/etc/ueventd.module.rc:$(TARGET_COPY_OUT_RECOVERY)/root/ueventd.module.rc \
    $(LOCAL_PATH)/rootdir/bin/load_modules.sh:$(TARGET_COPY_OUT_RECOVERY)/root/system/bin/load_modules.sh \
    $(LOCAL_PATH)/prebuilts/avb/q-gsi.avbpubkey:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/avb/q-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/avb/r-gsi.avbpubkey:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/avb/r-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/avb/s-gsi.avbpubkey:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/avb/s-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/avb/q-gsi.avbpubkey:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/first_stage_ramdisk/avb/q-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/avb/r-gsi.avbpubkey:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/first_stage_ramdisk/avb/r-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/avb/s-gsi.avbpubkey:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/first_stage_ramdisk/avb/s-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/avb/q-gsi.avbpubkey:$(TARGET_COPY_OUT_RECOVERY)/root/avb/q-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/avb/r-gsi.avbpubkey:$(TARGET_COPY_OUT_RECOVERY)/root/avb/r-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/avb/s-gsi.avbpubkey:$(TARGET_COPY_OUT_RECOVERY)/root/avb/s-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/avb/q-gsi.avbpubkey:$(TARGET_COPY_OUT_RECOVERY)/root/first_stage_ramdisk/avb/q-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/avb/r-gsi.avbpubkey:$(TARGET_COPY_OUT_RECOVERY)/root/first_stage_ramdisk/avb/r-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/avb/s-gsi.avbpubkey:$(TARGET_COPY_OUT_RECOVERY)/root/first_stage_ramdisk/avb/s-gsi.avbpubkey \
    $(LOCAL_PATH)/prebuilts/recovery_modules/adaptive-ts.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/adaptive-ts.ko \
    $(LOCAL_PATH)/prebuilts/recovery_modules/focaltech_ft8722.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/focaltech_ft8722.ko \
    $(LOCAL_PATH)/prebuilts/recovery_modules/omnivision_td4160.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/omnivision_td4160.ko \
    $(LOCAL_PATH)/prebuilts/recovery_modules/focaltech_ft8756_spi_ts.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/focaltech_ft8756_spi_ts.ko \
    $(LOCAL_PATH)/prebuilts/recovery_modules/nvt_nt36xxx_spi_ts.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/nvt_nt36xxx_spi_ts.ko \
    $(LOCAL_PATH)/prebuilts/recovery_modules/gpio.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/gpio.ko \
    $(LOCAL_PATH)/prebuilts/recovery_modules/tran_gesture.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/tran_gesture.ko \
    $(LOCAL_PATH)/prebuilts/firmware/hdl_firmware_00.img:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/lib/firmware/hdl_firmware_00.img \
    $(LOCAL_PATH)/prebuilts/firmware/hdl_firmware_01.img:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/lib/firmware/hdl_firmware_01.img \
    $(LOCAL_PATH)/prebuilts/firmware/focaltech_ts_fw.bin:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/lib/firmware/focaltech_ts_fw.bin \
    $(LOCAL_PATH)/prebuilts/firmware/novatek_ts_fw.bin:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/lib/firmware/novatek_ts_fw.bin \
    $(LOCAL_PATH)/prebuilts/firmware/hdl_firmware_00.img:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/vendor/firmware/hdl_firmware_00.img \
    $(LOCAL_PATH)/prebuilts/firmware/hdl_firmware_01.img:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/vendor/firmware/hdl_firmware_01.img \
    $(LOCAL_PATH)/prebuilts/firmware/focaltech_ts_fw.bin:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/vendor/firmware/focaltech_ts_fw.bin \
    $(LOCAL_PATH)/prebuilts/firmware/novatek_ts_fw.bin:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/vendor/firmware/novatek_ts_fw.bin \
    $(LOCAL_PATH)/prebuilts/firmware/hdl_firmware_00.img:$(TARGET_COPY_OUT_RECOVERY)/root/lib/firmware/hdl_firmware_00.img \
    $(LOCAL_PATH)/prebuilts/firmware/hdl_firmware_01.img:$(TARGET_COPY_OUT_RECOVERY)/root/lib/firmware/hdl_firmware_01.img \
    $(LOCAL_PATH)/prebuilts/firmware/focaltech_ts_fw.bin:$(TARGET_COPY_OUT_RECOVERY)/root/lib/firmware/focaltech_ts_fw.bin \
    $(LOCAL_PATH)/prebuilts/firmware/novatek_ts_fw.bin:$(TARGET_COPY_OUT_RECOVERY)/root/lib/firmware/novatek_ts_fw.bin \
    $(LOCAL_PATH)/prebuilts/firmware/hdl_firmware_00.img:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/hdl_firmware_00.img \
    $(LOCAL_PATH)/prebuilts/firmware/hdl_firmware_01.img:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/hdl_firmware_01.img \
    $(LOCAL_PATH)/prebuilts/firmware/focaltech_ts_fw.bin:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/focaltech_ts_fw.bin \
    $(LOCAL_PATH)/prebuilts/firmware/novatek_ts_fw.bin:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/novatek_ts_fw.bin

# Overlays
DEVICE_PACKAGE_OVERLAYS += $(LOCAL_PATH)/overlay

PRODUCT_PACKAGES += \
    BluetoothOverlayX6525 \
    TetheringOverlayX6525 \
    WifiOverlayX6525

# HALs / vendor services (matching stock lazy/binder behavior)
PRODUCT_PACKAGES += \
    android.hardware.cas@1.2-service-lazy \
    android.hardware.hardware_keystore.xml \
    android.hardware.wifi@1.0-service-lazy \
    libwifi-hal \
    vndservice \
    vndservicemanager

# Product characteristics
PRODUCT_CHARACTERISTICS := default

# Prebuilt Helix kernel omits CONFIG_AUDIT and sets CONFIG_IP6_NF_NAT/CONFIG_SYSVIPC,
# which conflicts with FCM level 6 kernel config requirements during OTA/VINTF check.
PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false

# Inherit the proprietary files
$(call inherit-product, vendor/infinix/X6525/X6525-vendor.mk)
