# 奶蛙的图层与动作

[返回项目首页](../README.md) · [开发与验证](DEVELOPMENT.md) · [素材与标志说明](../ASSET-NOTICE.txt)

奶蛙使用一组对齐的二维原画。程序在构建时缓存常用的手部姿势，运行时分别处理手指落点、眼神、耳罩和电脑角度。素材已包含在仓库中，编译和运行都无需调用图像生成服务。

## 原画

[Assets](../Assets) 里有 10 张 1536 × 1024 的 PNG 和一个 macOS 应用图标。绘制代码在同一套原画坐标内工作，左上角为原点。替换某张图时要保持画布、镜头和未变化部分对齐。

| 文件 | 用途 |
| --- | --- |
| [Master.png](../Assets/Master.png) | 默认姿势、头部和笔记本上盖的原画。 |
| [Silhouette.png](../Assets/Silhouette.png) | 透明外轮廓。边缘内侧会用原画补回。 |
| [Blink.png](../Assets/Blink.png) | 眨眼和闭眼时的面部图层。 |
| [Clear.png](../Assets/Clear.png) | 胳膊移开后露出的身体和电脑底座。 |
| [Free.png](../Assets/Free.png) | 收手和合盖时的身体。 |
| [Deck.png](../Assets/Deck.png) | 键盘与手部动作所需的底图。 |
| [Folded.png](../Assets/Folded.png) | 抱臂姿势和捧腹动作的起点。 |
| [Ear.png](../Assets/Ear.png) | 扶耳哼歌。 |
| [Chin.png](../Assets/Chin.png) | 托腮思考。 |
| [Cover.png](../Assets/Cover.png) | 双手捂住耳机。 |
| [NaiwaPet.icns](../Assets/NaiwaPet.icns) | 访达和系统界面使用的图标。 |

部分动作原画使用图像生成工具辅助制作。[Prompts.json](Prompts.json) 保存了抱臂、肘部修正、扶耳、托腮和捂耳的提示词，供理解每次改动的范围。相同的提示词无法保证生成完全相同的像素。

## 修改时的检查顺序

1. 看 [Artwork.swift](../Sources/Motion/Artwork.swift) 和 [FoundationArt.swift](../Sources/Motion/FoundationArt.swift) 的轮廓、遮挡和底图。改变镜头时，先校正裁剪区域和阴影。
2. 在 [Keybed.swift](../Sources/Motion/Keybed.swift) 调整 16 个落点。左右手按奶蛙自身的方向定义。Q、A、Z 对应近侧左手，P 对应远侧右手。
3. 在 [Gestures.swift](../Sources/Motion/Gestures.swift) 和 [FoldMotion.swift](../Sources/Motion/FoldMotion.swift) 检查手肘与腕部连接。抱臂的手臂与打字的手臂共用显示逻辑，避免同时出现。
4. 执行 `zsh build.zsh` 和 `zsh verify.zsh --built`。之后可以用 `zsh Scripts/desktop-check.zsh --gesture-test` 检查不同尺寸的窗口画面。

[FoldCheck.swift](../Tests/FoldCheck.swift) 会抽样检查右肘下方到肚皮之间的颜色变化、手掌透明度和动作切换。若大幅改变角色、镜头或配色，应同步更新测试的取样位置与期望值。

## 使用范围

代码的 MIT 许可不涵盖形象、原画、图标、演示图像与视频、动作图像缓存及第三方标志。其他用途请先核对[素材与标志说明](../ASSET-NOTICE.txt)。
