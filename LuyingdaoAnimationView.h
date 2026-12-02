#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

@interface LuyingdaoAnimationView : UIView

@property (nonatomic, assign) NSInteger type;
@property (nonatomic, assign) NSInteger transformType;

@property (nonatomic, assign) BOOL isEnableAnimation;
@property (nonatomic, assign) CGFloat fps;
@property (nonatomic, copy)   NSString *assetName;

@property (nonatomic, assign) CGFloat assetScale;
@property (nonatomic, assign) CGFloat assetOffsetX;
@property (nonatomic, assign) CGFloat assetOffsetY;

@property (nonatomic, assign) BOOL isAssetRotation;
@property (nonatomic, assign) BOOL isAssetReverseRotation;
@property (nonatomic, assign) CGFloat assetRotationFPS;

- (instancetype)initWithType:(NSInteger)type transformType:(NSInteger)transformType;
- (void)startAnimation;
- (void)stopAnimation;
- (void)updateSettings;
- (void)setupNotifications;
- (void)layoutSubviews;

@property (nonatomic, strong, readonly) UIImageView *animationImageView;
@property (nonatomic, strong, readonly) NSMutableArray *assetImages;
@property (nonatomic, assign, readonly) NSInteger currentFrameIndex;

@end

NS_ASSUME_NONNULL_END
