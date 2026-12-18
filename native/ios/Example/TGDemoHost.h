#import <UIKit/UIKit.h>
#import "TGDemoAppConfiguration.h"

typedef void (^TGDemoReply)(id data, NSString *error, BOOL expired);

/// Only the host talks to the account service. Never persist a password or copy credentials to logs.
@interface TGDemoHost : NSObject
@property(nonatomic, readonly) TGDemoAppConfiguration *config;
@property(nonatomic, readonly) NSString *openHost;
@property(nonatomic, readonly) NSDictionary *identity;
@property(nonatomic, readonly) NSDictionary *options;
@property(nonatomic, readonly) BOOL consent;
- (void)accept;
- (void)restore:(TGDemoReply)reply;
- (void)login:(NSString *)account password:(NSString *)password area:(NSString *)area reply:(TGDemoReply)reply;
- (void)scan:(UIViewController *)presenter reply:(TGDemoReply)reply;
- (void)policy:(BOOL)privacy reply:(TGDemoReply)reply;
- (void)devices:(NSInteger)offset reply:(TGDemoReply)reply;
- (void)logout;
@end
