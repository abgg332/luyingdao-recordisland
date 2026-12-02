#import "LuyingdaoConfig.h"

NSString *const kLuyingdaoPrefsDomain = @"com.luyingdao.recordislandprefs";
NSString *const kLuyingdaoAssetRootPath = @"/var/mobile/DynamicIsland";

@implementation LuyingdaoConfig {
    BOOL _isEnableRootAnimation;
    BOOL _isEnableRecordingTrailingAnimation;
    CGFloat _recordingAnimationFPS;
    NSString *_recordingAssetName;
    CGFloat _recordingAssetScale;
    CGFloat _recordingAssetOffsetX;
    CGFloat _recordingAssetOffsetY;
    BOOL _isEnableRecordingAssetRotation;
    BOOL _isEnableRecordingAssetReverseRotation;
    CGFloat _recordingAssetRotationFPS;
    BOOL _isEnableMiniAnimation;
    CGFloat _miniAnimationFPS;
    NSString *_miniAssetName;
    BOOL _isEnableTrailingAnimation;
    CGFloat _trailingAnimationFPS;
    NSString *_trailingAssetName;
}

+ (instancetype)sharedConfig {
    static LuyingdaoConfig *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self reloadPrefs];
    }
    return self;
}

- (void)reloadPrefs {
    // 必须用设置插件的 domain 读，否则读到的是宿主进程(SpringBoard)自己的 defaults，开关永远不生效
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:kLuyingdaoPrefsDomain];

    _isEnableRootAnimation = [defaults boolForKey:@"isEnableRootAnimation"];

    _isEnableRecordingTrailingAnimation = [defaults boolForKey:@"isEnableRecordingTrailingAnimation"];
    _recordingAnimationFPS = [defaults floatForKey:@"AnimationRecordingFPS"];
    if (_recordingAnimationFPS <= 0) _recordingAnimationFPS = 60.0f;
    _recordingAssetName = [defaults stringForKey:@"AssetRecordingName"];
    if (!_recordingAssetName || [_recordingAssetName length] == 0) _recordingAssetName = @"default";
    _recordingAssetScale = [defaults floatForKey:@"AssetRecordingScale"];
    if (_recordingAssetScale <= 0) _recordingAssetScale = 1.0f;
    _recordingAssetOffsetX = [defaults floatForKey:@"AssetRecordingOffsetX"];
    _recordingAssetOffsetY = [defaults floatForKey:@"AssetRecordingOffsetY"];
    _isEnableRecordingAssetRotation = [defaults boolForKey:@"isEnableRecordingAssetRotation"];
    _isEnableRecordingAssetReverseRotation = [defaults boolForKey:@"isEnableRecordingAssetReverseRotation"];
    _recordingAssetRotationFPS = [defaults floatForKey:@"AssetRotationRecordingFPS"];
    if (_recordingAssetRotationFPS <= 0) _recordingAssetRotationFPS = 5.0f;

    _isEnableMiniAnimation = [defaults boolForKey:@"isEnableMiniAnimation"];
    _miniAnimationFPS = [defaults floatForKey:@"MiniAnimationFPS"];
    if (_miniAnimationFPS <= 0) _miniAnimationFPS = 60.0f;
    _miniAssetName = [defaults stringForKey:@"MiniAssetName"];
    if (!_miniAssetName || [_miniAssetName length] == 0) _miniAssetName = @"default";

    _isEnableTrailingAnimation = [defaults boolForKey:@"isEnableTrailingAnimation"];
    _trailingAnimationFPS = [defaults floatForKey:@"AnimationTrailingFPS"];
    if (_trailingAnimationFPS <= 0) _trailingAnimationFPS = 60.0f;
    _trailingAssetName = [defaults stringForKey:@"AssetTrailingName"];
    if (!_trailingAssetName || [_trailingAssetName length] == 0) _trailingAssetName = @"default";
}

@end
