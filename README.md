# Android device tree for Infinix Smart 8 (X6525)

crDroid device tree for the Infinix Smart 8 X6525 (Unisoc T606 / UMS9230 /
qogirl6), converted from the original LineageOS 20 (Android 13) tree.

Build target:

```
crdroid_X6525-userdebug
```

## crDroid conversion notes

This branch (`12.0`) was converted from the LineageOS tree with reference to
[Seuj09/android_device_infinix_X6525](https://github.com/Seuj09/android_device_infinix_X6525/tree/lunaris-16.2)
(Lunaris, a real Android 16 platform build running on the same VNDK 33
Unisoc vendor blobs as this device). Done so far:

- Product identity switched from `lineage_X6525` to `crdroid_X6525`
  (`crdroid_X6525.mk`, `AndroidProducts.mk`).
- `BoardConfig.mk`: ISA bumped to `armv8-2a-dotprod` / `cortex-a55` baseline
  (T606 is all-ARMv8.2-A cores; see inline comment).
- `device.mk`: inherits AOSP's 4GB Dalvik heap profile instead of the stock
  Android-13-Go 128m/256m profile, and adds `PRODUCT_EXTRA_VNDK_VERSIONS :=
  33` alongside the existing `PRODUCT_SHIPPING_API_LEVEL := 33` Treble pin.
- Added `crdroid.dependencies` (needs real repo URLs filled in — see the
  TODOs in that file) and a `.github/workflows/build.yml` using the
  `namespace-profile-workshop` runner.

**Resolved via build-failure iteration:**

- The crDroid common-config inherit path was wrong: build run 46284790136
  (after the vendor-blobs fix below) failed dumpvars on
  `vendor/crdroid/config/common_full_phone.mk` not existing. Checked
  crdroidandroid/android's manifest directly (branches `12.0` and `13.0`,
  `snippets/crdroid.xml`): crDroid's vendor config repo
  (`crdroidandroid/android_vendor_crdroid`) is actually checked out at path
  **`vendor/lineage`**, not `vendor/crdroid` — it reuses Lineage's directory
  layout. `crdroid_X6525.mk` now inherits
  `vendor/lineage/config/common_full_phone.mk`, confirmed present in that
  repo on both branches.
- The CI workflow's `crdroid_branch` default was also wrong: it blindly
  copied this device tree's own git branch name (`"12.0"`), but that string
  is unrelated to crDroid's manifest branch of the same name. Checked each
  crDroid manifest branch's `default.xml`: branch `12.0` resolves to
  `lineage-19.0` / `android-12.0.0_r29` (Android 12) — a platform/vendor
  mismatch against this tree's VNDK 33 (Android 13) blobs. Branch `13.0`
  resolves to `lineage-20.0` / `android-13.0.0_r75` (Android 13), which
  matches, and is now the workflow's default.

**Not done / needs your verification before this actually builds or boots:**

- No `overlay/crdroid` directory was added. crDroid's own build docs expect
  device-specific overlays at `overlay/frameworks/base/core/res/res/values/
  config.xml` and `overlay/frameworks/base/packages/SystemUI/res/values/
  config.xml` with crDroid's `cr_config.xml` keys — those keys weren't
  fabricated here since getting them wrong silently produces a broken
  overlay; copy them from a crDroid device tree for a similar chipset.
- The LMKD/ZRAM/governor numeric tuning Lunaris iterated on
  (`x6525-perf.rc`, `swap_free_low_percentage`, etc.) was **not** ported —
  those values came from live `/proc/meminfo` + `oom_diag.sh` debugging on
  their specific build and would need the same validation here rather than
  being copied blind.
- Vendor blobs now resolved: `vendor/infinix/X6525` pulls from
  [Seuj09/android_vendor_infinix_X6525](https://github.com/Seuj09/android_vendor_infinix_X6525)
  (branch `lineage-20`), wired into both `crdroid.dependencies` and the CI
  workflow's local_manifest. The kernel repo URL in `crdroid.dependencies`
  is still a placeholder — not required yet since `BoardConfig.mk` sets
  `TARGET_FORCE_PREBUILT_KERNEL := true`.
- The CI workflow's `crdroid_branch` default (`12.0`) and local_manifest
  revision are unverified against the actual crDroid manifest.

See the top-level `README.md` and `docs/BRINGUP.md` in this repo for the full
walkthrough. The short version:

```bash
tools/unpack-super.sh super.img ~/dump
python3 tools/gen-blob-list.py ~/dump -o device/infinix/X6525/proprietary-files.txt
device/infinix/X6525/extract-files.sh ~/dump
# install prebuilts (kernel/dtb/dtbo), then:
source build/envsetup.sh && breakfast X6525 && mka bacon
```

## Beta Release (`v20.0-20261116-beta`)

Built cleanly from `lineage-20` with all bring-up debug helpers (`WITH_ADB_INSECURE`, `ignore_loglevel`, `init.X6525.diag.rc`, `boottrace.sh`) removed.

### Assets (from [`v20.0-20261116-beta`](https://github.com/Seuj09/android_device_infinix_X6525/releases/tag/v20.0-20261116-beta))
- `lineage-20.0-20261116-UNOFFICIAL-X6525.zip` (`.sha256sum`) — Full LineageOS 20 OTA package
- `boot.img`, `dtbo.img`, `vendor_boot.img` — Clean boot/recovery/DTBO images (`vbmeta*` omitted; assumes verification is already disabled)

### Installing / Updating

From LineageOS Recovery (`Apply Update` -> `Apply from ADB`):

```bash
adb sideload lineage-20.0-20261116-UNOFFICIAL-X6525.zip
```

> **Note for A/B slot `_a` stock backup**: `adb sideload` writes the OTA payload to the **inactive** slot (so if you are currently on slot `_b`, sideloading writes to slot `_a`). If you want to keep slot `_a` untouched as a stock backup, install only `vendor_boot_b`, `boot_b`, `dtbo_b`, and the extracted partition images onto `*_b` via `fastbootd` instead.

If you are switching from another ROM or stock, wipe data in Recovery (`Factory reset` -> `Format data/factory reset`) after/before sideloading.

## Subsystem & Runtime Diagnostics

Once booted into LineageOS (with USB debugging and `Settings -> System -> Developer options -> Rooted debugging` enabled):

```bash
curl -sL https://raw.githubusercontent.com/Seuj09/android_device_infinix_X6525/lineage-20/subsys_diag.sh | sh
curl -sL https://raw.githubusercontent.com/Seuj09/android_device_infinix_X6525/lineage-20/audit_diag.sh | sh
```
