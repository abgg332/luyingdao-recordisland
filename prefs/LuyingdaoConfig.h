#import <Foundation/Foundation.h>

extern NSString *const kLuyingdaoPrefsDomain;
extern NSString *const kLuyingdaoAssetRootPath;

@interface LuyingdaoConfig : NSObject

+ (instancetype)sharedConfig;

// 总开关
@property (nonatomic, assign, readonly) BOOL isEnableRootAnimation;

// 录屏岛设置
@property (nonatomic, assign, readonly) BOOL isEnableRecordingTrailingAnimation;
@property (nonatomic, assign, readonly) CGFloat recordingAnimationFPS;
@property (nonatomic, copy,   readonly) NSString *recordingAssetName;
@property (nonatomic, assign, readonly) CGFloat recordingAssetScale;
@property (nonatomic, assign, readonly) CGFloat recordingAssetOffsetX;
@property (nonatomic, assign, readonly) CGFloat recordingAssetOffsetY;
@property (nonatomic, assign, readonly) BOOL isEnableRecordingAssetRotation;
@property (nonatomic, assign, readonly) BOOL isEnableRecordingAssetReverseRotation;
@property (nonatomic, assign, readonly) CGFloat recordingAssetRotationFPS;

// 左侧 mini / 右侧 trailing 兼容设置
@property (nonatomic, assign, readonly) BOOL isEnableMiniAnimation;
@property (nonatomic, assign, readonly) CGFloat miniAnimationFPS;
@property (nonatomic, copy,   readonly) NSString *miniAssetName;
@property (nonatomic, assign, readonly) BOOL isEnableTrailingAnimation;
@property (nonatomic, assign, readonly) CGFloat trailingAnimationFPS;
@property (nonatomic, copy,   readonly) NSString *trailingAssetName;

- (void)reloadPrefs;

@end
