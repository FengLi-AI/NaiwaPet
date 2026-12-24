# 开发与验证

[返回项目首页](../README.md) · [素材结构](ARTWORK.md) · [使用说明](USAGE.md)

## 开发环境

在 Apple 芯片 Mac 上使用 Xcode 的 macOS SDK。0.7.1 在 macOS 27.2.1、Swift 6.4.4 上实测，使用 Swift 5 语言模式，部署目标为 arm64 macOS 14。代码使用 macOS 15 引入的音频接口时会进行运行时版本检查，构建时请使用含该接口的较新 SDK。暂无 Intel 和 Windows 版本。

项目直接使用 `xcrun` 驱动编译器。无需 Xcode 工程。首次构建会从 GitHub 下载 [Sparkle 2.11.1](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.1)，每次构建都用 [Scripts/sparkle.zsh](../Scripts/sparkle.zsh) 内固定的 SHA-256 校验发行归档，再嵌入框架和许可文本。离线构建可事先把同一份归档放到 `.build/Dependencies/Sparkle-2.11.1.tar.xz`。只有导出视频和进行媒体实播验证需要 FFmpeg。所有命令从仓库根目录执行。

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
- 更新包签名用于验证下载来源，不能替代 Apple 代码签名。临时签名构建的身份可能随二进制内容变化，详见 [Apple 代码签名与权限说明](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements)。在提供稳定的 Developer ID 签名之前，应保留升级后重连流程。只有用户在权限窗口明确确认后，应用才运行 `tccutil reset ListenEvent io.github.fengli-ai.NaiwaPet`。引导、轮询、更新和安装都不会主动重置权限。

## 应用内更新

`PetUpdates` 使用 [Sparkle](https://sparkle-project.org/documentation/) 的调度、下载和安装服务。菜单的自动检查开关直接读写 Sparkle 的偏好，默认间隔为 86400 秒。应用只显示签名清单内的纯文本，不请求外部更新说明。更新包只接受本项目正式版本目录中指定名称的完整 DMG。已启用清单签名、应用标识校验和解压前验签，禁用后台自动安装、系统画像、PKG 更新与解压前密钥轮换。

在有桌面会话的 Mac 上运行 `zsh Scripts/test-updates.zsh`。脚本用系统 Python 3 运行仅绑定本机回环地址的临时服务，用随机应用标识和一次性测试密钥创建两个测试版应用，实际验证更新发现、取消和跳过、错误签名、下载中断、替换、重启和偏好保留。该命令不会替换「应用程序」中的奶蛙。界面截图和请求路径保存在 `.build/Tests/Updates/`。常规窗口自检不启动更新服务。

### 发布新的正式版本

1. 同时递增 `Packaging/Info.plist` 中的三段版本号和整数构建号，保持应用标识、更新源和更新公钥不变。自行发行的分支应使用自己的标识、密钥和地址，同时调整 `UpdateDriver` 对更新包地址的检查。
2. 执行 `zsh package.zsh`、`zsh Scripts/verify-package.zsh --desktop` 和上述独立更新测试。确认通过后，在持有更新私钥的 Mac 上运行 `zsh Scripts/sign-update.zsh "一句简短的版本更新说明"`。普通构建和测试无需发布私钥。
3. 签名脚本核对钥匙串账户 `io.github.fengli-ai.NaiwaPet.updates` 对应的公钥，使用 Sparkle 的 `sign_update` 为完整 DMG 和 `dist/appcast.xml` 签名并验证。发布私钥应保存在本机钥匙串并另做安全备份。不要提交私钥，也不要对签名后的清单改字或重新格式化。
4. 按 `v<版本号>` 创建 GitHub Release 草稿，同时上传同次构建生成的 DMG、PKG、`SHA256SUMS.txt`、`appcast.xml` 和演示视频。签名后若重新打包，需要重新验包、签名、替换整组附件。核对服务器返回的文件大小和 SHA-256 后，再将草稿发布为最新正式版。
5. 下载 [最新版本清单](https://github.com/FengLi-AI/NaiwaPet/releases/latest/download/appcast.xml) 并与本地签名文件逐字节比对，核验 DMG 链接、签名和版本号。同步 README 和官网安装入口。保留历史版下载和标签。

Sparkle 的更新密钥用于验证更新来源。当前应用仍使用本地临时签名，未使用 Apple Developer ID，也未公证。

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

- `--gesture-test` 检查六个头部角度、十二张捧腹笑原画、不同大小的手臂、点击和拖动。`--interaction-test` 覆盖 24 个预览动作、8 种可用窗口大小、256 个暂停设置组合和 16 个旧偏好组合。另用 7 种工作区尺寸检查权限引导，覆盖首次启动、跳过、全屏延后、系统设置跳转失败、重试、授权撤销、升级提示、修复确认与取消、修复失败、安全输入、拖放文件地址与浮窗定位、合并按键计数和可选的 Apple Music 自动化。系统权限及授权弹窗由测试替身模拟，实际界面由 AppKit 创建。
- `--session` 在两个独立进程间传递测试设置，验证暂停时不弹窗，原先已接通的输入监控丢失后仅在恢复动作时引导一次。期间请保持屏幕排列不变。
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
| [Sources/Updates](../Sources/Updates) | 检查更新、安装授权、更新进度与原生提醒窗口。 |
| [Tests](../Tests) | 离线检查和可选的原生窗口测试。 |
| [Tools](../Tools) | 动作缓存生成、演示时间线与章节。 |
| [Packaging](../Packaging) | 应用元信息和安装向导内容。 |
