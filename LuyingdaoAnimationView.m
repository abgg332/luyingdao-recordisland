#import "LuyingdaoAnimationView.h"
#import "LuyingdaoConfig.h"

@interface LuyingdaoAnimationView () {
    CADisplayLink *_displayLink;
    NSInteger _currentFrameIndex;
    CFTimeInterval _lastFrameTime;
    NSTimeInterval _frameDuration;
    BOOL _isPlaying;
    NSString *_currentAssetName;
    CGFloat _currentFPS;
    BOOL _isAssetRotation;
    BOOL _isAssetReverseRotation;
    CGFloat _currentRotationFPS;
    CGFloat _currentRotationAngle;
    CFTimeInterval _lastRotationTime;
    NSTimeInterval _rotationDuration;
}

@end

@implementation LuyingdaoAnimationView

- (instancetype)initWithType:(NSInteger)type transformType:(NSInteger)transformType {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _type = type;
        _transformType = transformType;
        _isEnableAnimation = YES;
        _fps = 60.0f;
        _assetScale = 1.0f;
        _assetOffsetX = 0.0f;
        _assetOffsetY = 0.0f;
        _isAssetRotation = NO;
        _isAssetReverseRotation = NO;
        _assetRotationFPS = 5.0f;
        _assetImages = [NSMutableArray array];
        _animationImageView = [[UIImageView alloc] initWithFrame:self.bounds];
        _animationImageView.contentMode = UIViewContentModeScaleAspectFit;
        _animationImageView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _animationImageView.clipsToBounds = YES;
        [self addSubview:_animationImageView];
        self.backgroundColor = [UIColor clearColor];
        self.clipsToBounds = YES;
        _currentFrameIndex = 0;
        _isPlaying = NO;
    }
    return self;
}

- (void)dealloc {
    [self stopAnimation];
    _displayLink = nil;
}

- (void)loadAssetImages {
    _assetName = _assetName ?: @"default";
    if ([_currentAssetName isEqualToString:_assetName] && _assetImages.count > 0) {
        return;
    }
    _currentAssetName = _assetName;
    [_assetImages removeAllObjects];

    NSString *folder = [NSString stringWithFormat:@"%@/eye/%@/", kLuyingdaoAssetRootPath, _assetName];
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:folder]) {
        folder = [folder stringByDeletingLastPathComponent];
    }
    NSUInteger idx = 1;
    while (YES) {
        NSString *path = [NSString stringWithFormat:@"%@/%lu.png", folder, (unsigned long)idx];
        if (![fm fileExistsAtPath:path]) {
            if (idx == 1) {
                path = [NSString stringWithFormat:@"%@/0.png", folder];
                if (![fm fileExistsAtPath:path]) break;
            } else {
                break;
            }
        }
        UIImage *img = [UIImage imageWithContentsOfFile:path];
        if (img) {
            [_assetImages addObject:img];
        }
        idx++;
        if (idx > 1000) break;
    }

    if (_assetImages.count == 0) {
        NSString *eyeDir = [NSString stringWithFormat:@"%@/eye/", kLuyingdaoAssetRootPath];
        NSArray *dirs = [fm contentsOfDirectoryAtPath:eyeDir error:nil];
        if (dirs && dirs.count > 0) {
            _assetName = dirs.firstObject;
            [self loadAssetImages];
        }
    }
}

- (void)setupNotifications {
    [[NSNotificationCenter defaultCenter] removeObserver:self
                                                    name:UIScreenCapturedDidChangeNotification
                                                  object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(screenCaptureDidChange:)
                                                 name:UIScreenCapturedDidChangeNotification
                                               object:nil];
}

- (void)screenCaptureDidChange:(NSNotification *)noti {
    if ([[LuyingdaoConfig sharedConfig] isEnableRootAnimation]) {
        if ([[UIScreen mainScreen] isCaptured]) {
            [self startAnimation];
        } else {
            [self stopAnimation];
        }
    }
}

- (void)startAnimation {
    if (_isPlaying || !_isEnableAnimation) return;
    [self loadAssetImages];
    if (_assetImages.count == 0) return;

    _isPlaying = YES;
    _currentFrameIndex = 0;
    _lastFrameTime = CACurrentMediaTime();
    _currentRotationAngle = 0.0f;
    _lastRotationTime = CACurrentMediaTime();

    _frameDuration = 1.0f / MAX(_fps, 1.0f);
    _rotationDuration = 1.0f / MAX(_assetRotationFPS, 1.0f);

    _displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(step)];
    [_displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

- (void)stopAnimation {
    _isPlaying = NO;
    if (_displayLink) {
        [_displayLink invalidate];
        _displayLink = nil;
    }
}

- (void)step {
    if (!_isPlaying || _assetImages.count == 0) return;

    CFTimeInterval now = CACurrentMediaTime();
    if (now - _lastFrameTime >= _frameDuration) {
        _lastFrameTime = now;
        UIImage *img = _assetImages[_currentFrameIndex % _assetImages.count];
        _animationImageView.image = img;

        CGSize viewSize = self.bounds.size;
        CGSize imgSize = img.size;
        CGFloat scale = _assetScale;
        CGFloat w = imgSize.width * scale;
        CGFloat h = imgSize.height * scale;
        CGFloat x = (viewSize.width - w) / 2.0f + _assetOffsetX * 10.0f;
        CGFloat y = (viewSize.height - h) / 2.0f + _assetOffsetY * 10.0f;
        _animationImageView.frame = CGRectMake(x, y, w, h);

        if (_isAssetRotation && now - _lastRotationTime >= _rotationDuration) {
            _lastRotationTime = now;
            CGFloat delta = _isAssetReverseRotation ? -10.0f : 10.0f;
            _currentRotationAngle += delta;
            _animationImageView.transform = CGAffineTransformMakeRotation(_currentRotationAngle * M_PI / 180.0f);
        }

        _currentFrameIndex++;
        if (_currentFrameIndex >= _assetImages.count) {
            _currentFrameIndex = 0;
        }
    }
}

- (void)updateSettings {
    _fps = MAX([[LuyingdaoConfig sharedConfig] recordingAnimationFPS], 1.0f);
    _assetName = [[LuyingdaoConfig sharedConfig] recordingAssetName];
    _assetScale = MAX([[LuyingdaoConfig sharedConfig] recordingAssetScale], 0.1f);
    _assetOffsetX = [[LuyingdaoConfig sharedConfig] recordingAssetOffsetX];
    _assetOffsetY = [[LuyingdaoConfig sharedConfig] recordingAssetOffsetY];
    _isAssetRotation = [[LuyingdaoConfig sharedConfig] isEnableRecordingAssetRotation];
    _isAssetReverseRotation = [[LuyingdaoConfig sharedConfig] isEnableRecordingAssetReverseRotation];
    _assetRotationFPS = MAX([[LuyingdaoConfig sharedConfig] recordingAssetRotationFPS], 0.1f);
    _isEnableAnimation = [[LuyingdaoConfig sharedConfig] isEnableRootAnimation] &&
                         [[LuyingdaoConfig sharedConfig] isEnableRecordingTrailingAnimation];

    _frameDuration = 1.0f / _fps;
    _rotationDuration = 1.0f / _assetRotationFPS;

    if (_isPlaying && _isEnableAnimation) {
        [self loadAssetImages];
    } else if (!_isEnableAnimation) {
        [self stopAnimation];
        _animationImageView.image = nil;
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _animationImageView.frame = self.bounds;
    [self updateSettings];
}

- (void)setIsEnableAnimation:(BOOL)enable {
    _isEnableAnimation = enable;
    if (enable) {
        [self startAnimation];
    } else {
        [self stopAnimation];
    }
}

@end
