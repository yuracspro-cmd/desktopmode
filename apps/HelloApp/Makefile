export ARCHS = armv7
export TARGET = iphone:clang:10.3:8.0

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = HelloApp
HelloApp_FILES = HelloApp.m
HelloApp_BUNDLE_EXTENSION = dmapp
HelloApp_INSTALL_PATH = /Library/DesktopMode/Apps
HelloApp_FRAMEWORKS = UIKit QuartzCore CoreGraphics
HelloApp_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
HelloApp_LDFLAGS = -Wl,-undefined,dynamic_lookup

include $(THEOS_MAKE_PATH)/bundle.mk
