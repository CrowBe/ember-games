THEOS ?= $(HOME)/theos
TARGET := iphone:clang:10.3:9.0
ARCHS = armv7
INSTALL_TARGET_PROCESSES = EmberGames

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = EmberGames

EmberGames_FILES = $(wildcard Sources/*.m)
EmberGames_FRAMEWORKS = UIKit CoreGraphics QuartzCore SpriteKit AVFoundation
EmberGames_CFLAGS = -fobjc-arc -ISources -Wno-deprecated-declarations

include $(THEOS_MAKE_PATH)/application.mk

after-install::
	install.exec "su mobile -c uicache || uicache"
