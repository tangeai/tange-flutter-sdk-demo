#import <UIKit/UIKit.h>
#import <TangeAds/TangeAds.h>
#import "TGDemoAppConfiguration.h"
#import "TGFormatDemo.h"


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
    self.packageField = [self field:@"包名（配置请求标识）" identifier:@"demo.packageName"];
    self.packageField.text = configuration.packageName;
    UILabel *environment = [UILabel new]; environment.text = @"平台环境";
    UILabel *appID = [UILabel new]; appID.text = @"App ID";
    UILabel *package = [UILabel new]; package.text = @"包名（配置请求标识）";
    self.hostLabel = [UILabel new]; self.hostLabel.numberOfLines = 0;
    self.hostLabel.text = configuration.openAPIHost;
    UILabel *instructions = [UILabel new]; instructions.numberOfLines = 0;
    instructions.text = @"切换环境会填入对应预设，App ID 和包名仍可修改。包名仅用于 SDK 配置请求，不修改安装包 Bundle ID。保存不会初始化广告；SDK 已初始化时，新配置需退出并重新启动应用后生效。";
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

@interface DemoViewController : UIViewController
@property(nonatomic, strong) UILabel *configurationSummary;
@property(nonatomic, strong) UIButton *configurationButton, *initializeButton;
@property(nonatomic, strong) TGDemoAppConfiguration *activeConfiguration;
@property(nonatomic, strong) UISwitch *consent;
@property(nonatomic, strong) UILabel *status;
@property(nonatomic, strong) TGLaunchController *launch;
@property(nonatomic, strong) UIButton *hotButton;
@property(nonatomic, strong) UILabel *hotStatus;
@property(nonatomic, strong) TGHotStartAdController *hotStart;
@property(nonatomic, strong) NSMutableArray<NSString *> *hotHistory;
@property(nonatomic, strong) UITextField *interstitialPlacementField;
@property(nonatomic, strong) UISwitch *autoShow;
@property(nonatomic, strong) UILabel *interstitialStatus;
@property(nonatomic, strong) TGInterstitialController *interstitial;
@property(nonatomic, strong) UIStackView *hotPanel, *interstitialPanel;
@property(nonatomic, strong) UITextField *launchPlacement;
@end
@implementation DemoViewController
- (UITextField *)field:(NSString *)placeholder secure:(BOOL)secure {
    UITextField *field = [UITextField new];
    field.placeholder = placeholder; field.secureTextEntry = secure;
    field.borderStyle = UITextBorderStyleRoundedRect;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    [field.heightAnchor constraintEqualToConstant:44].active = YES;
    return field;
}
- (void)viewDidLoad {
    [super viewDidLoad]; self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.configurationSummary = [UILabel new]; self.configurationSummary.numberOfLines = 0;
    self.configurationButton = [self button:@"应用配置" action:@selector(configureApplication)];
    [self refreshConfiguration];
    self.consent = [UISwitch new];
    UILabel *consentLabel = [UILabel new]; consentLabel.text = @"已取得用户广告 SDK 初始化授权";
    self.initializeButton = [self button:@"初始化原生 SDK" action:@selector(initializeSDK)];
    self.initializeButton.enabled = !TangeAds.isInitialized;
    UIButton *show = [self button:@"冷启动开屏" action:@selector(showLaunch)];
    self.status = [UILabel new]; self.status.numberOfLines = 0;
    self.status.text = @"SDK从 /v2/ad/config 获取渠道和广告位映射，冷热启业务广告 ID 由 SDK 内置。";
    UILabel *instructions = [UILabel new]; instructions.numberOfLines = 0;
    instructions.text = @"热启动示例：初始化后直接启用，无需填写热启广告 ID。按 Home 等待至少 3 秒，再从最近任务返回。首次启动、权限弹窗、页面切换不触发；类型、超时和展示间隔由服务端决定。";
    self.hotButton = [self button:@"启用热启动广告" action:@selector(toggleHotStart)];
    UIButton *suppress = [self button:@"下一次返回不展示广告" action:@selector(suppressHotStart)];
    UIButton *blocked = [self button:@"进入受限页面（模拟登录 / 支付 / 通话）" action:@selector(showRestrictedPage)];
    self.hotStatus = [UILabel new]; self.hotStatus.numberOfLines = 0;
    self.hotStatus.font = [UIFont systemFontOfSize:13]; self.hotStatus.text = @"热启未开启";
    self.hotHistory = [NSMutableArray array];
    self.interstitialPlacementField = [self field:@"插屏广告 ID（服务端 adId）" secure:NO];
    self.interstitialPlacementField.text = NSProcessInfo.processInfo.environment[@"TANGE_INTERSTITIAL_AD_ID"] ?: @"";
    self.autoShow = [UISwitch new]; self.autoShow.on = YES;
    UILabel *interstitialLabel = [UILabel new]; interstitialLabel.numberOfLines = 0;
    interstitialLabel.text = @"插屏：开启为加载后立即展示，关闭为只预加载。SDK 自动复用缓存和在途请求，无需布局容器。";
    UIButton *loadInterstitial = [self button:@"执行插屏加载（使用开关的 autoShow 值）" action:@selector(loadInterstitial)];
    UIButton *cancelInterstitial = [self button:@"取消插屏等待" action:@selector(cancelInterstitial)];
    UIButton *releaseInterstitial = [self button:@"释放插屏 / 修改广告 ID" action:@selector(releaseInterstitial)];
    self.interstitialStatus = [UILabel new]; self.interstitialStatus.numberOfLines = 0;
    self.interstitialStatus.text = @"请填写已配置的插屏业务广告 ID";
    self.title = @"广告演示";
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    self.navigationController.navigationBar.prefersLargeTitles = YES;
    UILabel *platform = [UILabel new];
    platform.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    platform.textColor = UIColor.secondaryLabelColor;
    platform.text = @"Tange Ads   /   iOS";
    self.configurationSummary.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    self.status.textColor = UIColor.secondaryLabelColor;
    self.status.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[platform, self.configurationSummary,
        self.configurationButton, self.status, [self row:consentLabel second:self.consent], self.initializeButton]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 14;
    self.hotPanel = [[UIStackView alloc] initWithArrangedSubviews:@[instructions, self.hotButton, suppress, blocked, self.hotStatus]];
    self.interstitialPanel = [[UIStackView alloc] initWithArrangedSubviews:@[interstitialLabel,
        self.interstitialPlacementField, self.autoShow, loadInterstitial, cancelInterstitial, releaseInterstitial, self.interstitialStatus]];
    for (UIStackView *panel in @[self.hotPanel, self.interstitialPanel]) {
        panel.axis = UILayoutConstraintAxisVertical;
        panel.spacing = 12;
        panel.hidden = YES;
    }
    UIButton *hot = [self button:@"热启动开屏" action:@selector(toggleHotPanel)];
    UIButton *interstitial = [self button:@"插屏广告" action:@selector(toggleInterstitialPanel)];
    platform.text = [platform.text stringByAppendingFormat:@"   ·   %@", TangeAds.versionName];
    self.interstitialPlacementField.placeholder = @"插屏业务广告位（选填）";
    self.interstitialStatus.text = @"留空使用 SDK 默认位";
    UILabel *enabledLabel = [UILabel new];
    enabledLabel.text = @"广告总开关";
    UISwitch *enabled = [UISwitch new];
    enabled.on = TangeAds.isAdsEnabled;
    [enabled addTarget:self action:@selector(changeAdsEnabled:) forControlEvents:UIControlEventValueChanged];
    [stack addArrangedSubview:[self row:enabledLabel second:enabled]];
    [self.consent addTarget:self action:@selector(consentChanged) forControlEvents:UIControlEventValueChanged];
    self.launchPlacement = [self field:@"开屏业务广告位（选填）" secure:NO];
    [stack addArrangedSubview:self.launchPlacement];
    UIButton *reward = [self button:@"激励视频" action:@selector(openFormat:)];
    reward.tag = TGDemoFormatReward;
    UIButton *native = [self button:@"原生广告" action:@selector(openFormat:)];
    native.tag = TGDemoFormatNative;
    UIButton *banner = [self button:@"横幅广告" action:@selector(openFormat:)];
    banner.tag = TGDemoFormatBanner;
    [stack addArrangedSubview:[self row:show second:hot]];
    [stack addArrangedSubview:self.hotPanel];
    [stack addArrangedSubview:[self row:interstitial second:reward]];
    [stack addArrangedSubview:self.interstitialPanel];
    [stack addArrangedSubview:[self row:native second:banner]];
    UIScrollView *scroll = [UIScrollView new]; scroll.translatesAutoresizingMaskIntoConstraints = NO;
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
- (UIButton *)button:(NSString *)text action:(SEL)action {
    UIButtonConfiguration *config = UIButtonConfiguration.tintedButtonConfiguration;
    config.title = text;
    config.buttonSize = UIButtonConfigurationSizeLarge;
    UIButton *button = [UIButton buttonWithConfiguration:config primaryAction:nil];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}
- (UIStackView *)row:(UIView *)first second:(UIView *)second {
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[first, second]];
    row.spacing = 12;
    row.alignment = UIStackViewAlignmentCenter;
    if ([second isKindOfClass:UIButton.class]) row.distribution = UIStackViewDistributionFillEqually;
    return row;
}
- (void)toggleHotPanel {
    self.hotPanel.hidden = !self.hotPanel.hidden;
    self.interstitialPanel.hidden = YES;
    [self.interstitial cancel];
}
- (void)toggleInterstitialPanel {
    self.interstitialPanel.hidden = !self.interstitialPanel.hidden;
    self.hotPanel.hidden = YES;
    if (self.interstitialPanel.hidden) [self.interstitial cancel];
}
- (void)openFormat:(UIButton *)sender {
    [self.interstitial cancel];
    __weak typeof(self) weakSelf = self;
    TGFormatDemo *page = [[TGFormatDemo alloc] initWithFormat:(TGDemoFormat)sender.tag authorized:^BOOL {
        return weakSelf.consent.isOn;
    }];
    [self.navigationController pushViewController:page animated:YES];
}
- (void)changeAdsEnabled:(UISwitch *)sender {
    if (!sender.isOn) [self releaseInterstitial];
    [TangeAds setAdsEnabled:sender.isOn];
    self.status.text = sender.isOn ? @"广告总开关已开启" : @"广告总开关已关闭";
}
- (void)consentChanged {
    if (self.consent.isOn) return;
    [self releaseInterstitial];
    if (self.hotStart) [TangeAds disableHotStart:self.hotStart];
    self.hotStart = nil;
    [self.hotButton setTitle:@"启用热启动广告" forState:UIControlStateNormal];
}
- (void)refreshConfiguration {
    TGDemoAppConfiguration *saved = [TGDemoAppConfiguration loadFromDefaults:NSUserDefaults.standardUserDefaults];
    self.configurationSummary.text = self.activeConfiguration && ![self.activeConfiguration isEqual:saved]
        ? [NSString stringWithFormat:@"当前 SDK：\n%@\n\n已保存（重启生效）：\n%@", self.activeConfiguration.summary, saved.summary]
        : [NSString stringWithFormat:@"应用配置：\n%@", saved.summary];
}
- (void)configureApplication {
    [self.interstitial cancel];
    DemoAppConfigurationViewController *page = [DemoAppConfigurationViewController new];
    __weak typeof(self) weakSelf = self;
    page.onSaved = ^{
        [weakSelf refreshConfiguration];
        weakSelf.status.text = TangeAds.isInitialized ? @"应用配置已保存，请退出并重新启动应用后生效" : @"应用配置已保存，可直接初始化";
    };
    [self presentViewController:[[UINavigationController alloc] initWithRootViewController:page] animated:YES completion:nil];
}
- (void)hotEvent:(NSString *)message {
    [self.hotHistory insertObject:message atIndex:0];
    if (self.hotHistory.count > 18) [self.hotHistory removeLastObject];
    self.hotStatus.text = [self.hotHistory componentsJoinedByString:@"\n"];
}
- (void)toggleHotStart {
    [self.view endEditing:YES];
    if (self.hotStart.isEnabled) {
        [TangeAds setHotStartAllowed:self.hotStart allowed:NO];
        [self.hotButton setTitle:@"启用热启动广告" forState:UIControlStateNormal];
        [self hotEvent:@"热启已暂停"]; return;
    }
    if (!self.consent.on || !TangeAds.isInitialized) {
        [self hotEvent:@"请先同意并初始化 SDK"]; return;
    }
    if (!TangeAds.isAdsEnabled) {
        [self hotEvent:@"请先开启广告总开关"]; return;
    }
    if (self.hotStart) {
        [TangeAds setHotStartAllowed:self.hotStart allowed:YES];
        [self.hotButton setTitle:@"暂停热启动广告" forState:UIControlStateNormal];
        [self hotEvent:@"热启已恢复"]; return;
    }
    TGHotStartOptions *options = [TGHotStartOptions new];
    options.minimumBackgroundDuration = 3; options.brandTitle = @"Tange";
    __weak typeof(self) weakSelf = self;
    UIViewController *(^presenter)(void) = ^UIViewController *{
        return weakSelf;
    };
    TGHotStartOptions *(^provider)(void) = ^TGHotStartOptions *{
        typeof(self) self = weakSelf;
        return self && self.consent.on && self.navigationController.topViewController == self &&
            !self.presentedViewController && !self.launch ? options : nil;
    };
    void (^events)(NSDictionary *) = ^(NSDictionary *event) {
        [weakSelf hotEvent:[NSString stringWithFormat:@"%@ · %@ %@", event[@"stage"], event[@"reason"], event[@"message"]]];
    };
    self.hotStart = [TangeAds enableHotStart:presenter optionsProvider:provider eventHandler:events];
    [self.hotButton setTitle:@"暂停热启动广告" forState:UIControlStateNormal];
    [self hotEvent:@"已启用：按 Home 等待至少 3 秒，再返回"];
}
- (void)suppressHotStart {
    if (self.hotStart) [TangeAds suppressNextHotStart:self.hotStart];
    [self hotEvent:self.hotStart.isEnabled ? @"下一次后台返回将跳过" : @"请先启用热启动广告"];
}
- (void)showRestrictedPage {
    [self.interstitial cancel];
    UIViewController *page = [UIViewController new];
    page.view.backgroundColor = UIColor.systemBackgroundColor;
    UILabel *label = [UILabel new]; label.numberOfLines = 0;
    label.text = @"受限业务页面\n按 Home 等待 3 秒后返回，本页不会展示热启广告。关闭本页后恢复热启资格。";
    UIButton *close = [self button:@"返回热启示例" action:@selector(closeRestrictedPage)];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[label, close]];
    stack.axis = UILayoutConstraintAxisVertical; stack.spacing = 24; stack.translatesAutoresizingMaskIntoConstraints = NO;
    [page.view addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:page.view.safeAreaLayoutGuide.leadingAnchor constant:24],
        [stack.trailingAnchor constraintEqualToAnchor:page.view.safeAreaLayoutGuide.trailingAnchor constant:-24],
        [stack.centerYAnchor constraintEqualToAnchor:page.view.centerYAnchor]]];
    [self presentViewController:page animated:YES completion:nil];
}
- (void)closeRestrictedPage { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)initializeSDK {
    [self.view endEditing:YES];
    if (!self.consent.on) { self.status.text = @"请先确认已经取得用户同意"; return; }
    if (TangeAds.isInitialized || !self.initializeButton.enabled) return;
    TGDemoAppConfiguration *configuration = [TGDemoAppConfiguration loadFromDefaults:NSUserDefaults.standardUserDefaults];
    self.initializeButton.enabled = NO; self.configurationButton.enabled = NO;
    self.status.text = @"正在加载广告配置…";
    NSMutableDictionary *options = [configuration.sdkOptions mutableCopy];
    options[@"initTimeoutMs"] = @10000;
    void (^completion)(NSError *) = ^(NSError *error) {
        self.status.text = error ? error.localizedDescription : @"初始化成功";
        if (!error) self.activeConfiguration = configuration;
        self.initializeButton.enabled = error != nil;
        self.configurationButton.enabled = YES;
        [self refreshConfiguration];
    };
    [TangeAds initialize:options completion:completion];
}
- (void)showLaunch {
    [self.view endEditing:YES];
    if (!self.consent.on || !TangeAds.isInitialized) {
        self.status.text = @"请先同意并初始化 SDK";
        return;
    }
    if (!TangeAds.isAdsEnabled) { self.status.text = @"请先开启广告总开关"; return; }
    if (self.launch) return;
    TGLaunchOptions *options = [TGLaunchOptions new];
    options.brandTitle = @"Tange";
    NSString *placement = [self.launchPlacement.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (placement.length) options.placementID = placement;
    self.launch = [TGLaunchController new];
    __weak typeof(self) weakSelf = self;
    void (^completion)(NSDictionary *) = ^(NSDictionary *result) {
        weakSelf.status.text = [NSString stringWithFormat:@"结果：%@", result[@"reason"]];
        weakSelf.launch = nil;
    };
    [TangeAds showLaunch:self.launch fromViewController:self options:options completion:completion];
}
- (void)loadInterstitial {
    [self.view endEditing:YES];
    NSString *placement = [self.interstitialPlacementField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!self.consent.on || !TangeAds.isInitialized) {
        self.interstitialStatus.text = @"请先同意并初始化 SDK"; return;
    }
    if (!TangeAds.isAdsEnabled) { self.interstitialStatus.text = @"请先开启广告总开关"; return; }
    if (!self.interstitial) {
        __weak typeof(self) weakSelf = self;
        void (^handler)(NSDictionary *) = ^(NSDictionary *event) {
            weakSelf.interstitialStatus.text = [NSString stringWithFormat:@"%@ · %@ %@", event[@"stage"], event[@"reason"] ?: @"", event[@"message"] ?: @""];
        };
        self.interstitial = [TangeAds createInterstitial:placement eventHandler:handler];
        self.interstitial.canShowAd = ^BOOL { return weakSelf.consent.on && !weakSelf.launch && !weakSelf.hotStart.isBusy; };
        self.interstitialPlacementField.enabled = NO;
    }
    if (self.autoShow.on) [TangeAds showInterstitial:self.interstitial fromViewController:self];
    else [TangeAds loadInterstitial:self.interstitial fromViewController:self];
}
- (void)cancelInterstitial { [self.interstitial cancel]; }
- (void)releaseInterstitial {
    if (self.interstitial) [TangeAds releaseInterstitial:self.interstitial];
    self.interstitial = nil;
    self.interstitialPlacementField.enabled = YES; self.interstitialStatus.text = @"插屏已释放";
}
- (void)dealloc {
    if (_interstitial) [TangeAds releaseInterstitial:_interstitial];
    if (_hotStart) [TangeAds disableHotStart:_hotStart];
    [_launch destroy];
}
@end

@interface DemoSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
@end
@implementation DemoSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions {
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.tintColor = [UIColor colorWithRed:0.08 green:0.42 blue:0.39 alpha:1];
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[DemoViewController new]];
    [self.window makeKeyAndVisible];
}
@end
@interface DemoAppDelegate : UIResponder <UIApplicationDelegate>
@end
@implementation DemoAppDelegate
- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *config = [[UISceneConfiguration alloc] initWithName:@"Default" sessionRole:session.role];
    config.delegateClass = DemoSceneDelegate.class; return config;
}
@end
int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(DemoAppDelegate.class)); }
}
