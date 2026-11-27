THEOS ?= $(HOME)/theos
TARGET := iphone:clang:10.3:9.0
ARCHS = armv7
PACKAGE_FORMAT ?= ipa
FINALPACKAGE ?= 1
INSTALL_TARGET_PROCESSES = EmberPlay

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = EmberPlay

# Shares the engine in Sources/Core with Ember Games; the games are in Sources/Play.
EmberPlay_FILES = $(wildcard ../Sources/Core/*.m ../Sources/Play/*.m)
EmberPlay_FRAMEWORKS = UIKit CoreGraphics QuartzCore SpriteKit AVFoundation
EmberPlay_CFLAGS = -fobjc-arc -I../Sources/Core -I../Sources/Play -Wno-deprecated-declarations
EmberPlay_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/application.mk

# Refuse to package a binary that imports anything iOS 9 lacks (we link against the 10.3 SDK).
before-package::
	$(ECHO_NOTHING)python3 ../tools/check-ios9-symbols.py $(THEOS_OBJ_DIR)/$(APPLICATION_NAME).app/$(APPLICATION_NAME)$(ECHO_END)
