#import "DMSettings.h"

static NSString *const kDir = @"/var/mobile/DesktopMode";
static NSString *const kFile = @"/var/mobile/DesktopMode/settings.plist";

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
    _d = [NSMutableDictionary dictionaryWithContentsOfFile:kFile];
    if (!_d) _d = [NSMutableDictionary dictionary];
    return self;
}

- (void)save {
    [[NSFileManager defaultManager] createDirectoryAtPath:kDir
                              withIntermediateDirectories:YES attributes:nil error:nil];
    [_d writeToFile:kFile atomically:YES];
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
