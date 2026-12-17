#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, TGDemoAPIEnvironment) {
    TGDemoAPIEnvironmentTest,
    TGDemoAPIEnvironmentProduction,
};

/// Demo-owned request identity. This never changes the installed Bundle ID.
@interface TGDemoAppConfiguration : NSObject
@property(nonatomic, readonly) TGDemoAPIEnvironment environment;
@property(nonatomic, copy, readonly) NSString *appID;
@property(nonatomic, copy, readonly) NSString *packageName;
@property(nonatomic, copy, readonly) NSString *environmentLabel;
@property(nonatomic, copy, readonly) NSString *openAPIHost;
@property(nonatomic, copy, readonly) NSString *summary;
@property(nonatomic, copy, readonly) NSDictionary *sdkOptions;
+ (instancetype)preset:(TGDemoAPIEnvironment)environment;
+ (instancetype)loadFromDefaults:(NSUserDefaults *)defaults;
- (instancetype)initWithEnvironment:(TGDemoAPIEnvironment)environment
                             appID:(NSString *)appID packageName:(NSString *)packageName;
- (BOOL)saveToDefaults:(NSUserDefaults *)defaults error:(NSError * _Nullable * _Nullable)error;
@end

NS_ASSUME_NONNULL_END
