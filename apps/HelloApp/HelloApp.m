#import <UIKit/UIKit.h>

// Пример приложения для DesktopMode: счётчик кликов, кнопка и поддержка светлой/тёмной темы.
// Подробнее: docs/DEVELOPING.md

// Функции и константа хоста (DesktopMode). Помечены weak_import: если пакет попадёт на старую версию
// DesktopMode без темы, он продолжит работать со светлым оформлением.
extern BOOL DMThemeIsDark(void) __attribute__((weak_import));
extern NSString *const DMThemeDidChangeNotification __attribute__((weak_import));

@interface HelloAppView : UIView
@end

@implementation HelloAppView {
    UILabel *_label;
    UIButton *_reset;
    NSInteger _clicks;
}

- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        _label = [[UILabel alloc] init];
        _label.textAlignment = NSTextAlignmentCenter;
        _label.numberOfLines = 0;
        _label.font = [UIFont systemFontOfSize:20];
        [self addSubview:_label];

        // Обычная UIButton работает: клик курсора превращается в UIControlEventTouchUpInside
        _reset = [UIButton buttonWithType:UIButtonTypeCustom];
        _reset.backgroundColor = [UIColor colorWithRed:0.04 green:0.45 blue:0.98 alpha:1];
        _reset.layer.cornerRadius = 8;
        _reset.titleLabel.font = [UIFont boldSystemFontOfSize:14];
        [_reset setTitle:@"Reset" forState:UIControlStateNormal];
        [_reset addTarget:self action:@selector(resetTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_reset];

        if (&DMThemeDidChangeNotification) {
            [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme)
                                                         name:DMThemeDidChangeNotification object:nil];
        }
        [self applyTheme];
        [self refresh];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme {
    BOOL dark = (DMThemeIsDark != NULL) && DMThemeIsDark();
    self.backgroundColor = dark ? [UIColor colorWithWhite:0.17 alpha:1] : [UIColor colorWithWhite:0.98 alpha:1];
    _label.textColor = dark ? [UIColor colorWithWhite:0.95 alpha:1] : [UIColor colorWithWhite:0.10 alpha:1];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    _label.frame = CGRectMake(20, 20, w - 40, h - 100);
    _reset.frame = CGRectMake((w - 110) / 2, h - 62, 110, 34);
}

- (void)refresh {
    _label.text = [NSString stringWithFormat:@"Hello from a .dmapp package\n\nClicks: %ld\n(click anywhere)", (long)_clicks];
}

- (void)resetTapped {
    _clicks = 0;
    [self refresh];
}

// Клик курсора по этому вью (протокол DMPointerTarget; точка в координатах вью)
- (void)dm_clickAtPoint:(CGPoint)p count:(NSInteger)count {
    if (CGRectContainsPoint(_reset.frame, p)) return;   // кнопку обработает UIControl
    _clicks++;
    [self refresh];
}

- (void)dm_appWillClose {
    NSLog(@"HelloApp: window closing after %ld clicks", (long)_clicks);
}

@end
