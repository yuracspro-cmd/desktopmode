#import "DMUtil.h"
#import "DMTheme.h"
#import "DMApps.h"
#import "DMIcons.h"
#import "DMSettings.h"
#import <sys/sysctl.h>
#import <objc/runtime.h>


static UILabel *DMLabel(CGRect f, CGFloat size, CGFloat weight, UIColor *color) {
    UILabel *l = [[UILabel alloc] initWithFrame:f];
    l.font = DMFont(size, weight);
    l.textColor = color;
    return l;
}

#pragma mark - Files

@implementation DMFilesContent {
    UILabel *_pathLabel;
    UITableView *_table;
    NSString *_path;
    NSArray<NSString *> *_entries;
}

// Тема сменилась: ячейки перерисовываются с новыми цветами текста
- (void)dm_themeDidChange {
    [_table reloadData];
}

- (instancetype)initWithFrame:(CGRect)f {
    self = [super initWithFrame:f];
    if (!self) return nil;

    self.backgroundColor = [UIColor clearColor];

    _pathLabel = [[UILabel alloc] initWithFrame:CGRectMake(14, 6, f.size.width - 28, 22)];
    _pathLabel.font = DMFont(12, 0.23);
    _pathLabel.textColor = [UIColor colorWithWhite:0.40 alpha:1];
    _pathLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self addSubview:_pathLabel];

    _table = [[UITableView alloc] initWithFrame:CGRectMake(0, 32, f.size.width, f.size.height - 32)
                                          style:UITableViewStylePlain];
    _table.dataSource = self;
    _table.rowHeight = 30;
    _table.backgroundColor = [UIColor clearColor];
    _table.separatorColor = [UIColor colorWithWhite:0 alpha:0.06];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self addSubview:_table];

    [self loadPath:@"/var/mobile"];
    return self;
}

- (BOOL)isDirectory:(NSString *)name {
    if ([name isEqualToString:@".."]) return YES;
    BOOL isDir = NO;
    NSString *full = [_path stringByAppendingPathComponent:name];
    [[NSFileManager defaultManager] fileExistsAtPath:full isDirectory:&isDir];
    return isDir;
}

- (void)loadPath:(NSString *)path {
    NSArray *raw = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:path error:nil];
    _path = [path copy];

    NSMutableArray *dirs = [NSMutableArray array];
    NSMutableArray *files = [NSMutableArray array];
    for (NSString *n in raw) {
        if ([n hasPrefix:@"."]) continue;
        BOOL isDir = NO;
        [[NSFileManager defaultManager] fileExistsAtPath:[path stringByAppendingPathComponent:n]
                                             isDirectory:&isDir];
        if (isDir) [dirs addObject:n]; else [files addObject:n];
    }
    NSComparator cmp = ^NSComparisonResult(NSString *a, NSString *b) {
        return [a caseInsensitiveCompare:b];
    };
    [dirs sortUsingComparator:cmp];
    [files sortUsingComparator:cmp];

    NSMutableArray *all = [NSMutableArray array];
    if (![path isEqualToString:@"/"]) [all addObject:@".."];
    [all addObjectsFromArray:dirs];
    [all addObjectsFromArray:files];
    _entries = all;

    _pathLabel.text = [NSString stringWithFormat:@"%@   (%lu)", path, (unsigned long)(dirs.count + files.count)];
    [_table reloadData];
    [_table setContentOffset:CGPointZero animated:NO];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return (NSInteger)_entries.count;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *rid = @"dmcell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:rid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid];
        cell.backgroundColor = [UIColor clearColor];
        cell.textLabel.font = [UIFont systemFontOfSize:14];
        cell.textLabel.highlightedTextColor = [UIColor whiteColor];
        UIView *sel = [[UIView alloc] init];
        sel.backgroundColor = [UIColor colorWithRed:0.22 green:0.50 blue:0.98 alpha:0.95];
        cell.selectedBackgroundView = sel;
    }
    NSString *name = _entries[(NSUInteger)ip.row];
    cell.textLabel.text = name;
    cell.textLabel.textColor = DMThemeColor(DMThemeText);
    DMThemeSkipTextColor(cell.textLabel);
    cell.imageView.image = DMMakeRowGlyph([self isDirectory:name], 18);
    return cell;
}

- (void)dm_clickAtPoint:(CGPoint)p count:(NSInteger)count {
    CGPoint tp = [_table convertPoint:p fromView:self];
    NSIndexPath *ip = [_table indexPathForRowAtPoint:tp];
    if (!ip) return;
    [_table selectRowAtIndexPath:ip animated:NO scrollPosition:UITableViewScrollPositionNone];
    if (count < 2) return;

    NSString *name = _entries[(NSUInteger)ip.row];
    if (![self isDirectory:name]) return;
    if ([name isEqualToString:@".."]) {
        [self loadPath:[_path stringByDeletingLastPathComponent]];
    } else {
        [self loadPath:[_path stringByAppendingPathComponent:name]];
    }
}

@end

#pragma mark - Notes

@implementation DMNotesContent

- (instancetype)initWithFrame:(CGRect)f {
    self = [super initWithFrame:f];
    if (!self) return nil;

    self.backgroundColor = [UIColor clearColor];

    _textView = [[UITextView alloc] initWithFrame:self.bounds];
    _textView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _textView.backgroundColor = [UIColor clearColor];
    _textView.textColor = [UIColor colorWithWhite:0.12 alpha:1];
    _textView.font = [UIFont systemFontOfSize:17];
    _textView.textContainerInset = UIEdgeInsetsMake(16, 14, 16, 14);
    _textView.autocorrectionType = UITextAutocorrectionTypeNo;
    _textView.autocapitalizationType = UITextAutocapitalizationTypeNone;
    // Системная клавиатура на телефоне не нужна: печатаем своей или Bluetooth-клавиатурой.
    _textView.inputView = [[UIView alloc] initWithFrame:CGRectZero];
    _textView.text = @"Notes\n\nClick here with the touchpad, then type with the slide-out keyboard on the phone or with a Bluetooth keyboard.\n";
    [self addSubview:_textView];
    return self;
}

@end

#pragma mark - Browser

// Страница: UIWebView, клики и ввод передаются через JavaScript
@interface DMWebPane : UIView <UIKeyInput, DMPointerTarget>
@property (nonatomic, strong, readonly) UIWebView *web;
@end

@implementation DMWebPane {
    BOOL _wantsInput;
    UIView *_emptyInput;
}

- (instancetype)initWithFrame:(CGRect)f {
    self = [super initWithFrame:f];
    if (!self) return nil;
    _web = [[UIWebView alloc] initWithFrame:self.bounds];
    _web.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _web.scalesPageToFit = YES;
    _web.backgroundColor = [UIColor whiteColor];
    [self addSubview:_web];
    _emptyInput = [[UIView alloc] initWithFrame:CGRectZero];
    return self;
}

- (BOOL)canBecomeFirstResponder { return YES; }
- (UIView *)inputView { return _emptyInput; }

- (BOOL)resignFirstResponder {
    [_web stringByEvaluatingJavaScriptFromString:@"if(document.activeElement)document.activeElement.blur();"];
    return [super resignFirstResponder];
}

static NSString *DMJSEscape(NSString *t) {
    t = [t stringByReplacingOccurrencesOfString:@"\\" withString:@"\\\\"];
    t = [t stringByReplacingOccurrencesOfString:@"\"" withString:@"\\\""];
    t = [t stringByReplacingOccurrencesOfString:@"\n" withString:@"\\n"];
    t = [t stringByReplacingOccurrencesOfString:@"\r" withString:@""];
    return t;
}

- (BOOL)dm_wantsKeyInput { return _wantsInput; }

- (void)dm_clickAtPoint:(CGPoint)p count:(NSInteger)count {
    CGPoint wp = [_web convertPoint:p fromView:self];
    CGFloat bw = MAX(1.0, _web.bounds.size.width);
    NSString *js = [NSString stringWithFormat:
        @"(function(px,py,bw){var k=window.innerWidth/bw;var x=px*k,y=py*k;"
        "var e=document.elementFromPoint(x,y);if(!e)return '';"
        "var t=e.tagName;"
        "if(t=='INPUT'){var ty=(e.type||'').toLowerCase();"
        " if(ty=='checkbox'||ty=='radio'||ty=='button'||ty=='submit'||ty=='reset'||ty=='image'||ty=='file'){e.click();return 'click';}}"
        "if(t=='INPUT'||t=='TEXTAREA'||e.isContentEditable){e.focus();return 'input';}"
        "function fire(n,type){var v=document.createEvent('MouseEvents');"
        " v.initMouseEvent(type,true,true,window,1,x,y,x,y,false,false,false,false,0,null);return n.dispatchEvent(v);}"
        "fire(e,'mousedown');fire(e,'mouseup');var ok=fire(e,'click');"
        "var a=e;while(a&&a.tagName!='A')a=a.parentNode;"
        "if(ok&&a&&a.href&&a.href.indexOf('javascript:')!=0){window.location.href=a.href;}"
        "return 'click';})(%f,%f,%f)", wp.x, wp.y, bw];
    NSString *res = [_web stringByEvaluatingJavaScriptFromString:js];
    _wantsInput = [res isEqualToString:@"input"];
}

- (BOOL)hasText { return YES; }

- (void)insertText:(NSString *)text {
    NSString *js = [NSString stringWithFormat:
        @"(function(t){var e=document.activeElement;if(!e)return;"
        "if(e.tagName=='INPUT'||e.tagName=='TEXTAREA'||e.isContentEditable){"
        " if(!document.execCommand('insertText',false,t)){"
        "  if(e.value!==undefined){var s=e.selectionStart,en=e.selectionEnd;"
        "   e.value=e.value.slice(0,s)+t+e.value.slice(en);e.selectionStart=e.selectionEnd=s+t.length;"
        "   e.dispatchEvent(new Event('input',{bubbles:true}));}}}})(\"%@\")", DMJSEscape(text)];
    [_web stringByEvaluatingJavaScriptFromString:js];
}

- (void)deleteBackward {
    [_web stringByEvaluatingJavaScriptFromString:@"document.execCommand('delete');"];
}

- (void)pressEnter {
    [_web stringByEvaluatingJavaScriptFromString:
        @"(function(){var e=document.activeElement;if(!e)return;"
        "if(e.tagName=='TEXTAREA'||e.isContentEditable){document.execCommand('insertLineBreak');return;}"
        "function ke(t){var v=document.createEvent('Event');v.initEvent(t,true,true);"
        " try{Object.defineProperty(v,'keyCode',{get:function(){return 13}});"
        " Object.defineProperty(v,'which',{get:function(){return 13}});"
        " Object.defineProperty(v,'key',{get:function(){return 'Enter'}});}catch(x){}"
        " return e.dispatchEvent(v);}"
        "var ok=ke('keydown');ke('keypress');ke('keyup');"
        "if(ok&&e.tagName=='INPUT'&&e.form){"
        " var b=e.form.querySelector('input[type=submit],button[type=submit],button:not([type])');"
        " if(b){b.click();}else{e.form.submit();}}})()"];
}

@end

@interface DMBrowserContent () <UIWebViewDelegate>
@end

@implementation DMBrowserContent {
    UIView *_bar;
    UIButton *_back, *_fwd, *_reload;
    UITextField *_url;
    DMWebPane *_pane;
}

static UIButton *DMToolButton(NSString *title, CGFloat size) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(0, 0, 34, 30);
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:[UIColor colorWithWhite:0.25 alpha:1] forState:UIControlStateNormal];
    [b setTitleColor:[UIColor colorWithWhite:0.7 alpha:1] forState:UIControlStateDisabled];
    b.titleLabel.font = DMFont(size, 0.23);
    return b;
}

- (instancetype)initWithFrame:(CGRect)f {
    self = [super initWithFrame:f];
    if (!self) return nil;
    self.backgroundColor = [UIColor whiteColor];

    if ([[DMSettings shared] boolForKey:@"desktopUA" default:NO]) {
        [[NSUserDefaults standardUserDefaults] registerDefaults:@{
            @"UserAgent": @"Mozilla/5.0 (Macintosh; Intel Mac OS X 10_12_6) AppleWebKit/603.3.8 (KHTML, like Gecko) Version/10.1.2 Safari/603.3.8" }];
    }

    _bar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, f.size.width, 44)];
    _bar.backgroundColor = [UIColor colorWithWhite:0.94 alpha:1];
    _bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self addSubview:_bar];

    _back = DMToolButton(@"‹", 26);
    _fwd = DMToolButton(@"›", 26);
    _reload = DMToolButton(@"↻", 18);
    [_back addTarget:self action:@selector(goBack) forControlEvents:UIControlEventTouchUpInside];
    [_fwd addTarget:self action:@selector(goForward) forControlEvents:UIControlEventTouchUpInside];
    [_reload addTarget:self action:@selector(reloadPage) forControlEvents:UIControlEventTouchUpInside];
    [_bar addSubview:_back];
    [_bar addSubview:_fwd];
    [_bar addSubview:_reload];

    _url = [[UITextField alloc] initWithFrame:CGRectZero];
    _url.backgroundColor = [UIColor colorWithWhite:0.86 alpha:1];
    _url.layer.cornerRadius = 8;
    _url.font = [UIFont systemFontOfSize:14];
    _url.textColor = [UIColor colorWithWhite:0.1 alpha:1];
    _url.placeholder = @"Search or enter website name";
    _url.autocorrectionType = UITextAutocorrectionTypeNo;
    _url.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _url.keyboardType = UIKeyboardTypeURL;
    _url.clearButtonMode = UITextFieldViewModeNever;
    _url.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 10)];
    _url.leftViewMode = UITextFieldViewModeAlways;
    _url.inputView = [[UIView alloc] initWithFrame:CGRectZero];
    [_url addTarget:self action:@selector(urlCommit) forControlEvents:UIControlEventEditingDidEndOnExit];
    [_url addTarget:self action:@selector(urlBegan) forControlEvents:UIControlEventEditingDidBegin];
    [_bar addSubview:_url];

    _pane = [[DMWebPane alloc] initWithFrame:CGRectMake(0, 44, f.size.width, f.size.height - 44)];
    _pane.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _pane.web.delegate = self;
    [self addSubview:_pane];

    [self layoutBar];
    [self updateButtons];
    [self loadHome];
    return self;
}

- (void)dealloc {
    _pane.web.delegate = nil;
    [_pane.web stopLoading];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self layoutBar];
}

- (void)layoutBar {
    CGFloat w = self.bounds.size.width;
    _back.center = CGPointMake(24, 22);
    _fwd.center = CGPointMake(58, 22);
    _reload.center = CGPointMake(92, 22);
    _url.frame = CGRectMake(116, 7, MAX(80, w - 116 - 12), 30);
}

- (void)loadHome {
    NSString *html =
        @"<html><head><meta name='viewport' content='width=device-width,initial-scale=1'>"
        "<style>body{font-family:-apple-system,Helvetica;background:#f4f5f7;color:#222;text-align:center;padding-top:90px}"
        "h1{font-weight:600;font-size:34px;margin-bottom:6px}p{color:#888;margin-top:0}"
        "a{display:inline-block;margin:10px;padding:14px 22px;border-radius:12px;background:#fff;color:#0a6cf5;"
        "text-decoration:none;font-size:18px;box-shadow:0 1px 4px rgba(0,0,0,.15)}</style></head><body>"
        "<h1>Browser</h1><p>Type an address or a search above</p>"
        "<a href='https://www.google.com'>Google</a><a href='https://en.wikipedia.org'>Wikipedia</a>"
        "<a href='https://www.bing.com'>Bing</a><a href='https://news.ycombinator.com'>Hacker News</a>"
        "</body></html>";
    [_pane.web loadHTMLString:html baseURL:[NSURL URLWithString:@"about:home"]];
    _url.text = @"";
}

- (NSURL *)URLFromInput:(NSString *)raw {
    NSString *s = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!s.length) return nil;
    if ([s rangeOfString:@"://"].location != NSNotFound) return [NSURL URLWithString:s];
    BOOL host = ([s rangeOfString:@" "].location == NSNotFound &&
                 ([s rangeOfString:@"."].location != NSNotFound || [s hasPrefix:@"localhost"]));
    if (host) return [NSURL URLWithString:[@"https://" stringByAppendingString:s]];
    NSString *q = [s stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
    return [NSURL URLWithString:[@"https://www.google.com/search?q=" stringByAppendingString:q ?: @""]];
}

- (void)urlCommit {
    NSURL *u = [self URLFromInput:_url.text];
    if (u) [_pane.web loadRequest:[NSURLRequest requestWithURL:u]];
}

- (void)urlBegan {
    // выделить весь адрес, чтобы новый текст заменил старый
    dispatch_async(dispatch_get_main_queue(), ^{
        UITextRange *r = [self->_url textRangeFromPosition:self->_url.beginningOfDocument
                                                toPosition:self->_url.endOfDocument];
        if (r) self->_url.selectedTextRange = r;
    });
}

- (void)goBack { if (_pane.web.canGoBack) [_pane.web goBack]; }
- (void)goForward { if (_pane.web.canGoForward) [_pane.web goForward]; }
- (void)reloadPage { [_pane.web reload]; }

- (void)updateButtons {
    _back.enabled = _pane.web.canGoBack;
    _fwd.enabled = _pane.web.canGoForward;
}

- (void)webViewDidStartLoad:(UIWebView *)w {
    _reload.alpha = 0.4;
}

- (void)webViewDidFinishLoad:(UIWebView *)w {
    _reload.alpha = 1.0;
    [self updateButtons];
    NSString *s = w.request.URL.absoluteString;
    if (![s hasPrefix:@"about:"] && !_url.isFirstResponder) _url.text = s;
}

- (void)webView:(UIWebView *)w didFailLoadWithError:(NSError *)error {
    _reload.alpha = 1.0;
    [self updateButtons];
    if (error.code == NSURLErrorCancelled) return;
    NSString *msg = [NSString stringWithFormat:
        @"<html><body style='font-family:Helvetica;text-align:center;padding-top:120px;color:#444'>"
        "<h2>Can't open the page</h2><p>%@</p></body></html>", error.localizedDescription];
    [w loadHTMLString:msg baseURL:nil];
}

@end

#pragma mark - Settings

@interface DMSettingsSidebar : UIView <DMPointerTarget>
@property (nonatomic, copy) void (^onSelect)(NSInteger idx);
@property (nonatomic, assign) NSInteger selected;
- (void)refreshTheme;
- (instancetype)initWithFrame:(CGRect)f items:(NSArray<NSDictionary *> *)items
                   deviceName:(NSString *)name subtitle:(NSString *)sub;
@end

static const CGFloat kSideRowTop = 132.0;
static const CGFloat kSideRowH = 34.0;

@implementation DMSettingsSidebar {
    NSArray<NSDictionary *> *_items;
    UIView *_hl;
    NSMutableArray<UILabel *> *_titles;
}

- (instancetype)initWithFrame:(CGRect)f items:(NSArray<NSDictionary *> *)items
                   deviceName:(NSString *)name subtitle:(NSString *)sub {
    self = [super initWithFrame:f];
    if (!self) return nil;
    _items = items;
    self.backgroundColor = [UIColor colorWithWhite:0.925 alpha:1];

    // «поиск» (декоративный)
    UIView *search = [[UIView alloc] initWithFrame:CGRectMake(12, 14, f.size.width - 24, 28)];
    search.backgroundColor = [UIColor colorWithWhite:0.86 alpha:1];
    search.layer.cornerRadius = 8;
    [self addSubview:search];
    UILabel *sl = DMLabel(CGRectMake(12, 0, 150, 28), 13, 0.0, [UIColor colorWithWhite:0.55 alpha:1]);
    sl.text = @"Search";
    [search addSubview:sl];

    // «профиль»
    UIView *av = [[UIView alloc] initWithFrame:CGRectMake(14, 56, 44, 44)];
    av.backgroundColor = [UIColor colorWithRed:0.62 green:0.68 blue:0.78 alpha:1];
    av.layer.cornerRadius = 22;
    [self addSubview:av];
    UILabel *ini = DMLabel(av.bounds, 22, 0.23, [UIColor whiteColor]);
    ini.text = @"i";
    ini.textAlignment = NSTextAlignmentCenter;
    [av addSubview:ini];
    UILabel *n = DMLabel(CGRectMake(68, 58, f.size.width - 76, 20), 14, 0.3, [UIColor colorWithWhite:0.1 alpha:1]);
    n.text = name;
    [self addSubview:n];
    UILabel *s = DMLabel(CGRectMake(68, 78, f.size.width - 76, 18), 11, 0.0, [UIColor colorWithWhite:0.45 alpha:1]);
    s.text = sub;
    [self addSubview:s];

    _hl = [[UIView alloc] init];
    _hl.backgroundColor = [UIColor colorWithRed:0.04 green:0.45 blue:0.98 alpha:1];
    _hl.layer.cornerRadius = 8;
    [self addSubview:_hl];

    _titles = [NSMutableArray array];
    for (NSUInteger i = 0; i < items.count; i++) {
        CGFloat y = kSideRowTop + (CGFloat)i * kSideRowH;
        UIView *ic = [[UIView alloc] initWithFrame:CGRectMake(20, y + 5, 24, 24)];
        ic.backgroundColor = items[i][@"color"];
        ic.layer.cornerRadius = 6;
        [self addSubview:ic];
        UILabel *g = DMLabel(ic.bounds, 14, 0.4, [UIColor whiteColor]);
        g.text = items[i][@"glyph"];
        g.textAlignment = NSTextAlignmentCenter;
        [ic addSubview:g];

        UILabel *t = DMLabel(CGRectMake(54, y, f.size.width - 64, kSideRowH), 14, 0.0, [UIColor colorWithWhite:0.1 alpha:1]);
        t.text = items[i][@"title"];
        DMThemeSkipTextColor(t);   // цвет задаёт setSelected: по теме
        [self addSubview:t];
        [_titles addObject:t];
    }
    [self setSelected:0];
    return self;
}

- (void)setSelected:(NSInteger)sel {
    _selected = sel;
    _hl.frame = CGRectMake(10, kSideRowTop + (CGFloat)sel * kSideRowH + 1, self.bounds.size.width - 20, kSideRowH - 2);
    for (NSUInteger i = 0; i < _titles.count; i++) {
        _titles[i].textColor = ((NSInteger)i == sel) ? [UIColor whiteColor] : DMThemeColor(DMThemeText);
    }
}

- (void)refreshTheme {
    [self setSelected:_selected];
}

- (void)dm_clickAtPoint:(CGPoint)p count:(NSInteger)count {
    if (p.y < kSideRowTop) return;
    NSInteger idx = (NSInteger)floor((p.y - kSideRowTop) / kSideRowH);
    if (idx < 0 || idx >= (NSInteger)_items.count) return;
    [self setSelected:idx];
    if (self.onSelect) self.onSelect(idx);
}

@end

static NSString *DMSysctlString(const char *name) {
    size_t sz = 0;
    if (sysctlbyname(name, NULL, &sz, NULL, 0) != 0 || sz == 0) return nil;
    char *buf = malloc(sz + 1);
    if (!buf) return nil;
    if (sysctlbyname(name, buf, &sz, NULL, 0) != 0) { free(buf); return nil; }
    buf[sz] = 0;
    NSString *s = [NSString stringWithUTF8String:buf];
    free(buf);
    return s;
}

// модель -> (название, чип)
static NSArray<NSString *> *DMModelInfo(NSString *machine) {
    NSDictionary *t = @{
        @"iPhone5,1": @[ @"iPhone 5", @"Apple A6 (2 cores, 1.3 GHz)" ],
        @"iPhone5,2": @[ @"iPhone 5", @"Apple A6 (2 cores, 1.3 GHz)" ],
        @"iPhone5,3": @[ @"iPhone 5c", @"Apple A6 (2 cores, 1.3 GHz)" ],
        @"iPhone5,4": @[ @"iPhone 5c", @"Apple A6 (2 cores, 1.3 GHz)" ],
        @"iPhone6,1": @[ @"iPhone 5s", @"Apple A7 (2 cores, 1.3 GHz)" ],
        @"iPhone6,2": @[ @"iPhone 5s", @"Apple A7 (2 cores, 1.3 GHz)" ],
        @"iPhone7,2": @[ @"iPhone 6", @"Apple A8 (2 cores, 1.4 GHz)" ],
        @"iPhone7,1": @[ @"iPhone 6 Plus", @"Apple A8 (2 cores, 1.4 GHz)" ],
        @"iPhone8,1": @[ @"iPhone 6s", @"Apple A9 (2 cores, 1.85 GHz)" ],
        @"iPhone8,2": @[ @"iPhone 6s Plus", @"Apple A9 (2 cores, 1.85 GHz)" ],
        @"iPhone8,4": @[ @"iPhone SE", @"Apple A9 (2 cores, 1.85 GHz)" ],
        @"iPad2,5": @[ @"iPad mini", @"Apple A5 (2 cores, 1 GHz)" ],
        @"iPad2,6": @[ @"iPad mini", @"Apple A5 (2 cores, 1 GHz)" ],
        @"iPad2,7": @[ @"iPad mini", @"Apple A5 (2 cores, 1 GHz)" ],
        @"iPad4,4": @[ @"iPad mini 2", @"Apple A7 (2 cores, 1.3 GHz)" ],
        @"iPad4,5": @[ @"iPad mini 2", @"Apple A7 (2 cores, 1.3 GHz)" ],
        @"iPad4,6": @[ @"iPad mini 2", @"Apple A7 (2 cores, 1.3 GHz)" ],
        @"iPad4,7": @[ @"iPad mini 3", @"Apple A7 (2 cores, 1.3 GHz)" ],
        @"iPad4,8": @[ @"iPad mini 3", @"Apple A7 (2 cores, 1.3 GHz)" ],
        @"iPad5,1": @[ @"iPad mini 4", @"Apple A8 (2 cores, 1.5 GHz)" ],
        @"iPad5,2": @[ @"iPad mini 4", @"Apple A8 (2 cores, 1.5 GHz)" ],
        @"iPhone9,1": @[ @"iPhone 7", @"Apple A10 Fusion (4 cores)" ],
        @"iPhone9,3": @[ @"iPhone 7", @"Apple A10 Fusion (4 cores)" ],
        @"iPhone9,2": @[ @"iPhone 7 Plus", @"Apple A10 Fusion (4 cores)" ],
        @"iPhone9,4": @[ @"iPhone 7 Plus", @"Apple A10 Fusion (4 cores)" ],
    };
    NSArray *r = t[machine];
    if (r) return r;
    return @[ [UIDevice currentDevice].model, [NSString stringWithFormat:@"%lu cores", (unsigned long)[NSProcessInfo processInfo].processorCount] ];
}

static UIImage *DMMakeDeviceImage(void) {
    CGSize sz = CGSizeMake(70, 130);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0);
    [[UIColor colorWithWhite:0.22 alpha:1] setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 2, 62, 126) cornerRadius:11] fill];
    [[UIColor colorWithWhite:0.05 alpha:1] setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(8, 16, 54, 92) cornerRadius:2] fill];
    [[UIColor colorWithRed:0.20 green:0.35 blue:0.75 alpha:1] setFill];
    [[UIBezierPath bezierPathWithRect:CGRectMake(9, 17, 52, 90)] fill];
    [[UIColor colorWithWhite:0.45 alpha:1] setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(27, 111, 16, 16)] fill];
    [[UIColor colorWithWhite:0.12 alpha:1] setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(28, 8, 14, 3) cornerRadius:1.5] fill];
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static NSString *DMBytesString(unsigned long long b) {
    return [NSString stringWithFormat:@"%.1f GB", (double)b / 1000000000.0];
}

@implementation DMSettingsContent {
    DMSettingsSidebar *_side;
    UIScrollView *_detail;
    NSArray<NSDictionary *> *_tabs;
    NSInteger _tab;
    CGFloat _builtWidth;
    CGFloat _y;
}

// Тема сменилась: подписи боковой панели берут цвета у темы сами
- (void)dm_themeDidChange {
    [_side refreshTheme];
}

static const CGFloat kSideW = 210.0;
static const CGFloat kPad = 26.0;

- (instancetype)initWithFrame:(CGRect)f {
    self = [super initWithFrame:f];
    if (!self) return nil;
    self.backgroundColor = [UIColor colorWithWhite:0.955 alpha:1];

    UIColor *blue = [UIColor colorWithRed:0.20 green:0.50 blue:0.98 alpha:1];
    UIColor *grey = [UIColor colorWithWhite:0.55 alpha:1];
    UIColor *purple = [UIColor colorWithRed:0.60 green:0.35 blue:0.90 alpha:1];
    UIColor *green = [UIColor colorWithRed:0.20 green:0.74 blue:0.35 alpha:1];
    UIColor *orange = [UIColor colorWithRed:1.0 green:0.58 blue:0.15 alpha:1];
    UIColor *red = [UIColor colorWithRed:0.95 green:0.30 blue:0.30 alpha:1];
    UIColor *teal = [UIColor colorWithRed:0.20 green:0.68 blue:0.85 alpha:1];
    _tabs = @[
        @{ @"id": @"about",     @"title": @"About",        @"glyph": @"i",  @"color": grey },
        @{ @"id": @"wallpaper", @"title": @"Wallpaper",    @"glyph": @"◐", @"color": blue },
        @{ @"id": @"dock",      @"title": @"Dock",         @"glyph": @"▬", @"color": purple },
        @{ @"id": @"display",   @"title": @"Display",      @"glyph": @"▭", @"color": teal },
        @{ @"id": @"touchpad",  @"title": @"Touchpad",     @"glyph": @"◎", @"color": green },
        @{ @"id": @"performance", @"title": @"Performance", @"glyph": @"▲", @"color": [UIColor colorWithRed:0.35 green:0.35 blue:0.85 alpha:1] },
        @{ @"id": @"browser",   @"title": @"Browser",      @"glyph": @"◉", @"color": orange },
        @{ @"id": @"privacy",   @"title": @"Privacy & Lock", @"glyph": @"●", @"color": red },
    ];

    NSString *machine = DMSysctlString("hw.machine") ?: @"?";
    NSArray *info = DMModelInfo(machine);
    NSString *sub = [NSString stringWithFormat:@"%@ · iOS %@", info[0], [UIDevice currentDevice].systemVersion];

    _side = [[DMSettingsSidebar alloc] initWithFrame:CGRectMake(0, 0, kSideW, f.size.height)
                                               items:_tabs
                                          deviceName:[UIDevice currentDevice].name
                                            subtitle:sub];
    _side.autoresizingMask = UIViewAutoresizingFlexibleHeight;
    __weak DMSettingsContent *ws = self;
    _side.onSelect = ^(NSInteger idx) { [ws showTab:idx]; };
    [self addSubview:_side];

    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(kSideW - 0.5, 0, 0.5, f.size.height)];
    line.backgroundColor = [UIColor colorWithWhite:0 alpha:0.12];
    line.autoresizingMask = UIViewAutoresizingFlexibleHeight;
    [self addSubview:line];

    _detail = [[UIScrollView alloc] initWithFrame:CGRectMake(kSideW, 0, f.size.width - kSideW, f.size.height)];
    _detail.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _detail.alwaysBounceVertical = YES;
    _detail.showsVerticalScrollIndicator = YES;
    [self addSubview:_detail];

    [self showTab:0];
    return self;
}

- (void)dealloc {
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    if (_builtWidth > 0 && fabs(w - _builtWidth) > 1) {
        // окно изменило ширину: пересобираем вкладку (с задержкой, чтобы не тормозить при растягивании)
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(rebuildTab) object:nil];
        [self performSelector:@selector(rebuildTab) withObject:nil afterDelay:0.2];
    }
}

- (void)rebuildTab {
    [self showTab:_tab];
}

- (void)setScreenSize:(CGSize)s {
    _screenSize = s;
    [self showTab:_tab];
}

- (void)setScreenScale:(CGFloat)k {
    _screenScale = k;
    [self showTab:_tab];
}

#pragma mark builders

- (CGFloat)detailWidth { return _detail.bounds.size.width; }

- (void)clearDetail {
    for (UIView *v in [_detail.subviews copy]) [v removeFromSuperview];
    _detail.contentOffset = CGPointZero;
    _y = 18;
}

- (void)addHeading:(NSString *)t {
    UILabel *l = DMLabel(CGRectMake(kPad, _y, [self detailWidth] - 2 * kPad, 26), 20, 0.4, [UIColor colorWithWhite:0.1 alpha:1]);
    l.text = t;
    [_detail addSubview:l];
    _y += 38;
}

- (void)addSectionTitle:(NSString *)t {
    UILabel *l = DMLabel(CGRectMake(kPad + 4, _y, [self detailWidth] - 2 * kPad, 18), 12, 0.3, [UIColor colorWithWhite:0.45 alpha:1]);
    l.text = t;
    [_detail addSubview:l];
    _y += 22;
}

- (void)addNote:(NSString *)t {
    CGFloat w = [self detailWidth] - 2 * kPad - 8;
    UILabel *l = DMLabel(CGRectMake(kPad + 4, _y, w, 10), 12, 0.0, [UIColor colorWithWhite:0.5 alpha:1]);
    l.numberOfLines = 0;
    l.text = t;
    CGSize s = [l sizeThatFits:CGSizeMake(w, 1000)];
    l.frame = CGRectMake(kPad + 4, _y, w, ceil(s.height));
    [_detail addSubview:l];
    _y += ceil(s.height) + 14;
}

// rows: [ @[ "Label", "value" | UIView ] , ... ]
- (void)addCard:(NSArray<NSArray *> *)rows {
    CGFloat w = [self detailWidth] - 2 * kPad;
    const CGFloat rh = 38;
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(kPad, _y, w, rh * rows.count)];
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 10;
    card.layer.borderWidth = 0.5;
    card.layer.borderColor = [UIColor colorWithWhite:0 alpha:0.10].CGColor;
    [_detail addSubview:card];

    for (NSUInteger i = 0; i < rows.count; i++) {
        CGFloat y = rh * (CGFloat)i;
        UILabel *k = DMLabel(CGRectMake(14, y, w * 0.45, rh), 14, 0.0, [UIColor colorWithWhite:0.1 alpha:1]);
        k.text = rows[i][0];
        [card addSubview:k];
        id v = rows[i][1];
        if ([v isKindOfClass:[NSString class]]) {
            UILabel *vl = DMLabel(CGRectMake(w * 0.40, y, w * 0.60 - 14, rh), 14, 0.0, [UIColor colorWithWhite:0.45 alpha:1]);
            vl.text = v;
            vl.textAlignment = NSTextAlignmentRight;
            vl.adjustsFontSizeToFitWidth = YES;
            vl.minimumScaleFactor = 0.7;
            [card addSubview:vl];
        } else if ([v isKindOfClass:[UIView class]]) {
            UIView *cv = v;
            CGRect cf = cv.frame;
            cf.origin.x = w - 14 - cf.size.width;
            cf.origin.y = y + (rh - cf.size.height) / 2;
            cv.frame = cf;
            [card addSubview:cv];
        }
        if (i > 0) {
            UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(14, y, w - 14, 0.5)];
            sep.backgroundColor = [UIColor colorWithWhite:0 alpha:0.09];
            [card addSubview:sep];
        }
    }
    _y += rh * rows.count + 16;
}

- (UISwitch *)switchForKey:(NSString *)key def:(BOOL)def {
    UISwitch *sw = [[UISwitch alloc] init];
    sw.on = [[DMSettings shared] boolForKey:key default:def];
    sw.accessibilityIdentifier = key;
    [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
    return sw;
}

- (UISegmentedControl *)segmentForKey:(NSString *)key titles:(NSArray *)titles def:(NSInteger)def width:(CGFloat)w {
    UISegmentedControl *sc = [[UISegmentedControl alloc] initWithItems:titles];
    sc.frame = CGRectMake(0, 0, w, 28);
    sc.selectedSegmentIndex = [[DMSettings shared] intForKey:key default:def];
    sc.accessibilityIdentifier = key;
    [sc addTarget:self action:@selector(segmentChanged:) forControlEvents:UIControlEventValueChanged];
    return sc;
}

- (UIButton *)pillButton:(NSString *)title action:(SEL)sel {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(0, 0, 220, 30);
    b.backgroundColor = [UIColor colorWithRed:0.04 green:0.45 blue:0.98 alpha:1];
    b.layer.cornerRadius = 8;
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = DMFont(13, 0.23);
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)switchChanged:(UISwitch *)sw {
    NSString *k = sw.accessibilityIdentifier;
    [[DMSettings shared] setBool:sw.isOn forKey:k];
    if (self.onChange) self.onChange(k);
}

- (void)segmentChanged:(UISegmentedControl *)sc {
    NSString *k = sc.accessibilityIdentifier;
    [[DMSettings shared] setInt:sc.selectedSegmentIndex forKey:k];
    if (self.onChange) self.onChange(k);
}

- (void)reloadTapped {
    if (self.onChange) self.onChange(@"reload");
    [self showTab:_tab];
}

#pragma mark tabs

- (void)showTab:(NSInteger)idx {
    _tab = idx;
    _builtWidth = self.bounds.size.width;
    [_side setSelected:idx];
    [self clearDetail];
    NSString *tid = _tabs[(NSUInteger)idx][@"id"];
    if ([tid isEqualToString:@"about"]) [self buildAbout];
    else if ([tid isEqualToString:@"wallpaper"]) [self buildWallpaper];
    else if ([tid isEqualToString:@"dock"]) [self buildDock];
    else if ([tid isEqualToString:@"display"]) [self buildDisplay];
    else if ([tid isEqualToString:@"touchpad"]) [self buildTouchpad];
    else if ([tid isEqualToString:@"performance"]) [self buildPerformance];
    else if ([tid isEqualToString:@"browser"]) [self buildBrowser];
    else [self buildPrivacy];
    _detail.contentSize = CGSizeMake([self detailWidth], _y + 10);
    if (DMThemeIsDark()) DMThemeApplyToView(_detail);
}

- (void)buildAbout {
    [self addHeading:@"About"];

    NSString *mach = DMSysctlString("hw.machine") ?: @"";
    UIImage *devImg = DMUserImage([@"device-" stringByAppendingString:mach]) ?: DMUserImage(@"device");
    UIImageView *dev = [[UIImageView alloc] initWithImage:devImg ?: DMMakeDeviceImage()];
    if (devImg && devImg.size.height > 0) {
        dev.contentMode = UIViewContentModeScaleAspectFit;
        dev.frame = CGRectMake(0, 0, MIN(200, 130 * devImg.size.width / devImg.size.height), 130);
    }
    dev.center = CGPointMake([self detailWidth] / 2, _y + 65);
    [_detail addSubview:dev];
    _y += 140;

    NSString *machine = DMSysctlString("hw.machine") ?: @"?";
    NSArray *info = DMModelInfo(machine);
    UILabel *name = DMLabel(CGRectMake(kPad, _y, [self detailWidth] - 2 * kPad, 30), 24, 0.4, [UIColor colorWithWhite:0.1 alpha:1]);
    name.text = info[0];
    name.textAlignment = NSTextAlignmentCenter;
    [_detail addSubview:name];
    _y += 44;

    unsigned long long mem = [NSProcessInfo processInfo].physicalMemory;
    double gb = (double)mem / (1024.0 * 1024.0 * 1024.0);
    NSString *memStr = (gb >= 0.9) ? [NSString stringWithFormat:@"%.0f GB", round(gb)]
                                   : [NSString stringWithFormat:@"%llu MB", mem / (1024ULL * 1024ULL)];

    [self addCard:@[
        @[ @"Name", [UIDevice currentDevice].name ],
        @[ @"Chip", info[1] ],
        @[ @"Memory", memStr ],
        @[ @"Model identifier", machine ],
        @[ @"Architecture", sizeof(void *) == 4 ? @"armv7 (32-bit)" : @"arm64" ],
    ]];

    [self addSectionTitle:@"DesktopMode"];
    [self addCard:@[
        @[ @"Version", DMTweakVersion() ],
    ]];

    [self addSectionTitle:@"iOS"];
    NSString *build = DMSysctlString("kern.osversion") ?: @"?";
    NSTimeInterval up = [NSProcessInfo processInfo].systemUptime;
    NSString *upStr = [NSString stringWithFormat:@"%dh %dm", (int)(up / 3600), ((int)up % 3600) / 60];
    [self addCard:@[
        @[ @"Version", [NSString stringWithFormat:@"%@ %@", @"iOS", [UIDevice currentDevice].systemVersion] ],
        @[ @"Build", build ],
        @[ @"Uptime", upStr ],
    ]];

    [self addSectionTitle:@"Displays"];
    CGSize nat = [UIScreen mainScreen].nativeBounds.size;
    NSString *ext = (_screenSize.width > 0)
        ? [NSString stringWithFormat:@"%.0f × %.0f", _screenSize.width * _screenScale, _screenSize.height * _screenScale]
        : @"-";
    [self addCard:@[
        @[ @"Built-in display", [NSString stringWithFormat:@"%.0f × %.0f", nat.width, nat.height] ],
        @[ @"External display", ext ],
    ]];

    [self addSectionTitle:@"Storage"];
    NSDictionary *fs = [[NSFileManager defaultManager] attributesOfFileSystemForPath:@"/var" error:nil];
    unsigned long long total = [fs[NSFileSystemSize] unsignedLongLongValue];
    unsigned long long free_ = [fs[NSFileSystemFreeSize] unsignedLongLongValue];
    [self addCard:@[
        @[ @"Data", total ? [NSString stringWithFormat:@"%@ available of %@", DMBytesString(free_), DMBytesString(total)] : @"-" ],
    ]];

    [self addSectionTitle:@"Battery"];
    UIDevice *d = [UIDevice currentDevice];
    d.batteryMonitoringEnabled = YES;
    NSString *lvl = (d.batteryLevel >= 0) ? [NSString stringWithFormat:@"%.0f%%", d.batteryLevel * 100] : @"-";
    NSString *st = @"Unknown";
    switch (d.batteryState) {
        case UIDeviceBatteryStateUnplugged: st = @"On battery"; break;
        case UIDeviceBatteryStateCharging: st = @"Charging"; break;
        case UIDeviceBatteryStateFull: st = @"Full"; break;
        default: break;
    }
    [self addCard:@[ @[ @"Level", lvl ], @[ @"State", st ] ]];

    [self addNote:@"Desktop Mode 0.5"];
}

- (void)buildWallpaper {
    [self addHeading:@"Wallpaper"];

    BOOL custom = (DMLoadUserWallpaper(CGSizeMake(320, 180)) != nil);
    UIImage *prev = DMLoadUserWallpaper(CGSizeMake(320, 180)) ?: DMMakeWallpaper(CGSizeMake(320, 180));
    UIImageView *iv = [[UIImageView alloc] initWithImage:prev];
    iv.frame = CGRectMake(([self detailWidth] - 320) / 2, _y, 320, 180);
    iv.layer.cornerRadius = 10;
    iv.layer.masksToBounds = YES;
    [_detail addSubview:iv];
    _y += 198;

    [self addCard:@[
        @[ @"Current", custom ? @"Your wallpaper" : @"Built-in gradient" ],
        @[ @"Your file", @"/var/mobile/Library/DesktopMode/wallpaper.jpg" ],
        @[ @"Apply changes", [self pillButton:@"Reload wallpaper & icons" action:@selector(reloadTapped)] ],
    ]];

    [self addSectionTitle:@"Icons"];
    NSMutableArray *rows = [NSMutableArray array];
    for (NSString *n in @[ @"files", @"notes", @"browser", @"settings", @"launchpad", @"store", @"apple", @"folder", @"file", @"cursor", @"device" ]) {
        [rows addObject:@[ [n stringByAppendingString:@".png"], DMUserImage(n) ? @"found" : @"default" ]];
    }
    [self addCard:rows];
    [self addNote:@"Default images come with the package (/Library/DesktopMode). Your own files in /var/mobile/Library/DesktopMode (wallpaper.jpg and icons/NAME.png) override them; settings and installed apps live there too and survive tweak updates: press Reload after changing. Missing files use built-in drawn icons."];
}

- (void)buildDock {
    [self addHeading:@"Dock"];
    [self addCard:@[
        @[ @"Magnify icons under cursor", [self switchForKey:@"magnify" def:YES] ],
        @[ @"Icon size", [self segmentForKey:@"dockSize" titles:@[ @"Small", @"Medium", @"Large" ] def:1 width:210] ],
    ]];
}

- (void)buildDisplay {
    [self addHeading:@"Display"];
    NSString *res = (_screenSize.width > 0)
        ? [NSString stringWithFormat:@"%.0f × %.0f", _screenSize.width, _screenSize.height] : @"-";
    [self addCard:@[
        @[ @"Appearance", [self segmentForKey:@"darkTheme" titles:@[ @"Light", @"Dark" ] def:0 width:160] ],
        @[ @"Window layout", [self segmentForKey:@"tiling" titles:@[ @"Free", @"Tiled" ] def:0 width:160] ],
        @[ @"Desktop resolution", res ],
        @[ @"Scale", [NSString stringWithFormat:@"@%.0fx", _screenScale > 0 ? _screenScale : 1] ],
        @[ @"Menu bar clock", [self segmentForKey:@"clock12" titles:@[ @"24-hour", @"12-hour" ] def:0 width:180] ],
        @[ @"Flip second screen 180°", [self switchForKey:@"secondFlip" def:NO] ],
    ]];
    [self addNote:@"Second screen (iPad) is always shown in landscape: if the iPad is held upright, the desktop is rotated, and the switch above flips it the other way. The picture is drawn for the external screen at its own resolution, 16:9 without bars. With AirPlay the image is compressed, so text can look soft; a cable adapter gives a sharper picture."];
}

- (void)buildTouchpad {
    [self addHeading:@"Touchpad"];
    [self addCard:@[
        @[ @"Pointer speed", [self segmentForKey:@"padSpeed" titles:@[ @"Slow", @"Normal", @"Fast" ] def:1 width:210] ],
    ]];
    [self addSectionTitle:@"Gestures"];
    [self addCard:@[
        @[ @"One finger", @"Move the pointer" ],
        @[ @"Tap", @"Click (twice: double click)" ],
        @[ @"Hold, then move", @"Drag" ],
        @[ @"Two fingers", @"Scroll" ],
    ]];
}

- (void)buildPerformance {
    [self addHeading:@"Performance"];
    [self addCard:@[
        @[ @"Mode", [self segmentForKey:@"perfMode" titles:@[ @"Power saving", @"Balanced", @"Performance" ] def:1 width:300] ],
    ]];
    [self addNote:@"Power saving: no animations, no window shadows, no dock magnification, background checks run less often. Best for battery and a weak connection.\n\nBalanced: everything on (default).\n\nPerformance: like Balanced, plus a window is cached while you drag it, so moving it is smoother."];
}

- (void)buildBrowser {
    [self addHeading:@"Browser"];
    [self addCard:@[
        @[ @"Request desktop websites", [self switchForKey:@"desktopUA" def:NO] ],
    ]];
    [self addNote:@"Applies to browser windows opened after the change. Old iOS 10 has an outdated certificate store, so some modern HTTPS sites may refuse to load."];
}

- (void)buildPrivacy {
    [self addHeading:@"Privacy & Lock"];
    [self addCard:@[
        @[ @"Blank external screen when locked", [self switchForKey:@"blankOnLock" def:YES] ],
        @[ @"Smooth fade on screen off/on", [self switchForKey:@"fadeAnim" def:YES] ],
    ]];
    [self addNote:@"When the phone is locked or the screen turns off, the external display goes black and the touchpad handle is hidden. Everything comes back about a second after unlocking."];
}

@end
