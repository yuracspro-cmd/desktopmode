#import "DMStore.h"
#import "DMDesktopView.h"
#import "DMAppRegistry.h"
#import "DMUtil.h"
#import "DMLog.h"
#import <CommonCrypto/CommonDigest.h>

static NSString *const kDefaultStoreURL = @"https://yuracspro-cmd.github.io/desktopmode/store/index.json";

static NSString *DMStoreURLString(void) {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:@"/var/mobile/DesktopMode/settings.plist"];
    NSString *u = d[@"storeURL"];
    return ([u isKindOfClass:[NSString class]] && u.length) ? u : kDefaultStoreURL;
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

#pragma mark - Ячейка

@interface DMStoreCell : UITableViewCell
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *summaryLabel;
@property (nonatomic, strong) UILabel *metaLabel;
@property (nonatomic, strong) UILabel *actionLabel;
@property (nonatomic, strong) UILabel *removeLabel;
@end

@implementation DMStoreCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if ((self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid])) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = [UIColor clearColor];

        _iconView = [[UIImageView alloc] initWithFrame:CGRectMake(16, 12, 48, 48)];
        [self.contentView addSubview:_iconView];

        _nameLabel = [[UILabel alloc] init];
        _nameLabel.font = DMFont(16, 0.3);
        _nameLabel.textColor = [UIColor colorWithWhite:0.1 alpha:1];
        [self.contentView addSubview:_nameLabel];

        _summaryLabel = [[UILabel alloc] init];
        _summaryLabel.font = [UIFont systemFontOfSize:13];
        _summaryLabel.textColor = [UIColor colorWithWhite:0.35 alpha:1];
        [self.contentView addSubview:_summaryLabel];

        _metaLabel = [[UILabel alloc] init];
        _metaLabel.font = [UIFont systemFontOfSize:11];
        _metaLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1];
        [self.contentView addSubview:_metaLabel];

        _actionLabel = [[UILabel alloc] init];
        _actionLabel.font = DMFont(13, 0.3);
        _actionLabel.textColor = [UIColor whiteColor];
        _actionLabel.textAlignment = NSTextAlignmentCenter;
        _actionLabel.layer.cornerRadius = 14;
        _actionLabel.layer.masksToBounds = YES;
        [self.contentView addSubview:_actionLabel];

        _removeLabel = [[UILabel alloc] init];
        _removeLabel.font = [UIFont systemFontOfSize:12];
        _removeLabel.textColor = [UIColor colorWithRed:0.80 green:0.22 blue:0.20 alpha:1];
        _removeLabel.textAlignment = NSTextAlignmentCenter;
        _removeLabel.text = @"Remove";
        [self.contentView addSubview:_removeLabel];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width;
    _actionLabel.frame = CGRectMake(w - 16 - 92, 22, 92, 28);
    _removeLabel.frame = CGRectMake(w - 16 - 92 - 70, 22, 64, 28);
    CGFloat tx = 76;
    CGFloat tw = _removeLabel.frame.origin.x - tx - 8;
    if (_removeLabel.hidden) tw = _actionLabel.frame.origin.x - tx - 8;
    _nameLabel.frame = CGRectMake(tx, 10, tw, 20);
    _summaryLabel.frame = CGRectMake(tx, 31, tw, 18);
    _metaLabel.frame = CGRectMake(tx, 50, tw, 14);
}

@end

#pragma mark - Store

@implementation DMStoreContent {
    UITableView *_table;
    UILabel *_title;
    UILabel *_status;
    UILabel *_refresh;
    UILabel *_empty;
    NSArray<NSDictionary *> *_apps;           // разобранный каталог
    NSURL *_catalogURL;
    NSMutableDictionary<NSString *, NSString *> *_busy;     // id -> текст состояния
    NSMutableDictionary<NSString *, UIImage *> *_icons;
    BOOL _loading;
}

- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.backgroundColor = [UIColor colorWithWhite:0.97 alpha:1];
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _busy = [NSMutableDictionary dictionary];
        _icons = [NSMutableDictionary dictionary];
        _apps = @[];

        UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, f.size.width, 54)];
        header.backgroundColor = [UIColor colorWithWhite:1 alpha:1];
        header.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 53, f.size.width, 1)];
        line.backgroundColor = [UIColor colorWithWhite:0.86 alpha:1];
        line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [header addSubview:line];
        [self addSubview:header];

        _title = [[UILabel alloc] initWithFrame:CGRectMake(16, 8, 140, 24)];
        _title.text = @"Store";
        _title.font = DMFont(20, 0.4);
        _title.textColor = [UIColor colorWithWhite:0.1 alpha:1];
        [header addSubview:_title];

        _status = [[UILabel alloc] initWithFrame:CGRectMake(16, 32, f.size.width - 140, 16)];
        _status.font = [UIFont systemFontOfSize:12];
        _status.textColor = [UIColor colorWithWhite:0.5 alpha:1];
        _status.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [header addSubview:_status];

        _refresh = [[UILabel alloc] initWithFrame:CGRectMake(f.size.width - 16 - 84, 13, 84, 28)];
        _refresh.text = @"Refresh";
        _refresh.font = DMFont(13, 0.3);
        _refresh.textAlignment = NSTextAlignmentCenter;
        _refresh.textColor = [UIColor colorWithRed:0.20 green:0.42 blue:0.90 alpha:1];
        _refresh.layer.cornerRadius = 14;
        _refresh.layer.borderWidth = 1;
        _refresh.layer.borderColor = [UIColor colorWithRed:0.20 green:0.42 blue:0.90 alpha:1].CGColor;
        _refresh.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [header addSubview:_refresh];

        _table = [[UITableView alloc] initWithFrame:CGRectMake(0, 54, f.size.width, f.size.height - 54) style:UITableViewStylePlain];
        _table.dataSource = self;
        _table.rowHeight = 72;
        _table.backgroundColor = [UIColor clearColor];
        _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:_table];

        _empty = [[UILabel alloc] initWithFrame:CGRectMake(24, 120, f.size.width - 48, 100)];
        _empty.numberOfLines = 0;
        _empty.textAlignment = NSTextAlignmentCenter;
        _empty.font = [UIFont systemFontOfSize:14];
        _empty.textColor = [UIColor colorWithWhite:0.45 alpha:1];
        _empty.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [self addSubview:_empty];

        [self reloadCatalog];
    }
    return self;
}

#pragma mark - Каталог

- (void)setStatus:(NSString *)text {
    _status.text = text;
}

- (void)reloadCatalog {
    if (_loading) return;
    _loading = YES;
    _catalogURL = [NSURL URLWithString:DMStoreURLString()];
    [self setStatus:@"Loading catalog…"];
    _empty.text = @"";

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
            [s setStatus:@"Catalog unavailable"];
            s->_empty.text = [NSString stringWithFormat:@"Cannot load the catalog:\n%@\n\nCheck the connection or set \"storeURL\" in /var/mobile/DesktopMode/settings.plist.", why];
            return;
        }
        [s parseCatalog:data];
    }];
}

- (void)parseCatalog:(NSData *)data {
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    NSArray *list = [root isKindOfClass:[NSDictionary class]] ? root[@"apps"] : nil;
    if (![list isKindOfClass:[NSArray class]]) {
        [self setStatus:@"Catalog unavailable"];
        _empty.text = @"The catalog has an unexpected format.";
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
    [_table reloadData];
    NSString *url = _catalogURL.host ?: @"catalog";
    [self setStatus:[NSString stringWithFormat:@"%lu apps · %@ · DesktopMode %@", (unsigned long)_apps.count, url, DMTweakVersion()]];
    _empty.text = _apps.count ? @"" : @"The catalog is empty.";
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
        [s->_table reloadData];
    }];
}

#pragma mark - Таблица

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)_apps.count;
}

- (DMAppInfo *)installedInfoForApp:(NSDictionary *)a {
    DMAppInfo *inst = [[DMAppRegistry shared] appForId:a[@"id"]];
    return inst;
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

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    DMStoreCell *cell = [tv dequeueReusableCellWithIdentifier:@"app"];
    if (!cell) cell = [[DMStoreCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"app"];

    NSDictionary *a = _apps[(NSUInteger)ip.row];
    NSString *aid = a[@"id"];
    cell.iconView.image = _icons[aid] ?: DMMakeLetterIcon(a[@"name"], aid, 48);
    cell.iconView.layer.cornerRadius = 11;
    cell.iconView.layer.masksToBounds = YES;
    cell.nameLabel.text = a[@"name"];
    NSString *summary = [a[@"summary"] isKindOfClass:[NSString class]] ? a[@"summary"] : @"";
    cell.summaryLabel.text = summary;
    NSString *author = [a[@"author"] isKindOfClass:[NSString class]] ? a[@"author"] : @"";
    NSString *ver = [a[@"version"] isKindOfClass:[NSString class]] ? a[@"version"] : @"";
    cell.metaLabel.text = [NSString stringWithFormat:@"v%@%@%@", ver, author.length ? @" · " : @"", author];

    NSInteger st = [self stateForApp:a];
    DMAppInfo *inst = [self installedInfoForApp:a];
    NSString *text = @"Get";
    UIColor *col = [UIColor colorWithRed:0.20 green:0.42 blue:0.90 alpha:1];
    switch (st) {
        case 1: text = @"Update"; col = [UIColor colorWithRed:0.95 green:0.55 blue:0.10 alpha:1]; break;
        case 2: text = @"Open"; col = [UIColor colorWithRed:0.20 green:0.68 blue:0.33 alpha:1]; break;
        case 3: text = [NSString stringWithFormat:@"Needs %@", a[@"requires"]]; col = [UIColor colorWithWhite:0.62 alpha:1]; break;
        case 4: text = _busy[aid]; col = [UIColor colorWithWhite:0.62 alpha:1]; break;
        case 5: text = @"Built-in"; col = [UIColor colorWithWhite:0.62 alpha:1]; break;
        default: break;
    }
    cell.actionLabel.text = text;
    cell.actionLabel.backgroundColor = col;
    cell.removeLabel.hidden = !(inst && !inst.builtin && st != 4);
    [cell setNeedsLayout];
    return cell;
}

#pragma mark - Клики (курсор)

- (void)dm_clickAtPoint:(CGPoint)p count:(NSInteger)count {
    // «Refresh» в шапке
    CGPoint hp = [_refresh.superview convertPoint:p fromView:self];
    if (CGRectContainsPoint(CGRectInset(_refresh.frame, -4, -4), hp)) {
        [self reloadCatalog];
        return;
    }

    CGPoint tp = [_table convertPoint:p fromView:self];
    NSIndexPath *ip = [_table indexPathForRowAtPoint:tp];
    if (!ip) return;
    DMStoreCell *cell = (DMStoreCell *)[_table cellForRowAtIndexPath:ip];
    if (!cell) return;
    CGPoint cp = [cell.contentView convertPoint:p fromView:self];
    NSDictionary *a = _apps[(NSUInteger)ip.row];

    if (!cell.removeLabel.hidden && CGRectContainsPoint(CGRectInset(cell.removeLabel.frame, -4, -6), cp)) {
        [self removeApp:a];
        return;
    }
    if (CGRectContainsPoint(CGRectInset(cell.actionLabel.frame, -4, -6), cp)) {
        switch ([self stateForApp:a]) {
            case 0:
            case 1: [self installApp:a]; break;
            case 2: [_desktop openApp:a[@"id"]]; break;
            default: break;
        }
    }
}

#pragma mark - Установка

- (void)finishInstall:(NSString *)aid error:(NSString *)error {
    [_busy removeObjectForKey:aid];
    if (error) {
        DMLog(@"store: install %@ failed: %@", aid, error);
        [self setStatus:[NSString stringWithFormat:@"Install failed: %@", error]];
    } else {
        [self setStatus:[NSString stringWithFormat:@"Installed %@", aid]];
        [_desktop appsDidChange];
    }
    [_table reloadData];
}

- (void)installApp:(NSDictionary *)a {
    NSString *aid = a[@"id"];
    if (_busy[aid]) return;
    NSArray *files = a[@"files"];
    _busy[aid] = [NSString stringWithFormat:@"0/%lu", (unsigned long)files.count];
    [_table reloadData];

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
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *dest = [dir stringByAppendingPathComponent:[aid stringByAppendingString:@".dmapp"]];
        [fm removeItemAtPath:dest error:nil];
        NSError *err = nil;
        if (![fm moveItemAtPath:tmp toPath:dest error:&err]) {
            [fm removeItemAtPath:tmp error:nil];
            [self finishInstall:aid error:err.localizedDescription ?: @"cannot write the package"];
            return;
        }
        [self finishInstall:aid error:nil];
        return;
    }

    NSDictionary *f = files[i];
    NSString *path = f[@"path"];
    NSURL *url = [NSURL URLWithString:path relativeToURL:base];
    _busy[aid] = [NSString stringWithFormat:@"%lu/%lu", (unsigned long)i, (unsigned long)files.count];
    [_table reloadData];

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
    if (!inst || inst.builtin || ![inst.bundlePath hasPrefix:DMUserAppsDirectory()]) {
        [self setStatus:@"Only apps installed from the Store can be removed here"];
        return;
    }
    [[NSFileManager defaultManager] removeItemAtPath:inst.bundlePath error:nil];
    [self setStatus:[NSString stringWithFormat:@"Removed %@", aid]];
    [_desktop appsDidChange];
    [_table reloadData];
}

@end
