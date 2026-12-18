#import "TGDemoAppConfiguration.h"

static NSString *const TGDemoConfigurationKey = @"tange_demo_app_configuration";

@implementation TGDemoAppConfiguration
- (instancetype)initWithEnvironment:(TGDemoAPIEnvironment)environment
                             appID:(NSString *)appID packageName:(NSString *)packageName {
    if ((self = [super init])) {
        _environment = environment == TGDemoAPIEnvironmentProduction ? environment : TGDemoAPIEnvironmentTest;
        _appID = [[appID stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] copy];
        _packageName = [[packageName stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] copy];
    }
    return self;
}
+ (instancetype)preset:(TGDemoAPIEnvironment)environment {
    if (environment == TGDemoAPIEnvironmentProduction) {
        NSURL *file = [NSBundle.mainBundle URLForResource:@"demo-production-id" withExtension:@"txt"];
        NSString *preset = file ? [NSString stringWithContentsOfURL:file encoding:NSUTF8StringEncoding error:nil] : nil;
        if (preset.length && [preset rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location == NSNotFound)
            return [[self alloc] initWithEnvironment:environment appID:preset packageName:@"com.tange365.icam365"];
    }
    return [[self alloc] initWithEnvironment:environment
        appID:environment == TGDemoAPIEnvironmentProduction ? @"YOUR_PRODUCTION_APP_ID" : @"1553153"
        packageName:@"com.tange365.icam365"];
}
+ (instancetype)loadFromDefaults:(NSUserDefaults *)defaults {
    NSDictionary *saved = [defaults dictionaryForKey:TGDemoConfigurationKey];
    TGDemoAPIEnvironment environment = [saved[@"environment"] isEqual:@"production"]
        ? TGDemoAPIEnvironmentProduction : TGDemoAPIEnvironmentTest;
    TGDemoAppConfiguration *preset = [self preset:environment];
    NSString *(^read)(NSString *, NSString *) = ^NSString *(NSString *key, NSString *fallback) {
        id value = saved[key];
        NSString *text = [value isKindOfClass:NSString.class]
            ? [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] : @"";
        return text.length ? text : fallback;
    };
    return [[self alloc] initWithEnvironment:environment appID:read(@"appId", preset.appID)
                               packageName:read(@"packageName", preset.packageName)];
}
- (BOOL)saveToDefaults:(NSUserDefaults *)defaults error:(NSError **)error {
    if (!self.appID.length || !self.packageName.length) {
        if (error) *error = [NSError errorWithDomain:@"TangeDemoConfiguration" code:1
            userInfo:@{NSLocalizedDescriptionKey: @"App ID 和包名不能为空"}];
        return NO;
    }
    [defaults setObject:@{@"environment": self.environment == TGDemoAPIEnvironmentProduction ? @"production" : @"test",
                         @"appId": self.appID, @"packageName": self.packageName} forKey:TGDemoConfigurationKey];
    return YES;
}
- (NSString *)environmentLabel {
    return self.environment == TGDemoAPIEnvironmentProduction ? @"正式环境" : @"测试环境";
}
- (NSString *)openAPIHost {
    return self.environment == TGDemoAPIEnvironmentProduction
        ? @"https://openapi-cn01.tange365.com" : @"https://openapi-test.tange365.com";
}
- (NSString *)summary {
    return [NSString stringWithFormat:@"%@ · App ID %@\n%@\n%@", self.environmentLabel, self.appID, self.packageName, self.openAPIHost];
}
- (NSDictionary *)sdkOptions {
    return @{@"appId": self.appID, @"packageName": self.packageName, @"environment": self.environment == TGDemoAPIEnvironmentProduction ? @"production" : @"test",
             @"testMode": @(self.environment == TGDemoAPIEnvironmentTest)};
}
- (BOOL)isEqual:(id)object {
    if (object == self) return YES;
    if (![object isKindOfClass:TGDemoAppConfiguration.class]) return NO;
    TGDemoAppConfiguration *other = object;
    return self.environment == other.environment && [self.appID isEqual:other.appID] && [self.packageName isEqual:other.packageName];
}
- (NSUInteger)hash { return self.environment ^ self.appID.hash ^ self.packageName.hash; }
@end
