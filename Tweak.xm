// DesktopMode 0.5.2
// Рабочий стол на внешнем экране (AirPlay/кабель) + тачпад и клавиатура на телефоне.
// При блокировке телефона внешний экран чернеет, а ввод отпускается.
// Лог: /var/mobile/DesktopMode.log

#import <UIKit/UIKit.h>
#import <notify.h>
#import "DMLog.h"
#import "DMUtil.h"
#import "DMSettings.h"
#import "DMDesktopView.h"
#import "DMTouchpad.h"

// Окно стола становится "ключевым" только пока идёт ввод с клавиатуры
// (иначе оно мешало бы экрану блокировки и телефон зависал).
@interface DMDesktopWindow : UIWindow
@property (nonatomic, assign) BOOL allowKey;
@end

@implementation DMDesktopWindow
- (BOOL)canBecomeKeyWindow {
    return self.allowKey;
}
@end

static DMDesktopWindow *gDesktopWindow = nil;
static DMDesktopView *gDesktop = nil;
static BOOL gSuspended = NO;
static int gTokLock = 0, gTokBlank = 0;
static NSUInteger gGeneration = 0;
static CFTimeInterval gLastLockChange = 0;

// 0, если плавные переходы выключены в настройках или включён режим экономии
static double FadeDuration(double d) {
    if (![[DMSettings shared] boolForKey:@"fadeAnim" default:YES]) return 0;
    return DMAnimDuration(d);
}

static void ApplySuspend(BOOL suspend) {
    if (suspend == gSuspended) return;
    gSuspended = suspend;
    DMLog(@"suspended = %d", suspend);
    double dur = FadeDuration(0.4);
    if (suspend) {
        [gDesktop releaseInput];
        [[DMTouchpadController shared] hide];
        if (gDesktopWindow) {
            gDesktopWindow.backgroundColor = [UIColor blackColor];
            DMDesktopView *dv = gDesktop;
            if (dur > 0) {
                [UIView animateWithDuration:dur animations:^{ dv.alpha = 0; }
                                 completion:^(BOOL f) { if (gSuspended) dv.hidden = YES; }];
            } else {
                dv.hidden = YES;
            }
        }
    } else if (gDesktopWindow) {
        DMDesktopView *dv = gDesktop;
        dv.hidden = NO;
        if (dur > 0) {
            [UIView animateWithDuration:dur * 1.5 animations:^{ dv.alpha = 1; }];
        } else {
            dv.alpha = 1;
        }
        [[DMTouchpadController shared] show];
    }
}

// Без записи в лог: вызывается часто
static BOOL DeviceLockedRaw(void) {
    uint64_t a = 0, b = 0;
    if (gTokLock) notify_get_state(gTokLock, &a);
    if (gTokBlank) notify_get_state(gTokBlank, &b);
    return (a != 0 || b != 0);
}

static BOOL DeviceLockedNow(void) {
    BOOL l = DeviceLockedRaw();
    DMLog(@"locked=%d", l);
    return l;
}

static void LockStateChanged(void) {
    BOOL enabled = [[DMSettings shared] boolForKey:@"blankOnLock" default:YES];
    BOOL locked = enabled && DeviceLockedNow();
    gGeneration++;
    gLastLockChange = CACurrentMediaTime();
    if (locked) {
        ApplySuspend(YES);
    } else if (gSuspended) {
        // Возвращаем стол не сразу, а через секунду после разблокировки
        NSUInteger gen = gGeneration;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (gen != gGeneration) return;
            BOOL en = [[DMSettings shared] boolForKey:@"blankOnLock" default:YES];
            if (!(en && DeviceLockedNow())) ApplySuspend(NO);
        });
    }
}

static void BuildDesktop(UIScreen *screen) {
    if (gDesktopWindow) return;

    DMLog(@"building desktop: bounds=%@ scale=%.1f modes=%lu",
          NSStringFromCGRect(screen.bounds), screen.scale,
          (unsigned long)screen.availableModes.count);

    DMDesktopWindow *w = [[DMDesktopWindow alloc] initWithFrame:screen.bounds];
    w.screen = screen;
    w.backgroundColor = [UIColor blackColor];

    DMDesktopView *dv = [[DMDesktopView alloc] initWithFrame:screen.bounds];
    dv.hostWindow = w;

    UIViewController *vc = [[UIViewController alloc] init];
    vc.view = dv;
    w.rootViewController = vc;
    w.hidden = NO;

    gDesktopWindow = w;
    gDesktop = dv;

    DMTouchpadController *tp = [DMTouchpadController shared];
    tp.desktop = dv;
    if (gSuspended) {
        dv.hidden = YES;
    } else {
        double dur = FadeDuration(0.5);
        if (dur > 0) {
            dv.alpha = 0;
            [UIView animateWithDuration:dur animations:^{ dv.alpha = 1; }];
        }
        [tp show];
    }
}

static void TearDownDesktop(void) {
    if (!gDesktopWindow) return;
    [gDesktop releaseInput];
    [[DMTouchpadController shared] externalGone];
    [DMTouchpadController shared].desktop = nil;
    [gDesktop.layer removeAllAnimations];
    DMDesktopWindow *w = gDesktopWindow;
    gDesktopWindow = nil;
    gDesktop = nil;
    w.hidden = YES;
    // Окно уничтожаем чуть позже, когда система закончит отключать экран
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        w.rootViewController = nil;
    });
    DMLog(@"external screen is gone, desktop removed");
}

static void Reconcile(void) {
    UIScreen *ext = nil;
    for (UIScreen *s in [UIScreen screens]) {
        if (s != [UIScreen mainScreen]) { ext = s; break; }
    }
    if (ext && !gDesktopWindow) {
        // Не строим окно во время блокировки/разблокировки: именно тогда SpringBoard занят экраном пароля
        BOOL settling = (CACurrentMediaTime() - gLastLockChange) < 2.0;
        if (!DeviceLockedRaw() && !settling) BuildDesktop(ext);
    } else if (!ext && gDesktopWindow) {
        TearDownDesktop();
    }
}

%ctor {
    @autoreleasepool {
        DMLog(@"loaded into %@", [[NSBundle mainBundle] bundleIdentifier]);

        dispatch_async(dispatch_get_main_queue(), ^{
            NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
            NSOperationQueue *q = [NSOperationQueue mainQueue];

            [nc addObserverForName:UIScreenDidConnectNotification object:nil queue:q
                        usingBlock:^(NSNotification *n) {
                DMLog(@"UIScreenDidConnectNotification");
                Reconcile();
            }];
            [nc addObserverForName:UIScreenDidDisconnectNotification object:nil queue:q
                        usingBlock:^(NSNotification *n) {
                DMLog(@"UIScreenDidDisconnectNotification");
                Reconcile();
            }];

            // Состояние блокировки: com.apple.springboard.lockstate / hasBlankedScreen
            notify_register_dispatch("com.apple.springboard.lockstate", &gTokLock,
                                     dispatch_get_main_queue(), ^(int t) { LockStateChanged(); });
            notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &gTokBlank,
                                     dispatch_get_main_queue(), ^(int t) { LockStateChanged(); });
            LockStateChanged();

            // Страховка: проверяем раз в 2 секунды, вдруг уведомление не придёт
            // (в режиме экономии реже)
            __block int tick = 0;
            DMTimer(2.0, YES, ^(NSTimer *t) {
                if (DMPerfMode() == 0 && (++tick % 3) != 0) return;
                Reconcile();
                // iPad: ручка (тачпад / второй экран) доступна и без внешнего экрана
                if (DMIsPad() && !gSuspended && !DeviceLockedRaw() &&
                    (CACurrentMediaTime() - gLastLockChange) > 2.0) {
                    [[DMTouchpadController shared] show];
                }
            });

            Reconcile();
        });
    }
}
