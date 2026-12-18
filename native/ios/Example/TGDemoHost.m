#import "TGDemoHost.h"
#import <Security/Security.h>
#import <TangeAds/TangeAds.h>
#import <TangeAds/TGDiagnostics.h>

static NSString *const TGConsentKey = @"demo.consent.v1";
static NSString *TGString(id value) { return [value isKindOfClass:NSString.class] ? value : @""; }
static NSDictionary *TGMap(id value) { return [value isKindOfClass:NSDictionary.class] ? value : @{}; }

@interface TGDemoHost () <NSURLSessionTaskDelegate>
@property(nonatomic, strong) TGDemoAppConfiguration *config;
@property(nonatomic, copy) NSString *openHost;
@property(nonatomic, copy) NSDictionary *identity;
@property(nonatomic) NSUInteger generation;
@end

@implementation TGDemoHost
- (instancetype)init {
    if ((self = [super init])) {
        _config = [TGDemoAppConfiguration loadFromDefaults:NSUserDefaults.standardUserDefaults];
        _openHost = _config.openAPIHost;
    }
    return self;
}
- (BOOL)consent { return [NSUserDefaults.standardUserDefaults boolForKey:TGConsentKey]; }
- (void)accept { [NSUserDefaults.standardUserDefaults setBool:YES forKey:TGConsentKey]; }
- (NSString *)businessHost {
    return self.config.environment == TGDemoAPIEnvironmentTest ? @"https://api-test.tange365.com" : @"https://api.plt.tange365.com";
}
- (NSDictionary *)options {
    NSMutableDictionary *options = self.config.sdkOptions.mutableCopy;
    options[@"businessApiHost"] = self.businessHost;
    options[@"openApiHost"] = self.openHost;
    if (self.identity) [options addEntriesFromDictionary:self.identity];
    return options;
}
- (NSDictionary *)key {
    return @{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
             (__bridge id)kSecAttrService:@"TangeNativeDemo.session.v1",
             (__bridge id)kSecAttrAccount:@"current"};
}
- (void)logout {
    self.generation++;
    self.identity = nil;
    SecItemDelete((__bridge CFDictionaryRef)self.key);
    [TangeAds updateUserInfo:0 token:@""];
}
- (void)saveIdentity:(id)data reply:(TGDemoReply)reply {
    NSDictionary *row = TGMap(data);
    NSString *token = TGString(row[@"token"]);
    NSString *uid = [(row[@"id"] ?: row[@"userId"]) description];
    if (!self.consent || !uid.length || [uid rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location != NSNotFound ||
        uid.longLongValue < 1 || uid.longLongValue > INT_MAX || !token.length ||
        [token rangeOfCharacterFromSet:NSCharacterSet.newlineCharacterSet].location != NSNotFound) {
        reply(nil, @"登录信息无效，请重试", NO); return;
    }
    NSDictionary *info = @{@"userId":@(uid.integerValue), @"token":token, @"nickname":TGString(row[@"nickname"])};
    NSMutableDictionary *item = self.key.mutableCopy;
    item[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
    item[(__bridge id)kSecValueData] = [NSJSONSerialization dataWithJSONObject:@{@"config":self.config.sdkOptions, @"identity":info} options:0 error:nil];
    SecItemDelete((__bridge CFDictionaryRef)self.key);
    if (SecItemAdd((__bridge CFDictionaryRef)item, NULL) != errSecSuccess) {
        reply(nil, @"无法保存登录状态，请重试", NO); return;
    }
    self.identity = info;
    reply(info, nil, NO);
}
- (void)restore:(TGDemoReply)reply {
    if (!self.consent) { reply(nil,nil,NO); return; }
    [TangeAds getCachedServices:self.config.sdkOptions completion:^(NSDictionary *ep, NSError *error) {
        NSString *host = TGString(ep[@"openApiHost"]);
        if ([host hasPrefix:@"https://"]) self.openHost = host;
        [self readSession:reply];
    }];
}
- (void)readSession:(TGDemoReply)reply {
    NSMutableDictionary *query = self.key.mutableCopy;
    query[(__bridge id)kSecReturnData] = @YES;
    CFTypeRef value = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &value);
    if (status == errSecItemNotFound) { reply(nil,nil,NO); return; }
    if (status != errSecSuccess) { reply(nil,@"请解锁设备后重试",NO); return; }
    NSDictionary *saved = TGMap([NSJSONSerialization JSONObjectWithData:CFBridgingRelease(value) options:0 error:nil]);
    if (![saved[@"config"] isEqual:self.config.sdkOptions] || !TGString(TGMap(saved[@"identity"])[@"token"]).length) {
        [self logout]; reply(nil,nil,NO); return;
    }
    self.identity = saved[@"identity"];
    [self request:@"/v2/auth/token" body:nil reply:^(id data, NSString *error, BOOL expired) {
        if (expired || (!error && ![TGMap(data)[@"user_id"] isEqual:self.identity[@"userId"]])) {
            [self logout]; reply(nil,@"登录已失效，请重新登录",YES);
        } else {
            reply(error ? nil : self.identity,error,NO);
        }
    }];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
 willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
 completionHandler:(void (^)(NSURLRequest *))completion { completion(nil); }
- (void)request:(NSString *)path body:(NSDictionary *)body reply:(TGDemoReply)reply {
    BOOL business = [path hasPrefix:@"/app/"];
    NSString *host = business ? self.businessHost : self.openHost;
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[host stringByAppendingString:path]]];
    r.timeoutInterval = 15;
    r.HTTPMethod = body ? @"POST" : @"GET";
    NSDictionary *app = NSBundle.mainBundle.infoDictionary;
    NSString *build = app[@"CFBundleVersion"];
    NSString *version = app[@"CFBundleShortVersionString"];
    NSMutableDictionary *headers = TangeAds.versionHeaders.mutableCopy;
    [headers addEntriesFromDictionary:@{@"Accept":@"application/json", @"Content-Type":@"application/json; charset=utf-8",
        @"X-Tg-App-Version":version, @"Accept-Language":@"zh-cn"}];
    if (!business) {
        [headers addEntriesFromDictionary:@{@"Authorization":self.identity[@"token"], @"X-Tg-App-Id":self.config.appID,
            @"X-Tg-App-Pkgname":self.config.packageName, @"X-Tg-Platform":@"ios", @"X-Tg-App-Platform":@"ios"}];
    }
    r.allHTTPHeaderFields = headers;
    if (body) {
        NSMutableDictionary *payload = body.mutableCopy;
        if (business) [payload addEntriesFromDictionary:@{@"appid":self.config.appID, @"pkgname":self.config.packageName,
            @"platform":@"ios", @"version":version, @"version_no":build, @"app_version_no":build,
            @"appstore":@"default", @"country_code":@"CN", @"language":@"zh-cn"}];
        r.HTTPBody = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    }
    NSUInteger generation = self.generation;
    NSURLSession *session = [NSURLSession sessionWithConfiguration:NSURLSessionConfiguration.ephemeralSessionConfiguration
                                                          delegate:self delegateQueue:nil];
    [[session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger http = [(NSHTTPURLResponse *)response statusCode];
        NSDictionary *json = data ? TGMap([NSJSONSerialization JSONObjectWithData:data options:0 error:nil]) : @{};
        BOOL expired = !business && (http == 401 || [json[@"code"] isEqual:@401]);
        BOOL ok = http == 200 && [json[@"ok"] isEqual:@1] && (business || [json[@"code"] isEqual:@200]);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.generation != generation) return;
            reply(ok ? json[@"data"] : nil, ok ? nil : (error ? @"网络请求失败，请重试" :
                  ([path isEqual:@"/app/user/login"] ? @"登录失败，请检查账号和密码" : @"请求失败，请重试")), expired);
        });
    }] resume];
    [session finishTasksAndInvalidate];
}
- (void)login:(NSString *)account password:(NSString *)password area:(NSString *)area reply:(TGDemoReply)reply {
    if (!self.consent) { reply(nil,@"请先同意协议",NO); return; }
    [self request:@"/app/user/login" body:@{@"username":account,@"pwd":password,@"area_code":area}
            reply:^(id data, NSString *error, BOOL expired) {
        if (error) reply(nil,error,NO); else [self saveIdentity:data reply:reply];
    }];
}
- (void)scan:(UIViewController *)presenter reply:(TGDemoReply)reply {
    if (!self.consent) { reply(nil,@"请先同意协议",NO); return; }
    [TGDiagnostics scanFromViewController:presenter completion:^(NSString *code, NSError *error) {
        if (!code.length) { reply(nil,error ? @"扫码失败，请重试" : nil,NO); return; }
        [TGDiagnostics authenticateCode:code options:self.options completion:^(NSDictionary *info, NSError *error) {
            [self saveIdentity:info reply:reply];
        }];
    }];
}
- (void)policy:(BOOL)privacy reply:(TGDemoReply)reply {
    [self request:privacy ? @"/app/privacy/detail/url" : @"/app/protocol/detail/url" body:@{} reply:reply];
}
- (void)devices:(NSInteger)offset reply:(TGDemoReply)reply {
    [self request:@"/v2/device/list" body:@{@"uuid":@"",@"name":@"",@"device_id":@"",@"offset":@(offset),@"limit":@20}
            reply:^(id data, NSString *error, BOOL expired) {
        NSArray *items = TGMap(data)[@"items"];
        NSNumber *total = TGMap(data)[@"total"];
        if (error || ![items isKindOfClass:NSArray.class] || ![total isKindOfClass:NSNumber.class]) {
            reply(nil,@"获取设备失败，请下拉重试",expired); return;
        }
        NSMutableArray *rows = [NSMutableArray new], *ids = [NSMutableArray new];
        for (id item in items) {
            NSDictionary *row = TGMap(item);
            if (!TGString(row[@"device_id"]).length) continue;
            [ids addObject:row[@"device_id"]];
            [rows addObject:[@{@"id":row[@"device_id"], @"name":TGString(row[@"device_name"]),
                @"product":TGString(row[@"product_name"]), @"owner":row[@"is_owner"] ?: NSNull.null} mutableCopy]];
        }
        NSDictionary *page = @{@"rows":rows, @"total":total, @"next":@(offset+items.count)};
        if (!ids.count) { reply(page,nil,NO); return; }
        __block int pending = 3;
        __block BOOL invalid = NO, incomplete = NO;
        for (NSString *path in @[@"/v2/device/online",@"/v2/device/thumbnail",@"/v2/stats/battery"]) {
            [self request:path body:@{@"device_id":[ids componentsJoinedByString:@","]} reply:^(id values, NSString *message, BOOL expired) {
                if (invalid) return;
                if (expired) { invalid = YES; reply(nil,@"登录已失效",YES); return; }
                incomplete |= message != nil;
                for (NSMutableDictionary *row in rows) {
                    NSDictionary *extra = TGMap(TGMap(values)[row[@"id"]]);
                    for (NSString *key in @[@"is_online",@"qoe",@"image_path",@"is_charging"])
                        if (extra[key] && extra[key] != NSNull.null) row[key] = extra[key];
                }
                if (--pending == 0) reply(page,incomplete ? @"部分设备信息暂未更新，下拉可重试" : nil,NO);
            }];
        }
    }];
}
@end
