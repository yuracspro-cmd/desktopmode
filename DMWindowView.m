#import "DMUtil.h"
#import "DMWindowView.h"
#import "DMSettings.h"
#import "DMTheme.h"

static const CGFloat kTitleH = 46.0;
static const CGFloat kCorner = 20.0;

@implementation DMWindowView {
    UIView *_body;
    UIView *_titleBar;
    UIView *_hairline;
    UILabel *_titleLabel;
    UIView *_closeDot;
    UIView *_minDot;
    UIView *_zoomDot;
}

+ (CGFloat)titleBarHeight {
    return kTitleH;
}

static UIView *DMMakeDot(void) {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 14, 14)];
    v.layer.cornerRadius = 7;
    v.layer.borderWidth = 0.5;
    v.layer.borderColor = [UIColor colorWithWhite:0 alpha:0.18].CGColor;
    return v;
}

- (instancetype)initWithAppId:(NSString *)appId
                        title:(NSString *)title
                        frame:(CGRect)frame
                      content:(UIView *)content {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    _appId = [appId copy];
    _title = [title copy];

    self.backgroundColor = [UIColor clearColor];
    self.layer.shadowColor = [UIColor blackColor].CGColor;
    self.layer.shadowOffset = CGSizeMake(0, 14);
    self.layer.shadowRadius = 24;

    _body = [[UIView alloc] initWithFrame:self.bounds];
    _body.layer.cornerRadius = kCorner;
    _body.layer.masksToBounds = YES;
    _body.backgroundColor = [UIColor colorWithWhite:0.97 alpha:0.96];
    [self addSubview:_body];

    _titleBar = [[UIView alloc] init];
    _titleBar.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.55];
    [_body addSubview:_titleBar];

    _hairline = [[UIView alloc] init];
    _hairline.backgroundColor = [UIColor colorWithWhite:0 alpha:0.10];
    [_body addSubview:_hairline];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.text = title;
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    _titleLabel.font = DMFont(14, 0.3);
    [_titleBar addSubview:_titleLabel];

    _closeDot = DMMakeDot();
    _minDot = DMMakeDot();
    _zoomDot = DMMakeDot();
    [_titleBar addSubview:_closeDot];
    [_titleBar addSubview:_minDot];
    [_titleBar addSubview:_zoomDot];

    _contentView = content;
    if (content) [_body addSubview:content];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyChromeTheme)
                                                 name:DMThemeDidChangeNotification object:nil];
    [self applyChromeTheme];
    self.active = YES;
    [self setNeedsLayout];
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

// Цвета рамки окна (заголовок, фон, линия) для светлой и тёмной темы
- (void)applyChromeTheme {
    BOOL d = DMThemeIsDark();
    _body.backgroundColor = d ? [UIColor colorWithWhite:0.14 alpha:0.96] : [UIColor colorWithWhite:0.97 alpha:0.96];
    _titleBar.backgroundColor = d ? [UIColor colorWithWhite:0.22 alpha:0.78] : [UIColor colorWithWhite:1.0 alpha:0.55];
    _hairline.backgroundColor = d ? [UIColor colorWithWhite:1 alpha:0.12] : [UIColor colorWithWhite:0 alpha:0.10];
    [self setActive:_active];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;

    _body.frame = self.bounds;
    _titleBar.frame = CGRectMake(0, 0, w, kTitleH);
    _hairline.frame = CGRectMake(0, kTitleH, w, 0.5);
    _titleLabel.frame = CGRectMake(90, 0, MAX(0, w - 180), kTitleH);
    _closeDot.center = CGPointMake(22, kTitleH / 2);
    _minDot.center = CGPointMake(44, kTitleH / 2);
    _zoomDot.center = CGPointMake(66, kTitleH / 2);
    _contentView.frame = CGRectMake(0, kTitleH + 0.5, w, MAX(0, h - kTitleH - 0.5));

    self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.bounds
                                                       cornerRadius:kCorner].CGPath;
}

- (void)setActive:(BOOL)active {
    _active = active;
    if (active) {
        _closeDot.backgroundColor = [UIColor colorWithRed:1.00 green:0.37 blue:0.34 alpha:1];
        _minDot.backgroundColor = [UIColor colorWithRed:1.00 green:0.74 blue:0.18 alpha:1];
        _zoomDot.backgroundColor = [UIColor colorWithRed:0.16 green:0.78 blue:0.25 alpha:1];
        _titleLabel.textColor = DMThemeIsDark() ? [UIColor colorWithWhite:0.92 alpha:1] : [UIColor colorWithWhite:0.15 alpha:1];
        self.layer.shadowOpacity = (DMPerfMode() == 0) ? 0 : 0.38;
    } else {
        UIColor *grey = [UIColor colorWithWhite:(DMThemeIsDark() ? 0.35 : 0.80) alpha:1];
        _closeDot.backgroundColor = grey;
        _minDot.backgroundColor = grey;
        _zoomDot.backgroundColor = grey;
        _titleLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1];
        self.layer.shadowOpacity = (DMPerfMode() == 0) ? 0 : 0.18;
    }
}

static BOOL DMNear(CGPoint a, CGPoint b, CGFloat r) {
    CGFloat dx = a.x - b.x, dy = a.y - b.y;
    return (dx * dx + dy * dy) <= r * r;
}

static const CGFloat kEdge = 8.0;     // толщина зоны у края
static const CGFloat kCornerGrab = 20.0; // размер зоны в углу

- (DMResizeEdge)resizeEdgesAtPoint:(CGPoint)p {
    CGSize sz = self.bounds.size;
    if (!CGRectContainsPoint(self.bounds, p)) return DMEdgeNone;
    BOOL l = p.x < kEdge, r = p.x > sz.width - kEdge;
    BOOL t = p.y < kEdge, b = p.y > sz.height - kEdge;
    // углы: захват шире, чем у обычного края
    if (p.x < kCornerGrab) {
        if (p.y < kCornerGrab) { l = YES; t = YES; }
        else if (p.y > sz.height - kCornerGrab) { l = YES; b = YES; }
    } else if (p.x > sz.width - kCornerGrab) {
        if (p.y < kCornerGrab) { r = YES; t = YES; }
        else if (p.y > sz.height - kCornerGrab) { r = YES; b = YES; }
    }
    DMResizeEdge e = DMEdgeNone;
    if (l) e |= DMEdgeLeft;
    if (r) e |= DMEdgeRight;
    if (t) e |= DMEdgeTop;
    if (b) e |= DMEdgeBottom;
    return e;
}

- (DMWindowZone)zoneAtPoint:(CGPoint)p {
    if (!CGRectContainsPoint(self.bounds, p)) return DMZoneNone;

    // Кружки заголовка важнее краёв (они лежат в углу окна)
    if (p.y < kTitleH) {
        if (DMNear(p, _closeDot.center, 11)) return DMZoneClose;
        if (DMNear(p, _minDot.center, 11)) return DMZoneMinimize;
        if (DMNear(p, _zoomDot.center, 11)) return DMZoneZoom;
    }
    // Развёрнутое окно не тянем за края
    if (!self.zoomed && [self resizeEdgesAtPoint:p] != DMEdgeNone) return DMZoneResize;
    if (p.y < kTitleH) return DMZoneTitle;
    return DMZoneContent;
}

@end
