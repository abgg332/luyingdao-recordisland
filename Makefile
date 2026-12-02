TARGET := iphone:clang:16.5:15.0
ARCHS ?= arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Luyingdao
Luyingdao_FILES = Tweak.xm LuyingdaoAnimationView.m LuyingdaoConfig.m
Luyingdao_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -Wno-error=unused-function
Luyingdao_FRAMEWORKS = UIKit QuartzCore
Luyingdao_PRIVATE_FRAMEWORKS = CydiaSubstrate

include $(THEOS)/makefiles/tweak.mk

SUBPROJECTS += prefs
include $(THEOS)/makefiles/aggregate.mk
