# Android 与 iOS 原生广告示例

Android 和 iOS 通过 `TangeAds` 提供与 Flutter 同名的 36 个公开方法。示例使用 SDK `1.0.3`，两个原生工程均可独立构建，无需安装 Flutter。

首次启动默认使用测试环境、App ID `1553153` 和包名 `com.tange365.icam365`。同一设备安装相同包名的不同示例可能覆盖旧应用或因签名不同而无法安装。测试自有应用时请使用已登记的标识、签名和广告位。激励视频在海外版验证。

运行手动广告示例前，搜索原生工程里的 `YOUR_..._ID`，将各平台的广告位占位符替换为当前应用已启用的业务广告位 ID。也可直接在带广告位输入框的页面填写。切换到正式环境前请配置自己的应用 ID。

## 获取原生库

在仓库根目录运行 `python3 native/prepare.py`。脚本按 [版本锁](sdk-lock.json) 从 pub.dev 下载两个地区的 SDK，校验归档与文件的 SHA-256，将 Android Maven 制品和 iOS XCFramework 放入忽略的 `native/.sdk/`。iOS 使用统一框架，两个原生工程均不链接 Flutter。切换 SDK 版本后重新运行脚本。

## Android

使用 JDK 17 和 Android SDK 36。在示例仓库根目录运行以下命令。

```sh
cd native/android
./gradlew :app:assembleChinaMainlandDebug :app:assembleOverseasDebug
```

在 Android Studio 的 Build Variants 中，中国大陆版选择 `chinaMainlandDebug`，海外版选择 `overseasDebug`。APK 位于 `app/build/outputs/apk/{chinaMainland,overseas}/debug/`。可用 `-PdemoApplicationId=com.example.adsdemo` 指定其他安装包名，需同步确认广告后台登记信息。

## iOS

使用 CocoaPods 和包含 iOS 18.4 或更新 SDK 的 Xcode，应用支持 iOS 15 及以上系统。在仓库根目录运行以下命令。

```sh
cd native/ios/Example
pod install --deployment
open TangeNativeDemo.xcworkspace
```

真机安装需要启用签名并选择对应的团队和描述文件。

## 页面与操作

三个 Demo 显示名称均为 `Tange Ads Demo`，测试包名为 `com.tange365.icam365`，测试 App ID 为 `1553153`。同一平台上安装相同包名的不同 Demo 会覆盖原包，签名不同会导致安装失败。

1. 在登录页右上角选择应用配置。确认隐私政策后，用测试账号登录或扫描调试二维码。宿主只保存受保护的会话，恢复时校验身份。切换配置会清除原登录状态。
2. 登录后默认进入“设备”。下拉刷新列表及广告，点击设备查看详情，返回时请求插屏。列表末尾为原生广告，底部为横幅。空列表仍可下拉刷新。
3. 切换到“广告演示”查看初始化状态，进入热启、插屏和开屏示例。右上方可进入第二、第三原生广告和诊断工具。开启本地配置后可测试手动开屏，海外渠道另可验证激励视频。

| 场景 | 操作 |
|---|---|
| 冷启动开屏 | 默认位或指定业务位，全屏展示后读取关闭或跳过原因 |
| 热启动开屏 | 默认开启，进入后台，至少 3 秒再返回。可测试跳过下一次和受限页面 |
| 插屏广告 | 预加载后展示，或直接请求展示。可取消等待、释放并更换业务位 |
| 海外激励视频 | 输入业务位，先加载再展示。奖励只在 onReward 增加一次，关闭时不重复计算 |
| 原生广告 | 列表末尾自动加载，可从顶部进入第二原生广告并调整模板，或进入第三原生广告 |
| 横幅广告 | 固定在设备列表底部，下拉刷新。请核对实际显示的素材 |

Android 源码见 [首页](android/app/src/main/java/com/tange/sdk/demo/MainActivity.kt)、[广告详情](android/app/src/main/java/com/tange/sdk/demo/AdFormatActivity.kt)和[热启](android/app/src/main/java/com/tange/sdk/demo/hotstart/DemoHotStart.kt)。iOS 源码见 [首页、开屏与插屏](ios/Example/main.m)和[广告详情](ios/Example/TGFormatDemo.m)。
