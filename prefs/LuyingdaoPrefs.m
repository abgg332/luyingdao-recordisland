#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

#import "LuyingdaoConfig.h"

#define LU_DOMAIN @"com.luyingdao.recordislandprefs"

@interface LuyingdaoRootListController : PSListController
@end

@implementation LuyingdaoRootListController

- (id)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"录屏岛";
}

@end

// ============ 子页控制器（Root.plist 引用，逐个加载同名 plist） ============

@interface DynamicAnimationMiniListController : PSListController
@end
@implementation DynamicAnimationMiniListController
- (id)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"PlayingMini" target:self];
    return _specifiers;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"左侧(mini)设置";
}
@end

@interface DynamicAnimationTrailingListController : PSListController
@end
@implementation DynamicAnimationTrailingListController
- (id)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"PlayingTrailing" target:self];
    return _specifiers;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"右侧设置";
}
@end

@interface DynamicAnimationRecordingMiniListController : PSListController
@end
@implementation DynamicAnimationRecordingMiniListController
- (id)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"RecordingMini" target:self];
    return _specifiers;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"录屏岛左侧(mini)设置";
}
@end

@interface DynamicAnimationRecordingTrailingListController : PSListController
@end
@implementation DynamicAnimationRecordingTrailingListController
- (id)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"RecordingTrailing" target:self];
    return _specifiers;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"录屏岛右侧设置";
}
@end

@interface DynamicAnimationMaskController : PSListController
@end
@implementation DynamicAnimationMaskController
- (id)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Mask" target:self];
    return _specifiers;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"遮罩设置";
}
@end

// ============ 自定义 cell ============
// 注：Theos 自带的 Preferences 头文件里 PSStaticTextCell 是 PSCellType 枚举值而非类，
// 自定义 cell 必须继承 PSTableCell。

@interface DynamicOpenCell : PSTableCell
@end
@implementation DynamicOpenCell
- (void)setSelected:(BOOL)selected animated:(BOOL)animated {
    [super setSelected:selected animated:animated];
    if (!selected) return;
    [self setSelected:NO animated:NO];

    PSSpecifier *spec = self.specifier;
    NSString *key = [spec propertyForKey:@"key"] ?: @"eye";
    NSString *folder = [key isEqualToString:@"mask"] ? @"mask" : @"eye";
    NSString *path = [NSString stringWithFormat:@"/var/mobile/DynamicIsland/%@", folder];

    // 优先 Filza，其次打开 Files App
    if ([[UIApplication sharedApplication] canOpenURL:[NSURL URLWithString:@"filza://"]]) {
        NSString *url = [NSString stringWithFormat:@"filza://view?id=%@", path];
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:url]
                                        options:@{} completionHandler:nil];
        return;
    }
    Class wsClass = objc_getClass("LSApplicationWorkspace");
    id workspace = [wsClass performSelector:@selector(defaultWorkspace)];
    if (workspace) {
        [workspace performSelector:@selector(openApplicationWithBundleID:)
                        withObject:@"com.apple.DocumentsApp"];
    }
}
@end

// 显示当前遮罩素材名（只读）
@interface DynamicMaskAssetCell : PSTableCell
@end
@implementation DynamicMaskAssetCell
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
    [super refreshCellContentsWithSpecifier:specifier];
    NSUserDefaults *defaults = [[NSUserDefaults alloc]
        initWithSuiteName:@"com.thefool.dynamicislandanimation.mask.prefs"];
    NSString *name = [defaults stringForKey:@"MaskAssetName"];
    if (!name || [name length] == 0) name = @"default";
    self.titleLabel.text = [NSString stringWithFormat:@"当前遮罩素材: %@", name];
}
@end

// ============ 素材名输入 cell ============
// 用于 AssetRecordingName / MiniAssetName 等素材名设置，点击弹出输入框
@interface DynamicAssetCell : PSTableCell
@end
@implementation DynamicAssetCell
- (void)setSelected:(BOOL)selected animated:(BOOL)animated {
    [super setSelected:selected animated:animated];
    if (!selected) return;
    [self setSelected:NO animated:NO];

    PSSpecifier *spec = self.specifier;
    NSString *key = [spec propertyForKey:@"key"] ?: @"AssetRecordingName";
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:LU_DOMAIN];
    NSString *currentValue = [defaults stringForKey:key] ?: @"default";

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"素材名"
                                                                 message:[NSString stringWithFormat:@"输入素材文件夹名称（在 %@/eye/ 下）", kLuyingdaoAssetRootPath]
                                                             preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
        textField.text = currentValue;
        textField.placeholder = @"default";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        UITextField *tf = alert.textFields.firstObject;
        NSString *newValue = tf.text ?: @"default";
        [defaults setObject:newValue forKey:key];
        [defaults synchronize];

        // 发送 Darwin 通知让 tweak 重新加载素材
        CFNotificationCenterRef center = CFNotificationCenterGetDarwinNotifyCenter();
        CFStringRef notifName = CFStringCreateWithCString(kCFAllocatorDefault, "com.luyingdao.recordislandprefs/updateAssetName", kCFStringEncodingUTF8);
        CFNotificationCenterPostNotification(center, notifName, NULL, NULL, TRUE);
        if (notifName) CFRelease(notifName);
    }]];

    UIViewController *vc = nil;
    UIWindow *window = [[UIApplication sharedApplication] keyWindow];
    if (window) vc = window.rootViewController;
    if (!vc) vc = [UIApplication sharedApplication].delegate.window.rootViewController;
    if (vc) [vc presentViewController:alert animated:YES completion:nil];
}
@end

// ============ 滑块 cell ============
// plist 中指定 cellClass 为 DynamicSliderCell，此处提供一个最小实现
// 避免 Preferences 框架因找不到类而崩溃
@interface DynamicSliderCell : PSTableCell
@end
@implementation DynamicSliderCell
@end
