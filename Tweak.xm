#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <substrate.h>

#import "LuyingdaoAnimationView.h"
#import "LuyingdaoConfig.h"

#define CFSTR_PREF(cstr) CFStringCreateWithCString(kCFAllocatorDefault, (cstr), kCFStringEncodingUTF8)

// ============ 运行时查找目标类 ============
// SpringBoard 的灵动岛元素类名被 OLLVM 混淆，无法硬编码。
// 实证特征：该类同时自己实现 setTrailingAnimationView: 和 detachedMinimalView
//（只找类自有方法，避免误 hook 继承自 UIView 的普通子类）
static Class gIslandElementClass = nil;
static BOOL gClassLocated = NO;

static IMP orig_setTrailingAnimationView = nil;
static IMP orig_setMiniAnimationView = nil;
static IMP orig_layoutSubviews = nil;
static IMP orig_setElementIdentifier = nil;

// NSMapTable 弱引用 key，元素视图释放后自动清理，避免悬空指针
static NSMapTable<UIView *, LuyingdaoAnimationView *> *gIslandViews = nil;

static Class findIslandElementClass(void) {
    if (gClassLocated) return gIslandElementClass;
    unsigned int count = 0;
    Class *classes = objc_copyClassList(&count);
    for (unsigned int i = 0; i < count; i++) {
        Class cls = classes[i];
        // 必须是类自己实现的方法（class_copyMethodList），不是继承来的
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

// 延迟重试：首次布局时 bounds 常为 0，直接 return 会永远挂不上
static void attachIslandToElementViewDelayed(UIView *elementUIView, NSInteger remaining);

static void attachIslandToElementView(UIView *elementUIView) {
    if (!elementUIView) return;

    if (![[LuyingdaoConfig sharedConfig] isEnableRootAnimation]) return;
    if (![[LuyingdaoConfig sharedConfig] isEnableRecordingTrailingAnimation]) return;

    // bounds 为 0 时延迟重试，最多 8 次（约 0.8 秒）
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

static void removeRecordingIslandForElementView(UIView *elementView) {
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
    // 身份确立早于首次布局，这里触发挂载，避免第一次展开不显示
    if (self && [self isKindOfClass:[UIView class]]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            attachIslandToElementView((UIView *)self);
        });
    }
}

static void prefsChangedCallback(CFNotificationCenterRef center, void *observer,
                                 CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    [[LuyingdaoConfig sharedConfig] reloadPrefs];
    // 配置变更后重新应用到所有已挂载的动画视图
    NSEnumerator *enumerator = [gIslandViews keyEnumerator];
    UIView *key;
    while ((key = [enumerator nextObject])) {
        LuyingdaoAnimationView *animView = [gIslandViews objectForKey:key];
        [animView updateSettings];
    }
}

// 录屏状态轮询兜底：控制中心启动录屏经常收不到 UIScreenCapturedDidChangeNotification
static void recordingPollTimerCallback(void) {
    static BOOL lastRecording = NO;
    BOOL now = isScreenRecording();
    if (now == lastRecording) return;
    lastRecording = now;

    if (![[LuyingdaoConfig sharedConfig] isEnableRootAnimation]) return;
    if (![[LuyingdaoConfig sharedConfig] isEnableRecordingTrailingAnimation]) return;

    dispatch_async(dispatch_get_main_queue(), ^{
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

    // 设置页改动后实时同步（Darwin 通知，无需注销）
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

    Class targetClass = findIslandElementClass();
    if (!targetClass) {
        NSLog(@"[录屏岛] 未找到灵动岛元素类（setTrailingAnimationView: + detachedMinimalView）");
    } else {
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
    }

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

    // 录屏状态轮询兜底（1 秒，仅状态变化时动作）
    dispatch_source_t pollTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0,
        dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    dispatch_source_set_timer(pollTimer,
        dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC),
        1 * NSEC_PER_SEC, 200 * NSEC_PER_MSEC);
    dispatch_source_set_event_handler(pollTimer, ^{
        recordingPollTimerCallback();
    });
    dispatch_resume(pollTimer);
}
