THEOS ?= $(HOME)/theos
TARGET := iphone:clang:10.3:9.0
ARCHS = armv7
PACKAGE_FORMAT ?= ipa
FINALPACKAGE ?= 1
INSTALL_TARGET_PROCESSES = EmberGames

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = EmberGames

EmberGames_FILES = $(wildcard Sources/Core/*.m Sources/Games/*.m)
EmberGames_FRAMEWORKS = UIKit CoreGraphics QuartzCore SpriteKit AVFoundation
EmberGames_CFLAGS = -fobjc-arc -ISources/Core -ISources/Games -Wno-deprecated-declarations
EmberGames_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/application.mk

# Refuse to package a binary that imports anything iOS 9 lacks (we link against the 10.3 SDK).
before-package::
	$(ECHO_NOTHING)python3 tools/check-ios9-symbols.py $(THEOS_OBJ_DIR)/$(APPLICATION_NAME).app/$(APPLICATION_NAME)$(ECHO_END)
