#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <substrate.h>

#import "LuyingdaoAnimationView.h"
#import "LuyingdaoConfig.h"

#define CFSTR_PREF(cstr) CFStringCreateWithCString(kCFAllocatorDefault, (cstr), kCFStringEncodingUTF8)


// ============ 运行时查找目标类 ============
// SpringBoard 的灵动岛元素类名被 OLLVM 混淆，无法硬编码。
// 实证特征：该类同时实现 setTrailingAnimationView: 和 detachedMinimalView
static Class gIslandElementClass = nil;
static BOOL gClassLocated = NO;

static IMP orig_setTrailingAnimationView = nil;
static IMP orig_setMiniAnimationView = nil;
static IMP orig_layoutSubviews = nil;
static IMP orig_setElementIdentifier = nil;

static NSMutableDictionary *gIslandViews = nil;

static Class findIslandElementClass(void) {
    if (gClassLocated) return gIslandElementClass;
    unsigned int count = 0;
    Class *classes = objc_copyClassList(&count);
    for (unsigned int i = 0; i < count; i++) {
        Class cls = classes[i];
        if (class_getInstanceMethod(cls, @selector(setTrailingAnimationView:)) &&
            class_getInstanceMethod(cls, @selector(detachedMinimalView))) {
            gIslandElementClass = cls;
            break;
        }
    }
    free(classes);
    gClassLocated = YES;
    return gIslandElementClass;
}

static BOOL isScreenRecording(void) {
    return [[UIScreen mainScreen] isCaptured];
}

static void ensureRecordingIslandForElementView(id elementView) {
    if (![[LuyingdaoConfig sharedConfig] isEnableRootAnimation]) return;
    if (![[LuyingdaoConfig sharedConfig] isEnableRecordingTrailingAnimation]) return;

    UIView *elementUIView = (UIView *)elementView;
    LuyingdaoAnimationView *animView = gIslandViews[elementView];
    if (!animView) {
        animView = [[LuyingdaoAnimationView alloc] initWithType:1 transformType:0];
        animView.frame = elementUIView.bounds;
        animView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        gIslandViews[elementView] = animView;
    }
    if (animView.superview != elementUIView) {
        [elementUIView addSubview:animView];
        [elementUIView bringSubviewToFront:animView];
    }
    [animView updateSettings];
    // 始终根据录屏状态决定是否启动动画
    if (isScreenRecording()) {
        [animView startAnimation];
    } else {
        [animView stopAnimation];
    }
}

static void removeRecordingIslandForElementView(id elementView) {
    LuyingdaoAnimationView *animView = gIslandViews[elementView];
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
    if (view && gIslandViews) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ensureRecordingIslandForElementView(self);
        });
    }
}

static void replaced_setMiniAnimationView(id self, SEL _cmd, id view) {
    if (orig_setMiniAnimationView) {
        ((void (*)(id, SEL, id))orig_setMiniAnimationView)(self, _cmd, view);
    }
    if (view && gIslandViews) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ensureRecordingIslandForElementView(self);
        });
    }
}

static void replaced_layoutSubviews(id self, SEL _cmd) {
    if (orig_layoutSubviews) {
        ((void (*)(id, SEL))orig_layoutSubviews)(self, _cmd);
    }
    if (gIslandViews) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ensureRecordingIslandForElementView(self);
        });
    }
}

static void replaced_setElementIdentifier(id self, SEL _cmd, NSString *identifier) {
    if (orig_setElementIdentifier) {
        ((void (*)(id, SEL, NSString *))orig_setElementIdentifier)(self, _cmd, identifier);
    }
}

static void prefsChangedCallback(CFNotificationCenterRef center, void *observer,
                                 CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    [[LuyingdaoConfig sharedConfig] reloadPrefs];
}

%ctor {
    gIslandViews = [NSMutableDictionary dictionary];

    // 设置页改动后实时同步（Darwin 通知，无需注销）
    CFNotificationCenterRef darwinCenter = CFNotificationCenterGetDarwinNotifyCenter();
    const char *prefNotifNames[] = {
        "com.luyingdao.recordislandprefs/updateEnableAnimation",
        "com.luyingdao.recordislandprefs/updateAnimationSetting",
        "com.luyingdao.recordislandprefs/updateAssetName",
        "com.thefool.dynamicislandanimation.mask.prefs/updateAnimationSetting",
        "com.thefool.dynamicislandanimation.mask.prefs/updateAssetName",
    };
    for (unsigned long i = 0; i < sizeof(prefNotifNames) / sizeof(prefNotifNames[0]); i++) {
        CFNotificationCenterAddObserver(darwinCenter, NULL, prefsChangedCallback,
                                        CFSTR_PREF(prefNotifNames[i]), NULL,
                                        CFNotificationSuspensionBehaviorDeliverImmediately);
    }

    Class targetClass = findIslandElementClass();
    if (!targetClass) {
        NSLog(@"[录屏岛] 未找到灵动岛元素类（setTrailingAnimationView: + detachedMinimalView）");
        return;
    }
    NSLog(@"[录屏岛] 找到目标类: %@", NSStringFromClass(targetClass));

    Method m;

    m = class_getInstanceMethod(targetClass, @selector(setTrailingAnimationView:));
    if (m) {
        MSHookMessageEx(targetClass, @selector(setTrailingAnimationView:),
                        (IMP)&replaced_setTrailingAnimationView, (IMP *)&orig_setTrailingAnimationView);
    }

    m = class_getInstanceMethod(targetClass, @selector(setMiniAnimationView:));
    if (m) {
        MSHookMessageEx(targetClass, @selector(setMiniAnimationView:),
                        (IMP)&replaced_setMiniAnimationView, (IMP *)&orig_setMiniAnimationView);
    }

    m = class_getInstanceMethod(targetClass, @selector(layoutSubviews));
    if (m) {
        MSHookMessageEx(targetClass, @selector(layoutSubviews),
                        (IMP)&replaced_layoutSubviews, (IMP *)&orig_layoutSubviews);
    }

    m = class_getInstanceMethod(targetClass, @selector(setElementIdentifier:));
    if (m) {
        MSHookMessageEx(targetClass, @selector(setElementIdentifier:),
                        (IMP)&replaced_setElementIdentifier, (IMP *)&orig_setElementIdentifier);
    }

    [[NSNotificationCenter defaultCenter] addObserverForName:UIScreenCapturedDidChangeNotification
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                    usingBlock:^(NSNotification *note) {
        if (![[LuyingdaoConfig sharedConfig] isEnableRootAnimation]) return;
        if (![[LuyingdaoConfig sharedConfig] isEnableRecordingTrailingAnimation]) return;

        if (isScreenRecording()) {
            [gIslandViews enumerateKeysAndObjectsUsingBlock:^(id key, LuyingdaoAnimationView *animView, BOOL *stop) {
                [animView startAnimation];
            }];
        } else {
            [gIslandViews enumerateKeysAndObjectsUsingBlock:^(id key, LuyingdaoAnimationView *animView, BOOL *stop) {
                [animView stopAnimation];
            }];
        }
    }];
}
