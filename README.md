# ONE 客户端 · iOS 版

对标 iOS `One 2.0.1 (25)` 协议的独立实现。Swift + UIKit，无第三方依赖。

> Android 的 APK 不能转成 IPA（系统、运行时、语言全不同）。这里是按同一套协议重新写的 iOS 原生工程，功能对齐安卓版。

## 目录

```
ONE/
  Api.swift            协议层：签名、AES、域名池、接口、分页
  Images.swift         图片加载：故障转移 + AES-CBC 解密 + 缓存
  Subtitles.swift      SRT/VTT/ASS 解析 + 迅雷字幕搜索
  SubtitleUI.swift     字幕面板（搜索/链接/字号/位置/样式/偏移）
  PlayerView.swift     AVPlayer 播放器：控制层 + 手势 + 字幕层
  ListController.swift 列表页（首页/发现/点播/收藏共用）
  DetailController.swift 详情页 + 全屏播放
  Tabs.swift           五个 Tab + 收藏存储
```

## 协议（与安卓版一致）

- `POST {host}/v2.5/{path}`，body = `base64(AES-128-CBC("k=v&..."))`
- 8 个签名头：`platform` `uuid` `timestamp` `token` `app-version` `sign` `user-key` `ip=0.0.0.0`
- `sign = md5hex(md5hex("0.0.0.0.3.{ts}.{user_key}.{uuid}") + SIGN_KEY)`
- `app-version = 2.0.1`（只有这个版本号才会返回 `video_download`）
- 完整片源在 `video_download`，`video_file` / `preview_video` 只是试看
- 图片：`AES-128-CBC`，钥匙 `saIZXc4yMvq0Iz56`，IV `kbJYtBJUECT0oyjo`

## 功能

- 首页（按日）、发现（内容 + 演员）、点播（全部/欧美/日本/LTX破解/国产/AI短剧/直播 + 按时间/按热门）、收藏、我的
- 播放器：进度条、±10 秒、倍速 0.5×–3×、适应/裁剪/拉伸、循环、全屏、长按 3×
- 手势：单击显隐控件、双击播放暂停、横滑调进度、左半屏竖滑调亮度、右半屏竖滑调音量（音量通过 MPVolumeView 底层 slider）
- 字幕：迅雷字幕搜索（主）、贴链接、SRT/VTT/ASS 解析、字号/位置/描边/底色/时间偏移
- 控件 10 秒自动隐藏，点一下恢复

## 没有实现（可以后续补）

- 画中画：需要 `AVPictureInPictureController` + `AVPlayerViewController`
- DLNA 投屏：安卓版有，iOS 版未移植
- 屏幕锁定：安卓版有，iOS 版未移植
- 邮箱登录：安卓版有，iOS 版只显示会话状态
- 固定比例显示模式（4:3 / 16:9 / 21:9）：iOS 版只做了适应/裁剪/拉伸
- 本机字幕文件选择：需要 `UIDocumentPickerViewController`

## 构建

**没有 Mac（Windows）**：用 GitHub Actions。

1. 在 https://github.com/settings/tokens 建一个 token（勾选 `repo` + `workflow`）
2. 运行脚本，它会自动建仓库、推送、等 Actions 跑完、把 IPA 下回来：

```powershell
$env:GITHUB_TOKEN = "ghp_xxx"
powershell -ExecutionPolicy Bypass -File .\push_and_build_ipa.ps1
```

成功后在脚本同目录得到 `ONE-unsigned.ipa`。

**有 Mac**：直接跑 `build_ipa_mac.sh`，或 Xcode 打开 `ONE.xcodeproj`。

```bash
bash build_ipa_mac.sh
```

命令行等价于：

```bash
xcodebuild -project ONE.xcodeproj -scheme ONE -configuration Release \
  -sdk iphoneos -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build

mkdir -p Payload && cp -R build/Build/Products/Release-iphoneos/ONE.app Payload/
zip -r ONE-unsigned.ipa Payload
```

**没有 Mac 也没有账号**：在 https://github.com/new 手工建一个空仓库，上传本目录，
`.github/workflows/ios.yml` 会在 `macos-14` 上自动编译，Actions → 对应 run → Artifacts 下载。

## 装到 iPhone

未签名的 IPA 用 Sideloadly（Windows 可用，需要 iTunes）或 AltStore 签名安装：

1. 电脑装 Sideloadly，手机连 USB
2. 把 `ONE-unsigned.ipa` 拖进去，填自己 Apple ID
3. 输 Apple ID 密码，点 Start

免费 Apple ID 签名的 App 有效期 7 天，到期重新签一次（AltStore 会自动续签）。
未签名的 IPA 用 Sideloadly（Windows 可用，需要 iTunes）或 AltStore 签名安装：

1. 电脑装 Sideloadly，手机连 USB
2. 把 `ONE-unsigned.ipa` 拖进去，填自己 Apple ID
3. 输 Apple ID 密码，点 Start

免费 Apple ID 签名的 App 有效期 7 天，到期重新签一次（AltStore 会自动续签）。

## 已知限制

- 播放器 `load` 里 `URL(string:)!` 假设 url 合法；异常流可能会崩，可以再包一层
- 全屏用新播放器实例从当前进度续播，不是同一个 `AVPlayer`
- 高版本 iOS 上 `UIScreen.main.brightness` 有弃用警告但可用
