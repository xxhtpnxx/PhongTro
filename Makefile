TARGET := iphone:clang:latest:14.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = PhongTro

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = PhongTro

PhongTro_FILES = $(wildcard *.m)
PhongTro_FRAMEWORKS = UIKit CoreGraphics CoreImage
PhongTro_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
PhongTro_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/application.mk
