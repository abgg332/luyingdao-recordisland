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

after-stage::
	@echo "==> 安装 PreferenceLoader 入口"
	@mkdir -p "$(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences"
	@cp $(THEOS_PROJECT_DIR)/prefs/LuyingdaoPrefs.plist "$(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/"

include $(THEOS)/makefiles/aggregate.mk
