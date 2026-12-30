PRODUCT_PACKAGES += GarfReader
PRODUCT_COPY_FILES += vendor/garfreader/arm/libioctl.so:system/app/GarfReader/lib/arm/libioctl.so
PRODUCT_COPY_FILES += vendor/garfreader/arm/libkoreader-monolibtic.so:system/app/GarfReader/lib/arm/libkoreader-monolibtic.so
PRODUCT_COPY_FILES += vendor/garfreader/arm/libluajit-launcher.so:system/app/GarfReader/lib/arm/libluajit-launcher.so
PRODUCT_COPY_FILES += vendor/garfreader/arm/libluajit.so:system/app/GarfReader/lib/arm/libluajit.so
PRODUCT_COPY_FILES += vendor/garfreader/arm/libsdcv.so:system/app/GarfReader/lib/arm/libsdcv.so
PRODUCT_PROPERTY_OVERRIDES += ro.garf.reader=true
PRODUCT_PACKAGE_OVERLAYS += vendor/garfreader/overlay
PRODUCT_PACKAGES += org.garfreader.platform
PRODUCT_COPY_FILES += vendor/garfreader/profiles/garf-profiles.xml:system/etc/permissions/garf-profiles.xml
PRODUCT_COPY_FILES += vendor/garfreader/preferred.xml:system/etc/preferred-apps/garfreader.xml
PRODUCT_DEFAULT_DEV_CERTIFICATE := vendor/garf-devkeys/devkey
PRODUCT_LOCALES := vi_VN en_US
