#import "DMSettings.h"
#import "DMUtil.h"

// Старое место (до 0.8.0): оттуда настройки переносятся один раз
static NSString *const kOldFile = @"/var/mobile/DesktopMode/settings.plist";

static NSString *DMSettingsFile(void) {
    return [DMDataDirectory() stringByAppendingPathComponent:@"settings.plist"];
}

@implementation DMSettings {
    NSMutableDictionary *_d;
}

+ (instancetype)shared {
    static DMSettings *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [[DMSettings alloc] init]; });
    return s;
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _d = [NSMutableDictionary dictionaryWithContentsOfFile:DMSettingsFile()];
    if (!_d) {
        _d = [NSMutableDictionary dictionaryWithContentsOfFile:kOldFile];   // миграция
        if (_d) [_d writeToFile:DMSettingsFile() atomically:YES];
    }
    if (!_d) _d = [NSMutableDictionary dictionary];
    return self;
}

- (void)save {
    [_d writeToFile:DMSettingsFile() atomically:YES];
}

- (BOOL)boolForKey:(NSString *)key default:(BOOL)def {
    id v = _d[key];
    return v ? [v boolValue] : def;
}

- (NSInteger)intForKey:(NSString *)key default:(NSInteger)def {
    id v = _d[key];
    return v ? [v integerValue] : def;
}

- (void)setBool:(BOOL)v forKey:(NSString *)key {
    _d[key] = @(v);
    [self save];
}

- (NSString *)stringForKey:(NSString *)key {
    id v = _d[key];
    return [v isKindOfClass:[NSString class]] ? v : nil;
}

- (void)setInt:(NSInteger)v forKey:(NSString *)key {
    _d[key] = @(v);
    [self save];
}

@end

NSInteger DMPerfMode(void) {
    // Слабые устройства (512 МБ ОЗУ: iPad mini 1, iPhone 4s) по умолчанию в режиме экономии
    NSInteger def = ([NSProcessInfo processInfo].physicalMemory < 700ULL * 1024ULL * 1024ULL) ? 0 : 1;
    return [[DMSettings shared] intForKey:@"perfMode" default:def];
}

double DMAnimDuration(double normal) {
    return DMPerfMode() == 0 ? 0.0 : normal;
}
