TARGET = iphone:clang:10.3:8.0
ARCHS = armv7
include $(THEOS)/makefiles/common.mk
BUNDLE_NAME = TGWeb
TGWeb_BUNDLE_EXTENSION = dmapp
TGWeb_FILES = TGWebApp.m
TGWeb_CFLAGS = -fobjc-arc
TGWeb_LDFLAGS = -undefined dynamic_lookup
TGWeb_FRAMEWORKS = UIKit Foundation
TGWeb_INSTALL_PATH = /Library/DesktopMode/Apps
include $(THEOS_MAKE_PATH)/bundle.mk
