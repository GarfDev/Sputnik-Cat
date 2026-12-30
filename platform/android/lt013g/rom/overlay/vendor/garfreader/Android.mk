LOCAL_PATH := $(call my-dir)
ifeq ($(TARGET_DEVICE),lt013g)
include $(CLEAR_VARS)
LOCAL_MODULE := GarfReader
LOCAL_MODULE_CLASS := APPS
LOCAL_MODULE_TAGS := optional
LOCAL_SRC_FILES := GarfReader.apk
LOCAL_MODULE_SUFFIX := $(COMMON_ANDROID_PACKAGE_SUFFIX)
LOCAL_CERTIFICATE := garfreader
LOCAL_DEX_PREOPT := false
LOCAL_OVERRIDES_PACKAGES := Trebuchet Launcher2 Launcher3
include $(BUILD_PREBUILT)
endif

include $(LOCAL_PATH)/profiles/Android.mk
