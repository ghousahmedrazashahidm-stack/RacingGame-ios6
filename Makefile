export ARCHS = armv7
export TARGET = iphone:clang:latest:6.0

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = RacingGame
RacingGame_FILES = main.m AppDelegate.m GameView.m
RacingGame_FRAMEWORKS = UIKit CoreGraphics QuartzCore Foundation
RacingGame_CFLAGS = -fobjc-arc -Wno-deprecated-declarations

include $(THEOS_MAKE_PATH)/application.mk
