# 奶蛙桌宠 · NaiwaPet

奶蛙戴着耳机，坐在 Mac 的桌面一角。你打字，它也敲键盘。你追剧，它抱起胳膊，偶尔点头，偶尔捧腹大笑。切到全屏，它就自动藏起来。

**[访问官网](https://fengli-ai.github.io/NaiwaPet/)**　·　**[下载 DMG](https://github.com/FengLi-AI/NaiwaPet/releases/download/v0.7.1/NaiwaPet-0.7.1-macos-arm64.dmg)**　·　[PKG 安装向导](https://github.com/FengLi-AI/NaiwaPet/releases/download/v0.7.1/NaiwaPet-0.7.1-macos-arm64.pkg)　·　[50 秒演示](https://github.com/FengLi-AI/NaiwaPet/releases/download/v0.7.1/NaiwaPet-demo.mp4)　·　[全部版本](https://github.com/FengLi-AI/NaiwaPet/releases)

[![奶蛙跟着打字，扶耳听歌，抱臂陪看，捧腹大笑](docs/media/preview.gif)](https://github.com/FengLi-AI/NaiwaPet/releases/latest)

**Apple 芯片 Mac · macOS 14 或更高版本**　｜　Swift + AppKit　｜　本地运行，无需账号

## 版本更新

**[v0.7.1](https://github.com/FengLi-AI/NaiwaPet/releases/tag/v0.7.1)**　修复升级后输入监控失效却不再提示的问题。授权时可直接拖入浮窗里的奶蛙，也可修复旧授权。快速连敲更容易触发「疯狂打字」。

**[v0.7.0](https://github.com/FengLi-AI/NaiwaPet/releases/tag/v0.7.0)**　新增「检查更新」。有新版本时，点「更新并重启」即可完成升级。

**从 v0.6.0 或更早版本升级**　先点菜单栏的耳机图标退出奶蛙，用上方 DMG 替换「应用程序」里的旧版，或运行 PKG。只需手动升级这一次。重新打开后，若奶蛙只能跟着节奏敲键，请到「权限设置…」检查输入监控。

**[v0.6.0](https://github.com/FengLi-AI/NaiwaPet/releases/tag/v0.6.0)**　优化了奶蛙的五官、表情和动作。

## 第一次见面

1. **选一种安装方式。** 打开 DMG，把「奶蛙桌宠」拖进 Applications，推出磁盘映像。也可以打开 PKG，按安装向导完成安装。
2. **从「应用程序」启动。** 第一次打开时，在引导页点「打开输入监控…」，按提示允许「奶蛙桌宠」。列表为空时，把浮窗里的奶蛙图标拖进「输入监控」，打开开关。新安装默认按键区跟打。选「稍后设置」也能跟着打字节奏敲键。
3. **试试左右手。** 在引导页或双击奶蛙打开「试按键区」，依次按 **Q、A、Z、P**。前三个键让近侧的手换排，最后一个键会换手。试按无需授权，按 Esc 返回桌面。

**升级后开关亮着，奶蛙却没反应？** 点菜单栏耳机图标 →「权限设置…」→「修复授权…」，确认后在 macOS 里允许当前的「奶蛙桌宠」。按系统提示退出并重新打开，看到「已接通」后，在其他应用里试试 Q 和 P。[查看详细步骤](docs/USAGE.md#升级后重新接通输入监控)

> 应用采用本地临时签名，安装包未使用 Developer ID 签名，也未经过 Apple 公证。首次打开下载文件时，macOS 可能提示无法验证开发者。请先核对[安装包校验值](https://github.com/FengLi-AI/NaiwaPet/releases/download/v0.7.1/SHA256SUMS.txt)，确认来源可信后参阅 [Apple 的安全说明](https://support.apple.com/zh-cn/102445)。也可以[从源码构建](#从源码构建)。

## 试试这些互动

| 你在做什么 | 奶蛙的反应 |
| --- | --- |
| 打字、移动指针 | 手跟着你在 16 个键区间移动，指针动时划动触控板。 |
| 连续快打 | 越敲越急，停下后甩甩手腕。 |
| 听歌、看视频 | 轻轻点头，或者抱臂陪看。平均半分钟左右随机做个表情。 |
| 摸头、点耳罩、戳肚子 | 蹭蹭手、掀起耳罩，或者护住肚子。 |
| 拖到另一块屏幕 | 被拎起来，落地回弹。下次打开时记住屏幕和位置。 |
| 调整 MacBook 开合角度 | 有可用传感器时，小电脑也跟着开合。也能手选角度。 |

音频状态只用于估计播放类型。音乐节奏和陪看反应由本地动画生成，所有动作都无声。自动识别不准时，可以在「媒体互动」里手动选择。

<details>
<summary>查看试按窗口和 24 个可预览的动作</summary>

<p>
  <img src="docs/media/keys.png" alt="试按键区" width="47%">
  <img src="docs/media/watch.png" alt="动作预览中的抱臂陪看" width="47%">
</p>

</details>

## 权限和隐私

- **输入监控**用于在其他应用中区分键区。键码在本机立即转成动作区域，程序不读取文字、不保存按键历史。未授权时按节奏交替敲键。
- **Apple Music 自动化**可选，仅在你主动开启精确判断时，用于询问「音乐」是否正在播放。普通听歌、陪看无需这项权限。

<details>
<summary>查看首次启动时的权限引导</summary>
<p><img src="docs/media/permissions.png" width="530" alt="奶蛙桌宠首次启动引导，可设置输入监控、试按或稍后设置"></p>
</details>

桌宠默认每天向 GitHub 检查一次新版本。右键奶蛙或点菜单栏耳机图标，取消勾选「每天自动检查更新」即可关闭，仍可手动「检查更新…」。只有你点「更新并重启」才会下载并验证安装包。检查更新不发送按键、媒体内容或个人设置。

奶蛙不录音、不截屏。全屏检测只用系统状态和窗口范围。详见[使用说明与常见问题](docs/USAGE.md)和[键盘跟随实现](Sources/Platform/Input.swift)。

## 从源码构建

在 Apple 芯片 Mac 上安装含 macOS SDK 的 Xcode，运行以下命令。首次构建会从 GitHub 下载并校验 [Sparkle 2.11.1](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.1)，后续可复用本地缓存。

```sh
git clone https://github.com/FengLi-AI/NaiwaPet.git
cd NaiwaPet
zsh build.zsh
open "dist/奶蛙桌宠.app"
```

用 `zsh verify.zsh` 跑离线测试，用 `zsh package.zsh` 生成 DMG、PKG 和校验文件。更多细节见[开发与验证](docs/DEVELOPMENT.md)和[素材结构](docs/ARTWORK.md)。

## 许可

本项目的代码、构建脚本和技术文档采用 [MIT 许可证](LICENSE)。[Sparkle](https://github.com/sparkle-project/Sparkle/blob/2.11.1/LICENSE) 及其依赖沿用各自的许可证，随应用附带。**奶蛙形象、分层图、图标、演示图片与视频、动作图像缓存和第三方标志不适用 MIT**，请阅读[素材与标志说明](ASSET-NOTICE.txt)。
