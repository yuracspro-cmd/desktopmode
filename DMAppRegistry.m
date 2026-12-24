#import "DMAppRegistry.h"
#import "DMLog.h"
#import "DMUtil.h"

@implementation DMAppInfo
@end

NSString *DMUserAppsDirectory(void) { return [DMDataDirectory() stringByAppendingPathComponent:@"Apps"]; }

static NSArray<NSString *> *DMAppDirs(void) {
    return @[ DMUserAppsDirectory(), @"/var/mobile/DesktopMode/Apps", @"/Library/DesktopMode/Apps" ];
}

// Иконка по умолчанию для пакета без icon.png: цветная плашка с первой буквой названия
UIImage *DMMakeLetterIcon(NSString *name, NSString *key, CGFloat s) {
    NSUInteger h = 0;
    for (NSUInteger i = 0; i < key.length; i++) h = h * 31 + [key characterAtIndex:i];
    CGFloat hue = (CGFloat)(h % 360) / 360.0;
    UIColor *top = [UIColor colorWithHue:hue saturation:0.45 brightness:0.95 alpha:1];
    UIColor *bottom = [UIColor colorWithHue:hue saturation:0.75 brightness:0.72 alpha:1];

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGRect r = CGRectMake(0, 0, s, s);
    [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:s * 0.23] addClip];

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = @[ (id)top.CGColor, (id)bottom.CGColor ];
    CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, NULL);
    CGContextDrawLinearGradient(c, g, CGPointMake(s / 2, 0), CGPointMake(s / 2, s), 0);
    CGGradientRelease(g);
    CGColorSpaceRelease(cs);

    NSString *letter = name.length ? [[name substringToIndex:1] uppercaseString] : @"?";
    UIFont *font = [UIFont boldSystemFontOfSize:s * 0.52];
    NSDictionary *attrs = @{ NSFontAttributeName: font, NSForegroundColorAttributeName: [UIColor whiteColor] };
    CGSize ts = [letter sizeWithAttributes:attrs];
    [letter drawAtPoint:CGPointMake((s - ts.width) / 2, (s - ts.height) / 2) withAttributes:attrs];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@implementation DMAppRegistry {
    NSMutableArray<DMAppInfo *> *_builtins;
    NSArray<DMAppInfo *> *_external;
    NSMutableDictionary<NSString *, UIImage *> *_iconCache;
}

+ (instancetype)shared {
    static DMAppRegistry *inst;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [[DMAppRegistry alloc] init]; });
    return inst;
}

- (instancetype)init {
    if ((self = [super init])) {
        _builtins = [NSMutableArray array];
        _external = @[];
        _iconCache = [NSMutableDictionary dictionary];
    }
    return self;
}

- (void)registerBuiltin:(DMAppInfo *)app {
    app.builtin = YES;
    for (NSUInteger i = 0; i < _builtins.count; i++) {
        if ([_builtins[i].appId isEqualToString:app.appId]) { _builtins[i] = app; return; }
    }
    [_builtins addObject:app];
}

- (void)reload {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableDictionary<NSString *, DMAppInfo *> *found = [NSMutableDictionary dictionary];
    NSMutableArray<NSString *> *order = [NSMutableArray array];

    for (NSString *dir in DMAppDirs()) {
        NSArray *names = [fm contentsOfDirectoryAtPath:dir error:nil];
        for (NSString *fn in [names sortedArrayUsingSelector:@selector(compare:)]) {
            if (![fn.pathExtension isEqualToString:@"dmapp"]) continue;
            NSString *path = [dir stringByAppendingPathComponent:fn];
            NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[path stringByAppendingPathComponent:@"Info.plist"]];
            if (!info) { DMLog(@"apps: no Info.plist in %@", path); continue; }

            NSString *aid = info[@"DMAppId"] ?: info[@"CFBundleIdentifier"];
            NSString *name = info[@"DMAppName"] ?: info[@"CFBundleDisplayName"] ?: info[@"CFBundleName"];
            if (![aid isKindOfClass:[NSString class]] || aid.length == 0) { DMLog(@"apps: %@ has no DMAppId", path); continue; }
            if (![name isKindOfClass:[NSString class]] || name.length == 0) name = aid;
            if ([self builtinForId:aid] || found[aid]) { DMLog(@"apps: duplicate id %@ (%@)", aid, path); continue; }

            CGFloat w = [info[@"DMDefaultWidth"] doubleValue];
            CGFloat h = [info[@"DMDefaultHeight"] doubleValue];
            if (w < 200) w = 640;
            if (h < 120) h = 400;

            DMAppInfo *app = [[DMAppInfo alloc] init];
            app.appId = aid;
            app.name = name;
            app.defaultSize = CGSizeMake(w, h);
            app.inDock = [info[@"DMInDock"] boolValue];
            NSString *ver = info[@"DMAppVersion"] ?: info[@"CFBundleVersion"] ?: info[@"CFBundleShortVersionString"];
            app.version = [ver isKindOfClass:[NSString class]] ? ver : @"";
            app.bundlePath = path;
            found[aid] = app;
            [order addObject:aid];
        }
    }

    NSMutableArray *list = [NSMutableArray array];
    for (NSString *aid in order) [list addObject:found[aid]];
    [list sortUsingComparator:^NSComparisonResult(DMAppInfo *a, DMAppInfo *b) {
        return [a.name caseInsensitiveCompare:b.name];
    }];
    _external = list;
    DMLog(@"apps: %lu builtin, %lu external", (unsigned long)_builtins.count, (unsigned long)_external.count);
}

- (DMAppInfo *)builtinForId:(NSString *)appId {
    for (DMAppInfo *a in _builtins) if ([a.appId isEqualToString:appId]) return a;
    return nil;
}

- (NSArray<DMAppInfo *> *)apps {
    return [_builtins arrayByAddingObjectsFromArray:_external];
}

- (NSArray<DMAppInfo *> *)dockApps {
    NSMutableArray *r = [NSMutableArray array];
    for (DMAppInfo *a in self.apps) if (a.inDock) [r addObject:a];
    return r;
}

- (DMAppInfo *)appForId:(NSString *)appId {
    for (DMAppInfo *a in self.apps) if ([a.appId isEqualToString:appId]) return a;
    return nil;
}

#pragma mark - Icons

- (void)clearIconCache {
    [_iconCache removeAllObjects];
}

- (UIImage *)iconForApp:(DMAppInfo *)app size:(CGFloat)s {
    NSString *key = [NSString stringWithFormat:@"%@@%.0f", app.appId, s];
    UIImage *hit = _iconCache[key];
    if (hit) return hit;

    UIImage *out = nil;
    if (app.builtin) {
        out = DMIconNamed(app.appId, app.iconKind, s);
    } else if (DMUserImage(app.appId)) {
        // ваша картинка /var/mobile/DesktopMode/icons/<id>.png
        out = DMIconNamed(app.appId, DMIconFiles, s);
    } else {
        UIImage *src = [UIImage imageWithContentsOfFile:[app.bundlePath stringByAppendingPathComponent:@"icon.png"]];
        if (src) {
            UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, s, s) cornerRadius:s * 0.23] addClip];
            [src drawInRect:CGRectMake(0, 0, s, s)];
            out = UIGraphicsGetImageFromCurrentImageContext();
            UIGraphicsEndImageContext();
        } else {
            out = DMMakeLetterIcon(app.name, app.appId, s);
        }
    }
    if (out) _iconCache[key] = out;
    return out;
}

#pragma mark - Content

static UIView *DMErrorContent(CGSize size, NSString *text) {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, size.width, size.height)];
    l.backgroundColor = [UIColor colorWithWhite:0.97 alpha:1];
    l.textColor = [UIColor colorWithRed:0.75 green:0.15 blue:0.12 alpha:1];
    l.font = [UIFont systemFontOfSize:15];
    l.numberOfLines = 0;
    l.textAlignment = NSTextAlignmentCenter;
    l.text = text;
    l.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    return l;
}

- (UIView *)makeContentForApp:(DMAppInfo *)app size:(CGSize)size desktop:(DMDesktopView *)desktop {
    if (app.builtin) {
        return app.factory ? app.factory(size, desktop) : nil;
    }

    NSBundle *bundle = [NSBundle bundleWithPath:app.bundlePath];
    if (!bundle) return DMErrorContent(size, [NSString stringWithFormat:@"Cannot open package:\n%@", app.bundlePath]);

    NSError *err = nil;
    if (![bundle loadAndReturnError:&err]) {
        DMLog(@"apps: load failed for %@: %@", app.appId, err);
        return DMErrorContent(size, [NSString stringWithFormat:@"Cannot load \"%@\":\n%@", app.name, err.localizedDescription ?: @"unknown error"]);
    }

    Class cls = bundle.principalClass;
    if (!cls || ![cls isSubclassOfClass:[UIView class]]) {
        DMLog(@"apps: %@ principal class is missing or not a UIView subclass", app.appId);
        return DMErrorContent(size, [NSString stringWithFormat:@"\"%@\":\nNSPrincipalClass must be a UIView subclass", app.name]);
    }

    UIView *v = [[cls alloc] initWithFrame:CGRectMake(0, 0, size.width, size.height)];
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    return v;
}

@end
