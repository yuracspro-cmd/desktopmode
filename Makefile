export ARCHS = armv7
export TARGET = iphone:clang:10.3:8.0
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DesktopMode

DesktopMode_FILES = Tweak.xm DMLog.m DMUtil.m DMSettings.m DMIcons.m DMWindowView.m DMApps.m DMAppRegistry.m DMTheme.m DMStore.m DMDesktopView.m DMTouchpad.m
DesktopMode_FRAMEWORKS = UIKit QuartzCore CoreGraphics
DesktopMode_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
DesktopMode_LDFLAGS = -Wl,-undefined,dynamic_lookup

include $(THEOS_MAKE_PATH)/tweak.mk
