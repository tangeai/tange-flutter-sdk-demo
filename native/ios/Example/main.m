#import <UIKit/UIKit.h>
#import <TangeAds/TangeAds.h>
#import "TGDemoAppConfiguration.h"
#import "TGFormatDemo.h"
#import "TGDemoHost.h"
#import <TangeAds/TGDiagnostics.h>
#import <AppTrackingTransparency/AppTrackingTransparency.h>


@interface DemoAppConfigurationViewController : UIViewController
@property(nonatomic, copy) void (^onSaved)(void);
@property(nonatomic, strong) UISegmentedControl *environmentControl;
@property(nonatomic, strong) UITextField *appIDField, *packageField;
@property(nonatomic, strong) UILabel *hostLabel, *errorLabel;
@end

@implementation DemoAppConfigurationViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"应用配置";
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"取消"
        style:UIBarButtonItemStylePlain target:self action:@selector(cancel)];
    TGDemoAppConfiguration *configuration = [TGDemoAppConfiguration loadFromDefaults:NSUserDefaults.standardUserDefaults];
    self.environmentControl = [[UISegmentedControl alloc] initWithItems:@[@"测试环境", @"正式环境"]];
    self.environmentControl.selectedSegmentIndex = configuration.environment;
    self.environmentControl.accessibilityIdentifier = @"demo.environment";
    [self.environmentControl addTarget:self action:@selector(environmentChanged) forControlEvents:UIControlEventValueChanged];
    self.appIDField = [self field:@"App ID" identifier:@"demo.appId"];
    self.appIDField.text = configuration.appID;
    self.packageField = [self field:@"包名" identifier:@"demo.packageName"];
    self.packageField.text = configuration.packageName;
    UILabel *environment = [UILabel new]; environment.text = @"平台环境";
    UILabel *appID = [UILabel new]; appID.text = @"App ID";
    UILabel *package = [UILabel new]; package.text = @"包名";
    self.hostLabel = [UILabel new]; self.hostLabel.numberOfLines = 0;
    self.hostLabel.text = configuration.openAPIHost;
    UILabel *instructions = [UILabel new]; instructions.numberOfLines = 0;
    instructions.text = @"切换环境会填入对应预设，App ID 和包名仍可修改。包名仅用于 SDK 配置请求，不修改安装包 Bundle ID。变更配置后将清除登录状态并重新加载。";
    self.errorLabel = [UILabel new]; self.errorLabel.numberOfLines = 0;
    self.errorLabel.textColor = UIColor.systemRedColor;
    UIButton *save = [UIButton buttonWithType:UIButtonTypeSystem];
    [save setTitle:@"保存配置" forState:UIControlStateNormal];
    save.accessibilityIdentifier = @"demo.saveConfiguration";
    [save addTarget:self action:@selector(save) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        environment, self.environmentControl, appID, self.appIDField, package, self.packageField,
        self.hostLabel, instructions, self.errorLabel, save]];
    stack.axis = UILayoutConstraintAxisVertical; stack.spacing = 16;
    UIScrollView *scroll = [UIScrollView new]; scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:scroll];
    stack.translatesAutoresizingMaskIntoConstraints = NO; [scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:24],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-24],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:24],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-48]]];
}
- (UITextField *)field:(NSString *)placeholder identifier:(NSString *)identifier {
    UITextField *field = [UITextField new];
    field.placeholder = placeholder; field.borderStyle = UITextBorderStyleRoundedRect;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.accessibilityIdentifier = identifier;
    [field.heightAnchor constraintEqualToConstant:44].active = YES;
    return field;
}
- (void)environmentChanged {
    TGDemoAppConfiguration *preset = [TGDemoAppConfiguration preset:self.environmentControl.selectedSegmentIndex];
    self.appIDField.text = preset.appID; self.packageField.text = preset.packageName;
    self.hostLabel.text = preset.openAPIHost; self.errorLabel.text = @"";
}
- (void)save {
    [self.view endEditing:YES];
    TGDemoAppConfiguration *configuration = [[TGDemoAppConfiguration alloc]
        initWithEnvironment:self.environmentControl.selectedSegmentIndex appID:self.appIDField.text ?: @""
        packageName:self.packageField.text ?: @""];
    NSError *error = nil;
    if (![configuration saveToDefaults:NSUserDefaults.standardUserDefaults error:&error]) {
        self.errorLabel.text = error.localizedDescription; return;
    }
    [self dismissViewControllerAnimated:YES completion:self.onSaved];
}
- (void)cancel { [self dismissViewControllerAnimated:YES completion:nil]; }
@end

static UIColor *Accent(void) { return [UIColor colorWithRed:0.18 green:0.42 blue:1 alpha:1]; }
static UIColor *Surface(void) { return [UIColor colorWithRed:0.975 green:0.977 blue:1 alpha:1]; }
static UILabel *Label(NSString *value, CGFloat size) {
    UILabel *view = [UILabel new];
    view.text = value; view.numberOfLines = 0;
    view.font = [UIFont systemFontOfSize:size weight:size >= 20 ? UIFontWeightSemibold : UIFontWeightRegular];
    return view;
}
static UIButton *Action(NSString *title, BOOL filled, dispatch_block_t tap) {
    UIButtonConfiguration *style = filled ? UIButtonConfiguration.filledButtonConfiguration : UIButtonConfiguration.borderedButtonConfiguration;
    style.title = title; style.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    if (!filled) {
        style.background.backgroundColor = UIColor.clearColor;
        style.background.strokeWidth = 1;
        style.background.strokeColor = UIColor.systemGrayColor;
    }
    UIButton *button = [UIButton buttonWithConfiguration:style primaryAction:nil];
    [button addAction:[UIAction actionWithHandler:^(UIAction *a){ tap(); }] forControlEvents:UIControlEventTouchUpInside];
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    return button;
}
static UITextField *Field(NSString *name, NSString *value) {
    UITextField *field = [UITextField new];
    field.placeholder = name; field.text = value; field.accessibilityLabel = name;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.backgroundColor = UIColor.whiteColor;
    field.layer.borderWidth = 1; field.layer.borderColor = UIColor.systemGrayColor.CGColor;
    field.layer.cornerRadius = 12;
    field.leftView = [[UIView alloc] initWithFrame:CGRectMake(0,0,14,1)];
    field.leftViewMode = UITextFieldViewModeAlways;
    [field.heightAnchor constraintEqualToConstant:54].active = YES;
    return field;
}
static UIStackView *Row(NSArray *views) {
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:views];
    row.spacing = 10; row.alignment = UIStackViewAlignmentCenter;
    return row;
}
static UIBarButtonItem *Icon(NSString *name, NSString *title, dispatch_block_t block) {
    UIBarButtonItem *item = [[UIBarButtonItem alloc] initWithPrimaryAction:
        [UIAction actionWithTitle:@"" image:[UIImage systemImageNamed:name] identifier:nil handler:^(UIAction *action){ block(); }]];
    item.accessibilityLabel = title;
    return item;
}
static NSString *Trim(NSString *text) {
    return [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

/// A scrollable page with an optional fixed banner and bottom navigation.
@interface DemoPage : UIViewController
@property(nonatomic, strong) UIScrollView *scroll;
@property(nonatomic, strong) UIStackView *content, *bottom;
@property(nonatomic, copy) dispatch_block_t onReturn;
@end
@implementation DemoPage
- (void)loadView {
    self.view = [UIView new]; self.view.backgroundColor = Surface();
    self.scroll = [UIScrollView new]; self.scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.scroll.alwaysBounceVertical = YES;
    self.content = [UIStackView new]; self.content.axis = UILayoutConstraintAxisVertical; self.content.spacing = 14;
    self.bottom = [UIStackView new]; self.bottom.axis = UILayoutConstraintAxisVertical;
    UIStackView *body = [[UIStackView alloc] initWithArrangedSubviews:@[self.scroll,self.bottom]];
    body.axis = UILayoutConstraintAxisVertical;
    [self.view addSubview:body]; [self.scroll addSubview:self.content];
    body.translatesAutoresizingMaskIntoConstraints = self.content.translatesAutoresizingMaskIntoConstraints = NO;
    UILayoutGuide *guide = self.view.safeAreaLayoutGuide, *area = self.scroll.contentLayoutGuide;
    NSLayoutConstraint *width = [self.content.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor constant:-48];
    width.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [body.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor], [body.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor],
        [body.topAnchor constraintEqualToAnchor:guide.topAnchor], [body.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor],
        [self.content.topAnchor constraintEqualToAnchor:area.topAnchor constant:20],
        [self.content.bottomAnchor constraintEqualToAnchor:area.bottomAnchor constant:-32],
        [self.content.centerXAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.centerXAnchor],
        [area.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor],
        [self.content.widthAnchor constraintLessThanOrEqualToConstant:540], width
    ]];
}
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.isMovingFromParentViewController && self.onReturn) self.onReturn();
}
@end

@interface DemoViewController : DemoPage <UITabBarDelegate>
@property(nonatomic, strong) TGDemoHost *host;
@property(nonatomic, strong) UITabBar *tabs;
@property(nonatomic, strong) UIRefreshControl *refresh;
@property(nonatomic, strong) UIStackView *cards;
@property(nonatomic, strong) UILabel *notice, *totalLabel, *status, *hotStatus;
@property(nonatomic, strong) UIView *nativeSlot, *bannerSlot;
@property(nonatomic, strong) NSLayoutConstraint *nativeHeight, *bannerHeight;
@property(nonatomic, strong) TGNativeAdController *nativeAd;
@property(nonatomic, strong) TGBannerAdController *banner;
@property(nonatomic, strong) TGLaunchController *launch;
@property(nonatomic, strong) TGHotStartAdController *hot;
@property(nonatomic, strong) TGInterstitialController *interstitial;
@property(nonatomic, strong) NSMutableArray *history;
@property(nonatomic, strong) UITextField *account, *password, *area;
@property(nonatomic, strong) UIButton *agree;
@property(nonatomic) BOOL busy, ready, showingDevices, blocked, restoring, fetching, authenticated;
@property(nonatomic) NSInteger offset, total, generation, adGeneration;
@property(nonatomic, copy) NSString *state;
@end

@implementation DemoViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.host = [TGDemoHost new]; self.history = [NSMutableArray new];
    self.navigationItem.backButtonTitle = @"返回";
    [self restore];
}
- (void)clearPage {
    self.generation++; self.fetching = NO;
    [self releaseList]; [self releaseInterstitial];
    self.scroll.refreshControl = nil;
    for (UIView *view in self.content.arrangedSubviews) [view removeFromSuperview];
    for (UIView *view in self.bottom.arrangedSubviews) [view removeFromSuperview];
    self.scroll.contentOffset = CGPointZero;
    self.navigationItem.rightBarButtonItems = nil; self.navigationItem.leftBarButtonItem = nil;
    self.navigationItem.title = @"";
    self.content.spacing = 14;
    self.showingDevices = NO;
}
- (void)restore {
    [self clearPage];
    self.restoring = YES;
    [self.content addArrangedSubview:Label(@"正在自动登录…",17)];
    __weak typeof(self) weak = self;
    [self.host restore:^(id data, NSString *error, BOOL expired) {
        typeof(self) self = weak;
        if (data) { [self signedIn:YES]; return; }
        if (error && !expired) {
            [self clearPage]; [self.content addArrangedSubview:Label(error,16)];
            [self.content addArrangedSubview:Action(@"重试",YES,^{ [weak restore]; })];
            [self.content addArrangedSubview:Action(@"退出登录",NO,^{ [weak logout]; })]; return;
        }
        [self loginPage:error];
    }];
}
- (void)loginPage:(NSString *)error {
    [self clearPage];
    self.restoring = NO; self.authenticated = NO; self.busy = NO;
    __weak typeof(self) weak = self;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:self.host.config.environmentLabel
        style:UIBarButtonItemStylePlain target:self action:@selector(configure)];
    UIImageView *mark = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"video"
        withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:36]]];
    mark.backgroundColor = Accent(); mark.tintColor = UIColor.whiteColor; mark.layer.cornerRadius = 22;
    mark.contentMode = UIViewContentModeCenter;
    [mark.widthAnchor constraintEqualToConstant:76].active = YES;
    [mark.heightAnchor constraintEqualToConstant:76].active = YES;
    UIStackView *logo = Row(@[[UIView new], mark, [UIView new]]);
    [logo.arrangedSubviews.firstObject.widthAnchor constraintEqualToAnchor:logo.arrangedSubviews.lastObject.widthAnchor].active = YES;
    UILabel *title = Label(@"欢迎登录",30), *detail = Label(@"Tange·广告SDK演示",15);
    UILabel *hint = Label(@"登录成功后安全保存身份，下次启动恢复登录",12);
    for (UILabel *label in @[title,detail,hint]) label.textAlignment = NSTextAlignmentCenter;
    detail.textColor = hint.textColor = UIColor.secondaryLabelColor;
    self.account = Field(@"手机号或邮箱",@""); self.account.keyboardType = UIKeyboardTypeEmailAddress;
    self.area = Field(@"区号",@"86");
    UILabel *plus = Label(@"  +",16);
    plus.frame = CGRectMake(0,0,26,44); self.area.leftView = plus; self.area.keyboardType = UIKeyboardTypeNumberPad;
    [self.area.widthAnchor constraintEqualToConstant:78].active = YES;
    self.password = Field(@"密码",@""); self.password.secureTextEntry = YES;
    self.password.textContentType = UITextContentTypePassword;
    self.password.returnKeyType = UIReturnKeyDone;
    [self.password addAction:[UIAction actionWithHandler:^(UIAction *a){ [weak submit:NO]; }] forControlEvents:UIControlEventEditingDidEndOnExit];
    UIButton *eye = [UIButton buttonWithType:UIButtonTypeSystem];
    [eye setImage:[UIImage systemImageNamed:@"eye"] forState:UIControlStateNormal];
    eye.frame = CGRectMake(0,0,50,44); eye.accessibilityLabel = @"显示或隐藏密码";
    [eye addAction:[UIAction actionWithHandler:^(UIAction *a) {
        weak.password.secureTextEntry = !weak.password.secureTextEntry;
    }] forControlEvents:UIControlEventTouchUpInside];
    self.password.rightView = eye; self.password.rightViewMode = UITextFieldViewModeAlways;
    self.agree = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.agree setImage:[UIImage systemImageNamed:@"square"] forState:UIControlStateNormal];
    [self.agree setImage:[UIImage systemImageNamed:@"checkmark.square.fill"] forState:UIControlStateSelected];
    self.agree.selected = self.host.consent; self.agree.accessibilityLabel = @"我已阅读并同意";
    [self.agree addAction:[UIAction actionWithHandler:^(UIAction *a){
        if (!weak.host.consent) [weak consentPrompt]; else weak.agree.selected = !weak.agree.selected;
    }] forControlEvents:UIControlEventTouchUpInside];
    UIButton *terms = [UIButton buttonWithType:UIButtonTypeSystem], *privacy = [UIButton buttonWithType:UIButtonTypeSystem];
    [terms setTitle:@"用户协议" forState:UIControlStateNormal]; [privacy setTitle:@"隐私政策" forState:UIControlStateNormal];
    [terms addAction:[UIAction actionWithHandler:^(UIAction *a){ [weak policy:NO]; }] forControlEvents:UIControlEventTouchUpInside];
    [privacy addAction:[UIAction actionWithHandler:^(UIAction *a){ [weak policy:YES]; }] forControlEvents:UIControlEventTouchUpInside];
    UIStackView *agreement = Row(@[self.agree,Label(@"我已阅读并同意",13),terms,Label(@"和",13),privacy,[UIView new]]);
    agreement.spacing = 3;
    self.notice = Label(error,14); self.notice.textColor = UIColor.systemRedColor; self.notice.hidden = !error.length;
    for (UIView *v in @[logo,title,detail,Row(@[self.area,self.account]),self.password,agreement,self.notice,
            Action(@"登录",YES,^{ [weak submit:NO]; }),Action(@"扫描调试二维码",NO,^{ [weak submit:YES]; }),hint])
        [self.content addArrangedSubview:v];
    [self.content setCustomSpacing:24 afterView:logo]; [self.content setCustomSpacing:8 afterView:title];
    [self.content setCustomSpacing:36 afterView:detail];
    if (!self.host.consent) dispatch_async(dispatch_get_main_queue(), ^{ [weak consentPrompt]; });
}
- (void)policy:(BOOL)privacy {
    [self.host policy:privacy reply:^(id data, NSString *error, BOOL expired) {
        NSURLComponents *url = [data isKindOfClass:NSString.class] ? [NSURLComponents componentsWithString:data] : nil;
        if (url.host.length && !url.user && !url.password && [@[@"http",@"https"] containsObject:url.scheme]) {
            url.scheme = @"https"; [UIApplication.sharedApplication openURL:url.URL options:@{} completionHandler:nil];
        } else { self.notice.text = @"无法打开协议，请稍后重试"; self.notice.hidden = NO; }
    }];
}
- (void)consentPrompt {
    if (self.presentedViewController || self.host.consent) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"用户协议与隐私政策"
        message:@"欢迎使用 iCam365 广告演示应用。\n\n为提供账号登录和广告演示服务，我们会处理你主动填写的账号信息，并在你同意后按需初始化广告 SDK。\n\n未同意前，不会登录、初始化广告 SDK 或请求广告。"
        preferredStyle:UIAlertControllerStyleAlert];
    for (NSString *title in @[@"阅读《用户协议》",@"阅读《隐私政策》"])
        [alert addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){
            [self policy:[title containsString:@"隐私"]];
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"不同意" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"同意并继续" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){
        [self.host accept]; self.agree.selected = YES;
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)submit:(BOOL)scan {
    if (self.busy) return;
    if (!self.host.consent) { [self consentPrompt]; return; }
    [self.view endEditing:YES];
    self.notice.hidden = NO;
    if (!self.agree.selected) { self.notice.text = @"请先阅读并勾选用户协议和隐私政策"; return; }
    if (!scan && (!Trim(self.account.text).length || !self.password.text.length)) {
        self.notice.text = @"请输入手机号或邮箱及密码"; return;
    }
    if (!scan && ![[NSPredicate predicateWithFormat:@"SELF MATCHES %@",@"[0-9]{1,4}"] evaluateWithObject:self.area.text]) {
        self.notice.text = @"区号无效"; return;
    }
    self.busy = YES; self.notice.text = @"正在登录…";
    TGDemoReply completion = ^(id data, NSString *error, BOOL expired) {
        self.busy = NO; self.notice.text = error; self.notice.hidden = !error.length;
        if (data) { self.password.text = @""; [self signedIn:NO]; }
    };
    if (scan) [self.host scan:self reply:completion];
    else [self.host login:Trim(self.account.text) password:self.password.text area:self.area.text reply:completion];
}
- (void)signedIn:(BOOL)restored {
    self.authenticated = YES; self.restoring = restored;
    [TangeAds setAdImpressionRecordingEnabled:YES];
    [self initializeSDK];
}
- (void)initializeSDK {
    if (!self.authenticated || !self.host.consent || self.busy) return;
    self.busy = YES;
    [self clearPage]; [self.content addArrangedSubview:Label(@"正在初始化",17)];
    NSDictionary *user = self.host.identity;
    [TangeAds updateUserInfo:[user[@"userId"] integerValue] token:user[@"token"]];
    void (^finish)(NSError *) = ^(NSError *error) {
        self.busy = NO; self.ready = !error;
        self.state = error ? @"广告初始化失败，请重试" : @"初始化成功";
        BOOL cold = self.restoring && self.ready && TangeAds.isAdsEnabled;
        self.restoring = NO;
        if (cold) [self launchWithOptions:[TGLaunchOptions new] page:self result:nil];
        else [self home:0];
    };
    if (TangeAds.isInitialized) finish(nil);
    else [TangeAds initialize:self.host.options completion:finish];
}
- (void)configure {
    if (self.busy) return;
    [self releaseInterstitial];
    DemoAppConfigurationViewController *page = [DemoAppConfigurationViewController new];
    page.onSaved = ^{
        TGDemoHost *next = [TGDemoHost new];
        if ([self.host.config isEqual:next.config]) { self.status.text = @"应用配置已保存，配置未变更"; return; }
        BOOL reset = self.authenticated || TangeAds.isInitialized;
        [self logout];
        self.host = next;
        if (reset) [TangeAds resetForConfigurationChange];
        [self restore];
    };
    [self presentViewController:[[UINavigationController alloc] initWithRootViewController:page] animated:YES completion:nil];
}
- (void)logout {
    self.ready = self.authenticated = NO;
    if (self.hot) [TangeAds disableHotStart:self.hot];
    self.hot = nil; [self.history removeAllObjects];
    [self releaseList]; [self releaseInterstitial]; [self.host logout];
    self.cards = nil; self.account.text = self.password.text = @"";
    [self.navigationController popToRootViewControllerAnimated:NO];
    [self loginPage:nil];
}
- (void)confirmLogout {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"退出登录"
        message:@"确定要退出当前账号吗？退出后需要重新登录。" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"确认退出" style:UIAlertActionStyleDestructive
        handler:^(UIAlertAction *a){ [self logout]; }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)diagnostics {
    if (self.busy) return;
    self.blocked = YES; [self releaseInterstitial];
    [self.nativeAd setRefreshVisible:NO];
    [TGDiagnostics showFromViewController:self options:self.host.options completion:^{
        self.blocked = NO;
        [self.nativeAd setRefreshVisible:YES];
        if (self.authenticated) [self home:self.showingDevices ? 0 : 1];
    }];
}
- (void)home:(NSUInteger)tab {
    [self clearPage]; self.showingDevices = tab == 0;
    self.title = tab ? @"Tange 广告 SDK" : @"设备列表";
    self.navigationItem.title = self.title;
    __weak typeof(self) weak = self;
    NSMutableArray *items = [NSMutableArray arrayWithObject:Icon(@"gearshape",@"诊断工具",^{ [weak diagnostics]; })];
    UIBarButtonItem *alternate = Icon(@"sidebar.right",@"第二原生广告",^{ [weak format:TGDemoFormatNative]; });
    alternate.enabled = self.ready;
    [items addObject:alternate];
    if (tab) [items addObject:Icon(@"slider.horizontal.3",@"应用配置",^{ [weak configure]; })];
    self.navigationItem.leftBarButtonItem = Icon(@"rectangle.portrait.and.arrow.right",@"退出登录",^{ [weak confirmLogout]; });
    self.navigationItem.rightBarButtonItems = items;
    self.tabs = [UITabBar new]; self.tabs.delegate = self;
    self.tabs.items = @[[[UITabBarItem alloc] initWithTitle:@"设备" image:[UIImage systemImageNamed:@"video"] tag:0],
                        [[UITabBarItem alloc] initWithTitle:@"广告演示" image:[UIImage systemImageNamed:@"rectangle.portrait"] tag:1]];
    self.tabs.selectedItem = self.tabs.items[tab];
    if (tab) [self adPage]; else [self devicePage];
    [self.bottom addArrangedSubview:self.tabs];
    if (self.ready && !self.hot) [self enableHot];
}
- (void)tabBar:(UITabBar *)tabBar didSelectItem:(UITabBarItem *)item {
    if (self.showingDevices != (item.tag == 0)) [self home:item.tag];
}
- (void)devicePage {
    UILabel *heading = Label(@"我的设备",22);
    self.totalLabel = Label(@"0 台",14);
    UILabel *pull = Label(@"下拉刷新",13); pull.textColor = UIColor.secondaryLabelColor;
    [self.content addArrangedSubview:Row(@[heading,self.totalLabel,[UIView new],pull])];
    self.notice = Label(@"正在加载设备…",14);
    [self.content addArrangedSubview:self.notice];
    self.cards = [UIStackView new]; self.cards.axis = UILayoutConstraintAxisVertical; self.cards.spacing = 16;
    [self.content addArrangedSubview:self.cards];
    self.nativeSlot = [UIView new]; self.bannerSlot = [UIView new];
    self.nativeHeight = [self.nativeSlot.heightAnchor constraintEqualToConstant:0]; self.nativeHeight.active = YES;
    self.bannerHeight = [self.bannerSlot.heightAnchor constraintEqualToConstant:0]; self.bannerHeight.active = YES;
    [self.content addArrangedSubview:self.nativeSlot]; [self.bottom addArrangedSubview:self.bannerSlot];
    self.refresh = [UIRefreshControl new]; self.scroll.refreshControl = self.refresh;
    [self.refresh addTarget:self action:@selector(reloadDevices) forControlEvents:UIControlEventValueChanged];
    [self reloadDevices];
}
- (void)reloadDevices {
    if (!self.ready && !self.busy && self.refresh.refreshing) { [self initializeSDK]; return; }
    [self loadDevices:0];
    NSInteger generation = self.generation;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.generation != generation || !self.showingDevices || !self.ready || !TangeAds.isAdsEnabled) return;
        [self releaseList]; [self.view layoutIfNeeded];
        NSInteger ticket = self.adGeneration;
        __weak typeof(self) weak = self;
        self.nativeAd = [TangeAds showNativeAd:self container:self.nativeSlot placementID:nil style:TGNativeAdLayoutStyleMediaWithFooter
            eventHandler:^(NSDictionary *event) {
                if (ticket == weak.adGeneration) [weak resize:weak.nativeHeight event:event];
            }];
        self.banner = [TangeAds showBanner:self container:self.bannerSlot placementID:nil eventHandler:^(NSDictionary *event) {
            if (ticket == weak.adGeneration) [weak resize:weak.bannerHeight event:event];
        }];
    });
}
- (void)resize:(NSLayoutConstraint *)height event:(NSDictionary *)event {
    if ([event[@"height"] doubleValue] > 0) height.constant = [event[@"height"] doubleValue];
    if ([@[@"closed",@"failed"] containsObject:event[@"stage"]]) height.constant = 0;
}
- (void)releaseList {
    self.adGeneration++;
    if (self.nativeAd) [TangeAds releaseNativeAd:self.nativeAd];
    if (self.banner) [TangeAds releaseBanner:self.banner];
    self.nativeAd = nil; self.banner = nil; self.nativeHeight.constant = self.bannerHeight.constant = 0;
}
- (void)loadDevices:(NSInteger)offset {
    if (self.fetching) return;
    self.fetching = YES; NSInteger generation = self.generation;
    __weak typeof(self) weak = self;
    [self.host devices:offset reply:^(NSDictionary *page, NSString *error, BOOL expired) {
        typeof(self) self = weak;
        if (!self || generation != self.generation) return;
        self.fetching = NO; [self.refresh endRefreshing];
        if (expired) { [self logout]; self.notice.text = @"登录已失效，请重新登录"; self.notice.hidden = NO; return; }
        self.notice.text = error;
        if (page) {
            if (!offset) for (UIView *v in self.cards.arrangedSubviews) [v removeFromSuperview];
            else if ([self.cards.arrangedSubviews.lastObject isKindOfClass:UIButton.class]) [self.cards.arrangedSubviews.lastObject removeFromSuperview];
            self.total = [page[@"total"] integerValue]; self.offset = [page[@"next"] integerValue];
            self.totalLabel.text = [NSString stringWithFormat:@"%ld 台",(long)self.total];
            if (!self.total) self.notice.text = @"暂无设备，下拉可刷新设备和广告";
            for (NSDictionary *device in page[@"rows"]) [self card:device];
            if (self.offset < self.total && self.offset > offset)
                [self.cards addArrangedSubview:Action(@"加载更多设备",NO,^{ [weak loadDevices:weak.offset]; })];
        }
        self.notice.hidden = !self.notice.text.length;
    }];
}
- (NSString *)connection:(NSDictionary *)row {
    return row[@"is_online"] ? ([row[@"is_online"] isEqual:@YES] ? @"在线" : @"离线") : @"状态未知";
}
- (NSString *)battery:(NSDictionary *)row {
    NSNumber *value = row[@"qoe"];
    return [value isKindOfClass:NSNumber.class] && value.integerValue >= 0 && value.integerValue <= 100 ?
        [NSString stringWithFormat:@"%@%%%@",value,[row[@"is_charging"] isEqual:@YES] ? @" · 充电中" : @""] : @"";
}
- (void)card:(NSDictionary *)row {
    UILabel *name = Label([row[@"name"] length] ? row[@"name"] : @"未命名设备",18);
    UIImageView *cover = [UIImageView new]; cover.backgroundColor = UIColor.secondarySystemFillColor;
    cover.contentMode = UIViewContentModeScaleAspectFill; cover.clipsToBounds = YES; cover.layer.cornerRadius = 10;
    [cover.heightAnchor constraintEqualToAnchor:cover.widthAnchor multiplier:9./16].active = YES;
    NSURL *url = [row[@"image_path"] isKindOfClass:NSString.class] ? [NSURL URLWithString:row[@"image_path"]] : nil;
    if ([url.scheme isEqual:@"https"] && url.host.length && !url.user && !url.password) {
        __weak UIImageView *target = cover;
        [[[NSURLSession sessionWithConfiguration:NSURLSessionConfiguration.ephemeralSessionConfiguration]
            dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *r, NSError *e){
            if (data) dispatch_async(dispatch_get_main_queue(), ^{ target.image = [UIImage imageWithData:data]; });
        }] resume];
    }
    UIStackView *card = [[UIStackView alloc] initWithArrangedSubviews:@[Row(@[name,[UIView new],Label([self connection:row],14)]),
        Row(@[Label(row[@"product"],13),[UIView new],Label([self battery:row],13)]),cover,
        Label([@"设备 ID  " stringByAppendingString:row[@"id"]],13)]];
    card.axis = UILayoutConstraintAxisVertical; card.spacing = 8; card.backgroundColor = UIColor.whiteColor;
    card.layer.cornerRadius = 16; card.layoutMarginsRelativeArrangement = YES; card.layoutMargins = UIEdgeInsetsMake(14,14,14,14);
    [self.cards addArrangedSubview:card];
    __weak typeof(self) weak = self;
    UIButton *open = [UIButton buttonWithType:UIButtonTypeCustom]; open.accessibilityLabel = name.text;
    [open addAction:[UIAction actionWithHandler:^(UIAction *a){ [weak deviceInfo:row]; }] forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:open]; open.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[[open.widthAnchor constraintEqualToAnchor:card.widthAnchor],
        [open.heightAnchor constraintEqualToAnchor:card.heightAnchor],[open.centerXAnchor constraintEqualToAnchor:card.centerXAnchor],
        [open.centerYAnchor constraintEqualToAnchor:card.centerYAnchor]]];
}
- (DemoPage *)push:(NSString *)title {
    DemoPage *page = [DemoPage new]; page.title = title;
    [page loadViewIfNeeded]; [self.navigationController pushViewController:page animated:YES]; return page;
}
- (void)deviceInfo:(NSDictionary *)row {
    if (self.navigationController.topViewController != self) return;
    [self releaseInterstitial];
    DemoPage *page = [self push:@"设备信息"];
    NSString *owner = [row[@"owner"] isEqual:@YES] ? @"我的设备" : [row[@"owner"] isEqual:@NO] ? @"共享设备" : @"未知";
    for (NSArray *pair in @[@[@"设备名称",[row[@"name"] length] ? row[@"name"] : @"未命名设备"],@[@"设备 ID",row[@"id"]],
        @[@"设备型号",[row[@"product"] length] ? row[@"product"] : @"暂无型号信息"],@[@"设备归属",owner],
        @[@"连接状态",[self connection:row]],@[@"电量",[self battery:row]]]) {
        if (![pair[1] length]) continue;
        [page.content addArrangedSubview:Label(pair[0],17)];
        UILabel *value = Label(pair[1],15); value.textColor = UIColor.secondaryLabelColor; [page.content addArrangedSubview:value];
    }
    if (!self.ready) return;
    self.interstitial = [TangeAds createInterstitial:@"YOUR_IOS_RETURN_INTERSTITIAL_ID" eventHandler:^(NSDictionary *event){}];
    [TangeAds loadInterstitial:self.interstitial fromViewController:page];
    __weak typeof(self) weak = self;
    page.onReturn = ^{
        if (weak.interstitial && weak.showingDevices && weak.navigationController.topViewController == weak)
            [TangeAds showInterstitial:weak.interstitial fromViewController:weak];
    };
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated]; [self.nativeAd setRefreshVisible:NO];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated]; [self.nativeAd setRefreshVisible:YES];
}
- (NSString *)mixedPlacement {
    NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
    if (![prefs boolForKey:@"useLocalAdConfig"]) return nil;
    NSString *channel = [[prefs stringForKey:@"tangeLocalAdConfigChannel"] isEqual:@"overseas"] ? @"overseas" : @"domestic";
    NSURL *dir = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    NSData *data = [NSData dataWithContentsOfURL:[dir URLByAppendingPathComponent:
        [NSString stringWithFormat:@"TangeLocalAdConfig/local-ad-%@.json",channel]]];
    id root = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    if (![root isKindOfClass:NSDictionary.class]) return nil;
    NSString *explicitID = root[@"demoMixedSplashPlacementId"];
    if ([explicitID isKindOfClass:NSString.class] && Trim(explicitID).length) return Trim(explicitID);
    if (![root[@"platforms"] isKindOfClass:NSArray.class]) return nil;
    for (NSDictionary *platform in root[@"platforms"]) {
        if (![platform isKindOfClass:NSDictionary.class] || ![[platform[@"name"] description].lowercaseString isEqual:@"topon"] ||
            ![platform[@"placements"] isKindOfClass:NSArray.class]) continue;
        NSInteger index = 0;
        for (NSDictionary *item in platform[@"placements"]) {
            if (![item isKindOfClass:NSDictionary.class] || ![[item[@"adType"] description].lowercaseString isEqual:@"splash"] ||
                [item[@"switch"] isEqual:@0] || ![item[@"adId"] isKindOfClass:NSString.class] || !Trim(item[@"adId"]).length) continue;
            if (++index == 2) return Trim(item[@"adId"]);
        }
    }
    return nil;
}
- (void)adPage {
    NSString *nick = self.host.identity[@"nickname"];
    [self.content addArrangedSubview:Label(nick.length ? nick : [NSString stringWithFormat:@"已登录 · ID %@", self.host.identity[@"userId"]],15)];
    [self.content addArrangedSubview:Label(@"Flutter / Android / iOS 共用原生广告核心",15)];
    [self.content addArrangedSubview:Label([NSString stringWithFormat:@"应用配置：\n%@ · App ID %@\n%@",
        self.host.config.environmentLabel,self.host.config.appID,self.host.config.packageName],15)];
    self.status = Label(self.state,15);
    [self.content addArrangedSubview:self.status];
    if (self.ready) [self.content addArrangedSubview:Label(@"普通页面默认开启热启；屏蔽页面退出后自动恢复",14)];
    UIImageView *check = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.square.fill"]];
    [self.content addArrangedSubview:Row(@[Label(@"同意初始化广告 SDK 并请求测试广告",15),check])];
    __weak typeof(self) weak = self;
    BOOL local = [NSUserDefaults.standardUserDefaults boolForKey:@"useLocalAdConfig"];
    NSString *mixed = [self mixedPlacement];
    BOOL overseas = [[NSUserDefaults.standardUserDefaults stringForKey:@"tangeLocalAdConfigChannel"] isEqual:@"overseas"];
    NSArray *buttons = @[Action(@"初始化",YES,^{ [weak initializeSDK]; }),
        Action(@"SDK 热启动广告 Demo",NO,^{ [weak hotPage]; }),
        Action(@"SDK 插屏广告 Demo",NO,^{ [weak interstitialPage]; }),
        Action(@"激励视频演示",NO,^{ [weak format:TGDemoFormatReward]; }),
        Action(@"SDK 原生全屏开屏",NO,^{ [weak splashPage:0]; }),
        Action(@"SDK 默认启动页",NO,^{ [weak splashPage:1]; }),
        Action(@"自定义布局（需支持嵌入式开屏）",NO,^{ [weak splashPage:2]; }),
        Action(@"开屏自渲染",NO,^{
            TGLaunchOptions *options = [TGLaunchOptions new]; options.placementID = mixed;
            [weak launchWithOptions:options page:weak result:weak.status];
        })];
    for (NSInteger i=0;i<buttons.count;i++) {
        UIButton *button = buttons[i];
        button.enabled = i == 0 ? !self.ready : self.ready && (i < 3 || local) &&
            (i != 3 || overseas) && (i != 7 || mixed.length);
        [self.content addArrangedSubview:button];
    }
    if (!local) [self.content addArrangedSubview:Label(@"请在诊断工具中开启本地配置，即可使用激励视频和开屏演示。",14)];
    if (!overseas) [self.content addArrangedSubview:Label(@"激励视频仅在海外版本提供。",14)];
    [self.content addArrangedSubview:Label(@"iOS SDK 仅支持全屏开屏，暂不支持嵌入式布局。",14)];
}
- (void)format:(TGDemoFormat)format {
    [self releaseInterstitial];
    __weak typeof(self) weak = self;
    TGFormatDemo *page = [[TGFormatDemo alloc] initWithFormat:format authorized:^BOOL{
        return weak.ready && weak.authenticated;
    }];
    [self.navigationController pushViewController:page animated:YES];
}
- (void)launchWithOptions:(TGLaunchOptions *)options page:(UIViewController *)page result:(UILabel *)result {
    if (self.launch || !self.ready) return;
    BOOL cold = result == nil;
    options.loadTimeout = 15;
    if (!result || !options.useHostLoadingPage) {
        options.brandTitle = @"iCam365";
        options.backgroundImage = [UIImage imageNamed:@"icam365_launch_background"];
        options.logo = [UIImage imageNamed:@"icam365_logo"];
    }
    if (!options.useHostLoadingPage) options.backgroundColor = [UIColor colorWithRed:0.96 green:0.98 blue:1 alpha:1];
    UIView *loading = nil;
    if (options.useHostLoadingPage) {
        loading = [[UIView alloc] initWithFrame:self.view.window.bounds];
        loading.backgroundColor = options.backgroundColor;
        if (options.backgroundImage) {
            UIImageView *background = [[UIImageView alloc] initWithImage:options.backgroundImage];
            background.frame = loading.bounds; background.contentMode = UIViewContentModeScaleAspectFill;
            [loading addSubview:background];
        }
        UILabel *brand = Label(options.brandTitle,22); brand.textAlignment = NSTextAlignmentCenter;
        brand.textColor = [options.backgroundColor isEqual:UIColor.darkGrayColor] ? UIColor.whiteColor : UIColor.labelColor;
        brand.frame = CGRectMake(0,CGRectGetHeight(loading.bounds)*.8,CGRectGetWidth(loading.bounds),36);
        [loading addSubview:brand];
        UIImageView *mark = [[UIImageView alloc] initWithImage:options.logo];
        mark.frame = CGRectMake(CGRectGetMidX(loading.bounds)-30,CGRectGetMinY(brand.frame)-70,60,60);
        [loading addSubview:mark]; [self.view.window addSubview:loading];
    }
    self.launch = [TGLaunchController new];
    __weak typeof(self) weak = self;
    [TangeAds showLaunch:self.launch fromViewController:page options:options completion:^(NSDictionary *info) {
        [loading removeFromSuperview]; weak.launch = nil;
        result.text = [NSString stringWithFormat:@"本次展示结果：%@",info[@"reason"] ?: @"已返回"];
        if (cold && weak.authenticated) [weak home:0];
    }];
}
- (void)splashPage:(NSInteger)mode {
    DemoPage *page = [self push:mode == 2 ? @"自定义开屏配置" : mode ? @"SDK 默认启动页" : @"SDK 原生全屏开屏"];
    [page.content addArrangedSubview:Label(@"填写开屏广告位 ID，确定后再加载广告。展示结束后可继续修改。",16)];
    UITextField *placement = Field(@"开屏广告位 ID（业务 adId）",@"YOUR_IOS_SPLASH_ID");
    [page.content addArrangedSubview:placement];
    [page.content addArrangedSubview:Label(@"留空使用默认广告位 YOUR_IOS_SPLASH_ID",13)];
    UITextField *brand = Field(@"品牌文字",@"iCam365");
    UISwitch *visible = [UISwitch new], *logo = [UISwitch new]; visible.on = logo.on = YES;
    UISegmentedControl *color = [[UISegmentedControl alloc] initWithItems:@[@"浅蓝",@"白色",@"深色"]];
    color.selectedSegmentIndex = 0;
    if (mode == 2) {
        [page.content addArrangedSubview:Label(@"iOS 使用原生全屏开屏，可调整背景、品牌文字和 Logo。",14)];
        [page.content addArrangedSubview:Row(@[Label(@"显示品牌区",16),visible])];
        [page.content addArrangedSubview:brand];
        [page.content addArrangedSubview:Row(@[Label(@"显示内置 Logo",16),logo])];
        [page.content addArrangedSubview:Label(@"页面背景",16)];
        [page.content addArrangedSubview:color];
    }
    UILabel *result = Label(@"",14); [page.content addArrangedSubview:result];
    __weak typeof(self) weak = self; __weak DemoPage *host = page;
    [page.content addArrangedSubview:Action(@"确定并展示广告",YES,^{
        [placement resignFirstResponder];
        TGLaunchOptions *options = [TGLaunchOptions new];
        options.placementID = Trim(placement.text).length ? Trim(placement.text) : @"YOUR_IOS_SPLASH_ID";
        options.useHostLoadingPage = mode != 0;
        if (mode) {
            if (mode == 1) options.backgroundImage = [UIImage imageNamed:@"icam365_launch_background"];
            [brand resignFirstResponder];
            options.brandTitle = visible.on ? brand.text : @"";
            options.logo = visible.on && logo.on ? [UIImage imageNamed:@"icam365_logo"] : nil;
            options.backgroundColor = @[Surface(),UIColor.whiteColor,UIColor.darkGrayColor][color.selectedSegmentIndex];
        }
        [weak launchWithOptions:options page:host result:result];
    })];
}
- (void)enableHot {
    TGHotStartOptions *options = [TGHotStartOptions new];
    options.minimumBackgroundDuration = 3; options.brandTitle = @"iCam365";
    options.backgroundImage = [UIImage imageNamed:@"icam365_launch_background"];
    options.logo = [UIImage imageNamed:@"icam365_logo"];
    __weak typeof(self) weak = self;
    self.hot = [TangeAds enableHotStart:^UIViewController *{ return weak.navigationController.topViewController; }
        optionsProvider:^TGHotStartOptions *{
            typeof(self) self = weak;
            UIViewController *page = self.navigationController.topViewController;
            return self.ready && !self.blocked && !self.launch && !page.presentedViewController &&
                (page == self || [page.title isEqual:@"热启动广告 Demo"] || [page.title isEqual:@"设备信息"]) ? options : nil;
        } eventHandler:^(NSDictionary *event){
            NSString *message = [NSString stringWithFormat:@"%@ · %@",event[@"stage"] ?: @"",event[@"reason"] ?: @""];
            [weak.history insertObject:message atIndex:0];
            if (weak.history.count > 18) [weak.history removeLastObject];
            weak.hotStatus.text = [weak.history componentsJoinedByString:@"\n"];
        }];
    [TangeAds setHotStartAllowed:self.hot allowed:YES];
}
- (void)hotPage {
    DemoPage *page = [self push:@"热启动广告 Demo"];
    __weak typeof(self) weak = self;
    self.hotStatus = Label(self.history.count ? [self.history componentsJoinedByString:@"\n"] : @"尚无事件",14);
    [page.content addArrangedSubview:Label(@"体验热启动广告",23)];
    [page.content addArrangedSubview:Label(@"普通页面默认开启热启。应用在后台停留至少 3 秒，再回到前台，才会触发热启检查。",16)];
    [page.content addArrangedSubview:Action(@"体验热启动广告",YES,^{
        weak.hotStatus.text = @"热启已开启。请上滑回到桌面或按 Home，等待至少 3 秒后再返回。";
    })];
    [page.content addArrangedSubview:Action(@"进入不展示热启广告的页面",NO,^{
        [TangeAds setHotStartAllowed:weak.hot allowed:NO];
        DemoPage *blocked = [weak push:@"本页已屏蔽热启广告"];
        [blocked.content addArrangedSubview:Label(@"在这里返回前台，不展示热启广告",21)];
        [blocked.content addArrangedSubview:Label(@"进入前调用 setHotStartAllowed(false)，点击左上角返回即可恢复热启。",16)];
        blocked.onReturn = ^{ if (weak.hot) [TangeAds setHotStartAllowed:weak.hot allowed:YES]; };
    })];
    [page.content addArrangedSubview:Action(@"下一次返回不展示广告",NO,^{ [TangeAds suppressNextHotStart:weak.hot]; })];
    [page.content addArrangedSubview:Label(@"热启监听由 App 默认开启，返回首页后仍然生效",15)];
    [page.content addArrangedSubview:Label(@"最近事件",18)];
    [page.content addArrangedSubview:self.hotStatus];
}
- (void)releaseInterstitial {
    if (self.interstitial) [TangeAds releaseInterstitial:self.interstitial];
    self.interstitial = nil;
}
- (void)interstitialPage {
    [self releaseInterstitial];
    DemoPage *page = [self push:@"SDK 插屏广告 Demo"];
    __weak typeof(self) weak = self; __weak DemoPage *host = page;
    UITextField *placement = Field(@"插屏广告 ID（选填）",@"YOUR_INTERSTITIAL_ID");
    UISwitch *autoShow = [UISwitch new]; autoShow.on = YES;
    UILabel *status = Label(@"",14);
    void (^load)(BOOL) = ^(BOOL show) {
        [placement resignFirstResponder];
        if (!weak.interstitial) {
            weak.interstitial = [TangeAds createInterstitial:Trim(placement.text) eventHandler:^(NSDictionary *event) {
                status.text = [NSString stringWithFormat:@"%@ · %@",event[@"stage"] ?: @"",event[@"reason"] ?: @""];
            }];
            placement.enabled = NO;
        }
        if (show) [TangeAds showInterstitial:weak.interstitial fromViewController:host];
        else [TangeAds loadInterstitial:weak.interstitial fromViewController:host];
    };
    [page.content addArrangedSubview:Label(@"无需广告容器。SDK 处理缓存复用、等待超时和加载成功后展示。",15)];
    [page.content addArrangedSubview:placement];
    [page.content addArrangedSubview:Row(@[Label(@"加载成功后立即展示",16),autoShow])];
    [page.content addArrangedSubview:Action(@"执行加载",YES,^{ load(autoShow.on); })];
    [page.content addArrangedSubview:Action(@"预加载 → 模拟设备预览 → 返回自动展示",NO,^{
        load(NO);
        DemoPage *preview = [weak push:@"设备预览示例"];
        [preview.content addArrangedSubview:Label(@"返回设备列表时，调用 TangeAds.showInterstitial。",16)];
        preview.onReturn = ^{ if (weak.interstitial && weak.navigationController.topViewController == host) load(YES); };
    })];
    [page.content addArrangedSubview:Action(@"取消等待",NO,^{ [weak.interstitial cancel]; })];
    [page.content addArrangedSubview:Action(@"释放并修改广告 ID",NO,^{ [weak releaseInterstitial]; placement.enabled = YES; status.text = @"已释放"; })];
    [page.content addArrangedSubview:status];
    page.onReturn = ^{ [weak releaseInterstitial]; };
}
- (void)dealloc {
    if (_hot) [TangeAds disableHotStart:_hot];
    [_launch destroy]; [self releaseList]; [self releaseInterstitial];
}
@end

@interface DemoSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
@end
@implementation DemoSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions {
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.tintColor = Accent();
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[DemoViewController new]];
    self.window.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    [self.window makeKeyAndVisible];
}
@end
@interface DemoAppDelegate : UIResponder <UIApplicationDelegate,TGDiagnosticTrackingAuthorizationHost>
@end
@implementation DemoAppDelegate
- (void)tangeDiagnosticsRequestTrackingAuthorization:(dispatch_block_t)completion {
    if (@available(iOS 14.0,*)) {
        [ATTrackingManager requestTrackingAuthorizationWithCompletionHandler:^(ATTrackingManagerAuthorizationStatus status){ dispatch_async(dispatch_get_main_queue(), completion); }];
    } else dispatch_async(dispatch_get_main_queue(), completion);
}
- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *config = [[UISceneConfiguration alloc] initWithName:@"Default" sessionRole:session.role];
    config.delegateClass = DemoSceneDelegate.class; return config;
}
@end
int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(DemoAppDelegate.class)); }
}
