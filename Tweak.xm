//
//  Tweak.xm
//  录屏岛 (Luyingdao) - 修复版 v3
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <substrate.h>

#import "LuyingdaoAnimationView.h"
#import "LuyingdaoConfig.h"

#define CFSTR_PREF(cstr) CFStringCreateWithCString(kCFAllocatorDefault, (cstr), kCFStringEncodingUTF8)

static NSString *const kLogTag = @"[录屏岛]";

#define LOG(...) NSLog(@"%@ %@", kLogTag, [NSString stringWithFormat:__VA_ARGS__])

// ============ 运行时查找目标类 ============
static Class gIslandElementClass = nil;
static BOOL gClassLocated = NO;
static NSInteger gScanAttempts = 0;

static IMP orig_setTrailingAnimationView = nil;
static IMP orig_setMiniAnimationView = nil;
static IMP orig_layoutSubviews = nil;
static IMP orig_setElementIdentifier = nil;

static NSMapTable<UIView *, LuyingdaoAnimationView *> *gIslandViews = nil;

// 前向声明
static void TFDInstallHooks(Class targetClass);
static void tryDiscoverClass(void);
static void attachIslandToElementView(UIView *elementUIView);
static void attachIslandToElementViewDelayed(UIView *elementUIView, NSInteger remaining);

// Hook 实现函数前向声明
static void replaced_setTrailingAnimationView(id self, SEL _cmd, id view);
static void replaced_setMiniAnimationView(id self, SEL _cmd, id view);
static void replaced_layoutSubviews(id self, SEL _cmd);
static void replaced_setElementIdentifier(id self, SEL _cmd, NSString *identifier);

static Class findIslandElementClass(void) {
    if (gClassLocated) return gIslandElementClass;
    unsigned int count = 0;
    Class *classes = objc_copyClassList(&count);
    Class found = nil;
    for (unsigned int i = 0; i < count; i++) {
        Class cls = classes[i];
        BOOL hasTrailing = NO, hasDetached = NO;
        unsigned int mcount = 0;
        Method *methods = class_copyMethodList(cls, &mcount);
        for (unsigned int j = 0; j < mcount; j++) {
            SEL s = method_getName(methods[j]);
            if (s == @selector(setTrailingAnimationView:)) hasTrailing = YES;
            if (s == @selector(detachedMinimalView)) hasDetached = YES;
            if (hasTrailing && hasDetached) break;
        }
        free(methods);
        if (hasTrailing && hasDetached) {
            found = cls;
            break;
        }
    }
    free(classes);
    if (found) {
        gIslandElementClass = found;
        gClassLocated = YES;
        LOG(@"找到灵动岛元素类: %@", NSStringFromClass(found));
    } else {
        gScanAttempts++;
        LOG(@"第 %ld 次扫描：未找到灵动岛元素类", (long)gScanAttempts);
    }
    return gIslandElementClass;
}

static void tryDiscoverClass(void) {
    if (gClassLocated) return;
    if (gScanAttempts >= 10) {
        LOG(@"扫描已达上次数，停止重试");
        return;
    }
    Class c = findIslandElementClass();
    if (!c) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            tryDiscoverClass();
        });
    } else {
        TFDInstallHooks(c);
    }
}

static void TFDInstallHooks(Class targetClass) {
    LOG(@"开始 hook 类: %@", NSStringFromClass(targetClass));
    Method m;

    m = class_getInstanceMethod(targetClass, @selector(setTrailingAnimationView:));
    if (m) {
        MSHookMessageEx(targetClass, @selector(setTrailingAnimationView:),
                        (IMP)&replaced_setTrailingAnimationView, (IMP *)&orig_setTrailingAnimationView);
        LOG(@"已 hook -setTrailingAnimationView:");
    }

    m = class_getInstanceMethod(targetClass, @selector(setMiniAnimationView:));
    if (m) {
        MSHookMessageEx(targetClass, @selector(setMiniAnimationView:),
                        (IMP)&replaced_setMiniAnimationView, (IMP *)&orig_setMiniAnimationView);
        LOG(@"已 hook -setMiniAnimationView:");
    }

    m = class_getInstanceMethod(targetClass, @selector(layoutSubviews));
    if (m) {
        MSHookMessageEx(targetClass, @selector(layoutSubviews),
                        (IMP)&replaced_layoutSubviews, (IMP *)&orig_layoutSubviews);
        LOG(@"已 hook -layoutSubviews:");
    }

    m = class_getInstanceMethod(targetClass, @selector(setElementIdentifier:));
    if (m) {
        MSHookMessageEx(targetClass, @selector(setElementIdentifier:),
                        (IMP)&replaced_setElementIdentifier, (IMP *)&orig_setElementIdentifier);
        LOG(@"已 hook -setElementIdentifier:");
    }
}

static BOOL isScreenRecording(void) {
    return [[UIScreen mainScreen] isCaptured];
}

static void attachIslandToElementView(UIView *elementUIView) {
    if (!elementUIView) return;

    if (![[LuyingdaoConfig sharedConfig] isEnableRootAnimation]) return;
    if (![[LuyingdaoConfig sharedConfig] isEnableRecordingTrailingAnimation]) return;

    if (elementUIView.bounds.size.width <= 0 || elementUIView.bounds.size.height <= 0) {
        attachIslandToElementViewDelayed(elementUIView, 8);
        return;
    }

    LuyingdaoAnimationView *animView = [gIslandViews objectForKey:elementUIView];
    if (!animView) {
        animView = [[LuyingdaoAnimationView alloc] initWithType:1 transformType:0];
        animView.frame = elementUIView.bounds;
        animView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [gIslandViews setObject:animView forKey:elementUIView];
        LOG(@"新建动画视图并挂载到元素: %@", NSStringFromClass([elementUIView class]));
    }
    if (animView.superview != elementUIView) {
        [elementUIView addSubview:animView];
        [elementUIView bringSubviewToFront:animView];
    }
    [animView updateSettings];
    if (isScreenRecording()) {
        [animView startAnimation];
        LOG(@"录屏中，启动动画");
    } else {
        [animView stopAnimation];
    }
}

static void attachIslandToElementViewDelayed(UIView *elementUIView, NSInteger remaining) {
    if (remaining <= 0) return;
    __weak UIView *weakView = elementUIView;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UIView *v = weakView;
        if (!v) return;
        if (v.bounds.size.width <= 0 || v.bounds.size.height <= 0) {
            attachIslandToElementViewDelayed(v, remaining - 1);
        } else {
            attachIslandToElementView(v);
        }
    });
}

static void removedRecordingIslandForElementView(UIView *elementView) {
    LuyingdaoAnimationView *animView = [gIslandViews objectForKey:elementView];
    if (animView) {
        [animView stopAnimation];
        [animView removeFromSuperview];
        [gIslandViews removeObjectForKey:elementView];
    }
}

static void replaced_setTrailingAnimationView(id self, SEL _cmd, id view) {
    if (orig_setTrailingAnimationView) {
        ((void (*)(id, SEL, id))orig_setTrailingAnimationView)(self, _cmd, view);
    }
    if (self && [self isKindOfClass:[UIView class]]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            attachIslandToElementView((UIView *)self);
        });
    }
}

static void replaced_setMiniAnimationView(id self, SEL _cmd, id view) {
    if (orig_setMiniAnimationView) {
        ((void (*)(id, SEL, id))orig_setMiniAnimationView)(self, _cmd, view);
    }
    if (self && [self isKindOfClass:[UIView class]]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            attachIslandToElementView((UIView *)self);
        });
    }
}

static void replaced_layoutSubviews(id self, SEL _cmd) {
    if (orig_layoutSubviews) {
        ((void (*)(id, SEL))orig_layoutSubviews)(self, _cmd);
    }
    if (self && [self isKindOfClass:[UIView class]]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            attachIslandToElementView((UIView *)self);
        });
    }
}

static void replaced_setElementIdentifier(id self, SEL _cmd, NSString *identifier) {
    if (orig_setElementIdentifier) {
        ((void (*)(id, SEL, NSString *))orig_setElementIdentifier)(self, _cmd, identifier);
    }
    if (self && [self isKindOfClass:[UIView class]]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            attachIslandToElementView((UIView *)self);
        });
    }
}

static void prefsChangedCallback(CFNotificationCenterRef center, void *observer,
                                 CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    [[LuyingdaoConfig sharedConfig] reloadPrefs];
    NSEnumerator *enumerator = [gIslandViews keyEnumerator];
    UIView *key;
    while ((key = [enumerator nextObject])) {
        LuyingdaoAnimationView *animView = [gIslandViews objectForKey:key];
        [animView updateSettings];
    }
}

static void recordingPollTimerCallback(void) {
    static BOOL lastRecording = NO;
    BOOL now = isScreenRecording();
    if (now == lastRecording) return;
    lastRecording = now;

    if (![[LuyingdaoConfig sharedConfig] isEnableRootAnimation]) return;
    if (![[LuyingdaoConfig sharedConfig] isEnableRecordingTrailingAnimation]) return;

    dispatch_async(dispatch_get_main_queue(), ^{
        LOG(@"录屏状态变化：%@", now ? @"开始" : @"结束");
        NSEnumerator *enumerator = [gIslandViews keyEnumerator];
        UIView *key;
        if (now) {
            while ((key = [enumerator nextObject])) {
                LuyingdaoAnimationView *animView = [gIslandViews objectForKey:key];
                [animView startAnimation];
            }
        } else {
            while ((key = [enumerator nextObject])) {
                LuyingdaoAnimationView *animView = [gIslandViews objectForKey:key];
                [animView stopAnimation];
            }
        }
    });
}

%ctor {
    gIslandViews = [NSMapTable weakToStrongObjectsMapTable];
    LOG(@"%ctor 开始，pid=%d", getpid());

    CFNotificationCenterRef darwinCenter = CFNotificationCenterGetDarwinNotifyCenter();
    const char *prefNotifNames[] = {
        "com.luyingdao.recordislandprefs/updateEnableAnimation",
        "com.luyingdao.recordislandprefs/updateAnimationSetting",
        "com.luyingdao.recordislandprefs/updateAssetName",
    };
    for (unsigned long i = 0; i < sizeof(prefNotifNames) / sizeof(prefNotifNames[0]); i++) {
        CFNotificationCenterAddObserver(darwinCenter, NULL, prefsChangedCallback,
                                        CFSTR_PREF(prefNotifNames[i]), NULL,
                                        CFNotificationSuspensionBehaviorDeliverImmediately);
    }

    tryDiscoverClass();

    [[NSNotificationCenter defaultCenter] addObserverForName:UIScreenCapturedDidChangeNotification
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                    usingBlock:^(NSNotification *note) {
        if (![[LuyingdaoConfig sharedConfig] isEnableRootAnimation]) return;
        if (![[LuyingdaoConfig sharedConfig] isEnableRecordingTrailingAnimation]) return;

        NSEnumerator *enumerator = [gIslandViews keyEnumerator];
        UIView *key;
        if (isScreenRecording()) {
            while ((key = [enumerator nextObject])) {
                LuyingdaoAnimationView *animView = [gIslandViews objectForKey:key];
                [animView startAnimation];
            }
        } else {
            while ((key = [enumerator nextObject])) {
                LuyingdaoAnimationView *animView = [gIslandViews objectForKey:key];
                [animView stopAnimation];
            }
        }
    }];

    dispatch_source_t pollTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0,
        dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    dispatch_source_set_timer(pollTimer,
        dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC),
        1 * NSEC_PER_SEC, 200 * NSEC_PER_MSEC);
    dispatch_source_set_event_handler(pollTimer, ^{
        recordingPollTimerCallback();
    });
    dispatch_resume(pollTimer);

    LOG(@"%ctor 结束");
}
