#import <UIKit/UIKit.h>

extern BOOL DMThemeIsDark(void) __attribute__((weak_import));
extern NSString *const DMThemeDidChangeNotification __attribute__((weak_import));
static NSString *const kDir = @"/var/mobile/Library/DesktopMode/Data/tgweb";

// Web page: turns cursor clicks and keyboard input into JavaScript.
@interface TGWebPane : UIView <UIKeyInput>
@property (nonatomic, strong) UIWebView *web;
@end

@implementation TGWebPane
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        _web = [[UIWebView alloc] initWithFrame:self.bounds];
        _web.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:_web];
    }
    return self;
}
- (NSString *)js:(NSString *)s { return [_web stringByEvaluatingJavaScriptFromString:s]; }
- (void)dm_clickAtPoint:(CGPoint)p count:(NSInteger)count {
    CGFloat inner = [[self js:@"window.innerWidth"] floatValue];
    CGFloat k = inner > 0 ? self.bounds.size.width / inner : 1;
    [self js:[NSString stringWithFormat:
        @"(function(){var e=document.elementFromPoint(%f,%f);window.__dm=null;if(!e)return;"
         "if(e.tagName=='TEXTAREA'||(e.tagName=='INPUT'&&!/^(submit|button|file|checkbox|radio)$/.test(e.type)))"
         "{window.__dm=e;}else{e.click();}})()", p.x / k, p.y / k]];
}
- (BOOL)dm_wantsKeyInput { return [[self js:@"window.__dm?'1':''"] length] > 0; }
- (BOOL)canBecomeFirstResponder { return YES; }
- (BOOL)hasText { return YES; }
- (void)edit:(NSString *)expr {
    [self js:[NSString stringWithFormat:
        @"(function(){var e=window.__dm;if(!e)return;e.value=%@;['input','keyup'].forEach(function(n){"
         "var v=document.createEvent('Event');v.initEvent(n,true,true);e.dispatchEvent(v);});})()", expr]];
}
- (void)insertText:(NSString *)text {
    if ([text isEqualToString:@"\n"]) { [self pressEnter]; return; }
    NSData *d = [NSJSONSerialization dataWithJSONObject:@[text] options:0 error:NULL];
    NSString *a = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
    [self edit:[NSString stringWithFormat:@"e.value+%@[0]", a]];
}
- (void)deleteBackward { [self edit:@"e.value.slice(0,-1)"]; }
- (void)pressEnter {
    [self js:@"(function(){var e=window.__dm;if(!e||!e.form)return;"
              "var b=e.form.querySelector('button');if(b){b.click();}else{e.form.submit();}})()"];
}
@end

// Window content: address bar and the page.
@interface TGWebView : UIView
@end

@implementation TGWebView {
    UITextField *_url;
    UIButton *_go;
    TGWebPane *_pane;
}
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _url = [UITextField new];
        _url.borderStyle = UITextBorderStyleRoundedRect;
        _url.placeholder = @"https://my-server.onrender.com";
        _url.font = [UIFont systemFontOfSize:13];
        _url.autocapitalizationType = UITextAutocapitalizationTypeNone;
        _url.autocorrectionType = UITextAutocorrectionTypeNo;
        _go = [UIButton buttonWithType:UIButtonTypeSystem];
        [_go setTitle:@"Open" forState:UIControlStateNormal];
        [_go addTarget:self action:@selector(open) forControlEvents:UIControlEventTouchUpInside];
        _pane = [TGWebPane new];
        [self addSubview:_url];
        [self addSubview:_go];
        [self addSubview:_pane];
        [self applyTheme];
        if (&DMThemeDidChangeNotification != NULL)
            [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme)
                                                         name:DMThemeDidChangeNotification object:nil];
        _url.text = [NSString stringWithContentsOfFile:[kDir stringByAppendingPathComponent:@"url.txt"]
                                              encoding:NSUTF8StringEncoding error:NULL];
        if (_url.text.length) [self open];
    }
    return self;
}
- (void)applyTheme {
    BOOL dark = DMThemeIsDark != NULL && DMThemeIsDark();
    self.backgroundColor = [UIColor colorWithWhite:dark ? 0.17 : 0.98 alpha:1];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    _url.frame = CGRectMake(6, 5, w - 72, 28);
    _go.frame = CGRectMake(w - 62, 5, 56, 28);
    _pane.frame = CGRectMake(0, 38, w, h - 38);
}
- (void)open {
    NSString *s = [_url.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!s.length) return;
    if ([s rangeOfString:@"://"].location == NSNotFound) s = [@"https://" stringByAppendingString:s];
    NSURL *u = [NSURL URLWithString:s];
    if (![u.scheme isEqualToString:@"https"]) return;
    _url.text = s;
    [[NSFileManager defaultManager] createDirectoryAtPath:kDir withIntermediateDirectories:YES attributes:nil error:NULL];
    [s writeToFile:[kDir stringByAppendingPathComponent:@"url.txt"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    [_pane.web loadRequest:[NSURLRequest requestWithURL:u]];
}
- (void)dm_appWillClose { [_pane.web stopLoading]; }
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
@end
