include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = LuyingdaoPrefs
LuyingdaoPrefs_FILES = LuyingdaoPrefs.m
LuyingdaoPrefs_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
LuyingdaoPrefs_INSTALL_PATH = /Library/PreferenceBundles
LuyingdaoPrefs_FRAMEWORKS = UIKit
LuyingdaoPrefs_PRIVATE_FRAMEWORKS = Preferences
LuyingdaoPrefs_RESOURCE_FILES = Info.plist Root.plist Mask.plist PlayingMini.plist PlayingTrailing.plist RecordingMini.plist RecordingTrailing.plist icon.png icon@2x.png icon@3x.png
LuyingdaoPrefs_LDFLAGS = -Wl,-undefined,dynamic_lookup

include $(THEOS)/makefiles/bundle.mk

after-stage::
	@echo "==> 安装 PreferenceLoader 入口"
	@mkdir -p "$(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences"
	@cp prefs/LuyingdaoPrefs.plist "$(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/"
