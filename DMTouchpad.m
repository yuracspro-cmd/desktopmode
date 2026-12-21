#import "DMUtil.h"
#import "DMTouchpad.h"
#import "DMSettings.h"
#import "DMLog.h"

#pragma mark - Keyboard view

@protocol DMKeyboardDelegate <NSObject>
- (void)keyboardTypeText:(NSString *)text;
- (void)keyboardDelete;
- (void)keyboardReturn;
@end

typedef NS_ENUM(NSInteger, DMKbLayout) {
    DMKbEN = 0,
    DMKbRU = 1,
    DMKbNUM = 2
};

enum {
    kTagLetter = 0,
    kTagShift = 1001,
    kTagDelete = 1002,
    kTagLayout = 1003,
    kTagLang = 1004,
    kTagSpace = 1005,
    kTagReturn = 1006
};

@interface DMKeyboardView : UIView
@property (nonatomic, weak) id<DMKeyboardDelegate> delegate;
+ (CGFloat)preferredHeight;
@end

@implementation DMKeyboardView {
    DMKbLayout _layout;
    DMKbLayout _lastLetters;
    BOOL _shift;
    NSMutableArray<UIButton *> *_letterButtons;
    NSMutableArray<NSString *> *_letterBase;
    UIButton *_shiftButton;
    NSTimer *_repeat;
    NSInteger _repeatTicks;
}

+ (CGFloat)preferredHeight {
    return 4 * 42 + 3 * 8 + 16;
}

- (instancetype)initWithFrame:(CGRect)f {
    self = [super initWithFrame:f];
    if (!self) return nil;
    self.backgroundColor = [UIColor colorWithWhite:0.82 alpha:1];
    _layout = DMKbEN;
    _lastLetters = DMKbEN;
    [self rebuild];
    return self;
}

- (void)dealloc {
    [_repeat invalidate];
}

- (NSArray<NSString *> *)rowsForLayout {
    switch (_layout) {
        case DMKbRU:  return @[ @"йцукенгшщзхъ", @"фывапролджэ", @"ячсмитьбю" ];
        case DMKbNUM: return @[ @"1234567890", @"-/:;()$&@\"", @".,?!'" ];
        default:      return @[ @"qwertyuiop", @"asdfghjkl", @"zxcvbnm" ];
    }
}

- (UIButton *)keyWithTitle:(NSString *)t frame:(CGRect)f tag:(NSInteger)tag special:(BOOL)special {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = f;
    b.tag = tag;
    [b setTitle:t forState:UIControlStateNormal];
    [b setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:special ? 15 : 21];
    b.backgroundColor = special ? [UIColor colorWithRed:0.67 green:0.70 blue:0.74 alpha:1]
                                : [UIColor colorWithWhite:0.98 alpha:1];
    b.layer.cornerRadius = 6;
    b.layer.shadowColor = [UIColor blackColor].CGColor;
    b.layer.shadowOpacity = 0.25;
    b.layer.shadowRadius = 0;
    b.layer.shadowOffset = CGSizeMake(0, 1);
    b.showsTouchWhenHighlighted = YES;
    [b addTarget:self action:@selector(keyDown:) forControlEvents:UIControlEventTouchDown];
    if (tag == kTagDelete) {
        [b addTarget:self action:@selector(stopRepeat)
    forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    }
    [self addSubview:b];
    return b;
}

- (void)rebuild {
    for (UIView *v in [self.subviews copy]) [v removeFromSuperview];
    _letterButtons = [NSMutableArray array];
    _letterBase = [NSMutableArray array];
    _shiftButton = nil;

    NSArray<NSString *> *rows = [self rowsForLayout];
    CGFloat W = self.bounds.size.width;
    CGFloat margin = 3, gap = 4, rowH = 42, vgap = 8, top = 8;

    NSUInteger maxCount = 0;
    for (NSString *r in rows) maxCount = MAX(maxCount, r.length);
    CGFloat keyW = (W - 2 * margin - (maxCount - 1) * gap) / maxCount;
    CGFloat avail = W - 2 * margin;

    for (NSUInteger ri = 0; ri < rows.count; ri++) {
        NSString *row = rows[ri];
        NSUInteger n = row.length;
        CGFloat y = top + ri * (rowH + vgap);
        CGFloat block = n * keyW + (n - 1) * gap;
        BOOL lastRow = (ri == 2);
        CGFloat x;
        CGFloat special = 0;

        if (lastRow) {
            BOOL hasShift = (_layout != DMKbNUM);
            if (hasShift) {
                special = (avail - block - 2 * gap) / 2;
                special = MIN(special, keyW * 1.8);
                CGFloat total = block + 2 * special + 2 * gap;
                x = margin + (avail - total) / 2;
                _shiftButton = [self keyWithTitle:@"⇧" frame:CGRectMake(x, y, special, rowH) tag:kTagShift special:YES];
                _shiftButton.backgroundColor = _shift ? [UIColor whiteColor] : [UIColor colorWithRed:0.67 green:0.70 blue:0.74 alpha:1];
                x += special + gap;
            } else {
                special = MIN(keyW * 1.8, avail - block - gap);
                CGFloat total = block + special + gap;
                x = margin + (avail - total) / 2;
            }
        } else {
            x = margin + (avail - block) / 2;
        }

        for (NSUInteger i = 0; i < n; i++) {
            NSString *ch = [row substringWithRange:NSMakeRange(i, 1)];
            UIButton *b = [self keyWithTitle:ch frame:CGRectMake(x, y, keyW, rowH) tag:kTagLetter special:NO];
            [_letterButtons addObject:b];
            [_letterBase addObject:ch];
            x += keyW + gap;
        }

        if (lastRow) {
            [self keyWithTitle:@"⌫" frame:CGRectMake(x, y, special, rowH) tag:kTagDelete special:YES];
        }
    }

    // нижний ряд
    CGFloat y = top + 3 * (rowH + vgap);
    CGFloat x = margin;
    CGFloat w1 = 52, w2 = 44, wRet = 76;
    [self keyWithTitle:(_layout == DMKbNUM ? @"abc" : @"123") frame:CGRectMake(x, y, w1, rowH) tag:kTagLayout special:YES];
    x += w1 + gap;
    if (_layout != DMKbNUM) {
        NSString *next = (_layout == DMKbEN) ? @"RU" : @"EN";
        [self keyWithTitle:next frame:CGRectMake(x, y, w2, rowH) tag:kTagLang special:YES];
        x += w2 + gap;
    }
    CGFloat spaceW = W - margin - wRet - gap - x;
    [self keyWithTitle:@"space" frame:CGRectMake(x, y, spaceW, rowH) tag:kTagSpace special:NO];
    x += spaceW + gap;
    UIButton *ret = [self keyWithTitle:@"return" frame:CGRectMake(x, y, wRet, rowH) tag:kTagReturn special:YES];
    ret.backgroundColor = [UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:1];
    [ret setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];

    [self applyShift];
}

- (void)applyShift {
    for (NSUInteger i = 0; i < _letterButtons.count; i++) {
        NSString *base = _letterBase[i];
        BOOL up = _shift && _layout != DMKbNUM;
        [_letterButtons[i] setTitle:(up ? [base uppercaseString] : base) forState:UIControlStateNormal];
    }
    _shiftButton.backgroundColor = _shift ? [UIColor whiteColor] : [UIColor colorWithRed:0.67 green:0.70 blue:0.74 alpha:1];
}

- (void)keyDown:(UIButton *)b {
    switch (b.tag) {
        case kTagLetter:
            [self.delegate keyboardTypeText:b.currentTitle];
            if (_shift) { _shift = NO; [self applyShift]; }
            break;
        case kTagShift:
            _shift = !_shift;
            [self applyShift];
            break;
        case kTagDelete:
            [self.delegate keyboardDelete];
            [self startRepeat];
            break;
        case kTagLayout:
            if (_layout == DMKbNUM) _layout = _lastLetters;
            else { _lastLetters = _layout; _layout = DMKbNUM; }
            _shift = NO;
            [self rebuild];
            break;
        case kTagLang:
            _layout = (_layout == DMKbEN) ? DMKbRU : DMKbEN;
            _lastLetters = _layout;
            _shift = NO;
            [self rebuild];
            break;
        case kTagSpace:
            [self.delegate keyboardTypeText:@" "];
            break;
        case kTagReturn:
            [self.delegate keyboardReturn];
            break;
        default:
            break;
    }
}

- (void)startRepeat {
    [_repeat invalidate];
    _repeatTicks = 0;
    __weak DMKeyboardView *weakSelf = self;
    _repeat = DMTimer(0.07, YES, ^(NSTimer *t) {
        DMKeyboardView *s = weakSelf;
        if (!s) { [t invalidate]; return; }
        s->_repeatTicks++;
        if (s->_repeatTicks > 6) [s.delegate keyboardDelete];
    });
}

- (void)stopRepeat {
    [_repeat invalidate];
    _repeat = nil;
}

@end

#pragma mark - Touchpad view

@protocol DMTouchpadViewDelegate <NSObject>
- (void)padMove:(CGPoint)d;
- (void)padDown;
- (void)padUp;
- (void)padScroll:(CGPoint)d;
- (void)padSecondaryClick;
@end

@interface DMTouchpadView : UIView
@property (nonatomic, weak) id<DMTouchpadViewDelegate> delegate;
@end

@implementation DMTouchpadView {
    CGPoint _last;
    CGPoint _lastCentroid;
    NSTimeInterval _start;
    NSTimeInterval _twoStart;
    CGFloat _total;
    BOOL _dragging;
    BOOL _scrolling;
    BOOL _twoMoved;
    CGFloat _twoTotal;
    NSTimer *_hold;
}

- (instancetype)initWithFrame:(CGRect)f {
    self = [super initWithFrame:f];
    if (!self) return nil;
    self.multipleTouchEnabled = YES;
    self.backgroundColor = [UIColor colorWithRed:0.13 green:0.14 blue:0.19 alpha:1];
    self.layer.cornerRadius = 18;
    self.layer.borderWidth = 1;
    self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.12].CGColor;
    return self;
}

- (void)dealloc {
    [_hold invalidate];
}

- (NSArray<UITouch *> *)activeTouches:(UIEvent *)e {
    NSMutableArray *a = [NSMutableArray array];
    for (UITouch *t in [e touchesForView:self]) {
        if (t.phase != UITouchPhaseEnded && t.phase != UITouchPhaseCancelled) [a addObject:t];
    }
    return a;
}

- (CGPoint)centroidOf:(NSArray<UITouch *> *)ts {
    CGFloat x = 0, y = 0;
    for (UITouch *t in ts) {
        CGPoint p = [t locationInView:self];
        x += p.x;
        y += p.y;
    }
    NSUInteger n = MAX((NSUInteger)1, ts.count);
    return CGPointMake(x / n, y / n);
}

- (void)cancelHold {
    [_hold invalidate];
    _hold = nil;
}

- (void)startHold {
    [self cancelHold];
    __weak DMTouchpadView *weakSelf = self;
    _hold = DMTimer(0.32, NO, ^(NSTimer *t) {
        DMTouchpadView *s = weakSelf;
        if (!s) return;
        s->_hold = nil;
        if (s->_total <= 5.0 && !s->_scrolling && !s->_dragging) {
            s->_dragging = YES;
            [s.delegate padDown];
        }
    });
}

- (void)resetState {
    [self cancelHold];
    _dragging = NO;
    _scrolling = NO;
    _twoMoved = NO;
    _twoTotal = 0;
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    NSArray<UITouch *> *act = [self activeTouches:event];
    if (act.count == 1 && !_scrolling) {
        _last = [act[0] locationInView:self];
        _start = event.timestamp;
        _total = 0;
        _dragging = NO;
        [self startHold];
    } else if (act.count >= 2) {
        [self cancelHold];
        if (_dragging) {
            _dragging = NO;
            [self.delegate padUp];
        }
        if (!_scrolling) {
            _scrolling = YES;
            _twoMoved = NO;
            _twoTotal = 0;
            _twoStart = event.timestamp;
        }
        _lastCentroid = [self centroidOf:act];
    }
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    NSArray<UITouch *> *act = [self activeTouches:event];

    if (_scrolling) {
        if (act.count >= 2) {
            CGPoint c = [self centroidOf:act];
            CGPoint d = CGPointMake(c.x - _lastCentroid.x, c.y - _lastCentroid.y);
            _lastCentroid = c;
            _twoTotal += hypotf(d.x, d.y);
            if (_twoTotal > 5.0) _twoMoved = YES;
            [self.delegate padScroll:CGPointMake(d.x * 3.0, d.y * 3.0)];
        }
        return;
    }

    if (act.count == 1) {
        CGPoint p = [act[0] locationInView:self];
        CGPoint d = CGPointMake(p.x - _last.x, p.y - _last.y);
        _last = p;
        CGFloat speed = hypotf(d.x, d.y);
        _total += speed;
        if (!_dragging && _total > 5.0) [self cancelHold];
        if (_total > 2.0) {
            // Телефон маленький, монитор большой: чем быстрее палец, тем сильнее усиление
            CGFloat gain = 3.2 + MIN(speed, 24.0) / 24.0 * 5.0;
            NSInteger sp = [[DMSettings shared] intForKey:@"padSpeed" default:1];
            gain *= (sp == 0 ? 0.6 : (sp == 2 ? 1.5 : 1.0));
            [self.delegate padMove:CGPointMake(d.x * gain, d.y * gain)];
        }
    }
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    NSArray<UITouch *> *act = [self activeTouches:event];

    if (_scrolling) {
        if (act.count == 0) {
            if (!_twoMoved && (event.timestamp - _twoStart) < 0.35) [self.delegate padSecondaryClick];
            [self resetState];
        }
        return;
    }

    if (act.count == 0) {
        [self cancelHold];
        if (_dragging) {
            _dragging = NO;
            [self.delegate padUp];
        } else if (_total < 6.0 && (event.timestamp - _start) < 0.30) {
            [self.delegate padDown];
            [self.delegate padUp];
        }
        [self resetState];
    }
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_dragging) [self.delegate padUp];
    [self resetState];
}

@end

#pragma mark - Controller

@interface DMTouchpadController () <DMTouchpadViewDelegate, DMKeyboardDelegate>
@property (nonatomic, strong) UIWindow *handleWindow;
@property (nonatomic, strong) UIView *handlePill;
@property (nonatomic, strong) UIView *popup;
@property (nonatomic, strong) UIButton *popupPad;
@property (nonatomic, strong) UIButton *popupSecond;
@property (nonatomic, strong) UIWindow *padWindow;
@property (nonatomic, strong) UIView *padRoot;
@property (nonatomic, strong) DMTouchpadView *padView;
@property (nonatomic, strong) UILabel *hintLabel;
@property (nonatomic, strong) DMKeyboardView *keyboard;
@property (nonatomic, assign) BOOL keyboardShown;

// Режим "второй экран": рабочий стол на экране самого устройства, управление пальцем
@property (nonatomic, strong) UIWindow *secondWindow;
@property (nonatomic, strong) DMDesktopView *secondDesktop;
@property (nonatomic, strong) UIView *secondRoot;
@property (nonatomic, strong) DMKeyboardView *secondKeyboard;
@property (nonatomic, strong) UIButton *secondKbButton;
@property (nonatomic, strong) UIButton *secondExitButton;
@property (nonatomic, assign) BOOL secondKeyboardShown;
@property (nonatomic, assign) BOOL secondActive;
@end

@implementation DMTouchpadController

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    __weak DMTouchpadController *ws = self;
    [[NSNotificationCenter defaultCenter] addObserverForName:@"DMSettingChanged" object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *n) {
        if ([n.userInfo[@"key"] isEqualToString:@"secondFlip"]) [ws layoutSecond];
    }];
    return self;
}

+ (instancetype)shared {
    static DMTouchpadController *c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ c = [[DMTouchpadController alloc] init]; });
    return c;
}

#pragma mark show / hide

- (void)setDesktop:(DMDesktopView *)d {
    _desktop = d;
    if (_secondActive) {
        _secondDesktop.partner = d;
        d.partner = _secondDesktop;
    }
}

- (void)show {
    if (!_handleWindow) [self buildHandle];
    if (!_padWindow) [self buildPad];
    _handleWindow.hidden = NO;
    if (_secondActive) _secondWindow.hidden = NO;
}

// Полное скрытие (блокировка экрана): ничего не должно светиться поверх экрана блокировки
- (void)hide {
    _handleWindow.hidden = YES;
    _padWindow.hidden = YES;
    _secondWindow.hidden = YES;
    _popup.hidden = YES;
    _keyboardShown = NO;
    if (_padRoot) [self layoutPadAnimated:NO];
}

// Внешний экран отключили: тачпад больше не нужен. На iPad ручка остаётся (режим "второй экран").
- (void)externalGone {
    _padWindow.hidden = YES;
    _keyboardShown = NO;
    if (_padRoot) [self layoutPadAnimated:NO];
    _popup.hidden = YES;
    if (!DMIsPad() && !_secondActive) _handleWindow.hidden = YES;
}

#pragma mark handle + popup

- (void)buildHandle {
    DMRotatingVC *vc = [[DMRotatingVC alloc] init];
    DMPassWindow *w = [[DMPassWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    w.windowLevel = UIWindowLevelStatusBar + 100;
    w.backgroundColor = [UIColor clearColor];
    w.rootViewController = vc;
    _handleWindow = w;

    _handlePill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 28, 88)];
    _handlePill.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
    _handlePill.layer.cornerRadius = 12;
    [vc.view addSubview:_handlePill];

    UILabel *g = [[UILabel alloc] initWithFrame:_handlePill.bounds];
    g.text = @"◎";
    g.textAlignment = NSTextAlignmentCenter;
    g.textColor = [UIColor colorWithWhite:1 alpha:0.9];
    g.font = [UIFont systemFontOfSize:18];
    [_handlePill addSubview:g];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTapped)];
    [_handlePill addGestureRecognizer:tap];

    _popup = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 210, 108)];
    _popup.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.92];
    _popup.layer.cornerRadius = 14;
    _popup.hidden = YES;
    [vc.view addSubview:_popup];

    _popupPad = [self popupButton:@"Touchpad" y:8 action:@selector(chooseTouchpad)];
    _popupSecond = [self popupButton:@"Second screen" y:58 action:@selector(chooseSecond)];
    [_popup addSubview:_popupPad];
    [_popup addSubview:_popupSecond];

    __weak DMTouchpadController *ws = self;
    vc.onLayout = ^{ [ws layoutHandle]; };
    [self layoutHandle];
}

- (UIButton *)popupButton:(NSString *)title y:(CGFloat)y action:(SEL)sel {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(10, y, 190, 42);
    b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.14];
    b.layer.cornerRadius = 10;
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [b setTitleColor:[UIColor colorWithWhite:1 alpha:0.35] forState:UIControlStateDisabled];
    b.titleLabel.font = DMFont(17, 0.23);
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)layoutHandle {
    CGSize s = _handleWindow.rootViewController.view.bounds.size;
    if (s.width < 1) s = [UIScreen mainScreen].bounds.size;
    _handlePill.frame = CGRectMake(0, s.height / 2 - 44, 28, 88);
    _popup.frame = CGRectMake(36, s.height / 2 - 54, 210, 108);
}

- (void)handleTapped {
    if (!DMIsPad()) {
        if (self.desktop) [self showPad];
        return;
    }
    _popupPad.enabled = (self.desktop != nil);
    [_popupSecond setTitle:(_secondActive ? @"Close second screen" : @"Second screen") forState:UIControlStateNormal];
    _popup.hidden = !_popup.hidden;
}

- (void)chooseTouchpad {
    _popup.hidden = YES;
    if (self.desktop) [self showPad];
}

- (void)chooseSecond {
    _popup.hidden = YES;
    if (_secondActive) [self stopSecond]; else [self startSecond];
}

#pragma mark touchpad window

- (void)buildPad {
    CGRect s = [UIScreen mainScreen].bounds;
    DMRotatingVC *vc = [[DMRotatingVC alloc] init];
    _padWindow = [[UIWindow alloc] initWithFrame:s];
    _padWindow.windowLevel = UIWindowLevelStatusBar + 200;
    _padWindow.rootViewController = vc;
    _padWindow.hidden = YES;

    _padRoot = vc.view;
    _padRoot.backgroundColor = [UIColor colorWithRed:0.05 green:0.06 blue:0.09 alpha:1];

    UIButton *exitB = [UIButton buttonWithType:UIButtonTypeSystem];
    exitB.frame = CGRectMake(8, 22, 80, 36);
    [exitB setTitle:@"Exit" forState:UIControlStateNormal];
    exitB.titleLabel.font = DMFont(17, 0.23);
    [exitB addTarget:self action:@selector(hidePad) forControlEvents:UIControlEventTouchUpInside];
    [_padRoot addSubview:exitB];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(90, 22, s.size.width - 180, 36)];
    title.text = @"Touchpad";
    title.textAlignment = NSTextAlignmentCenter;
    title.textColor = [UIColor colorWithWhite:1 alpha:0.85];
    title.font = DMFont(17, 0.3);
    title.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [_padRoot addSubview:title];

    UIButton *kb = [UIButton buttonWithType:UIButtonTypeSystem];
    kb.frame = CGRectMake(s.size.width - 98, 22, 90, 36);
    [kb setTitle:@"Keyboard" forState:UIControlStateNormal];
    kb.titleLabel.font = DMFont(17, 0.23);
    kb.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [kb addTarget:self action:@selector(toggleKeyboard) forControlEvents:UIControlEventTouchUpInside];
    [_padRoot addSubview:kb];

    _padView = [[DMTouchpadView alloc] initWithFrame:CGRectZero];
    _padView.delegate = self;
    [_padRoot addSubview:_padView];

    _hintLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _hintLabel.numberOfLines = 0;
    _hintLabel.textAlignment = NSTextAlignmentCenter;
    _hintLabel.textColor = [UIColor colorWithWhite:1 alpha:0.35];
    _hintLabel.font = [UIFont systemFontOfSize:14];
    _hintLabel.text = @"1 finger: move\ntap: click\nhold, then move: drag\n2 fingers: scroll";
    _hintLabel.userInteractionEnabled = NO;
    [_padView addSubview:_hintLabel];

    CGFloat kbH = [DMKeyboardView preferredHeight];
    _keyboard = [[DMKeyboardView alloc] initWithFrame:CGRectMake(0, s.size.height, s.size.width, kbH)];
    _keyboard.delegate = self;
    [_padRoot addSubview:_keyboard];

    __weak DMTouchpadController *ws = self;
    vc.onLayout = ^{ [ws layoutPadAnimated:NO]; };
    [self layoutPadAnimated:NO];
}

- (void)layoutPadAnimated:(BOOL)animated {
    CGRect s = _padRoot.bounds;
    CGFloat kbH = [DMKeyboardView preferredHeight];
    CGFloat top = 64;
    CGFloat bottom = _keyboardShown ? kbH + 10 : 12;
    CGRect padFrame = CGRectMake(12, top, s.size.width - 24, s.size.height - top - bottom);
    CGRect kbFrame = CGRectMake(0, _keyboardShown ? s.size.height - kbH : s.size.height, s.size.width, kbH);

    void (^apply)(void) = ^{
        self->_padView.frame = padFrame;
        self->_hintLabel.frame = self->_padView.bounds;
        self->_keyboard.frame = kbFrame;
    };
    if (animated) [UIView animateWithDuration:DMAnimDuration(0.25) animations:apply];
    else apply();
}

- (void)showPad {
    _padWindow.hidden = NO;
}

- (void)hidePad {
    _padWindow.hidden = YES;
}

- (void)toggleKeyboard {
    _keyboardShown = !_keyboardShown;
    [self layoutPadAnimated:YES];
}

#pragma mark second screen (экран устройства = второй рабочий стол)

- (void)startSecond {
    if (_secondActive) return;
    _secondActive = YES;

    if (!_secondWindow) {
        DMRotatingVC *vc = [[DMRotatingVC alloc] init];
        CGRect s = [UIScreen mainScreen].bounds;
        _secondWindow = [[UIWindow alloc] initWithFrame:s];
        _secondWindow.windowLevel = UIWindowLevelStatusBar + 150;
        _secondWindow.rootViewController = vc;
        vc.view.backgroundColor = [UIColor blackColor];

        _secondRoot = [[UIView alloc] initWithFrame:vc.view.bounds];
        [vc.view addSubview:_secondRoot];
        _secondDesktop = [[DMDesktopView alloc] initWithFrame:_secondRoot.bounds];
        _secondDesktop.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _secondDesktop.hostWindow = _secondWindow;
        _secondDesktop.directTouch = YES;
        [_secondRoot addSubview:_secondDesktop];

        _secondExitButton = [self cornerButton:@"✕" action:@selector(stopSecond)];
        _secondKbButton = [self cornerButton:@"⌨" action:@selector(toggleSecondKeyboard)];
        _secondExitButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        _secondKbButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [_secondRoot addSubview:_secondExitButton];
        [_secondRoot addSubview:_secondKbButton];

        CGFloat kbH = [DMKeyboardView preferredHeight];
        _secondKeyboard = [[DMKeyboardView alloc] initWithFrame:CGRectMake(0, s.size.height, s.size.width, kbH)];
        _secondKeyboard.delegate = self;
        _secondKeyboard.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
        [_secondRoot addSubview:_secondKeyboard];

        __weak DMTouchpadController *ws = self;
        vc.onLayout = ^{ [ws layoutSecond]; };
    }
    _secondDesktop.partner = self.desktop;
    self.desktop.partner = _secondDesktop;
    _secondKeyboardShown = NO;
    [self layoutSecond];
    _secondWindow.hidden = NO;
    DMLog(@"second screen started");
}

- (void)stopSecond {
    if (!_secondActive) return;
    _secondActive = NO;
    [_secondDesktop releaseInput];
    [_secondDesktop moveAllWindowsToPartner];
    // окна второго экрана возвращаем на основной стол, чтобы не потерять
    if (self.desktop) self.desktop.partner = nil;
    _secondWindow.hidden = YES;
    ((DMRotatingVC *)_secondWindow.rootViewController).onLayout = nil;
    _secondWindow.rootViewController = nil;
    _secondWindow = nil;
    _secondDesktop = nil;
    _secondRoot = nil;
    _secondKeyboard = nil;
    _secondKbButton = nil;
    _secondExitButton = nil;
    DMLog(@"second screen stopped");
    if (!DMIsPad() && !self.desktop) _handleWindow.hidden = YES;
}

- (UIButton *)cornerButton:(NSString *)t action:(SEL)sel {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(0, 0, 44, 30);
    b.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
    b.layer.cornerRadius = 8;
    [b setTitle:t forState:UIControlStateNormal];
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:16];
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)layoutSecond {
    if (!_secondWindow || !_secondRoot) return;
    CGSize s = _secondWindow.rootViewController.view.bounds.size;
    // Экран второго стола всегда горизонтальный: если iPad стоит вертикально, поворачиваем картинку
    BOOL portrait = s.width < s.height;
    CGSize L = portrait ? CGSizeMake(s.height, s.width) : s;
    BOOL flip = [[DMSettings shared] boolForKey:@"secondFlip" default:NO];
    CGFloat ang = (portrait ? (CGFloat)M_PI_2 : 0.0) + (flip ? (CGFloat)M_PI : 0.0);

    _secondRoot.transform = CGAffineTransformIdentity;
    _secondRoot.bounds = CGRectMake(0, 0, L.width, L.height);
    _secondRoot.center = CGPointMake(s.width / 2, s.height / 2);
    _secondRoot.transform = CGAffineTransformMakeRotation(ang);

    CGFloat kbH = [DMKeyboardView preferredHeight];
    _secondExitButton.frame = CGRectMake(L.width - 52, 36, 44, 30);
    _secondKbButton.frame = CGRectMake(L.width - 100, 36, 44, 30);
    _secondKeyboard.frame = CGRectMake(0, _secondKeyboardShown ? L.height - kbH : L.height, L.width, kbH);
}

- (void)toggleSecondKeyboard {
    _secondKeyboardShown = !_secondKeyboardShown;
    [UIView animateWithDuration:DMAnimDuration(0.25) animations:^{ [self layoutSecond]; }];
}

#pragma mark - DMTouchpadViewDelegate

- (void)padMove:(CGPoint)d { [self.desktop moveCursorBy:d]; }
- (void)padDown { [self.desktop pointerDown]; }
- (void)padUp { [self.desktop pointerUp]; }
- (void)padScroll:(CGPoint)d { [self.desktop scrollBy:d]; }
- (void)padSecondaryClick { [self.desktop secondaryClick]; }

#pragma mark - DMKeyboardDelegate

// Набор идёт в тот стол, где сейчас есть поле ввода
- (DMDesktopView *)typingDesktop {
    if (_secondDesktop && [_secondDesktop hasInputFocus]) return _secondDesktop;
    return self.desktop ?: _secondDesktop;
}

- (void)keyboardTypeText:(NSString *)text { [[self typingDesktop] typeText:text]; }
- (void)keyboardDelete { [[self typingDesktop] deleteBackward]; }
- (void)keyboardReturn { [[self typingDesktop] pressReturn]; }

@end
