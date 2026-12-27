#import "DMTheme.h"
#import "DMSettings.h"
#import <objc/runtime.h>

NSString *const DMThemeDidChangeNotification = @"ai.local.desktopmode.themeDidChange";

BOOL DMThemeIsDark(void) {
    return [[DMSettings shared] intForKey:@"darkTheme" default:0] == 1;
}

UIColor *DMThemeColor(DMThemeRole role) {
    BOOL d = DMThemeIsDark();
    switch (role) {
        case DMThemeBackground:    return d ? [UIColor colorWithWhite:0.17 alpha:1] : [UIColor colorWithWhite:0.98 alpha:1];
        case DMThemeSidebar:       return d ? [UIColor colorWithWhite:0.12 alpha:1] : [UIColor colorWithWhite:0.93 alpha:1];
        case DMThemeCard:          return d ? [UIColor colorWithWhite:0.24 alpha:1] : [UIColor whiteColor];
        case DMThemeText:          return d ? [UIColor colorWithWhite:0.95 alpha:1] : [UIColor colorWithWhite:0.10 alpha:1];
        case DMThemeSecondaryText: return d ? [UIColor colorWithWhite:0.62 alpha:1] : [UIColor colorWithWhite:0.45 alpha:1];
        case DMThemeSeparator:     return d ? [UIColor colorWithWhite:1 alpha:0.12] : [UIColor colorWithWhite:0 alpha:0.10];
        case DMThemeAccent:        return [UIColor colorWithRed:0.04 green:0.45 blue:0.98 alpha:1];
        case DMThemeSelection:     return d ? [UIColor colorWithWhite:1 alpha:0.14] : [UIColor colorWithWhite:0 alpha:0.08];
        case DMThemeButton:        return d ? [UIColor colorWithWhite:0.34 alpha:1] : [UIColor colorWithWhite:0.92 alpha:1];
    }
    return [UIColor grayColor];
}

#pragma mark - Перекраска готовых вью

static char kOrigBG, kOrigText, kOrigSep, kOrigBtn, kOrigBtnDis, kSkipText;

void DMThemeSkipTextColor(UIView *v) {
    objc_setAssociatedObject(v, &kSkipText, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// Оттенок серого -> тёмный вариант; цветные не трогаем
static UIColor *DMDarkVariant(UIColor *c) {
    CGFloat r = 0, g = 0, b = 0, a = 1, w = 0;
    if ([c getRed:&r green:&g blue:&b alpha:&a]) {
        if (fabs(r - g) > 0.03 || fabs(g - b) > 0.03) return c;
        w = r;
    } else if (![c getWhite:&w alpha:&a]) {
        return c;
    }
    return [UIColor colorWithWhite:0.16 + (1.0 - w) * 0.80 alpha:a];
}

static void DMRecolor(id obj, const void *key, UIColor *(^get)(void), void (^set)(UIColor *), BOOL dark) {
    id orig = objc_getAssociatedObject(obj, key);
    if (!orig) {
        UIColor *cur = get();
        orig = cur ?: (id)[NSNull null];
        objc_setAssociatedObject(obj, key, orig, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UIColor *base = (orig == (id)[NSNull null]) ? nil : (UIColor *)orig;
    set((dark && base) ? DMDarkVariant(base) : base);
}

static void DMApplyRec(UIView *v, BOOL dark) {
    if ([v isKindOfClass:[UISwitch class]] || [v isKindOfClass:[UISegmentedControl class]]) return;

    DMRecolor(v, &kOrigBG, ^UIColor *{ return v.backgroundColor; }, ^(UIColor *c) { v.backgroundColor = c; }, dark);

    if (objc_getAssociatedObject(v, &kSkipText)) {
        // цвет текста выбран по теме самим вью: оставляем как есть
    } else if ([v isKindOfClass:[UILabel class]]) {
        UILabel *l = (UILabel *)v;
        DMRecolor(l, &kOrigText, ^UIColor *{ return l.textColor; }, ^(UIColor *c) { if (c) l.textColor = c; }, dark);
    } else if ([v isKindOfClass:[UITextView class]]) {
        UITextView *t = (UITextView *)v;
        DMRecolor(t, &kOrigText, ^UIColor *{ return t.textColor; }, ^(UIColor *c) { if (c) t.textColor = c; }, dark);
    } else if ([v isKindOfClass:[UITextField class]]) {
        UITextField *t = (UITextField *)v;
        DMRecolor(t, &kOrigText, ^UIColor *{ return t.textColor; }, ^(UIColor *c) { if (c) t.textColor = c; }, dark);
    } else if ([v isKindOfClass:[UITableView class]]) {
        UITableView *t = (UITableView *)v;
        DMRecolor(t, &kOrigSep, ^UIColor *{ return t.separatorColor; }, ^(UIColor *c) { t.separatorColor = c; }, dark);
    } else if ([v isKindOfClass:[UIButton class]]) {
        UIButton *b = (UIButton *)v;
        DMRecolor(b, &kOrigBtn, ^UIColor *{ return [b titleColorForState:UIControlStateNormal]; },
                  ^(UIColor *c) { [b setTitleColor:c forState:UIControlStateNormal]; }, dark);
        DMRecolor(b, &kOrigBtnDis, ^UIColor *{ return [b titleColorForState:UIControlStateDisabled]; },
                  ^(UIColor *c) { [b setTitleColor:c forState:UIControlStateDisabled]; }, dark);
    }

    for (UIView *s in v.subviews) DMApplyRec(s, dark);
}

void DMThemeApplyToView(UIView *root) {
    if (root) DMApplyRec(root, DMThemeIsDark());
}
