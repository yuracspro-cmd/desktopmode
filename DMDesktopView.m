#import "DMUtil.h"
#import "DMDesktopView.h"
#import "DMIcons.h"
#import "DMWindowView.h"
#import "DMApps.h"
#import "DMAppRegistry.h"
#import "DMStore.h"
#import "DMTheme.h"
#import "DMLog.h"
#import "DMSettings.h"
#import <QuartzCore/QuartzCore.h>

typedef NS_ENUM(NSInteger, DMDragMode) {
    DMDragNone = 0,
    DMDragMove,
    DMDragResize
};

static const CGFloat kMenuH = 32.0;
static CGFloat kIconSize = 62.0;
static const CGFloat kIconGap = 16.0;
static const CGFloat kDockPadX = 20.0;
static CGFloat kDockH = 88.0;

@interface DMDesktopView ()
@property (nonatomic, strong) UIImageView *wallpaperView;
@property (nonatomic, strong) UIView *windowLayer;
@property (nonatomic, strong) UIView *menuBar;
@property (nonatomic, strong) UILabel *appNameLabel;
@property (nonatomic, strong) NSArray<UILabel *> *menuLabels;
@property (nonatomic, strong) UILabel *clockLabel;
@property (nonatomic, strong) UIView *snapPreview;
@property (nonatomic, strong) UIImage *arrowImage;
@property (nonatomic, strong) NSArray<UIImage *> *resizeCursors;
@property (nonatomic, assign) NSInteger cursorKind;   // -1 стрелка, 0..3 курсоры изменения размера
@property (nonatomic, strong) UILabel *batteryLabel;
@property (nonatomic, strong) UIView *ctxMenu;
@property (nonatomic, strong) UIView *ctxHighlight;
@property (nonatomic, strong) NSArray<NSValue *> *ctxRows;
@property (nonatomic, strong) NSArray *ctxActions;
@property (nonatomic, assign) BOOL downInCtx;
@property (nonatomic, strong) UIView *dock;
@property (nonatomic, strong) NSMutableArray<UIImageView *> *dockIcons;
@property (nonatomic, strong) NSMutableArray<UIView *> *dockDots;
@property (nonatomic, strong) NSMutableArray<NSString *> *dockIds;
@property (nonatomic, strong) NSMutableArray<NSValue *> *dockBaseFrames;
@property (nonatomic, strong) UIImageView *cursorView;
@property (nonatomic, strong) UIImageView *logoView;
@property (nonatomic, strong) UIView *launchpad;
@property (nonatomic, strong) NSMutableArray<NSString *> *launchIds;
@property (nonatomic, strong) NSMutableArray<NSValue *> *launchCells;
@property (nonatomic, assign) BOOL launchOpen;
@property (nonatomic, assign) BOOL hoverWasNear;
@property (nonatomic, assign) BOOL downInMenu;
@property (nonatomic, assign) CGPoint touchLast;
@property (nonatomic, assign) BOOL touchActive;
@property (nonatomic, weak) UITouch *activeTouch;
@property (nonatomic, strong) NSMutableArray<DMWindowView *> *windows;
@property (nonatomic, strong) NSDateFormatter *clockFormatter;
@property (nonatomic, strong) NSTimer *clockTimer;

@property (nonatomic, weak) DMWindowView *focusedWindow;
@property (nonatomic, strong) id<UIKeyInput> focusedInput;
@property (nonatomic, weak) UIWindow *previousKeyWindow;

@property (nonatomic, assign) BOOL isDown;
@property (nonatomic, assign) DMDragMode dragMode;
@property (nonatomic, assign) DMResizeEdge resizeEdges;
@property (nonatomic, assign) CGPoint downPoint;
@property (nonatomic, weak) DMWindowView *downWindow;
@property (nonatomic, assign) BOOL downInDock;
@property (nonatomic, assign) NSTimeInterval lastClickTime;
@property (nonatomic, assign) CGPoint lastClickPoint;
@property (nonatomic, assign) NSInteger clickCount;
@property (nonatomic, assign) NSInteger cascade;
@end

@implementation DMDesktopView

@synthesize cursor = _cursor;

#pragma mark - Setup

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    self.clipsToBounds = YES;
    self.backgroundColor = [UIColor blackColor];
    _magnify = [[DMSettings shared] boolForKey:@"magnify" default:YES];
    _windows = [NSMutableArray array];

    [self buildWallpaper];

    _windowLayer = [[UIView alloc] initWithFrame:self.bounds];
    _windowLayer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self addSubview:_windowLayer];

    [self buildMenuBar];
    [self registerBuiltinApps];
    [[DMAppRegistry shared] reload];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(themeChanged)
                                                 name:DMThemeDidChangeNotification object:nil];
    [self buildDock];

    UIImage *cur = DMMakeCursorImage(1.3);
    _cursorView = [[UIImageView alloc] initWithImage:cur];
    _cursorView.userInteractionEnabled = NO;
    [self addSubview:_cursorView];
    _cursor = CGPointMake(frame.size.width * 0.5, frame.size.height * 0.5);
    _cursorView.frame = CGRectMake(_cursor.x, _cursor.y, cur.size.width, cur.size.height);
    _arrowImage = cur;
    _cursorKind = -1;

    _clockFormatter = [[NSDateFormatter alloc] init];
    _clockFormatter.dateFormat = [[DMSettings shared] intForKey:@"clock12" default:0] ? @"EEE d MMM   h:mm a" : @"EEE d MMM   HH:mm";
    [self updateClock];
    __weak DMDesktopView *weakSelf = self;
    _clockTimer = DMTimer(10.0, YES, ^(NSTimer *t) {
        DMDesktopView *s = weakSelf;
        if (!s) { [t invalidate]; return; }
        [s updateClock];
    });

    return self;
}

- (void)dealloc {
    [_clockTimer invalidate];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)buildWallpaper {
    CGSize sz = self.bounds.size;
    UIImage *img = DMLoadUserWallpaper(sz);
    if (img) {
        DMLog(@"user wallpaper loaded");
    } else {
        // Свои обои не найдены: рисуем градиент меньшего размера, GPU растянет его сам.
        img = DMMakeWallpaper(CGSizeMake(MAX(sz.width / 2, 320), MAX(sz.height / 2, 180)));
    }
    _wallpaperView = [[UIImageView alloc] initWithFrame:self.bounds];
    _wallpaperView.opaque = YES;
    _wallpaperView.image = img;
    _wallpaperView.contentMode = UIViewContentModeScaleAspectFill;
    _wallpaperView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self addSubview:_wallpaperView];
}

static UILabel *DMMenuLabel(NSString *text, BOOL bold) {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = DMFont(14, bold ? 0.4 : 0.23);
    l.textColor = [UIColor whiteColor];
    l.shadowColor = [UIColor colorWithWhite:0 alpha:0.30];
    l.shadowOffset = CGSizeMake(0, 1);
    [l sizeToFit];
    return l;
}

- (void)buildMenuBar {
    CGFloat w = self.bounds.size.width;
    _menuBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, kMenuH)];
    _menuBar.backgroundColor = [UIColor colorWithWhite:0 alpha:0.16];
    _menuBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self addSubview:_menuBar];

    // Простой круглый значок вместо чужого логотипа
    _logoView = [[UIImageView alloc] initWithFrame:CGRectMake(16, (kMenuH - 14) / 2, 14, 14)];
    _logoView.tintColor = [UIColor whiteColor];
    [_menuBar addSubview:_logoView];
    [self updateLogo];

    _appNameLabel = DMMenuLabel(@"Desktop", YES);
    [_menuBar addSubview:_appNameLabel];

    NSMutableArray *labels = [NSMutableArray array];
    for (NSString *t in @[ @"File", @"Edit", @"View", @"Window", @"Help" ]) {
        UILabel *l = DMMenuLabel(t, NO);
        [_menuBar addSubview:l];
        [labels addObject:l];
    }
    _menuLabels = labels;

    _clockLabel = DMMenuLabel(@"00:00", NO);
    _clockLabel.textAlignment = NSTextAlignmentRight;
    _clockLabel.frame = CGRectMake(w - 220, (kMenuH - 20) / 2, 204, 20);
    _clockLabel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [_menuBar addSubview:_clockLabel];

    [UIDevice currentDevice].batteryMonitoringEnabled = YES;
    _batteryLabel = DMMenuLabel(@"", NO);
    _batteryLabel.textAlignment = NSTextAlignmentRight;
    _batteryLabel.frame = CGRectMake(w - 290, (kMenuH - 20) / 2, 100, 20);
    _batteryLabel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [_menuBar addSubview:_batteryLabel];

    [self layoutMenu];
}

- (void)updateLogo {
    UIImage *a = DMUserImage(@"apple");
    if (a) {
        _logoView.image = [a imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
        _logoView.backgroundColor = [UIColor clearColor];
        _logoView.layer.cornerRadius = 0;
        _logoView.contentMode = UIViewContentModeScaleAspectFit;
        _logoView.frame = CGRectMake(16, (kMenuH - 18) / 2, 18, 18);
    } else {
        _logoView.image = nil;
        _logoView.backgroundColor = [UIColor colorWithWhite:1 alpha:0.92];
        _logoView.layer.cornerRadius = 7;
        _logoView.frame = CGRectMake(16, (kMenuH - 14) / 2, 14, 14);
    }
}

- (void)layoutMenu {
    [_appNameLabel sizeToFit];
    CGRect f = _appNameLabel.frame;
    f.origin = CGPointMake(44, (kMenuH - f.size.height) / 2);
    _appNameLabel.frame = f;
    CGFloat x = CGRectGetMaxX(f) + 22;
    for (UILabel *l in _menuLabels) {
        [l sizeToFit];
        CGRect lf = l.frame;
        lf.origin = CGPointMake(x, (kMenuH - lf.size.height) / 2);
        l.frame = lf;
        x = CGRectGetMaxX(lf) + 20;
    }
}

- (void)buildDock {
    NSInteger sizeIdx = [[DMSettings shared] intForKey:@"dockSize" default:1];
    kIconSize = (sizeIdx == 0) ? 52.0 : (sizeIdx == 2 ? 76.0 : 62.0);
    kDockH = kIconSize + 26.0;
    if (_dock) [_dock removeFromSuperview];

    NSMutableArray<NSString *> *items = [NSMutableArray arrayWithObject:@"launchpad"];
    for (DMAppInfo *app in [DMAppRegistry shared].dockApps) [items addObject:app.appId];
    NSUInteger n = items.count;
    CGFloat dockW = n * kIconSize + (n - 1) * kIconGap + 2 * kDockPadX;
    CGSize sz = self.bounds.size;

    _dock = [[UIView alloc] initWithFrame:CGRectMake((sz.width - dockW) / 2, sz.height - kDockH - 12, dockW, kDockH)];
    _dock.clipsToBounds = NO;
    _dock.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin;
    if (_cursorView) [self insertSubview:_dock belowSubview:_cursorView];
    else [self addSubview:_dock];

    // "Стекло": светлая полупрозрачная плашка с кромкой (без размытия, чтобы не тормозило)
    UIView *glass = [[UIView alloc] initWithFrame:_dock.bounds];
    glass.backgroundColor = [UIColor colorWithWhite:1 alpha:0.20];
    glass.layer.cornerRadius = kIconSize * 0.48;
    glass.layer.borderWidth = 1;
    glass.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.38].CGColor;
    [_dock addSubview:glass];

    _dockIcons = [NSMutableArray array];
    _dockDots = [NSMutableArray array];
    _dockIds = [NSMutableArray array];
    _dockBaseFrames = [NSMutableArray array];

    for (NSUInteger i = 0; i < n; i++) {
        NSString *itemId = items[i];
        CGRect fr = CGRectMake(kDockPadX + i * (kIconSize + kIconGap), 12, kIconSize, kIconSize);
        UIImageView *iv = [[UIImageView alloc] initWithFrame:fr];
        iv.image = [self iconForAppId:itemId size:kIconSize];
        [_dock addSubview:iv];

        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(CGRectGetMidX(fr) - 2.5, kDockH - 9, 5, 5)];
        dot.layer.cornerRadius = 2.5;
        dot.backgroundColor = [UIColor colorWithWhite:1 alpha:0.9];
        dot.hidden = YES;
        [_dock addSubview:dot];

        [_dockIcons addObject:iv];
        [_dockDots addObject:dot];
        [_dockIds addObject:itemId];
        [_dockBaseFrames addObject:[NSValue valueWithCGRect:fr]];
    }
}

- (void)updateClock {
    _clockLabel.text = [_clockFormatter stringFromDate:[NSDate date]];

    UIDevice *dev = [UIDevice currentDevice];
    float lvl = dev.batteryLevel;
    if (lvl < 0) {
        _batteryLabel.text = @"";
    } else {
        BOOL charging = (dev.batteryState == UIDeviceBatteryStateCharging);
        _batteryLabel.text = [NSString stringWithFormat:@"%@%d%%", charging ? @"\u26A1 " : @"", (int)roundf(lvl * 100)];
    }
}

#pragma mark - Windows

- (DMWindowView *)windowForApp:(NSString *)appId {
    for (DMWindowView *w in _windows) {
        if ([w.appId isEqualToString:appId]) return w;
    }
    return nil;
}

- (DMWindowView *)windowAtPoint:(CGPoint)p {
    for (NSInteger i = (NSInteger)_windows.count - 1; i >= 0; i--) {
        DMWindowView *w = _windows[(NSUInteger)i];
        if (!w.hidden && CGRectContainsPoint(w.frame, p)) return w;
    }
    return nil;
}

- (CGFloat)externalScale {
    for (UIScreen *sc in [UIScreen screens]) {
        if (sc != [UIScreen mainScreen]) return sc.scale;
    }
    return 1.0;
}

- (void)applySettingKey:(NSString *)key {
    DMSettings *st = [DMSettings shared];
    if ([key isEqualToString:@"magnify"]) {
        _magnify = [st boolForKey:@"magnify" default:YES];
        if (!_magnify) [self resetDockTransforms];
    } else if ([key isEqualToString:@"dockSize"]) {
        [self buildDock];
        [self refreshDock];
    } else if ([key isEqualToString:@"clock12"]) {
        _clockFormatter.dateFormat = [st intForKey:@"clock12" default:0] ? @"EEE d MMM   h:mm a" : @"EEE d MMM   HH:mm";
        [self updateClock];
    } else if ([key isEqualToString:@"perfMode"]) {
        for (DMWindowView *w in _windows) w.active = w.active;   // пересчитать тени
        if (DMPerfMode() == 0) [self resetDockTransforms];
    } else if ([key isEqualToString:@"reload"]) {
        [self reloadAssets];
    } else if ([key isEqualToString:@"tiling"]) {
        [self retileIfNeeded];
    } else if ([key isEqualToString:@"darkTheme"]) {
        [[NSNotificationCenter defaultCenter] postNotificationName:DMThemeDidChangeNotification object:nil];
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:@"DMSettingChanged" object:nil userInfo:@{ @"key": key }];
}

- (void)reloadAssets {
    DMClearIconCache();
    [[DMAppRegistry shared] reload];
    [[DMAppRegistry shared] clearIconCache];
    CGSize sz = self.bounds.size;
    UIImage *img = DMLoadUserWallpaper(sz);
    if (!img) img = DMMakeWallpaper(CGSizeMake(MAX(sz.width / 2, 320), MAX(sz.height / 2, 180)));
    _wallpaperView.image = img;
    [self buildDock];
    [self refreshDock];
    [self updateLogo];
    UIImage *cur = DMMakeCursorImage(1.3);
    _arrowImage = cur;
    _resizeCursors = nil;
    _cursorKind = -1;
    _cursorView.image = cur;
    [self positionCursorView];
    if (_launchOpen) { [self closeLaunchpadAnimated:NO]; }
    DMLog(@"assets reloaded");
}

#pragma mark - Launchpad

- (UIImage *)iconForAppId:(NSString *)appId size:(CGFloat)size {
    if ([appId isEqualToString:@"launchpad"]) return DMIconNamed(@"launchpad", DMIconLaunchpad, size);
    DMAppInfo *app = [[DMAppRegistry shared] appForId:appId];
    return app ? [[DMAppRegistry shared] iconForApp:app size:size] : nil;
}

- (void)openLaunchpad {
    if (_launchOpen) return;
    _launchOpen = YES;
    CGSize sz = self.bounds.size;

    UIView *lp = [[UIView alloc] initWithFrame:self.bounds];
    lp.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    lp.userInteractionEnabled = NO;

    UIImageView *bg = [[UIImageView alloc] initWithFrame:self.bounds];
    bg.image = DMMakeSoftImage(_wallpaperView.image, 14.0);
    bg.contentMode = UIViewContentModeScaleAspectFill;
    [lp addSubview:bg];
    UIView *dim = [[UIView alloc] initWithFrame:self.bounds];
    dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.38];
    [lp addSubview:dim];

    UIView *search = [[UIView alloc] initWithFrame:CGRectMake((sz.width - 260) / 2, 64, 260, 34)];
    search.backgroundColor = [UIColor colorWithWhite:1 alpha:0.20];
    search.layer.cornerRadius = 10;
    [lp addSubview:search];
    UILabel *sl = [[UILabel alloc] initWithFrame:search.bounds];
    sl.text = @"Search";
    sl.textAlignment = NSTextAlignmentCenter;
    sl.textColor = [UIColor colorWithWhite:1 alpha:0.7];
    sl.font = [UIFont systemFontOfSize:15];
    [search addSubview:sl];

    NSArray<DMAppInfo *> *apps = [DMAppRegistry shared].apps;
    const CGFloat icon = 108, cellW = 180, cellH = 172;
    NSUInteger n = apps.count;
    NSUInteger cols = MIN((NSUInteger)7, n);
    NSUInteger rows = (n + cols - 1) / cols;
    CGFloat x0 = (sz.width - cols * cellW) / 2;
    CGFloat y0 = (sz.height - rows * cellH) / 2 - 24;

    _launchIds = [NSMutableArray array];
    _launchCells = [NSMutableArray array];
    for (NSUInteger i = 0; i < n; i++) {
        DMAppInfo *a = apps[i];
        CGFloat cx = x0 + (CGFloat)(i % cols) * cellW;
        CGFloat cy = y0 + (CGFloat)(i / cols) * cellH;
        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(cx + (cellW - icon) / 2, cy, icon, icon)];
        iv.image = [[DMAppRegistry shared] iconForApp:a size:icon];
        [lp addSubview:iv];
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(cx, cy + icon + 10, cellW, 22)];
        l.text = a.name;
        l.textAlignment = NSTextAlignmentCenter;
        l.textColor = [UIColor whiteColor];
        l.font = DMFont(16, 0.23);
        l.shadowColor = [UIColor colorWithWhite:0 alpha:0.5];
        l.shadowOffset = CGSizeMake(0, 1);
        [lp addSubview:l];
        [_launchIds addObject:a.appId];
        [_launchCells addObject:[NSValue valueWithCGRect:CGRectMake(cx, cy, cellW, cellH - 20)]];
    }

    UIView *dotv = [[UIView alloc] initWithFrame:CGRectMake(sz.width / 2 - 4, sz.height - kDockH - 44, 8, 8)];
    dotv.layer.cornerRadius = 4;
    dotv.backgroundColor = [UIColor colorWithWhite:1 alpha:0.85];
    [lp addSubview:dotv];

    _launchpad = lp;
    [self insertSubview:lp aboveSubview:_windowLayer];
    lp.alpha = 0;
    [UIView animateWithDuration:DMAnimDuration(0.18) animations:^{ lp.alpha = 1; }];
}

- (void)closeLaunchpadAnimated:(BOOL)animated {
    if (!_launchOpen) return;
    _launchOpen = NO;
    UIView *lp = _launchpad;
    _launchpad = nil;
    if (animated) {
        [UIView animateWithDuration:DMAnimDuration(0.15) animations:^{ lp.alpha = 0; }
                         completion:^(BOOL f) { [lp removeFromSuperview]; }];
    } else {
        [lp removeFromSuperview];
    }
}

- (void)closeLaunchpad { [self closeLaunchpadAnimated:YES]; }

- (NSInteger)launchIndexAtPoint:(CGPoint)p {
    for (NSUInteger i = 0; i < _launchCells.count; i++) {
        if (CGRectContainsPoint([_launchCells[i] CGRectValue], p)) return (NSInteger)i;
    }
    return -1;
}

// Смена темы: перекрашиваем содержимое встроенных окон (Store и сторонние приложения красят себя сами)
- (void)themeChanged {
    for (DMWindowView *w in _windows) {
        DMAppInfo *a = [[DMAppRegistry shared] appForId:w.appId];
        if (a.builtin && ![a.appId isEqualToString:@"store"]) DMThemeApplyToView(w.contentView);
        if ([w.contentView respondsToSelector:@selector(dm_themeDidChange)]) [(id)w.contentView performSelector:@selector(dm_themeDidChange)];
    }
}

- (void)appsDidChange {
    [[DMAppRegistry shared] reload];
    [[DMAppRegistry shared] clearIconCache];
    [self buildDock];
    [self refreshDock];
}

- (void)registerBuiltinApps {
    DMAppRegistry *reg = [DMAppRegistry shared];

    void (^add)(NSString *, NSString *, DMIconKind, CGSize, UIView *(^)(CGSize, DMDesktopView *)) =
    ^(NSString *aid, NSString *name, DMIconKind kind, CGSize size, UIView *(^factory)(CGSize, DMDesktopView *)) {
        DMAppInfo *a = [[DMAppInfo alloc] init];
        a.appId = aid;
        a.name = name;
        a.iconKind = kind;
        a.defaultSize = size;
        a.inDock = YES;
        a.factory = factory;
        [reg registerBuiltin:a];
    };

    add(@"files", @"Files", DMIconFiles, CGSizeMake(640, 380), ^UIView *(CGSize cs, DMDesktopView *d) {
        return [[DMFilesContent alloc] initWithFrame:CGRectMake(0, 0, cs.width, cs.height)];
    });
    add(@"browser", @"Browser", DMIconBrowser, CGSizeMake(980, 620), ^UIView *(CGSize cs, DMDesktopView *d) {
        return [[DMBrowserContent alloc] initWithFrame:CGRectMake(0, 0, cs.width, cs.height)];
    });
    add(@"notes", @"Notes", DMIconNotes, CGSizeMake(520, 360), ^UIView *(CGSize cs, DMDesktopView *d) {
        return [[DMNotesContent alloc] initWithFrame:CGRectMake(0, 0, cs.width, cs.height)];
    });
    add(@"store", @"Store", DMIconStore, CGSizeMake(860, 560), ^UIView *(CGSize cs, DMDesktopView *d) {
        DMStoreContent *st = [[DMStoreContent alloc] initWithFrame:CGRectMake(0, 0, cs.width, cs.height)];
        st.desktop = d;
        return st;
    });
    add(@"settings", @"Settings", DMIconSettings, CGSizeMake(780, 500), ^UIView *(CGSize cs, DMDesktopView *d) {
        DMSettingsContent *sc = [[DMSettingsContent alloc] initWithFrame:CGRectMake(0, 0, cs.width, cs.height)];
        sc.screenSize = d.bounds.size;
        sc.screenScale = [d externalScale];
        __weak DMDesktopView *wd = d;   // у каждого стола (основной и «второй экран») свой обработчик
        sc.onChange = ^(NSString *key) { [wd applySettingKey:key]; };
        return sc;
    });
}

- (void)openApp:(NSString *)appId {
    if ([appId isEqualToString:@"launchpad"]) {
        if (_launchOpen) [self closeLaunchpad]; else [self openLaunchpad];
        return;
    }
    if (_launchOpen) [self closeLaunchpad];

    DMWindowView *existing = [self windowForApp:appId];
    if (existing) {
        existing.hidden = NO;
        [self focusWindow:existing];
        [self retileIfNeeded];
        [self refreshDock];
        return;
    }

    DMAppInfo *app = [[DMAppRegistry shared] appForId:appId];
    if (!app) return;
    CGSize cs = app.defaultSize;
    NSString *title = app.name;
    UIView *content = [[DMAppRegistry shared] makeContentForApp:app size:cs desktop:self];
    if (!content) return;
    if (app.builtin && ![app.appId isEqualToString:@"store"]) DMThemeApplyToView(content);

    CGFloat step = (CGFloat)(_cascade % 5) * 34.0;
    _cascade++;
    CGSize scr = self.bounds.size;
    CGFloat fw = MIN(cs.width, scr.width - 40);
    CGFloat fh = MIN(cs.height + [DMWindowView titleBarHeight], scr.height - kMenuH - 30);
    CGFloat fx = MAX(10, MIN(150 + step, scr.width - fw - 10));
    CGFloat fy = MAX(kMenuH + 6, MIN(90 + step, scr.height - fh - 10));
    CGRect f = CGRectMake(fx, fy, fw, fh);
    DMWindowView *w = [[DMWindowView alloc] initWithAppId:appId title:title frame:f content:content];
    [_windowLayer addSubview:w];
    [_windows addObject:w];
    [self focusWindow:w];
    [self retileIfNeeded];
    [self refreshDock];
}

- (void)focusWindow:(DMWindowView *)w {
    _focusedWindow = w;
    for (DMWindowView *x in _windows) x.active = (x == w);
    if (w) {
        [_windowLayer bringSubviewToFront:w];
        [_windows removeObject:w];
        [_windows addObject:w];
    }
    _appNameLabel.text = w ? w.title : @"Desktop";
    [self layoutMenu];
}

- (void)focusTopVisibleWindow {
    DMWindowView *top = nil;
    for (NSInteger i = (NSInteger)_windows.count - 1; i >= 0; i--) {
        DMWindowView *w = _windows[(NSUInteger)i];
        if (!w.hidden) { top = w; break; }
    }
    [self focusWindow:top];
}

- (void)closeWindow:(DMWindowView *)w {
    if ([w.contentView respondsToSelector:@selector(dm_appWillClose)]) [(id<DMAppContent>)w.contentView dm_appWillClose];
    if (_focusedInput && [(UIView *)_focusedInput isDescendantOfView:w]) [self resignInput];
    [w removeFromSuperview];
    [_windows removeObject:w];
    [self focusTopVisibleWindow];
    [self retileIfNeeded];
    [self refreshDock];
}

- (void)minimizeWindow:(DMWindowView *)w {
    if (_focusedInput && [(UIView *)_focusedInput isDescendantOfView:w]) [self resignInput];
    w.hidden = YES;
    [self focusTopVisibleWindow];
    [self retileIfNeeded];
}

- (void)toggleZoom:(DMWindowView *)w {
    CGSize sz = self.bounds.size;
    CGRect target;
    if (!w.zoomed) {
        w.restoreFrame = w.frame;
        target = CGRectMake(10, kMenuH + 6, sz.width - 20, sz.height - kMenuH - 6 - (kDockH + 24));
        w.zoomed = YES;
    } else {
        target = w.restoreFrame;
        w.zoomed = NO;
    }
    [UIView animateWithDuration:DMAnimDuration(0.22) animations:^{
        w.frame = target;
    }];
}

- (void)refreshDock {
    for (NSUInteger i = 0; i < _dockIds.count; i++) {
        _dockDots[i].hidden = ([self windowForApp:_dockIds[i]] == nil);
    }
}

#pragma mark - Dock hover

- (void)resetDockTransforms {
    for (UIImageView *iv in _dockIcons) iv.transform = CGAffineTransformIdentity;
}

- (void)updateHover {
    [self updateCtxHighlight];
    [self updateCursorShape];
    if (!_magnify || DMPerfMode() == 0) return;
    CGPoint lp = [_dock convertPoint:_cursor fromView:self];
    BOOL near = (lp.y > -30 && lp.y < kDockH + 10 && lp.x > -30 && lp.x < _dock.bounds.size.width + 30);
    if (!near && !_hoverWasNear) return;   // далеко от дока: ничего не пересчитываем
    _hoverWasNear = near;
    for (NSUInteger i = 0; i < _dockIcons.count; i++) {
        CGRect base = [_dockBaseFrames[i] CGRectValue];
        CGFloat s = 1.0;
        if (near) {
            CGFloat d = fabs(lp.x - CGRectGetMidX(base));
            s = 1.0 + 0.55 * MAX(0.0, 1.0 - d / 120.0);
        }
        CGFloat ty = -(kIconSize * (s - 1.0)) / 2.0;
        _dockIcons[i].transform = CGAffineTransformMake(s, 0, 0, s, 0, ty);
    }
}

- (NSInteger)dockIndexAtPoint:(CGPoint)p {
    CGPoint lp = [_dock convertPoint:p fromView:self];
    if (lp.y < -14 || lp.y > kDockH || lp.x < 0 || lp.x > _dock.bounds.size.width) return -1;
    for (NSUInteger i = 0; i < _dockBaseFrames.count; i++) {
        CGRect b = [_dockBaseFrames[i] CGRectValue];
        if (lp.x >= CGRectGetMinX(b) - kIconGap / 2 && lp.x <= CGRectGetMaxX(b) + kIconGap / 2) return (NSInteger)i;
    }
    return -1;
}

#pragma mark - Pointer

- (void)moveCursorBy:(CGPoint)d {
    CGSize sz = self.bounds.size;
    CGPoint old = _cursor;
    _cursor.x = MIN(MAX(_cursor.x + d.x, 0), sz.width - 1);
    _cursor.y = MIN(MAX(_cursor.y + d.y, 0), sz.height - 1);
    CGFloat dx = _cursor.x - old.x;
    CGFloat dy = _cursor.y - old.y;

    [self positionCursorView];

    if (_isDown && _downWindow) {
        if (_dragMode == DMDragMove) {
            CGRect f = _downWindow.frame;
            f.origin.x += dx;
            f.origin.y += dy;
            f.origin.y = MAX(f.origin.y, kMenuH);
            f.origin.y = MIN(f.origin.y, sz.height - 60);
            f.origin.x = MAX(f.origin.x, 80 - f.size.width);
            f.origin.x = MIN(f.origin.x, sz.width - 80);
            _downWindow.frame = f;
            [self updateSnapPreview];
        } else if (_dragMode == DMDragResize) {
            [self resizeWindow:_downWindow edges:_resizeEdges dx:dx dy:dy];
        }
    }
    [self updateHover];
}

// Изменение размера за край/угол: противоположная сторона остаётся на месте
- (void)resizeWindow:(DMWindowView *)w edges:(DMResizeEdge)e dx:(CGFloat)dx dy:(CGFloat)dy {
    static const CGFloat kMinW = 300, kMinH = 200;
    CGSize sz = self.bounds.size;
    CGRect f = w.frame;
    CGFloat left = CGRectGetMinX(f), right = CGRectGetMaxX(f);
    CGFloat top = CGRectGetMinY(f), bottom = CGRectGetMaxY(f);

    if (e & DMEdgeLeft)   left   = MIN(left + dx, right - kMinW);
    if (e & DMEdgeRight)  right  = MAX(right + dx, left + kMinW);
    if (e & DMEdgeTop)    top    = MIN(MAX(top + dy, kMenuH), bottom - kMinH);
    if (e & DMEdgeBottom) bottom = MAX(bottom + dy, top + kMinH);

    // нижний край не уходит далеко за экран
    bottom = MIN(bottom, sz.height + 400);

    w.frame = CGRectMake(left, top, right - left, bottom - top);
}

- (void)pointerDown {
    _isDown = YES;
    _downPoint = _cursor;
    _dragMode = DMDragNone;
    _downWindow = nil;
    if (_ctxMenu) { _downInCtx = YES; return; }
    _downInMenu = (_cursor.y < kMenuH);
    _downInDock = ([self dockIndexAtPoint:_cursor] >= 0);
    if (_downInMenu || _downInDock) return;
    if (_launchOpen) return;

    DMWindowView *w = [self windowAtPoint:_cursor];
    _downWindow = w;
    if (!w) return;

    [self focusWindow:w];
    DMWindowZone zone = [w zoneAtPoint:[w convertPoint:_cursor fromView:self]];
    if (zone == DMZoneTitle) {
        _dragMode = DMDragMove;
        if (DMPerfMode() == 2) {
            w.layer.shouldRasterize = YES;
            w.layer.rasterizationScale = 1.0;
        }
    }
    else if (zone == DMZoneResize) {
        _dragMode = DMDragResize;
        _resizeEdges = [w resizeEdgesAtPoint:[w convertPoint:_cursor fromView:self]];
    }
}

- (void)pointerUp {
    if (!_isDown) return;
    _isDown = NO;
    if (_downInCtx) {
        _downInCtx = NO;
        [self activateContextMenu];
        return;
    }
    if (_downWindow) _downWindow.layer.shouldRasterize = NO;

    CGFloat dist = hypotf(_cursor.x - _downPoint.x, _cursor.y - _downPoint.y);
    DMDragMode mode = _dragMode;
    _dragMode = DMDragNone;
    BOOL moved = dist > 6.0;

    if (moved) {
        _clickCount = 0;
        if (mode == DMDragMove && _downWindow) [self snapWindow:_downWindow];
        return;
    }
    if (mode == DMDragResize) return;

    NSTimeInterval now = CACurrentMediaTime();
    CGFloat dd = hypotf(_cursor.x - _lastClickPoint.x, _cursor.y - _lastClickPoint.y);
    if (now - _lastClickTime < 0.45 && dd < 12.0) _clickCount++; else _clickCount = 1;
    _lastClickTime = now;
    _lastClickPoint = _cursor;

    [self handleClickWithCount:_clickCount];
}

- (void)handleClickWithCount:(NSInteger)count {
    if (_downInMenu) {
        for (UILabel *l in _menuLabels) {
            if ([l.text isEqualToString:@"Window"] &&
                _cursor.x >= l.frame.origin.x - 8 && _cursor.x <= CGRectGetMaxX(l.frame) + 8) {
                [self showWindowMenuAtX:l.frame.origin.x - 8];
            }
        }
        return;
    }
    if (_downInDock) {
        NSInteger idx = [self dockIndexAtPoint:_cursor];
        if (idx >= 0) [self openApp:_dockIds[(NSUInteger)idx]];
        return;
    }

    if (_launchOpen) {
        NSInteger li = [self launchIndexAtPoint:_cursor];
        if (li >= 0) {
            NSString *aid = _launchIds[(NSUInteger)li];
            [self closeLaunchpad];
            [self openApp:aid];
        } else {
            [self closeLaunchpad];
        }
        return;
    }

    DMWindowView *w = _downWindow;
    if (!w) {
        // клик по обоям: снять фокус
        [self resignInput];
        [self focusWindow:nil];
        return;
    }

    DMWindowZone zone = [w zoneAtPoint:[w convertPoint:_cursor fromView:self]];
    switch (zone) {
        case DMZoneClose:    [self closeWindow:w]; break;
        case DMZoneMinimize: [self minimizeWindow:w]; break;
        case DMZoneZoom:     [self toggleZoom:w]; break;
        case DMZoneTitle:
            if (count >= 2) [self toggleZoom:w];
            break;
        case DMZoneContent:
            [self forwardClickToWindow:w count:count];
            break;
        default:
            break;
    }
}

- (void)forwardClickToWindow:(DMWindowView *)w count:(NSInteger)count {
    UIView *content = w.contentView;
    if (!content) return;
    CGPoint p = [content convertPoint:_cursor fromView:self];
    UIView *hit = [content hitTest:p withEvent:nil];
    if (!hit) hit = content;

    // 1. Вью, которые умеют принимать клик сами
    for (UIView *v = hit; v && v != w; v = v.superview) {
        if ([v respondsToSelector:@selector(dm_clickAtPoint:count:)]) {
            [(id<DMPointerTarget>)v dm_clickAtPoint:[v convertPoint:_cursor fromView:self] count:count];
            if ([v respondsToSelector:@selector(dm_wantsKeyInput)] && [(id<DMPointerTarget>)v dm_wantsKeyInput]) {
                [self focusInput:(UIView<UIKeyInput> *)v];
            } else {
                [self resignInput];
            }
            return;
        }
    }
    // 2. Поля ввода (UITextField тоже UIControl, поэтому проверяем раньше кнопок)
    for (UIView *v = hit; v && v != w; v = v.superview) {
        if ([v isKindOfClass:[UITextView class]] || [v isKindOfClass:[UITextField class]]) {
            [self focusInput:(UIView<UIKeyInput> *)v];
            return;
        }
    }
    // 3. Кнопки, переключатели и прочие UIControl
    for (UIView *v = hit; v && v != w; v = v.superview) {
        if ([v isKindOfClass:[UIControl class]]) {
            UIControl *c = (UIControl *)v;
            if (!c.enabled) return;
            if ([c isKindOfClass:[UISegmentedControl class]]) {
                UISegmentedControl *sg = (UISegmentedControl *)c;
                CGPoint lp = [sg convertPoint:_cursor fromView:self];
                NSInteger cnt = (NSInteger)sg.numberOfSegments;
                if (cnt > 0) {
                    NSInteger si = (NSInteger)floor(lp.x / (sg.bounds.size.width / cnt));
                    si = MAX(0, MIN(cnt - 1, si));
                    sg.selectedSegmentIndex = si;
                    [sg sendActionsForControlEvents:UIControlEventValueChanged];
                }
            } else if ([c isKindOfClass:[UISwitch class]]) {
                UISwitch *sw = (UISwitch *)c;
                [sw setOn:!sw.isOn animated:YES];
                [sw sendActionsForControlEvents:UIControlEventValueChanged];
            } else {
                [c sendActionsForControlEvents:UIControlEventTouchUpInside];
            }
            return;
        }
    }
    // 4. Пустое место
    [self resignInput];
}

#pragma mark - Snap

// Область рабочего стола для раскладки окон
- (CGRect)tileArea {
    CGSize sz = self.bounds.size;
    CGFloat top = kMenuH + 6;
    return CGRectMake(8, top, sz.width - 16, sz.height - top - (kDockH + 24));
}

// Куда прилипнет окно, если сейчас отпустить кнопку у текущей позиции курсора:
// углы экрана: четверть; левый/правый край: половина; верхний край: весь экран. CGRectZero, если не у края.
- (CGRect)snapRectForCursor:(BOOL *)maximize {
    *maximize = NO;
    CGSize sz = self.bounds.size;
    static const CGFloat kEdge = 10.0, kCorner = 130.0;
    CGRect area = [self tileArea];
    CGFloat halfW = (area.size.width - 8) / 2, halfH = (area.size.height - 8) / 2;
    CGFloat lx = area.origin.x, rx = area.origin.x + halfW + 8;
    CGFloat ty = area.origin.y, by = area.origin.y + halfH + 8;

    BOOL L = _cursor.x <= kEdge, R = _cursor.x >= sz.width - 1 - kEdge;
    BOOL T = _cursor.y <= kMenuH + kEdge, B = _cursor.y >= sz.height - 1 - kEdge;
    BOOL nearTop = _cursor.y <= kMenuH + kCorner, nearBottom = _cursor.y >= sz.height - kCorner;
    BOOL nearLeft = _cursor.x <= kCorner, nearRight = _cursor.x >= sz.width - kCorner;

    if ((L && nearTop) || (T && nearLeft))     return CGRectMake(lx, ty, halfW, halfH);
    if ((R && nearTop) || (T && nearRight))    return CGRectMake(rx, ty, halfW, halfH);
    if ((L && nearBottom) || (B && nearLeft))  return CGRectMake(lx, by, halfW, halfH);
    if ((R && nearBottom) || (B && nearRight)) return CGRectMake(rx, by, halfW, halfH);
    if (L) return CGRectMake(lx, ty, halfW, area.size.height);
    if (R) return CGRectMake(rx, ty, halfW, area.size.height);
    if (T) { *maximize = YES; return area; }
    return CGRectZero;
}

- (void)hideSnapPreview {
    _snapPreview.hidden = YES;
}

// Полупрозрачная подсказка, куда прилипнет окно
- (void)updateSnapPreview {
    BOOL mx = NO;
    CGRect r = (_isDown && _downWindow && _dragMode == DMDragMove) ? [self snapRectForCursor:&mx] : CGRectZero;
    if (CGRectIsEmpty(r)) { [self hideSnapPreview]; return; }

    UIColor *accent = DMThemeColor(DMThemeAccent);
    if (!_snapPreview) {
        _snapPreview = [[UIView alloc] initWithFrame:r];
        _snapPreview.userInteractionEnabled = NO;
        _snapPreview.layer.cornerRadius = 12;
        _snapPreview.layer.borderWidth = 2;
        if (_cursorView) [self insertSubview:_snapPreview belowSubview:_cursorView];
        else [self addSubview:_snapPreview];
        _snapPreview.hidden = YES;
    }
    _snapPreview.backgroundColor = [accent colorWithAlphaComponent:0.20];
    _snapPreview.layer.borderColor = [accent colorWithAlphaComponent:0.75].CGColor;
    if (_snapPreview.hidden) {
        _snapPreview.frame = r;
        _snapPreview.hidden = NO;
    } else if (!CGRectEqualToRect(_snapPreview.frame, r)) {
        [UIView animateWithDuration:0.12 animations:^{ _snapPreview.frame = r; }];
    }
}

// Поставить окно в область (с анимацией)
- (void)tileWindow:(DMWindowView *)w toRect:(CGRect)r {
    if (!w || CGRectIsEmpty(r)) return;
    w.hidden = NO;
    w.zoomed = NO;
    [UIView animateWithDuration:DMAnimDuration(0.20) animations:^{ w.frame = r; }];
}

// Прилипание окна при отпускании: четверть, половина или весь экран
- (void)snapWindow:(DMWindowView *)w {
    BOOL mx = NO;
    CGRect r = [self snapRectForCursor:&mx];
    [self hideSnapPreview];
    if (CGRectIsEmpty(r)) return;
    if (mx) { if (!w.zoomed) [self toggleZoom:w]; return; }
    [self tileWindow:w toRect:r];
}

// Включена ли автораскладка (Settings, Display, Window layout: Tiled)
- (void)retileIfNeeded {
    if ([[DMSettings shared] intForKey:@"tiling" default:0] == 1) [self tileAllWindows];
}

// Разложить все открытые окна, не перекрывая друг друга: 1 на весь экран, 2 рядом,
// 3 одно большое слева и два справа, дальше сетка
- (void)tileAllWindows {
    NSMutableArray<DMWindowView *> *vis = [NSMutableArray array];
    for (DMWindowView *w in _windows) if (!w.hidden) [vis addObject:w];
    NSUInteger n = vis.count;
    if (n == 0) return;
    CGRect area = [self tileArea];
    CGFloat gap = 8;

    if (n == 3) {
        CGFloat halfW = (area.size.width - gap) / 2, halfH = (area.size.height - gap) / 2;
        [self tileWindow:vis[0] toRect:CGRectMake(area.origin.x, area.origin.y, halfW, area.size.height)];
        [self tileWindow:vis[1] toRect:CGRectMake(area.origin.x + halfW + gap, area.origin.y, halfW, halfH)];
        [self tileWindow:vis[2] toRect:CGRectMake(area.origin.x + halfW + gap, area.origin.y + halfH + gap, halfW, halfH)];
        return;
    }

    NSUInteger cols = (NSUInteger)ceil(sqrt((double)n));
    if (n == 2) cols = 2;
    NSUInteger rows = (n + cols - 1) / cols;
    CGFloat cw = (area.size.width - gap * (cols - 1)) / cols;
    CGFloat ch = (area.size.height - gap * (rows - 1)) / rows;
    for (NSUInteger i = 0; i < n; i++) {
        NSUInteger row = i / cols, col = i % cols;
        NSUInteger inRow = (row == rows - 1) ? (n - row * cols) : cols;   // в последней строке окон может быть меньше
        CGFloat w = (inRow == cols) ? cw : (area.size.width - gap * (inRow - 1)) / inRow;
        CGFloat x = area.origin.x + col * (w + gap);
        CGFloat y = area.origin.y + row * (ch + gap);
        [self tileWindow:vis[i] toRect:CGRectMake(x, y, w, ch)];
    }
}

// Курсор: стрелка или курсор изменения размера, когда он над краем или углом окна
- (void)positionCursorView {
    CGSize s = _cursorView.image.size;
    CGPoint o = _cursor;
    if (_cursorKind >= 0) { o.x -= s.width / 2; o.y -= s.height / 2; }
    _cursorView.frame = CGRectMake(o.x, o.y, s.width, s.height);
}

- (NSInteger)cursorKindForEdges:(DMResizeEdge)e {
    BOOL l = e & DMEdgeLeft, r = e & DMEdgeRight, t = e & DMEdgeTop, b = e & DMEdgeBottom;
    if ((l || r) && (t || b)) return ((l && t) || (r && b)) ? 2 : 3;
    if (l || r) return 0;
    if (t || b) return 1;
    return -1;
}

- (void)updateCursorShape {
    NSInteger kind = -1;
    if (_isDown && _dragMode == DMDragResize) {
        kind = [self cursorKindForEdges:_resizeEdges];
    } else if (!_isDown && !_ctxMenu && !_launchOpen && _cursor.y >= kMenuH) {
        DMWindowView *w = [self windowAtPoint:_cursor];
        if (w && !w.zoomed) {
            CGPoint lp = [w convertPoint:_cursor fromView:self];
            if ([w zoneAtPoint:lp] == DMZoneResize) kind = [self cursorKindForEdges:[w resizeEdgesAtPoint:lp]];
        }
    }
    if (kind == _cursorKind) return;
    _cursorKind = kind;
    if (kind >= 0) {
        if (!_resizeCursors) {
            NSMutableArray *a = [NSMutableArray array];
            for (NSInteger i = 0; i < 4; i++) [a addObject:DMMakeResizeCursorImage(i, 1.3)];
            _resizeCursors = a;
        }
        _cursorView.image = _resizeCursors[(NSUInteger)kind];
    } else {
        _cursorView.image = _arrowImage;
    }
    [self positionCursorView];
}

#pragma mark - Меню текста (правая кнопка в поле ввода)

static NSString *DMSelectedText(UIView *v) {
    if ([v isKindOfClass:[UITextView class]]) {
        UITextView *tv = (UITextView *)v;
        NSRange r = tv.selectedRange;
        return (r.length > 0 && NSMaxRange(r) <= tv.text.length) ? [tv.text substringWithRange:r] : nil;
    }
    if ([v isKindOfClass:[UITextField class]]) {
        UITextField *tf = (UITextField *)v;
        UITextRange *r = tf.selectedTextRange;
        return (r && !r.isEmpty) ? [tf textInRange:r] : nil;
    }
    return nil;
}

static void DMSelectAllText(UIView *v) {
    if ([v isKindOfClass:[UITextView class]]) {
        UITextView *tv = (UITextView *)v;
        tv.selectedRange = NSMakeRange(0, tv.text.length);
    } else if ([v isKindOfClass:[UITextField class]]) {
        UITextField *tf = (UITextField *)v;
        tf.selectedTextRange = [tf textRangeFromPosition:tf.beginningOfDocument toPosition:tf.endOfDocument];
    }
}

// Поле ввода под курсором в окне (UITextField, UITextView или вью, принимающее ввод с клавиатуры)
- (UIView<UIKeyInput> *)textInputUnderCursorInWindow:(DMWindowView *)w {
    UIView *content = w.contentView;
    if (!content) return nil;
    UIView *hit = [content hitTest:[content convertPoint:_cursor fromView:self] withEvent:nil] ?: content;
    for (UIView *v = hit; v && v != w; v = v.superview) {
        if ([v isKindOfClass:[UITextView class]] || [v isKindOfClass:[UITextField class]]) return (UIView<UIKeyInput> *)v;
        if ([v conformsToProtocol:@protocol(UIKeyInput)] && [v respondsToSelector:@selector(dm_wantsKeyInput)] &&
            [(id<DMPointerTarget>)v dm_wantsKeyInput]) return (UIView<UIKeyInput> *)v;
    }
    return nil;
}

// Cut, Copy, Paste, Select All. Возвращает NO, если показывать нечего.
- (BOOL)showTextMenuForInput:(UIView<UIKeyInput> *)inp {
    if (_focusedInput != inp) [self focusInput:inp];   // уже в фокусе: выделение не сбрасываем

    NSString *selected = DMSelectedText(inp);
    NSString *clip = [UIPasteboard generalPasteboard].string;
    NSMutableArray *titles = [NSMutableArray array];
    NSMutableArray *actions = [NSMutableArray array];
    __weak UIView<UIKeyInput> *wi = inp;

    if (selected.length) {
        [titles addObject:@"Cut"];
        [actions addObject:[^{
            UIView<UIKeyInput> *i = wi;
            if (!i) return;
            [UIPasteboard generalPasteboard].string = DMSelectedText(i);
            [i deleteBackward];   // при выделении удаляет выделенное
        } copy]];
        [titles addObject:@"Copy"];
        [actions addObject:[^{
            UIView<UIKeyInput> *i = wi;
            NSString *t = i ? DMSelectedText(i) : nil;
            if (t.length) [UIPasteboard generalPasteboard].string = t;
        } copy]];
    }
    if (clip.length) {
        [titles addObject:@"Paste"];
        [actions addObject:[^{
            NSString *c = [UIPasteboard generalPasteboard].string;
            UIView<UIKeyInput> *i = wi;
            if (i && c.length) [i insertText:c];
        } copy]];
    }
    if ([inp hasText]) {
        [titles addObject:@"Select All"];
        [actions addObject:[^{ UIView<UIKeyInput> *i = wi; if (i) DMSelectAllText(i); } copy]];
    }
    if (titles.count == 0) return NO;
    [self showContextMenuWithTitles:titles actions:actions];
    return YES;
}

#pragma mark - Context menu (правая кнопка)

- (void)dismissContextMenu {
    [_ctxMenu removeFromSuperview];
    _ctxMenu = nil;
    _ctxHighlight = nil;
    _ctxRows = nil;
    _ctxActions = nil;
    _downInCtx = NO;
}

- (void)showContextMenuWithTitles:(NSArray<NSString *> *)titles actions:(NSArray *)actions {
    [self showContextMenuWithTitles:titles actions:actions atPoint:_cursor];
}

// Меню окна из строки меню («Window»): раскладка окон
- (void)showWindowMenuAtX:(CGFloat)x {
    [self dismissContextMenu];
    NSMutableArray *titles = [NSMutableArray array];
    NSMutableArray *actions = [NSMutableArray array];
    __weak DMDesktopView *ws = self;
    __weak DMWindowView *fw = (_focusedWindow && !_focusedWindow.hidden) ? _focusedWindow : nil;
    CGRect area = [self tileArea];
    CGFloat halfW = (area.size.width - 8) / 2;

    if (fw) {
        [titles addObject:@"Left Half"];
        [actions addObject:[^{ [ws tileWindow:fw toRect:CGRectMake(area.origin.x, area.origin.y, halfW, area.size.height)]; } copy]];
        [titles addObject:@"Right Half"];
        [actions addObject:[^{ [ws tileWindow:fw toRect:CGRectMake(area.origin.x + halfW + 8, area.origin.y, halfW, area.size.height)]; } copy]];
        [titles addObject:@"Fill Screen"];
        [actions addObject:[^{ if (fw && !fw.zoomed) [ws toggleZoom:fw]; } copy]];
    }
    [titles addObject:@"Tile All Windows"];
    [actions addObject:[^{ [ws tileAllWindows]; } copy]];
    if (_partner && fw) {
        [titles addObject:@"Move to Other Screen"];
        [actions addObject:[^{ [ws sendFocusedWindowToPartner]; } copy]];
    }
    [self showContextMenuWithTitles:titles actions:actions atPoint:CGPointMake(MAX(x, 4), kMenuH)];
}

- (void)showContextMenuWithTitles:(NSArray<NSString *> *)titles actions:(NSArray *)actions atPoint:(CGPoint)at {
    const CGFloat rowH = 34, menuW = 190, pad = 6;
    CGSize sz = self.bounds.size;
    CGFloat menuH = pad * 2 + rowH * titles.count;
    CGFloat x = MIN(at.x, sz.width - menuW - 4);
    CGFloat y = MIN(at.y, sz.height - menuH - 4);

    UIView *m = [[UIView alloc] initWithFrame:CGRectMake(x, y, menuW, menuH)];
    m.backgroundColor = [UIColor colorWithWhite:0.14 alpha:0.94];
    m.layer.cornerRadius = 9;
    m.layer.borderWidth = 1;
    m.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.18].CGColor;
    m.userInteractionEnabled = NO;

    UIView *hl = [[UIView alloc] initWithFrame:CGRectMake(pad, pad, menuW - 2 * pad, rowH)];
    hl.backgroundColor = [UIColor colorWithRed:0.25 green:0.50 blue:0.95 alpha:1];
    hl.layer.cornerRadius = 5;
    hl.hidden = YES;
    [m addSubview:hl];

    NSMutableArray *rows = [NSMutableArray array];
    for (NSUInteger i = 0; i < titles.count; i++) {
        CGRect r = CGRectMake(pad, pad + i * rowH, menuW - 2 * pad, rowH);
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectInset(r, 10, 0)];
        l.text = titles[i];
        l.textColor = [UIColor whiteColor];
        l.font = [UIFont systemFontOfSize:15];
        [m addSubview:l];
        [rows addObject:[NSValue valueWithCGRect:CGRectOffset(r, x, y)]];
    }

    if (_cursorView) [self insertSubview:m belowSubview:_cursorView];
    else [self addSubview:m];
    _ctxMenu = m;
    _ctxHighlight = hl;
    _ctxRows = rows;
    _ctxActions = actions;
    [self updateCtxHighlight];
}

- (NSInteger)ctxRowAtPoint:(CGPoint)p {
    for (NSUInteger i = 0; i < _ctxRows.count; i++) {
        if (CGRectContainsPoint([_ctxRows[i] CGRectValue], p)) return (NSInteger)i;
    }
    return -1;
}

- (void)updateCtxHighlight {
    if (!_ctxMenu) return;
    NSInteger i = [self ctxRowAtPoint:_cursor];
    if (i < 0) { _ctxHighlight.hidden = YES; return; }
    CGRect r = [_ctxRows[(NSUInteger)i] CGRectValue];
    _ctxHighlight.frame = [_ctxMenu convertRect:r fromView:self];
    _ctxHighlight.hidden = NO;
}

- (void)activateContextMenu {
    NSInteger i = [self ctxRowAtPoint:_cursor];
    NSArray *actions = _ctxActions;
    [self dismissContextMenu];
    if (i >= 0 && (NSUInteger)i < actions.count) {
        void (^act)(void) = actions[(NSUInteger)i];
        act();
    }
}

- (void)secondaryClick {
    if (_launchOpen || _cursor.y < kMenuH) return;
    [self dismissContextMenu];

    NSMutableArray *titles = [NSMutableArray array];
    NSMutableArray *actions = [NSMutableArray array];
    __weak DMDesktopView *ws = self;

    NSInteger di = [self dockIndexAtPoint:_cursor];
    DMWindowView *w = [self windowAtPoint:_cursor];

    if (di >= 0) {
        NSString *aid = _dockIds[(NSUInteger)di];
        DMWindowView *aw = [self windowForApp:aid];
        [titles addObject:@"Open"];
        [actions addObject:[^{ [ws openApp:aid]; } copy]];
        if (aw) {
            [titles addObject:@"Close"];
            [actions addObject:[^{ [ws closeWindow:aw]; } copy]];
        }
    } else if (w) {
        [self focusWindow:w];
        UIView<UIKeyInput> *tin = [self textInputUnderCursorInWindow:w];
        if (tin && [self showTextMenuForInput:tin]) return;
        [titles addObject:@"Close"];
        [actions addObject:[^{ [ws closeWindow:w]; } copy]];
        [titles addObject:@"Minimize"];
        [actions addObject:[^{ [ws minimizeWindow:w]; } copy]];
        [titles addObject:(w.zoomed ? @"Restore" : @"Zoom")];
        [actions addObject:[^{ [ws toggleZoom:w]; } copy]];
        CGRect area = [self tileArea];
        CGFloat halfW = (area.size.width - 8) / 2;
        [titles addObject:@"Left Half"];
        [actions addObject:[^{ [ws tileWindow:w toRect:CGRectMake(area.origin.x, area.origin.y, halfW, area.size.height)]; } copy]];
        [titles addObject:@"Right Half"];
        [actions addObject:[^{ [ws tileWindow:w toRect:CGRectMake(area.origin.x + halfW + 8, area.origin.y, halfW, area.size.height)]; } copy]];
    } else {
        [titles addObject:@"Launchpad"];
        [actions addObject:[^{ [ws openLaunchpad]; } copy]];
        [titles addObject:@"Tile Windows"];
        [actions addObject:[^{ [ws tileAllWindows]; } copy]];
        [titles addObject:@"Settings"];
        [actions addObject:[^{ [ws openApp:@"settings"]; } copy]];
    }
    [self showContextMenuWithTitles:titles actions:actions];
}

- (void)scrollBy:(CGPoint)d {
    if (_launchOpen) return;
    DMWindowView *w = [self windowAtPoint:_cursor];
    if (!w || !w.contentView) return;
    CGPoint p = [w.contentView convertPoint:_cursor fromView:self];
    UIView *hit = [w.contentView hitTest:p withEvent:nil];
    for (UIView *v = hit; v && v != w; v = v.superview) {
        if ([v isKindOfClass:[UIScrollView class]]) {
            UIScrollView *sv = (UIScrollView *)v;
            CGPoint o = sv.contentOffset;
            o.y -= d.y * 1.6;
            o.x -= d.x * 1.6;
            CGFloat minY = -sv.contentInset.top;
            CGFloat maxY = MAX(minY, sv.contentSize.height + sv.contentInset.bottom - sv.bounds.size.height);
            o.y = MIN(MAX(o.y, minY), maxY);
            CGFloat minX = -sv.contentInset.left;
            CGFloat maxX = MAX(minX, sv.contentSize.width + sv.contentInset.right - sv.bounds.size.width);
            o.x = MIN(MAX(o.x, minX), maxX);
            [sv setContentOffset:o animated:NO];
            return;
        }
    }
}

#pragma mark - Keyboard input

- (void)focusInput:(UIView<UIKeyInput> *)input {
    if (_focusedInput && _focusedInput != input) [(UIResponder *)_focusedInput resignFirstResponder];
    _focusedInput = input;

    if (!_previousKeyWindow) {
        UIWindow *kw = [UIApplication sharedApplication].keyWindow;
        if (kw != self.hostWindow) _previousKeyWindow = kw;
    }
    // Чтобы Bluetooth-клавиатура попадала в наше поле, окно стола должно быть ключевым
    if (self.hostWindow) {
        if ([self.hostWindow respondsToSelector:@selector(setAllowKey:)]) [self.hostWindow setValue:@YES forKey:@"allowKey"];
        [self.hostWindow makeKeyWindow];
    }
    [input becomeFirstResponder];

    if ([input isKindOfClass:[UITextView class]]) {
        UITextView *tv = (UITextView *)input;
        UITextPosition *pos = [tv closestPositionToPoint:[tv convertPoint:_cursor fromView:self]];
        if (pos) tv.selectedTextRange = [tv textRangeFromPosition:pos toPosition:pos];
    }
}

- (void)resignInput {
    if (_focusedInput) [(UIResponder *)_focusedInput resignFirstResponder];
    _focusedInput = nil;
    if ([self.hostWindow respondsToSelector:@selector(setAllowKey:)]) [self.hostWindow setValue:@NO forKey:@"allowKey"];
    if (_previousKeyWindow) {
        [_previousKeyWindow makeKeyWindow];
        _previousKeyWindow = nil;
    }
}

- (BOOL)hasInputFocus {
    return _focusedInput != nil;
}

#pragma mark - Two displays

- (void)detachWindow:(DMWindowView *)w {
    if (_focusedInput && [(UIView *)_focusedInput isDescendantOfView:w]) [self resignInput];
    [w removeFromSuperview];
    [_windows removeObject:w];
    [self focusTopVisibleWindow];
    [self refreshDock];
}

- (void)adoptWindow:(DMWindowView *)w {
    CGSize sz = self.bounds.size;
    CGRect f = w.frame;
    f.size.width = MIN(f.size.width, sz.width - 20);
    f.size.height = MIN(f.size.height, sz.height - kMenuH - 20);
    f.origin = CGPointMake(MAX(10, (sz.width - f.size.width) / 2),
                           kMenuH + 14 + (CGFloat)(_cascade % 5) * 30.0);
    _cascade++;
    w.zoomed = NO;
    w.hidden = NO;
    [_windowLayer addSubview:w];
    w.frame = f;
    [_windows addObject:w];
    [self focusWindow:w];
    [self refreshDock];
}

- (void)moveAllWindowsToPartner {
    DMDesktopView *other = _partner;
    if (!other) return;
    for (DMWindowView *w in [_windows copy]) {
        [self detachWindow:w];
        [other adoptWindow:w];
    }
}

// Меню Window: переносит активное окно на другой экран
- (void)sendFocusedWindowToPartner {
    DMDesktopView *other = _partner;
    DMWindowView *w = _focusedWindow;
    if (!other || !w) return;
    [self detachWindow:w];
    [other adoptWindow:w];
}

#pragma mark - Direct touch (экран самого устройства)

- (void)setDirectTouch:(BOOL)on {
    _directTouch = on;
    _cursorView.hidden = on;
}

- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
    if (_directTouch) return [self pointInside:p withEvent:e] ? self : nil;
    return [super hitTest:p withEvent:e];
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!_directTouch || _touchActive) return;
    UITouch *t = [touches anyObject];
    CGPoint p = [t locationInView:self];
    _activeTouch = t;
    _touchActive = YES;
    _touchLast = p;
    [self moveCursorBy:CGPointMake(p.x - _cursor.x, p.y - _cursor.y)];
    [self pointerDown];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!_directTouch || !_touchActive || ![touches containsObject:_activeTouch]) return;
    CGPoint p = [_activeTouch locationInView:self];
    CGPoint d = CGPointMake(p.x - _touchLast.x, p.y - _touchLast.y);
    _touchLast = p;
    [self moveCursorBy:d];
    // Тянем палец внутри содержимого окна: прокрутка
    if (_dragMode == DMDragNone && _downWindow && !_downInDock && !_downInMenu && !_launchOpen) {
        [self scrollBy:CGPointMake(d.x / 1.6, d.y / 1.6)];
    }
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!_directTouch || !_touchActive || ![touches containsObject:_activeTouch]) return;
    _touchActive = NO;
    _activeTouch = nil;
    [self pointerUp];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self touchesEnded:touches withEvent:event];
}

- (void)releaseInput {
    [self resignInput];
}

- (void)typeText:(NSString *)text {
    if (_focusedInput && text.length) [_focusedInput insertText:text];
}

- (void)deleteBackward {
    if (_focusedInput) [_focusedInput deleteBackward];
}

- (void)pressReturn {
    if (!_focusedInput) return;
    if ([(id)_focusedInput respondsToSelector:@selector(pressEnter)]) {
        [(id)_focusedInput performSelector:@selector(pressEnter)];
    } else if ([(id)_focusedInput isKindOfClass:[UITextField class]]) {
        [(UIControl *)_focusedInput sendActionsForControlEvents:UIControlEventEditingDidEndOnExit];
    } else {
        [_focusedInput insertText:@"\n"];
    }
}

@end
