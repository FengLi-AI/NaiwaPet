# 奶蛙桌宠 · NaiwaPet

奶蛙戴着耳机，坐在 Mac 的桌面一角。你打字，它也敲键盘。你追剧，它抱起胳膊，偶尔点头，偶尔捧腹大笑。切到全屏，它就自动藏起来。

**[访问官网](https://fengli-ai.github.io/NaiwaPet/)**　·　**[下载 DMG](https://github.com/FengLi-AI/NaiwaPet/releases/download/v0.5.0/NaiwaPet-0.5.0-macos-arm64.dmg)**　·　[PKG 安装向导](https://github.com/FengLi-AI/NaiwaPet/releases/download/v0.5.0/NaiwaPet-0.5.0-macos-arm64.pkg)　·　[50 秒演示](https://github.com/FengLi-AI/NaiwaPet/releases/download/v0.5.0/NaiwaPet-demo.mp4)　·　[全部版本](https://github.com/FengLi-AI/NaiwaPet/releases)

[![奶蛙跟着打字，扶耳听歌，抱臂陪看，捧腹大笑](docs/media/preview.gif)](https://github.com/FengLi-AI/NaiwaPet/releases/latest)

**Apple 芯片 Mac · macOS 14 或更高版本**　｜　Swift + AppKit　｜　本地运行，无需账号

> 本分支用 24 张[表情原画](docs/ARTWORK.md#眼神嘴型与脸颊)更新了眼神、嘴型和脸颊。[单独构建动作预览](docs/DEVELOPMENT.md#单独预览新版动作)后，打开即可连看八个表情，按 ⌘R 重播。上方的下载和演示对应已发布的 0.5.0。

## 第一次见面

1. **选一种安装方式。** 打开 DMG，把「奶蛙桌宠」拖进 Applications，推出磁盘映像。也可以打开 PKG，按安装向导完成安装。
2. **从「应用程序」启动。** 第一次打开时，在引导页点「打开输入监控…」，按提示允许「奶蛙桌宠」。新安装默认按键区跟打。选「稍后设置」也能跟着打字节奏敲键。
3. **试试左右手。** 在引导页或双击奶蛙打开「试按键区」，依次按 **Q、A、Z、P**。前三个键让近侧的手换排，最后一个键会换手。试按无需授权，按 Esc 返回桌面。

升级前请先退出旧版。原来选过的跟随方式会保留。右键奶蛙或点菜单栏的耳机图标，随时可以回到「权限设置」。

> 应用采用本地临时签名，安装包未使用 Developer ID 签名，也未经过 Apple 公证。首次打开下载文件时，macOS 可能提示无法验证开发者。请先核对[安装包校验值](https://github.com/FengLi-AI/NaiwaPet/releases/download/v0.5.0/SHA256SUMS.txt)，确认来源可信后参阅 [Apple 的安全说明](https://support.apple.com/zh-cn/102445)。也可以[从源码构建](#从源码构建)。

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
<summary>查看 0.5.0 的试按窗口和 20 个可预览的动作</summary>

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

桌宠不上传数据、不录音、不截屏。全屏检测只用系统状态和窗口范围。详见[使用说明与常见问题](docs/USAGE.md)和[键盘跟随实现](Sources/Platform/Input.swift)。

## 从源码构建

在 Apple 芯片 Mac 上安装含 macOS SDK 的 Xcode，运行以下命令。构建过程只使用本地工具和仓库内的素材。

```sh
git clone https://github.com/FengLi-AI/NaiwaPet.git
cd NaiwaPet
zsh build.zsh
open "dist/奶蛙桌宠.app"
```

用 `zsh verify.zsh` 跑离线测试，用 `zsh package.zsh` 生成 DMG、PKG 和校验文件。更多细节见[开发与验证](docs/DEVELOPMENT.md)和[素材结构](docs/ARTWORK.md)。

## 许可

代码、构建脚本和技术文档采用 [MIT 许可证](LICENSE)。**奶蛙形象、分层图、图标、演示图片与视频、动作图像缓存和第三方标志不适用 MIT**，请阅读[素材与标志说明](ASSET-NOTICE.txt)。
