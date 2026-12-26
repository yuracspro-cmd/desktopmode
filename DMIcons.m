#import "DMIcons.h"
#import "DMUtil.h"

// Сначала ваши файлы в /var/mobile/DesktopMode, потом стандартные из пакета в /Library/DesktopMode
static NSArray<NSString *> *DMAssetDirs(void) {
    return @[ DMDataDirectory(), @"/var/mobile/DesktopMode", @"/Library/DesktopMode" ];
}


static void DMDrawLinear(CGContextRef c, CGRect r, UIColor *top, UIColor *bottom) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = @[ (id)top.CGColor, (id)bottom.CGColor ];
    CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, NULL);
    CGContextDrawLinearGradient(c, g,
                                CGPointMake(CGRectGetMidX(r), CGRectGetMinY(r)),
                                CGPointMake(CGRectGetMidX(r), CGRectGetMaxY(r)), 0);
    CGGradientRelease(g);
    CGColorSpaceRelease(cs);
}

static void DMDrawRadial(CGContextRef c, CGPoint center, CGFloat radius, UIColor *color) {
    CGFloat r = 0, g = 0, b = 0, a = 0;
    [color getRed:&r green:&g blue:&b alpha:&a];
    CGFloat comps[8] = { r, g, b, a, r, g, b, 0.0 };
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGGradientRef gr = CGGradientCreateWithColorComponents(cs, comps, NULL, 2);
    CGContextDrawRadialGradient(c, gr, center, 0, center, radius, 0);
    CGGradientRelease(gr);
    CGColorSpaceRelease(cs);
}

UIImage *DMMakeAppIcon(DMIconKind kind, CGFloat s) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGRect r = CGRectMake(0, 0, s, s);
    UIBezierPath *shape = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:s * 0.23];

    CGContextSaveGState(c);
    [shape addClip];

    if (kind == DMIconFiles) {
        DMDrawLinear(c, r,
                     [UIColor colorWithRed:0.36 green:0.74 blue:1.00 alpha:1],
                     [UIColor colorWithRed:0.07 green:0.40 blue:0.93 alpha:1]);
        [[UIColor colorWithWhite:1 alpha:0.96] setFill];
        // вкладка папки
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.20, s * 0.27, s * 0.26, s * 0.14)
                                    cornerRadius:s * 0.04] fill];
        // корпус папки
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.20, s * 0.35, s * 0.60, s * 0.40)
                                    cornerRadius:s * 0.06] fill];
    } else if (kind == DMIconNotes) {
        DMDrawLinear(c, r,
                     [UIColor colorWithRed:1.00 green:0.89 blue:0.38 alpha:1],
                     [UIColor colorWithRed:0.98 green:0.69 blue:0.10 alpha:1]);
        [[UIColor colorWithWhite:1 alpha:0.97] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.22, s * 0.17, s * 0.56, s * 0.66)
                                    cornerRadius:s * 0.05] fill];
        [[UIColor colorWithWhite:0 alpha:0.28] setFill];
        for (int i = 0; i < 4; i++) {
            CGFloat y = s * (0.31 + 0.12 * i);
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.30, y, s * 0.40, s * 0.03)
                                        cornerRadius:s * 0.015] fill];
        }
    } else if (kind == DMIconBrowser) {
        DMDrawLinear(c, r,
                     [UIColor colorWithRed:0.45 green:0.85 blue:1.00 alpha:1],
                     [UIColor colorWithRed:0.05 green:0.45 blue:0.95 alpha:1]);
        CGPoint ctr = CGPointMake(s / 2, s / 2);
        [[UIColor colorWithWhite:1 alpha:0.95] setStroke];
        UIBezierPath *ring = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(ctr.x - s * 0.33, ctr.y - s * 0.33, s * 0.66, s * 0.66)];
        ring.lineWidth = s * 0.035;
        [ring stroke];
        CGContextSaveGState(c);
        CGContextTranslateCTM(c, ctr.x, ctr.y);
        CGContextRotateCTM(c, (CGFloat)M_PI / 4.0f);
        UIBezierPath *n1 = [UIBezierPath bezierPath];
        [n1 moveToPoint:CGPointMake(0, -s * 0.26)];
        [n1 addLineToPoint:CGPointMake(s * 0.07, 0)];
        [n1 addLineToPoint:CGPointMake(-s * 0.07, 0)];
        [n1 closePath];
        [[UIColor colorWithRed:1.0 green:0.30 blue:0.28 alpha:1] setFill];
        [n1 fill];
        UIBezierPath *n2 = [UIBezierPath bezierPath];
        [n2 moveToPoint:CGPointMake(0, s * 0.26)];
        [n2 addLineToPoint:CGPointMake(s * 0.07, 0)];
        [n2 addLineToPoint:CGPointMake(-s * 0.07, 0)];
        [n2 closePath];
        [[UIColor whiteColor] setFill];
        [n2 fill];
        CGContextRestoreGState(c);
    } else if (kind == DMIconLaunchpad) {
        DMDrawLinear(c, r,
                     [UIColor colorWithWhite:0.94 alpha:1],
                     [UIColor colorWithWhite:0.70 alpha:1]);
        NSArray *cols = @[
            [UIColor colorWithRed:1.00 green:0.35 blue:0.33 alpha:1],
            [UIColor colorWithRed:1.00 green:0.62 blue:0.15 alpha:1],
            [UIColor colorWithRed:1.00 green:0.84 blue:0.20 alpha:1],
            [UIColor colorWithRed:0.30 green:0.80 blue:0.35 alpha:1],
            [UIColor colorWithRed:0.20 green:0.70 blue:0.95 alpha:1],
            [UIColor colorWithRed:0.20 green:0.45 blue:0.98 alpha:1],
            [UIColor colorWithRed:0.62 green:0.35 blue:0.90 alpha:1],
            [UIColor colorWithRed:0.95 green:0.35 blue:0.65 alpha:1],
            [UIColor colorWithWhite:0.35 alpha:1]
        ];
        CGFloat d = s * 0.17, gap = s * 0.23, o = s / 2 - gap;
        for (int i = 0; i < 9; i++) {
            CGFloat cx = o + (i % 3) * gap, cy = o + (i / 3) * gap;
            [cols[(NSUInteger)i] setFill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(cx - d / 2, cy - d / 2, d, d)] fill];
        }
    } else if (kind == DMIconStore) {
        DMDrawLinear(c, r,
                     [UIColor colorWithRed:0.62 green:0.55 blue:1.00 alpha:1],
                     [UIColor colorWithRed:0.30 green:0.28 blue:0.88 alpha:1]);
        // сумка: ручка и корпус
        [[UIColor colorWithWhite:1 alpha:0.96] setStroke];
        UIBezierPath *handle = [UIBezierPath bezierPath];
        [handle moveToPoint:CGPointMake(s * 0.36, s * 0.42)];
        [handle addCurveToPoint:CGPointMake(s * 0.64, s * 0.42)
                  controlPoint1:CGPointMake(s * 0.36, s * 0.16)
                  controlPoint2:CGPointMake(s * 0.64, s * 0.16)];
        handle.lineWidth = s * 0.055;
        handle.lineCapStyle = kCGLineCapRound;
        [handle stroke];
        [[UIColor colorWithWhite:1 alpha:0.97] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.22, s * 0.38, s * 0.56, s * 0.42)
                                    cornerRadius:s * 0.07] fill];
        // стрелка вниз на сумке
        [[UIColor colorWithRed:0.34 green:0.30 blue:0.90 alpha:1] setFill];
        UIBezierPath *arrow = [UIBezierPath bezierPath];
        [arrow moveToPoint:CGPointMake(s * 0.46, s * 0.47)];
        [arrow addLineToPoint:CGPointMake(s * 0.54, s * 0.47)];
        [arrow addLineToPoint:CGPointMake(s * 0.54, s * 0.56)];
        [arrow addLineToPoint:CGPointMake(s * 0.60, s * 0.56)];
        [arrow addLineToPoint:CGPointMake(s * 0.50, s * 0.67)];
        [arrow addLineToPoint:CGPointMake(s * 0.40, s * 0.56)];
        [arrow addLineToPoint:CGPointMake(s * 0.46, s * 0.56)];
        [arrow closePath];
        [arrow fill];
    } else {
        DMDrawLinear(c, r,
                     [UIColor colorWithRed:0.74 green:0.76 blue:0.80 alpha:1],
                     [UIColor colorWithRed:0.42 green:0.44 blue:0.50 alpha:1]);
        CGPoint ctr = CGPointMake(s / 2, s / 2);
        [[UIColor colorWithWhite:1 alpha:0.96] setFill];
        for (int i = 0; i < 8; i++) {
            CGContextSaveGState(c);
            CGContextTranslateCTM(c, ctr.x, ctr.y);
            CGContextRotateCTM(c, (CGFloat)i * (CGFloat)M_PI / 4.0f);
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(-s * 0.05, -s * 0.31, s * 0.10, s * 0.14)
                                        cornerRadius:s * 0.02] fill];
            CGContextRestoreGState(c);
        }
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(ctr.x - s * 0.24, ctr.y - s * 0.24, s * 0.48, s * 0.48)] fill];
        [[UIColor colorWithRed:0.56 green:0.58 blue:0.63 alpha:1] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(ctr.x - s * 0.09, ctr.y - s * 0.09, s * 0.18, s * 0.18)] fill];
    }

    CGContextRestoreGState(c);

    // тонкая светлая кромка, как у стеклянных иконок
    UIBezierPath *edge = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(r, 0.5, 0.5)
                                                    cornerRadius:s * 0.23];
    [[UIColor colorWithWhite:1 alpha:0.40] setStroke];
    edge.lineWidth = 1.0;
    [edge stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

UIImage *DMMakeCursorImage(CGFloat k) {
    UIImage *user = DMUserImage(@"cursor");
    if (user && user.size.height > 0) {
        CGFloat h = 24 * k;
        CGSize sz = CGSizeMake(user.size.width * h / user.size.height, h);
        UIGraphicsBeginImageContextWithOptions(sz, NO, 0);
        [user drawInRect:CGRectMake(0, 0, sz.width, sz.height)];
        UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
        return out;
    }
    CGSize size = CGSizeMake(16 * k, 24 * k);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0);
    UIBezierPath *p = [UIBezierPath bezierPath];
    CGPoint pts[] = {
        {1.0, 1.0}, {1.0, 17.5}, {5.0, 13.5}, {8.0, 20.5},
        {10.6, 19.4}, {7.7, 12.6}, {13.0, 12.6}
    };
    for (int i = 0; i < 7; i++) {
        CGPoint q = CGPointMake(pts[i].x * k, pts[i].y * k);
        if (i == 0) [p moveToPoint:q]; else [p addLineToPoint:q];
    }
    [p closePath];
    p.lineJoinStyle = kCGLineJoinRound;
    [[UIColor whiteColor] setStroke];
    p.lineWidth = 2.4 * k;
    [p stroke];
    [[UIColor blackColor] setFill];
    [p fill];
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

UIImage *DMMakeResizeCursorImage(NSInteger kind, CGFloat k) {
    CGFloat S = ceil(34 * k);
    CGFloat L = 22 * k;           // длина двойной стрелки
    CGFloat head = 7.5 * k, hw = 6.5 * k, sw = 2.2 * k;
    CGFloat angles[] = { 0, M_PI_2, M_PI_4, -M_PI_4 };
    CGFloat ang = angles[(kind < 0 || kind > 3) ? 0 : kind];

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(S, S), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextTranslateCTM(c, S / 2, S / 2);
    CGContextRotateCTM(c, ang);

    UIBezierPath *p = [UIBezierPath bezierPath];
    CGPoint pts[] = {
        { -L / 2, 0 }, { -L / 2 + head, -hw }, { -L / 2 + head, -sw },
        { L / 2 - head, -sw }, { L / 2 - head, -hw }, { L / 2, 0 },
        { L / 2 - head, hw }, { L / 2 - head, sw },
        { -L / 2 + head, sw }, { -L / 2 + head, hw }
    };
    for (int i = 0; i < 10; i++) {
        if (i == 0) [p moveToPoint:pts[i]]; else [p addLineToPoint:pts[i]];
    }
    [p closePath];
    p.lineJoinStyle = kCGLineJoinRound;
    [[UIColor whiteColor] setStroke];
    p.lineWidth = 2.6 * k;
    [p stroke];
    [[UIColor blackColor] setFill];
    [p fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

UIImage *DMMakeWallpaper(CGSize size) {
    UIGraphicsBeginImageContextWithOptions(size, YES, 1.0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    NSArray *cols = @[
        (id)[UIColor colorWithRed:0.04 green:0.08 blue:0.30 alpha:1].CGColor,
        (id)[UIColor colorWithRed:0.28 green:0.12 blue:0.55 alpha:1].CGColor,
        (id)[UIColor colorWithRed:0.08 green:0.28 blue:0.58 alpha:1].CGColor
    ];
    CGFloat locs[3] = { 0.0, 0.55, 1.0 };
    CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)cols, locs);
    CGContextDrawLinearGradient(c, g, CGPointZero, CGPointMake(size.width, size.height), 0);
    CGGradientRelease(g);
    CGColorSpaceRelease(cs);

    CGFloat w = size.width, h = size.height;
    DMDrawRadial(c, CGPointMake(w * 0.22, h * 0.30), w * 0.55,
                 [UIColor colorWithRed:0.25 green:0.65 blue:1.00 alpha:0.75]);
    DMDrawRadial(c, CGPointMake(w * 0.82, h * 0.78), w * 0.50,
                 [UIColor colorWithRed:1.00 green:0.42 blue:0.72 alpha:0.60]);
    DMDrawRadial(c, CGPointMake(w * 0.55, h * 0.05), w * 0.38,
                 [UIColor colorWithRed:0.30 green:0.92 blue:0.82 alpha:0.40]);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

UIImage *DMMakeRowGlyph(BOOL folder, CGFloat s) {
    UIImage *user = DMUserImage(folder ? @"folder" : @"file");
    if (user) {
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
        [user drawInRect:CGRectMake(0, 0, s, s)];
        UIImage *o = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
        return o;
    }
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
    if (folder) {
        [[UIColor colorWithRed:0.20 green:0.55 blue:0.98 alpha:1] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.05, s * 0.18, s * 0.40, s * 0.20)
                                    cornerRadius:s * 0.06] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.05, s * 0.28, s * 0.90, s * 0.58)
                                    cornerRadius:s * 0.10] fill];
    } else {
        [[UIColor colorWithWhite:0.62 alpha:1] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.20, s * 0.08, s * 0.60, s * 0.84)
                                    cornerRadius:s * 0.08] fill];
        [[UIColor colorWithWhite:1 alpha:0.9] setFill];
        for (int i = 0; i < 3; i++) {
            [[UIBezierPath bezierPathWithRect:CGRectMake(s * 0.30, s * (0.28 + 0.18 * i), s * 0.40, s * 0.06)] fill];
        }
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

UIImage *DMLoadUserWallpaper(CGSize size) {
    UIImage *src = nil;
    for (NSString *dir in DMAssetDirs()) {
        for (NSString *ext in @[ @"jpg", @"png", @"jpeg" ]) {
            src = [UIImage imageWithContentsOfFile:[NSString stringWithFormat:@"%@/wallpaper.%@", dir, ext]];
            if (src) break;
        }
        if (src) break;
    }
    if (!src || src.size.width < 1 || src.size.height < 1) return nil;

    CGFloat k = MAX(size.width / src.size.width, size.height / src.size.height);
    CGSize ds = CGSizeMake(src.size.width * k, src.size.height * k);
    UIGraphicsBeginImageContextWithOptions(size, YES, 1.0);
    [src drawInRect:CGRectMake((size.width - ds.width) / 2, (size.height - ds.height) / 2, ds.width, ds.height)];
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return out;
}


#pragma mark - User images

static NSMutableDictionary *gIconCache;

void DMClearIconCache(void) {
    [gIconCache removeAllObjects];
}

UIImage *DMUserImage(NSString *name) {
    for (NSString *dir in DMAssetDirs()) {
        for (NSString *ext in @[ @"png", @"jpg", @"jpeg" ]) {
            NSString *path = [NSString stringWithFormat:@"%@/icons/%@.%@", dir, name, ext];
            UIImage *i = [UIImage imageWithContentsOfFile:path];
            if (i && i.size.width > 0) return i;
        }
    }
    return nil;
}

UIImage *DMIconNamed(NSString *name, DMIconKind kind, CGFloat s) {
    if (!gIconCache) gIconCache = [NSMutableDictionary dictionary];
    NSString *key = [NSString stringWithFormat:@"%@@%.0f", name, s];
    UIImage *hit = gIconCache[key];
    if (hit) return hit;

    UIImage *out = nil;
    UIImage *src = DMUserImage(name);
    if (src) {
        CGImageAlphaInfo ai = CGImageGetAlphaInfo(src.CGImage);
        BOOL opaque = (ai == kCGImageAlphaNone || ai == kCGImageAlphaNoneSkipFirst || ai == kCGImageAlphaNoneSkipLast);
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
        // Квадратная картинка без прозрачности получает скруглённые углы
        if (opaque) [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, s, s) cornerRadius:s * 0.23] addClip];
        [src drawInRect:CGRectMake(0, 0, s, s)];
        out = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    } else {
        out = DMMakeAppIcon(kind, s);
    }
    if (out) gIconCache[key] = out;
    return out;
}

UIImage *DMMakeSoftImage(UIImage *src, CGFloat divisor) {
    if (!src) return nil;
    CGSize sz = CGSizeMake(MAX(8, floor(src.size.width / divisor)), MAX(8, floor(src.size.height / divisor)));
    UIGraphicsBeginImageContextWithOptions(sz, YES, 1.0);
    CGContextSetInterpolationQuality(UIGraphicsGetCurrentContext(), kCGInterpolationHigh);
    [src drawInRect:CGRectMake(0, 0, sz.width, sz.height)];
    UIImage *o = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return o;
}
