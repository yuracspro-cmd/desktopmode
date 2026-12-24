#import "DMStore.h"
#import "DMDesktopView.h"
#import "DMAppRegistry.h"
#import "DMUtil.h"
#import "DMSettings.h"
#import "DMTheme.h"
#import <QuartzCore/QuartzCore.h>
#import "DMLog.h"
#import <CommonCrypto/CommonDigest.h>

static NSString *const kDefaultStoreURL = @"https://yuracspro-cmd.github.io/desktopmode/store/index.json";

static NSString *DMStoreURLString(void) {
    NSString *u = [[DMSettings shared] stringForKey:@"storeURL"];
    return u.length ? u : kDefaultStoreURL;
}

// Идентификатор и пути из каталога попадают в файловую систему: пропускаем только безопасные
static BOOL DMSafeId(NSString *s) {
    if (![s isKindOfClass:[NSString class]] || s.length == 0 || s.length > 64) return NO;
    NSCharacterSet *bad = [[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyz0123456789._-"] invertedSet];
    return [s rangeOfCharacterFromSet:bad].location == NSNotFound && ![s hasPrefix:@"."];
}

static BOOL DMSafeRelPath(NSString *s) {
    if (![s isKindOfClass:[NSString class]] || s.length == 0 || [s hasPrefix:@"/"]) return NO;
    for (NSString *c in [s componentsSeparatedByString:@"/"]) {
        if (c.length == 0 || [c isEqualToString:@".."] || [c isEqualToString:@"."]) return NO;
    }
    return YES;
}

static NSString *DMSHA256(NSData *data) {
    unsigned char h[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, h);
    NSMutableString *out = [NSMutableString string];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [out appendFormat:@"%02x", h[i]];
    return out;
}


static const CGFloat kSideW = 196;
static const CGFloat kPad = 28;

// Цвет «обложки» по ключу (id приложения): стабильный оттенок
static CGFloat DMHueForKey(NSString *key) {
    NSUInteger h = 0;
    for (NSUInteger i = 0; i < key.length; i++) h = h * 31 + [key characterAtIndex:i];
    return (CGFloat)(h % 360) / 360.0;
}

static UILabel *DMStoreLabel(CGRect f, CGFloat size, CGFloat weight, UIColor *color) {
    UILabel *l = [[UILabel alloc] initWithFrame:f];
    l.font = DMFont(size, weight);
    l.textColor = color;
    l.backgroundColor = [UIColor clearColor];
    return l;
}

#pragma mark - Store

@implementation DMStoreContent {
    UIView *_sidebar;
    UIScrollView *_scroll;
    NSMutableArray<NSDictionary *> *_sideHits;   // {rect, key} в координатах сайдбара
    NSMutableArray<NSDictionary *> *_hits;       // {rect, action, id} в координатах _scroll
    NSArray<NSDictionary *> *_apps;              // разобранный каталог
    NSURL *_catalogURL;
    NSMutableDictionary<NSString *, NSString *> *_busy;     // id -> текст состояния
    NSMutableDictionary<NSString *, UIImage *> *_icons;
    NSString *_section;                          // discover | cat:<имя> | installed | updates
    NSString *_statusText;
    NSString *_errorText;
    NSString *_notice;                           // сообщение об ошибке установки (красная строка над списком)
    CGFloat _builtWidth;
    BOOL _loading;
}

- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _busy = [NSMutableDictionary dictionary];
        _icons = [NSMutableDictionary dictionary];
        _apps = @[];
        _sideHits = [NSMutableArray array];
        _hits = [NSMutableArray array];
        _section = @"discover";

        _sidebar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, kSideW, f.size.height)];
        _sidebar.autoresizingMask = UIViewAutoresizingFlexibleHeight;
        [self addSubview:_sidebar];

        _scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(kSideW, 0, f.size.width - kSideW, f.size.height)];
        _scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:_scroll];

        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(themeChanged)
                                                     name:DMThemeDidChangeNotification object:nil];
        [self themeChanged];
        [self reloadCatalog];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)themeChanged {
    self.backgroundColor = DMThemeColor(DMThemeBackground);
    _sidebar.backgroundColor = DMThemeColor(DMThemeSidebar);
    [self rebuildSidebar];
    [self rebuildMain];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    if (_builtWidth > 0 && fabs(w - _builtWidth) > 1) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(relayout) object:nil];
        [self performSelector:@selector(relayout) withObject:nil afterDelay:0.15];
    }
}

- (void)relayout {
    [self rebuildSidebar];
    [self rebuildMain];
}

#pragma mark - Каталог

- (void)reloadCatalog {
    if (_loading) return;
    _loading = YES;
    _catalogURL = [NSURL URLWithString:DMStoreURLString()];
    _errorText = nil;
    _notice = nil;
    _statusText = @"Loading…";
    [self rebuildSidebar];
    [self rebuildMain];

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:_catalogURL
                                                       cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                   timeoutInterval:20];
    __weak DMStoreContent *ws = self;
    [NSURLConnection sendAsynchronousRequest:req queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        DMStoreContent *s = ws;
        if (!s) return;
        s->_loading = NO;
        NSInteger code = [resp isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)resp).statusCode : 200;
        if (err || !data || code != 200) {
            NSString *why = err ? err.localizedDescription : [NSString stringWithFormat:@"HTTP %ld", (long)code];
            DMLog(@"store: catalog failed: %@", why);
            s->_statusText = @"Catalog unavailable";
            s->_errorText = [NSString stringWithFormat:@"Cannot load the catalog:\n%@\n\nCheck the connection or set \"storeURL\" in settings.plist (/var/mobile/Library/DesktopMode).", why];
            [s rebuildSidebar];
            [s rebuildMain];
            return;
        }
        [s parseCatalog:data];
    }];
}

- (void)parseCatalog:(NSData *)data {
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    NSArray *list = [root isKindOfClass:[NSDictionary class]] ? root[@"apps"] : nil;
    if (![list isKindOfClass:[NSArray class]]) {
        _statusText = @"Catalog unavailable";
        _errorText = @"The catalog has an unexpected format.";
        [self rebuildSidebar];
        [self rebuildMain];
        return;
    }

    NSMutableArray *ok = [NSMutableArray array];
    for (id item in list) {
        if (![item isKindOfClass:[NSDictionary class]]) continue;
        NSDictionary *a = item;
        if (!DMSafeId(a[@"id"]) || ![a[@"name"] isKindOfClass:[NSString class]]) continue;
        NSArray *files = a[@"files"];
        if (![files isKindOfClass:[NSArray class]] || files.count == 0) continue;
        BOOL valid = YES;
        for (id f in files) {
            if (![f isKindOfClass:[NSDictionary class]] || !DMSafeRelPath(f[@"path"]) || ![f[@"sha256"] isKindOfClass:[NSString class]]) { valid = NO; break; }
        }
        if (valid) [ok addObject:a];
    }
    _apps = ok;
    _errorText = _apps.count ? nil : @"The catalog is empty.";
    _statusText = [NSString stringWithFormat:@"%lu apps · %@", (unsigned long)_apps.count, _catalogURL.host ?: @"catalog"];
    // если выбранной категории больше нет, возвращаемся на «Discover»
    BOOL found = NO;
    for (NSDictionary *it in [self sidebarItems]) if ([it[@"key"] isEqualToString:_section]) found = YES;
    if (!found) _section = @"discover";
    [self rebuildSidebar];
    [self rebuildMain];
    for (NSDictionary *a in _apps) [self loadIconForApp:a];
}

- (NSURL *)baseURLForApp:(NSDictionary *)a {
    NSString *base = [a[@"base"] isKindOfClass:[NSString class]] ? a[@"base"] : @"";
    if (base.length && ![base hasSuffix:@"/"]) base = [base stringByAppendingString:@"/"];
    return [NSURL URLWithString:base relativeToURL:_catalogURL];
}

- (void)loadIconForApp:(NSDictionary *)a {
    NSString *icon = a[@"icon"];
    NSString *aid = a[@"id"];
    if (![icon isKindOfClass:[NSString class]] || !DMSafeRelPath(icon) || _icons[aid]) return;
    NSURL *url = [NSURL URLWithString:icon relativeToURL:[self baseURLForApp:a]];
    __weak DMStoreContent *ws = self;
    [NSURLConnection sendAsynchronousRequest:[NSURLRequest requestWithURL:url] queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        DMStoreContent *s = ws;
        UIImage *img = (!err && data) ? [UIImage imageWithData:data] : nil;
        if (!s || !img) return;
        s->_icons[aid] = img;
        [s rebuildMain];
    }];
}

#pragma mark - Состояния приложений

- (DMAppInfo *)installedInfoForApp:(NSDictionary *)a {
    return [[DMAppRegistry shared] appForId:a[@"id"]];
}

// 0 = Get, 1 = Update, 2 = Open, 3 = нужна новая версия DesktopMode, 4 = занято, 5 = встроенное
- (NSInteger)stateForApp:(NSDictionary *)a {
    if (_busy[a[@"id"]]) return 4;
    DMAppInfo *inst = [self installedInfoForApp:a];
    if (inst && inst.builtin) return 5;
    NSString *req = [a[@"requires"] isKindOfClass:[NSString class]] ? a[@"requires"] : nil;
    if (req && ![DMTweakVersion() isEqualToString:@"unknown"] && DMVersionCompare(DMTweakVersion(), req) < 0) return 3;
    if (!inst) return 0;
    NSString *v = [a[@"version"] isKindOfClass:[NSString class]] ? a[@"version"] : @"";
    return (DMVersionCompare(v, inst.version) > 0) ? 1 : 2;
}

- (NSString *)categoryOfApp:(NSDictionary *)a {
    NSString *c = a[@"category"];
    return ([c isKindOfClass:[NSString class]] && c.length) ? c : @"Apps";
}

- (NSArray<NSDictionary *> *)appsForSection:(NSString *)sec {
    NSMutableArray *r = [NSMutableArray array];
    for (NSDictionary *a in _apps) {
        NSInteger st = [self stateForApp:a];
        BOOL installed = ([self installedInfoForApp:a] && ![self installedInfoForApp:a].builtin);
        if ([sec isEqualToString:@"discover"]) [r addObject:a];
        else if ([sec isEqualToString:@"installed"]) { if (installed) [r addObject:a]; }
        else if ([sec isEqualToString:@"updates"]) { if (st == 1) [r addObject:a]; }
        else if ([sec hasPrefix:@"cat:"]) { if ([[self categoryOfApp:a] isEqualToString:[sec substringFromIndex:4]]) [r addObject:a]; }
    }
    return r;
}

- (NSArray<NSDictionary *> *)sidebarItems {
    NSMutableArray *items = [NSMutableArray array];
    [items addObject:@{ @"key": @"discover", @"title": @"Discover", @"glyph": @"★", @"badge": @0 }];
    NSMutableSet *cats = [NSMutableSet set];
    for (NSDictionary *a in _apps) [cats addObject:[self categoryOfApp:a]];
    for (NSString *c in [[cats allObjects] sortedArrayUsingSelector:@selector(caseInsensitiveCompare:)]) {
        [items addObject:@{ @"key": [@"cat:" stringByAppendingString:c], @"title": c, @"glyph": @"◆", @"badge": @0 }];
    }
    [items addObject:@{ @"key": @"installed", @"title": @"Installed", @"glyph": @"✓", @"badge": @0 }];
    NSUInteger upd = [self appsForSection:@"updates"].count;
    [items addObject:@{ @"key": @"updates", @"title": @"Updates", @"glyph": @"↻", @"badge": @(upd) }];
    return items;
}

#pragma mark - Боковая панель

- (void)rebuildSidebar {
    for (UIView *v in [_sidebar.subviews copy]) [v removeFromSuperview];
    [_sideHits removeAllObjects];
    _builtWidth = self.bounds.size.width;
    CGFloat h = _sidebar.bounds.size.height;
    UIColor *text = DMThemeColor(DMThemeText);
    UIColor *accent = DMThemeColor(DMThemeAccent);

    UIView *edge = [[UIView alloc] initWithFrame:CGRectMake(kSideW - 1, 0, 1, h)];
    edge.backgroundColor = DMThemeColor(DMThemeSeparator);
    edge.autoresizingMask = UIViewAutoresizingFlexibleHeight;
    [_sidebar addSubview:edge];

    UILabel *title = DMStoreLabel(CGRectMake(20, 20, kSideW - 40, 28), 22, 0.4, text);
    title.text = @"Store";
    [_sidebar addSubview:title];

    CGFloat y = 66;
    const CGFloat rowH = 34;
    for (NSDictionary *it in [self sidebarItems]) {
        BOOL sel = [it[@"key"] isEqualToString:_section];
        CGRect row = CGRectMake(10, y, kSideW - 20, rowH);
        if (sel) {
            UIView *bg = [[UIView alloc] initWithFrame:row];
            bg.backgroundColor = DMThemeColor(DMThemeSelection);
            bg.layer.cornerRadius = 8;
            [_sidebar addSubview:bg];
        }
        UILabel *g = DMStoreLabel(CGRectMake(row.origin.x + 10, y, 22, rowH), 15, 0.0, accent);
        g.text = it[@"glyph"];
        g.textAlignment = NSTextAlignmentCenter;
        [_sidebar addSubview:g];

        UILabel *t = DMStoreLabel(CGRectMake(row.origin.x + 38, y, row.size.width - 38 - 36, rowH), 14, sel ? 0.3 : 0.0, text);
        t.text = it[@"title"];
        [_sidebar addSubview:t];

        NSInteger badge = [it[@"badge"] integerValue];
        if (badge > 0) {
            UILabel *b = DMStoreLabel(CGRectMake(row.origin.x + row.size.width - 30, y + 7, 22, 20), 11, 0.4, [UIColor whiteColor]);
            b.text = [NSString stringWithFormat:@"%ld", (long)badge];
            b.textAlignment = NSTextAlignmentCenter;
            b.backgroundColor = [UIColor colorWithRed:0.95 green:0.27 blue:0.24 alpha:1];
            b.layer.cornerRadius = 10;
            b.layer.masksToBounds = YES;
            [_sidebar addSubview:b];
        }
        [_sideHits addObject:@{ @"rect": [NSValue valueWithCGRect:row], @"key": it[@"key"] }];
        y += rowH + 2;
    }

    // внизу: состояние каталога и обновление
    UILabel *st = DMStoreLabel(CGRectMake(20, h - 74, kSideW - 36, 30), 10, 0.0, DMThemeColor(DMThemeSecondaryText));
    st.numberOfLines = 2;
    st.text = _statusText ?: @"";
    st.autoresizingMask = UIViewAutoresizingFlexibleTopMargin;
    [_sidebar addSubview:st];

    CGRect rr = CGRectMake(10, h - 40, kSideW - 20, 30);
    UILabel *refresh = DMStoreLabel(rr, 13, 0.3, accent);
    refresh.text = @"↻  Refresh";
    refresh.textAlignment = NSTextAlignmentCenter;
    refresh.autoresizingMask = UIViewAutoresizingFlexibleTopMargin;
    [_sidebar addSubview:refresh];
    [_sideHits addObject:@{ @"rect": [NSValue valueWithCGRect:rr], @"key": @"__refresh" }];
}

#pragma mark - Основная область

- (UILabel *)pillWithText:(NSString *)text color:(UIColor *)col bg:(UIColor *)bg frame:(CGRect)f {
    UILabel *l = DMStoreLabel(f, 13, 0.4, col);
    l.text = text;
    l.textAlignment = NSTextAlignmentCenter;
    l.backgroundColor = bg;
    l.layer.cornerRadius = f.size.height / 2;
    l.layer.masksToBounds = YES;
    return l;
}

// Текст и цвет главной кнопки приложения: {title, color}
- (void)buttonForApp:(NSDictionary *)a title:(NSString **)title color:(UIColor **)color {
    UIColor *accent = DMThemeColor(DMThemeAccent);
    UIColor *dim = DMThemeColor(DMThemeSecondaryText);
    NSInteger st = [self stateForApp:a];
    switch (st) {
        case 1: *title = @"Update"; *color = [UIColor colorWithRed:0.95 green:0.55 blue:0.10 alpha:1]; break;
        case 2: *title = @"Open"; *color = accent; break;
        case 3: *title = [NSString stringWithFormat:@"Needs %@", a[@"requires"]]; *color = dim; break;
        case 4: *title = _busy[a[@"id"]]; *color = dim; break;
        case 5: *title = @"Built-in"; *color = dim; break;
        default: *title = @"Get"; *color = accent; break;
    }
}

- (UIImage *)iconForApp:(NSDictionary *)a size:(CGFloat)s {
    UIImage *img = _icons[a[@"id"]];
    if (img) return img;
    DMAppInfo *inst = [self installedInfoForApp:a];
    if (inst) return [[DMAppRegistry shared] iconForApp:inst size:s];
    return DMMakeLetterIcon(a[@"name"], a[@"id"], s);
}

- (NSString *)titleForSection:(NSString *)sec {
    if ([sec isEqualToString:@"discover"]) return @"Discover";
    if ([sec isEqualToString:@"installed"]) return @"Installed";
    if ([sec isEqualToString:@"updates"]) return @"Updates";
    return [sec hasPrefix:@"cat:"] ? [sec substringFromIndex:4] : @"Store";
}

- (void)rebuildMain {
    for (UIView *v in [_scroll.subviews copy]) [v removeFromSuperview];
    [_hits removeAllObjects];
    CGFloat W = _scroll.bounds.size.width;
    CGFloat availW = W - 2 * kPad;
    UIColor *text = DMThemeColor(DMThemeText);
    UIColor *dim = DMThemeColor(DMThemeSecondaryText);
    CGFloat y = 26;

    UILabel *h1 = DMStoreLabel(CGRectMake(kPad, y, availW - 130, 36), 30, 0.45, text);
    h1.text = [self titleForSection:_section];
    [_scroll addSubview:h1];

    NSArray *list = [self appsForSection:_section];
    if ([_section isEqualToString:@"updates"] && list.count > 0) {
        CGRect r = CGRectMake(W - kPad - 104, y + 4, 104, 28);
        [_scroll addSubview:[self pillWithText:@"Update All" color:DMThemeColor(DMThemeAccent) bg:DMThemeColor(DMThemeButton) frame:r]];
        [_hits addObject:@{ @"rect": [NSValue valueWithCGRect:r], @"action": @"updateall", @"id": @"" }];
    }
    y += 56;

    if (_notice.length) {
        UILabel *n = DMStoreLabel(CGRectMake(kPad, y - 16, availW, 20), 12, 0.0, [UIColor colorWithRed:0.90 green:0.30 blue:0.27 alpha:1]);
        n.numberOfLines = 0;
        n.text = _notice;
        CGSize fit = [n sizeThatFits:CGSizeMake(availW, CGFLOAT_MAX)];
        n.frame = CGRectMake(kPad, y - 16, availW, fit.height);
        [_scroll addSubview:n];
        y += fit.height + 4;
    }

    if (_errorText || list.count == 0) {
        NSString *msg = _errorText;
        if (!msg) {
            if (_loading) msg = @"Loading…";
            else if ([_section isEqualToString:@"updates"]) msg = @"Everything is up to date.";
            else if ([_section isEqualToString:@"installed"]) msg = @"No apps installed from the Store yet.";
            else msg = @"Nothing here yet.";
        }
        UILabel *m = DMStoreLabel(CGRectMake(kPad, 60, availW, 140), 14, 0.0, dim);
        m.numberOfLines = 0;
        m.textAlignment = NSTextAlignmentCenter;
        m.text = msg;
        [_scroll addSubview:m];
        _scroll.contentSize = CGSizeMake(W, y + 200);
        return;
    }

    // «Витрина»: крупная карточка с рекомендуемым приложением
    if ([_section isEqualToString:@"discover"]) {
        NSDictionary *feat = list[0];
        for (NSDictionary *a in list) if ([a[@"featured"] boolValue]) { feat = a; break; }
        CGFloat hh = availW >= 520 ? 206 : 180;
        UIView *card = [[UIView alloc] initWithFrame:CGRectMake(kPad, y, availW, hh)];
        card.layer.cornerRadius = 18;
        card.layer.masksToBounds = YES;
        CGFloat hue = DMHueForKey(feat[@"id"]);
        CAGradientLayer *g = [CAGradientLayer layer];
        g.frame = card.bounds;
        g.colors = @[ (id)[UIColor colorWithHue:hue saturation:0.55 brightness:0.96 alpha:1].CGColor,
                      (id)[UIColor colorWithHue:fmod(hue + 0.07, 1.0) saturation:0.85 brightness:0.62 alpha:1].CGColor ];
        g.startPoint = CGPointMake(0, 0);
        g.endPoint = CGPointMake(1, 1);
        [card.layer addSublayer:g];

        UILabel *kick = DMStoreLabel(CGRectMake(26, 22, availW - 200, 16), 11, 0.4, [UIColor colorWithWhite:1 alpha:0.78]);
        kick.text = @"FEATURED";
        [card addSubview:kick];
        UILabel *nm = DMStoreLabel(CGRectMake(26, 42, availW - 200, 38), 30, 0.5, [UIColor whiteColor]);
        nm.text = feat[@"name"];
        nm.adjustsFontSizeToFitWidth = YES;
        [card addSubview:nm];
        UILabel *sm = DMStoreLabel(CGRectMake(26, 84, availW - 200, 40), 14, 0.0, [UIColor colorWithWhite:1 alpha:0.92]);
        sm.numberOfLines = 2;
        sm.text = [feat[@"summary"] isKindOfClass:[NSString class]] ? feat[@"summary"] : @"";
        [card addSubview:sm];

        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(availW - 26 - 112, (hh - 112) / 2, 112, 112)];
        iv.image = [self iconForApp:feat size:112];
        iv.layer.cornerRadius = 26;
        iv.layer.masksToBounds = YES;
        [card addSubview:iv];

        NSString *bt = nil; UIColor *bc = nil;
        [self buttonForApp:feat title:&bt color:&bc];
        CGRect br = CGRectMake(26, hh - 26 - 32, 96, 32);
        UILabel *btn = [self pillWithText:bt color:[UIColor colorWithWhite:0.1 alpha:1] bg:[UIColor colorWithWhite:1 alpha:0.94] frame:br];
        btn.font = DMFont(14, 0.45);
        [card addSubview:btn];
        [_scroll addSubview:card];
        [_hits addObject:@{ @"rect": [NSValue valueWithCGRect:CGRectOffset(br, card.frame.origin.x, card.frame.origin.y)],
                            @"action": @"main", @"id": feat[@"id"] }];
        y += hh + 26;

        UILabel *sec = DMStoreLabel(CGRectMake(kPad, y, availW, 24), 19, 0.4, text);
        sec.text = @"All apps";
        [_scroll addSubview:sec];
        y += 34;
    }

    // Сетка карточек
    NSInteger cols = availW >= 560 ? 2 : 1;
    const CGFloat gap = 14, cardH = 102;
    CGFloat cw = (availW - gap * (cols - 1)) / cols;
    NSInteger i = 0;
    for (NSDictionary *a in list) {
        NSInteger col = i % cols, row = i / cols;
        CGFloat cx = kPad + col * (cw + gap), cy = y + row * (cardH + gap);
        UIView *card = [[UIView alloc] initWithFrame:CGRectMake(cx, cy, cw, cardH)];
        card.backgroundColor = DMThemeColor(DMThemeCard);
        card.layer.cornerRadius = 14;
        card.layer.borderWidth = 0.5;
        card.layer.borderColor = DMThemeColor(DMThemeSeparator).CGColor;
        [_scroll addSubview:card];

        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(14, 19, 62, 62)];
        iv.image = [self iconForApp:a size:62];
        iv.layer.cornerRadius = 15;
        iv.layer.masksToBounds = YES;
        [card addSubview:iv];

        CGFloat tw = cw - 90 - 14 - 84;
        UILabel *nm = DMStoreLabel(CGRectMake(90, 14, tw, 20), 15, 0.4, text);
        nm.text = a[@"name"];
        [card addSubview:nm];
        UILabel *sm = DMStoreLabel(CGRectMake(90, 36, tw, 32), 12, 0.0, dim);
        sm.numberOfLines = 2;
        sm.text = [a[@"summary"] isKindOfClass:[NSString class]] ? a[@"summary"] : @"";
        [card addSubview:sm];
        NSString *ver = [a[@"version"] isKindOfClass:[NSString class]] ? a[@"version"] : @"";
        NSString *cat = [self categoryOfApp:a];
        UILabel *mt = DMStoreLabel(CGRectMake(90, 74, tw, 14), 11, 0.0, dim);
        mt.text = [NSString stringWithFormat:@"%@ · v%@", cat, ver];
        [card addSubview:mt];

        NSString *bt = nil; UIColor *bc = nil;
        [self buttonForApp:a title:&bt color:&bc];
        CGRect br = CGRectMake(cw - 14 - 76, 22, 76, 28);
        [card addSubview:[self pillWithText:bt color:bc bg:DMThemeColor(DMThemeButton) frame:br]];
        [_hits addObject:@{ @"rect": [NSValue valueWithCGRect:CGRectOffset(CGRectInset(br, -3, -3), cx, cy)],
                            @"action": @"main", @"id": a[@"id"] }];

        DMAppInfo *inst = [self installedInfoForApp:a];
        if (inst && !inst.builtin && [self stateForApp:a] != 4) {
            CGRect rr = CGRectMake(cw - 14 - 76, 58, 76, 22);
            UILabel *rm = DMStoreLabel(rr, 12, 0.0, [UIColor colorWithRed:0.90 green:0.30 blue:0.27 alpha:1]);
            rm.text = @"Remove";
            rm.textAlignment = NSTextAlignmentCenter;
            [card addSubview:rm];
            [_hits addObject:@{ @"rect": [NSValue valueWithCGRect:CGRectOffset(CGRectInset(rr, -3, -3), cx, cy)],
                                @"action": @"remove", @"id": a[@"id"] }];
        }
        i++;
    }
    NSInteger rows = (i + cols - 1) / cols;
    y += rows * (cardH + gap) + 16;
    _scroll.contentSize = CGSizeMake(W, y);
}

#pragma mark - Клики (курсор)

- (NSDictionary *)appWithId:(NSString *)aid {
    for (NSDictionary *a in _apps) if ([a[@"id"] isEqualToString:aid]) return a;
    return nil;
}

- (void)dm_clickAtPoint:(CGPoint)p count:(NSInteger)count {
    if (CGRectContainsPoint(_sidebar.frame, p)) {
        CGPoint sp = [_sidebar convertPoint:p fromView:self];
        for (NSDictionary *h in _sideHits) {
            if (!CGRectContainsPoint([h[@"rect"] CGRectValue], sp)) continue;
            NSString *key = h[@"key"];
            if ([key isEqualToString:@"__refresh"]) { [self reloadCatalog]; return; }
            _section = key;
            _scroll.contentOffset = CGPointZero;
            [self rebuildSidebar];
            [self rebuildMain];
            return;
        }
        return;
    }

    CGPoint sp = [_scroll convertPoint:p fromView:self];
    for (NSDictionary *h in _hits) {
        if (!CGRectContainsPoint([h[@"rect"] CGRectValue], sp)) continue;
        NSString *act = h[@"action"];
        NSDictionary *a = [self appWithId:h[@"id"]];
        if ([act isEqualToString:@"updateall"]) {
            for (NSDictionary *u in [self appsForSection:@"updates"]) [self installApp:u];
        } else if ([act isEqualToString:@"remove"] && a) {
            [self removeApp:a];
        } else if ([act isEqualToString:@"main"] && a) {
            switch ([self stateForApp:a]) {
                case 0:
                case 1: [self installApp:a]; break;
                case 2: [_desktop openApp:a[@"id"]]; break;
                default: break;
            }
        }
        return;
    }
}

#pragma mark - Установка

- (void)finishInstall:(NSString *)aid error:(NSString *)error {
    [_busy removeObjectForKey:aid];
    if (error) {
        DMLog(@"store: install %@ failed: %@", aid, error);
        _statusText = @"Install failed";
        _notice = [NSString stringWithFormat:@"Install failed: %@", error];
    } else {
        _statusText = [NSString stringWithFormat:@"Installed %@", aid];
        _notice = nil;
        [_desktop appsDidChange];
    }
    [self rebuildSidebar];
    [self rebuildMain];
}

- (void)installApp:(NSDictionary *)a {
    NSString *aid = a[@"id"];
    if (_busy[aid]) return;
    _notice = nil;
    NSArray *files = a[@"files"];
    _busy[aid] = [NSString stringWithFormat:@"0/%lu", (unsigned long)files.count];
    [self rebuildMain];

    NSString *tmp = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"dmstore-%@-%u", aid, arc4random()]];
    [[NSFileManager defaultManager] createDirectoryAtPath:tmp withIntermediateDirectories:YES attributes:nil error:nil];
    [self fetchFiles:files index:0 base:[self baseURLForApp:a] into:tmp appId:aid];
}

- (void)fetchFiles:(NSArray *)files index:(NSUInteger)i base:(NSURL *)base into:(NSString *)tmp appId:(NSString *)aid {
    NSFileManager *fm = [NSFileManager defaultManager];
    if (i >= files.count) {
        // проверка пакета и перенос на место
        NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[tmp stringByAppendingPathComponent:@"Info.plist"]];
        NSString *pid = info[@"DMAppId"] ?: info[@"CFBundleIdentifier"];
        if (![pid isEqualToString:aid]) {
            [fm removeItemAtPath:tmp error:nil];
            [self finishInstall:aid error:@"package Info.plist does not match the catalog"];
            return;
        }
        NSString *dir = DMUserAppsDirectory();
        NSError *derr = nil;
        if (![fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:&derr]) {
            [fm removeItemAtPath:tmp error:nil];
            [self finishInstall:aid error:[NSString stringWithFormat:@"cannot create %@ (%@)", dir, derr.localizedDescription]];
            return;
        }
        NSString *dest = [dir stringByAppendingPathComponent:[aid stringByAppendingString:@".dmapp"]];
        [fm removeItemAtPath:dest error:nil];
        NSError *err = nil;
        if (![fm moveItemAtPath:tmp toPath:dest error:&err]) {
            // перенос между разделами мог не получиться: пробуем копированием
            err = nil;
            if (![fm copyItemAtPath:tmp toPath:dest error:&err]) {
                [fm removeItemAtPath:tmp error:nil];
                [self finishInstall:aid error:[NSString stringWithFormat:@"cannot write %@ (%@)", dest, err.localizedDescription ?: @"unknown error"]];
                return;
            }
            [fm removeItemAtPath:tmp error:nil];
        }
        [self finishInstall:aid error:nil];
        return;
    }

    NSDictionary *f = files[i];
    NSString *path = f[@"path"];
    NSURL *url = [NSURL URLWithString:path relativeToURL:base];
    _busy[aid] = [NSString stringWithFormat:@"%lu/%lu", (unsigned long)i, (unsigned long)files.count];
    [self rebuildMain];

    __weak DMStoreContent *ws = self;
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url
                                                       cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                   timeoutInterval:30];
    [NSURLConnection sendAsynchronousRequest:req queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        DMStoreContent *s = ws;
        if (!s) return;
        NSInteger code = [resp isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)resp).statusCode : 200;
        NSString *fail = nil;
        if (err || !data || code != 200) {
            fail = err ? err.localizedDescription : [NSString stringWithFormat:@"%@: HTTP %ld", path, (long)code];
        } else if (![[DMSHA256(data) lowercaseString] isEqualToString:[f[@"sha256"] lowercaseString]]) {
            fail = [NSString stringWithFormat:@"%@: checksum mismatch", path];
        } else {
            NSString *out = [tmp stringByAppendingPathComponent:path];
            [[NSFileManager defaultManager] createDirectoryAtPath:[out stringByDeletingLastPathComponent]
                                      withIntermediateDirectories:YES attributes:nil error:nil];
            if (![data writeToFile:out atomically:YES]) fail = [NSString stringWithFormat:@"cannot write %@", path];
        }
        if (fail) {
            [[NSFileManager defaultManager] removeItemAtPath:tmp error:nil];
            [s finishInstall:aid error:fail];
            return;
        }
        [s fetchFiles:files index:i + 1 base:base into:tmp appId:aid];
    }];
}

- (void)removeApp:(NSDictionary *)a {
    NSString *aid = a[@"id"];
    DMAppInfo *inst = [[DMAppRegistry shared] appForId:aid];
    // удаляем только то, что поставил пользователь в свой каталог
    if (!inst || inst.builtin || ![inst.bundlePath hasPrefix:@"/var/mobile/"]) {
        _statusText = @"Only apps installed from the Store can be removed here";
        [self rebuildSidebar];
        return;
    }
    [[NSFileManager defaultManager] removeItemAtPath:inst.bundlePath error:nil];
    _statusText = [NSString stringWithFormat:@"Removed %@", aid];
    [_desktop appsDidChange];
    [self rebuildSidebar];
    [self rebuildMain];
}

@end
