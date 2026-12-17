# Android 与 iOS 原生广告示例

Android 和 iOS 通过 `TangeAds` 提供与 Flutter 同名的 36 个公开方法。示例使用 SDK `1.0.2-beta.1`，两个原生工程均可独立构建，无需安装 Flutter。

首次启动默认使用测试环境、App ID `1553153` 和包名 `com.tange365.icam365`。同一设备安装相同包名的不同示例可能覆盖旧应用或因签名不同而无法安装。测试自有应用时请使用已登记的标识、签名和广告位。激励视频在海外版验证。

## 获取原生库

在仓库根目录运行 `python3 native/prepare.py`。脚本按 [版本锁](sdk-lock.json) 从 pub.dev 下载两个地区的 SDK，校验归档与文件的 SHA-256，将 Android Maven 制品和 iOS XCFramework 放入忽略的 `native/.sdk/`。iOS 使用统一框架，两个原生工程均不链接 Flutter。切换 SDK 版本后重新运行脚本。

## Android

使用 JDK 17 和 Android SDK 36。在示例仓库根目录运行以下命令。

```sh
cd native/android
./gradlew :app:assembleFullDebug :app:assembleGgDebug
```

`full` 对应中国大陆，`gg` 对应海外。APK 位于 `app/build/outputs/apk/{full,gg}/debug/`。可用 `-PdemoApplicationId=com.example.adsdemo` 指定其他安装包名，需同步确认广告后台登记信息。

## iOS

使用 CocoaPods 和包含 iOS 18.4 或更新 SDK 的 Xcode，应用支持 iOS 15 及以上系统。在仓库根目录运行以下命令。

```sh
cd native/ios/Example
pod install --deployment
open TangeNativeDemo.xcworkspace
```

真机安装需要启用签名并选择对应的团队和描述文件。

## 页面与操作

在首页核对应用配置和环境，获得用户同意后初始化。可直接进入页面浏览，未授权或未就绪时无法请求广告。服务端总开关和业务位仍需有效。客户身份由业务宿主管理，原生示例未接入 Flutter 登录和真实设备列表。

| 场景 | 操作 |
|---|---|
| 冷启动开屏 | 默认位或指定业务位，全屏展示后读取关闭或跳过原因 |
| 热启动开屏 | 启用后进后台，至少 3 秒再返回。可测试跳过下一次和受限页面 |
| 插屏广告 | 预加载后展示，或直接请求展示。可取消等待、释放并更换业务位 |
| 海外激励视频 | 输入业务位，先加载再展示。奖励只在 onReward 增加一次，关闭时不重复计算 |
| 原生广告 | 选择标题在上、图左文右或媒体与底栏，加载、刷新或移除 |
| 横幅广告 | 等待容器布局后加载，可刷新或移除。loaded 不能作为曝光证据 |

Android 源码见 [首页](android/app/src/main/java/com/tange/sdk/demo/MainActivity.kt)、[广告详情](android/app/src/main/java/com/tange/sdk/demo/AdFormatActivity.kt)和[热启](android/app/src/main/java/com/tange/sdk/demo/hotstart/DemoHotStart.kt)。iOS 源码见 [首页、开屏与插屏](ios/Example/main.m)和[广告详情](ios/Example/TGFormatDemo.m)。
