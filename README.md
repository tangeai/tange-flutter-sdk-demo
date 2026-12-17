# Tange 广告 SDK 示例

在 Android 和 iOS 上演示开屏、插屏、原生广告、横幅和海外激励视频。示例从隐私同意与登录开始，展示如何在设备列表、页面返回和应用前后台切换时调用 SDK。Flutter 插件固定为 pub.dev 的 [tange_ads 0.4.3-beta.1](https://pub.dev/packages/tange_ads/versions/0.4.3-beta.1)。

## 选择接入方式

Flutter 使用根目录工程。原生客户可直接打开 [Android 和 iOS 示例](native/README.md)，先执行 `python3 native/prepare.py` 获取原生依赖。三端使用相同的 `TangeAds` 方法名。

默认测试 App ID 为 `1553153`，包名为 `com.tange365.icam365`。同包名的示例无法并存，请先检查测试设备已有的应用。

## 运行 Flutter 示例

使用 Flutter 3.27.4 / Dart 3.6.2 或兼容版本。Android 需要 JDK 17、Android SDK 36，iOS 需要 Xcode、CocoaPods 和 iOS 15 或更高版本。

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub lib test integration_test
flutter test --no-pub
flutter run
```

在 iOS 上首次运行前，从项目根目录执行 `(cd ios && pod install --deployment)`。安装到 iPhone 时，请在 Xcode 的 Runner target 中配置自己的签名团队和 Bundle ID。Android 如需独立的安装包名，可用 `ORG_GRADLE_PROJECT_demoApplicationId=com.example.adsdemo flutter run`。设备上的安装包名和广告后台登记的信息需要匹配。

## 配置与演示

首次启动后，在登录页右上角的应用配置中选择环境，填入已开通的 Tange App ID 和包名，使用该环境下的测试账号登录。源码中以 `YOUR_` 开头的值是占位符。广告演示页可填写自己的广告位；登录、设备列表和实际广告展示需要对应环境的账号、后台配置和可用素材。

| 演示 | 源码入口 |
| --- | --- |
| 首次同意、会话恢复和登录 | [demo_host.dart](lib/app/demo_host.dart) |
| 开屏、热启动和广告演示入口 | [ad_demo.dart](lib/ad_demo.dart) |
| 插屏的加载、展示及关闭 | [interstitial_demo.dart](lib/interstitial_demo.dart) |
| 设备列表中的原生广告及返回插屏 | [device_list_page.dart](lib/app/device_list_page.dart) |
| 激励视频与奖励回调 | [reward_video_demo.dart](lib/reward_video_demo.dart) |

第二、第三原生页共用一个业务广告位。请在 `flutter run` 或 `flutter build apk` 时传入当前应用和环境下已启用的业务广告位 ID。仅填写 App ID 和包名时，这些页面仍会使用占位符。

```sh
flutter run \
  --dart-define=TANGE_ALTERNATE_NATIVE_AD_ID=你的原生广告位 \
  --dart-define=TANGE_DEVICE_LIST_INTERSTITIAL_AD_ID=你的设备返回插屏广告位 \
  --dart-define=TANGE_INTERSTITIAL_AD_ID=你的演示页插屏广告位
```

插屏及激励视频演示页也支持在运行时填写广告位。设备列表底部横幅使用 SDK 的横幅接口。

## 仓库维护

本仓库供开发者下载和阅读示例。公司维护者负责更新官方版本，项目不接受外部代码提交。

## 许可与品牌

共享示例源自 Tange Flutter SDK 的 example 目录，随附[上游版权及许可声明](LICENSES/tange-example-BSD-3-Clause.txt)。SDK 与广告平台依赖按各自条款分发。iCam365 名称、图标与启动图为品牌素材。

## 两个地区的 Release 构建

根目录使用 pub.dev 的 `tange_ads 0.4.3-beta.1`。运行以下命令生成国内 APK 和 iOS App。

```sh
PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile
ORG_GRADLE_PROJECT_shrink=false flutter build apk --release --no-pub
flutter build ios --release --no-pub
```

海外版在新目录中生成，使用相同版本的 `tange_ads_overseas`。iOS 使用两种分发共用的原生框架。TikTokBusinessSDK 的交易接口需要 iOS 18.4 或更高版本 SDK 的 StoreKit 链接声明。为 iPhone 安装包配置自己的签名团队与描述文件。

```sh
python3 tool/prepare_overseas.py build/overseas
cd build/overseas
PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile
ORG_GRADLE_PROJECT_shrink=false flutter build apk --release --no-pub
```
