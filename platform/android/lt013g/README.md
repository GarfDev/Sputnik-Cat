# Sputnik Cat on Galaxy Tab 3 8.0 (SM-T311, lt013g)

This is the source snapshot for reader **123926** and the Android 7.1.2 ARMv7 system it runs on. The reader evolves independently of the original system image. The APK on the test tablet when this snapshot was prepared was **123925**. Version 123926 also handles a delayed HTTP header following a Calibre thumbnail and falls back to catalog art if native cover extraction throws.

## What lives where

- [Reader UI](../../../frontend/apps/reader), [home screen](../../../frontend/apps/filemanager/homescreen.lua), [Calibre shelf](../../../plugins/opds.koplugin/calibreshelf.lua), [EPUB checks](../../../frontend/document/epubguard.lua) and [chess](../../../plugins/ink_knight.koplugin) live in the main reader tree.
- The [launcher](launcher/java/org/koreader/launcher) adds in-app Wi-Fi, Bluetooth and wake handling. The optional profile library is provided by the system. The compile-only contract must stay out of the APK.
- The [system manifest](rom/manifest.xml) pins 587 source projects. [System changes](rom/lt013g.patch) cover framework input policy, Bluetooth pairing, the kernel configuration, device initialization, recovery packaging, ext4 and release tools. [New files](rom/overlay) include the product makefiles, default HOME activity, system layouts and Bluetooth service bridge.
- [Source Serif 4](https://github.com/adobe-fonts/source-serif) and [Literata](https://github.com/googlefonts/literata) include their OFL terms in the font directories. The [ninja icon notice](ninja/NOTICE.txt) includes the source and license.

## Reader

Use a fresh build checkout. The preparation command modifies that checkout and its two submodules in place. Ordinary builds can skip it. The Android make target includes the reading fonts for both builds.

Use the [Android build prerequisites](../../../doc/Building_targets.md), Python 3, Git, JDK 17, an Android platform JAR for API 25 and your own 800 × 1280 PNG. Keep private inputs outside the source tree. Run from the repository root.

```sh
git submodule update --init --recursive
D=platform/android/lt013g
python3 "$D/prepare.py" reader "$PWD" "$FRAME_PNG" "$ANDROID_HOME/platforms/android-25/android.jar"
GARFREADER_HOME=1 ./kodev release android-arm
```

The launcher patch targets android-luajit-launcher e1ae6a95cd348d201aa45cef02b10f575236cd13. The native Lua changes target koreader-base 1c19eea26149170b7679320ee2d4f435b72dd368. Keep the HOME manifest injection enabled. The special build expects the ROM's storage permission provisioning or explicit user grants. It does not grant permissions automatically. The wake handler leaves secure keyguards in place.

## Android system

Use a separate Linux build tree and the Android N build toolchain (JDK 8 and Python 2.7). Initialize Repo with the pinned manifest, for example by putting [manifest.xml](rom/manifest.xml) in a local manifest Git repository as default.xml. Sync it and fetch the Git LFS content for ARM WebView. The expected WebView SHA-256 is `feeedd44677f5643e2de2de4a44061f7bd31a662e78909d6e052b4fe1468870a`.

Run the following from the reader checkout with a clean Android tree, a local PNG and the ARMv7 APK. The script checks the upstream files, applies the patch and stages the overlay, boot animation, APK and native libraries. It does not connect to a device.

```sh
python3 platform/android/lt013g/prepare.py android "$ANDROID_TREE" "$FRAME_PNG" "$READER_APK"
```

Supply the Samsung files locally under `vendor/samsung/<device>/proprietary/<target>` in the Android tree. [vendor-files.tsv](rom/vendor-files.tsv) lists device, source path, target path, bytes and SHA-256. These 71 proprietary files are excluded. Supply your own staging keys under `vendor/garf-devkeys` for devkey, platform, shared, media, garfreader, cyngn-app and cyngn-priv-app. The sepolicy testkey.x509.pem alias must reference the staging devkey certificate. Keep release keys outside the checkout.

```sh
cd "$ANDROID_TREE"
export GARF_LZMA_PRODUCT=lineage_lt013g
source build/envsetup.sh
lunch lineage_lt013g-user
make -j4 target-files-package otatools
```

Use Android release tools with your own signing identities. Keep the LZMA environment variable during signing. Check the recovery size against 8 MiB, the embedded key against the OTA signing certificate, and the reconstructed filesystem before considering hardware tests. This source tree excludes device backups, personal images, PARAM contents, flash packages and signing materials.

## Checks

From the reader root with the base submodule, LuaJIT, libarchive and JDK 17 available, run `python3 platform/android/lt013g/tests/run.py`. The tests generate temporary books and cover data. They check layout migration, cached and offline covers, malformed downloads, Wi-Fi input rules and Vietnamese font coverage.

For this export, applying the patches reproduced the modified platform source files and reader Lua from the working build. The Java additions compiled against API 25. The Kotlin hooks were ported from the local launcher integration. A full Gradle build and a fresh ROM build from this export remain unverified.
