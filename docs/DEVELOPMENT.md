# 开发与验证

[返回项目首页](../README.md) · [素材结构](ARTWORK.md) · [使用说明](USAGE.md)

## 开发环境

在 Apple 芯片 Mac 上使用 Xcode 的 macOS SDK。0.6.0 在 macOS 27.2.1、Swift 6.4.4 上实测，使用 Swift 5 语言模式，部署目标为 arm64 macOS 14。代码使用 macOS 15 引入的音频接口时会进行运行时版本检查，构建时请使用含该接口的较新 SDK。暂无 Intel 和 Windows 版本。

项目直接使用 `xcrun` 驱动编译器。无需 Xcode 工程、第三方 Swift 包、模型下载或网络服务。只有导出视频和进行媒体实播验证需要 FFmpeg。所有命令从仓库根目录执行。

## 本地构建

```sh
zsh build.zsh
zsh verify.zsh --built
open "dist/奶蛙桌宠.app"
```

`build.zsh` 从原画生成 501 个姿势的手部动作缓存，检查亮键与普通版本，再编译 Swift 和 C，组装应用并进行本地临时签名。缓存、可执行测试文件和检查截图放在 `.build/`，应用和发布产物在 `dist/`。这两个目录不提交到仓库。

只改菜单等界面逻辑时可用 `zsh build.zsh --fast`。脚本检查绘制代码、缓存生成器和素材的指纹，输入发生变化就会重新生成缓存。更换 SDK 或怀疑缓存损坏时执行完整构建。

`zsh verify.zsh` 默认先快速构建，再检查 92 个物理键码、16 个键区、双手连续动作、136 个开合角度、抱臂轮廓和遮挡、媒体切换、电源与音量状态、呼吸光、应用签名、架构和内置资源。`--built` 可用于刚完成构建的同一份源码。

## 单独预览新版动作

```sh
zsh Scripts/build-preview.zsh
open "dist/奶蛙动作预览.app"
```

已经构建过同一份代码时可以加 `--built`。这个预览工具复用正式程序的动作、图层和试按窗口，只编译绘图和本地试按代码，使用独立的应用标识。无需替换已安装的桌宠，也无需开启输入监控。按 Esc 或关闭窗口即可退出。

窗口标题为「奶蛙 · 原画表情预览」。启动后依次播放侧眼嫌弃、突然瞪眼、眯眼忍笑、甩手叹气、被拎起来、音量太大、摸摸头和扶耳哼歌，播完自动停下。按 ⌘R 可以重播。单选任意动作可中断连播。慢放时按 Q 或 P 会立即回到正常速度并切换到试按键区。

底部可以切换迷你、标准和放大，宽度分别是 180、240 和 360 点，窗口空间不足时按可用尺寸缩小。三档共用一套[表情原画](ARTWORK.md#眼神嘴型与脸颊)。

构建独立预览后可在有图形界面的 Mac 上运行以下自检。它会实际触发 ⌘R、切换三档尺寸、核对表情和停止行为、试按 Q 后退出。各档截图保存在 `.build/Tests/viewer-*.png`。

```sh
dist/奶蛙动作预览.app/Contents/MacOS/NaiwaPreview --check
```

## 安装包

```sh
zsh package.zsh
zsh Scripts/verify-package.zsh
```

打包脚本默认执行完整构建和离线测试。已验证当前构建时可用 `zsh package.zsh --built`。两个安装包都使用 `Packaging/Info.plist` 中的版本和最低系统版本。

- DMG 含应用程序、指向 `/Applications` 的快捷方式和中文安装说明。
- PKG 使用系统安装向导，仅放置 `/Applications/奶蛙桌宠.app`，无安装脚本、后台服务或自动启动项。应用包设置为不可重定位，避免更新时覆盖开发目录里的副本。
- `dist/SHA256SUMS.txt` 列出两个安装包的 SHA-256。磁盘映像和安装包有时间等元数据，每次打包的散列可能不同。
- `Scripts/verify-package.zsh` 只读挂载 DMG，并在临时目录内展开 PKG。它会校验安装位置、架构、内置资源、签名和应用文件内容。追加 `--desktop` 可从两份包分别启动窗口自检，退出后清理临时目录。
- 这些脚本不执行系统安装，也不使用开发者证书或 Apple 公证服务。不要把签名私钥、证书或公证凭据提交到仓库。

## 可选窗口检查

以下命令短暂显示桌宠或测试窗口。使用内存设置和模拟键盘，不申请输入监控权限，不写入个人设置。窗口照片仅包含自检程序自己的视图。真实全屏测试会短暂切换测试窗口所在的桌面空间。

```sh
zsh Scripts/desktop-check.zsh
zsh Scripts/desktop-check.zsh --gesture-test
zsh Scripts/desktop-check.zsh --interaction-test
zsh Scripts/desktop-check.zsh --session
zsh Scripts/desktop-check.zsh --screens
zsh Scripts/desktop-check.zsh --measure
zsh Scripts/desktop-check.zsh --soak
```

- `--gesture-test` 检查六个头部角度、十二张捧腹笑原画、不同大小的手臂、点击和拖动。`--interaction-test` 覆盖 24 个预览动作、8 种可用窗口大小、256 个暂停设置组合和 16 个旧偏好组合。另用 7 种工作区尺寸检查权限引导，覆盖首次启动、跳过、全屏延后、系统设置跳转失败、重试、授权撤销和可选的 Apple Music 自动化。系统权限及授权弹窗由测试替身模拟，实际界面由 AppKit 创建。
- `--session` 在两个独立进程间传递测试设置，验证重启恢复和关闭过的引导不会再弹出。期间请保持屏幕排列不变。
- `--screens` 检查普通最大化、原生全屏、无边框全屏和返回桌面，校验桌宠、权限窗口和轮询同时隐藏或恢复。连接第二块屏幕时可验证跨屏隐藏。
- `--measure` 和 `--soak` 用于查看动作绘制开销。后者约三分钟，模拟事件到图层更新的延迟不包含系统合成和显示器扫描时间。

## 导出演示

需要带 libx264 的 FFmpeg 和 ffprobe。演示由桌宠自身的绘制代码按预设输入导出，不录制个人桌面。

```sh
zsh preview.zsh
zsh preview.zsh --fold
zsh Scripts/readme-preview.zsh
```

第一条导出含 8 章的 50 秒演示 `dist/NaiwaPet-demo.mp4`。第二条导出 8.5 秒抱臂片段 `dist/NaiwaPet-fold.mp4`。最后一条从完整演示选取片段，刷新首页的 `docs/media/preview.gif`。

运行 `zsh Scripts/media-check.zsh` 可以通过静音播放检查系统音频状态和 AVPlayer 的播放、暂停、继续。关闭其他播放器有助于隔离测试。测试会指定辅助播放器的视频类型，输出状态来自系统。播放器暂停后仍占用音频设备的时间会因设备而异。

## 从哪里改起

| 目录 | 主要入口 |
| --- | --- |
| [Sources/App](../Sources/App) | Desktop 管理桌宠生命周期，DesktopSettings 管理偏好和位置，PermissionGuide 与 PermissionWindow 管理首次启动和权限设置，Trial 提供试按和动作预览。 |
| [Sources/Motion](../Sources/Motion) | Keybed 管理键区和落点，Director 选择动作，Rhythm 调度敲键，Theatre 负责图层组合。 |
| [Sources/Platform](../Sources/Platform) | PermissionService 负责用户主动发起的授权和系统设置跳转。另含键盘、全屏、媒体、电量、音量和 MacBook 开合传感器。 |
| [Tests](../Tests) | 离线检查和可选的原生窗口测试。 |
| [Tools](../Tools) | 动作缓存生成、演示时间线与章节。 |
| [Packaging](../Packaging) | 应用元信息和安装向导内容。 |
