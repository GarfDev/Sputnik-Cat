LOCAL_PATH := $(call my-dir)
ifeq ($(TARGET_DEVICE),lt013g)
include $(CLEAR_VARS)
LOCAL_MODULE := org.garfreader.platform
LOCAL_SRC_FILES := Profiles.java
LOCAL_MODULE_TAGS := optional
include $(BUILD_JAVA_LIBRARY)
endif
