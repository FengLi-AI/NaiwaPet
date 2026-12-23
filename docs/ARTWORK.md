# 奶蛙的图层与动作

[返回项目首页](../README.md) · [开发与验证](DEVELOPMENT.md) · [素材与标志说明](../ASSET-NOTICE.txt)

奶蛙使用一组对齐的二维原画。程序在构建时缓存常用的手部姿势，运行时分别处理手指落点、眼神、耳罩和电脑角度。素材已包含在仓库中，编译和运行都无需调用图像生成服务。

## 原画

[Assets](../Assets) 保留了 10 张 1536 × 1024 的原画和一个 macOS 应用图标。另外六张透明图集各为 1254 × 1254，均分为四格。当前构建使用五张图集，每格宽高 627 像素。原画和图集都从左上角起算，图集里的姿势经配准后绘制到同一块画布上。替换图集时需要一并检查裁剪范围、耳罩和眼睛的位置。

| 文件 | 用途 |
| --- | --- |
| [Master.png](../Assets/Master.png) | 日常低头姿势、肩部、手掌和笔记本上盖的原画。 |
| [Silhouette.png](../Assets/Silhouette.png) | 透明外轮廓。边缘内侧会用原画补回。 |
| [Blink.png](../Assets/Blink.png) | 旧版闭眼图层，保留供对照。当前构建使用动态眼皮。 |
| [Clear.png](../Assets/Clear.png) | 胳膊移开后露出的身体和电脑底座。 |
| [Free.png](../Assets/Free.png) | 收手和合盖时的身体。 |
| [Deck.png](../Assets/Deck.png) | 键盘与手部动作所需的底图。 |
| [Folded.png](../Assets/Folded.png) | 抱臂姿势和捧腹动作的起点。 |
| [Ear.png](../Assets/Ear.png) | 扶耳哼歌。 |
| [Chin.png](../Assets/Chin.png) | 托腮思考。 |
| [Cover.png](../Assets/Cover.png) | 双手捂住耳机。 |
| [HeadTurns.png](../Assets/HeadTurns.png) | 上一版的四个头部角度，仅供回看。 |
| [TurnShoulders.png](../Assets/TurnShoulders.png) | 左上格用于转向侧面，左下格和右下格用于回望过渡和正脸。 |
| [TurnArc.png](../Assets/TurnArc.png) | 左下格用于完整侧脸，左上格用于临近正脸的过渡。 |
| [BellyLaugh.png](../Assets/BellyLaugh.png) | 大笑的四个主要姿势，包括仰头和弯腰到最低点。 |
| [LaughBeats.png](../Assets/LaughBeats.png) | 憋笑、笑出声、低头和睁眼缓过来。 |
| [LaughArc.png](../Assets/LaughArc.png) | 轻微后仰、前倾、深弯腰和闭眼收笑。 |
| [NaiwaPet.icns](../Assets/NaiwaPet.icns) | 访达和系统界面使用的图标。 |

部分动作原画使用图像生成工具辅助制作。[Prompts.json](Prompts.json) 保存了抱臂、肘部修正、扶耳、托腮和捂耳的提示词，供理解每次改动的范围。[ExpressionPrompts.json](ExpressionPrompts.json) 收录六张图集使用的提示词。参考视频和聊天画面保留在项目外。相同的提示词无法保证生成完全相同的像素。

## 肩颈和手臂

默认朝向直接使用 `Master` 的低头姿势。[Portrait.swift](../Sources/Motion/Portrait.swift) 沿耳垫和下巴保留清晰轮廓，只有投在胸口的阴影逐渐变淡。[FoundationArt.swift](../Sources/Motion/FoundationArt.swift) 补齐转头和点头时露出的皮肤。调头部位置时要一起检查耳垫下缘、背部轮廓和腋下的亮暗过渡。

奶蛙自己的右臂在画面左边。[Theatre.swift](../Sources/Motion/Theatre.swift) 把这边的肩部限制在活动手臂和身体轮廓内，抬肘时减少原画的固定阴影。[Sleeve.swift](../Sources/Motion/Sleeve.swift) 根据手臂弧线调整渐变方向。扶耳、托腮时，头部前后的两张手臂图共用同一段位移，防止手腕分开。

## 转头和捧腹笑

[Portrait.swift](../Sources/Motion/Portrait.swift) 按耳罩和肩膀对齐各个姿势。六个朝向从侧面到正面依次为 `profile`、`threeQuarter`、`desk`、`toward`、`half` 和 `front`。每个角度有独立的头部轮廓和耳罩点击区域。日常看键盘用 `desk`，回望时视线先动，再切换头部姿势。大幅转头用分张原画，慢放能看出姿势切换。

[Face.swift](../Sources/Motion/Face.swift) 在载入时补齐眼睛与嘴巴下面的皮肤。每个朝向单独标定眼睛和唇尖，再按当下神态绘制眼球、瞳孔、上下眼皮和嘴角。掀耳罩时另补一层皮肤盖住原来的银边。

[Laughter.swift](../Sources/Motion/Laughter.swift) 把十二个上身姿势的底边对齐到画布纵坐标 870。每张都带有自己的双手、耳机和肚子。松开抱臂后，由这组图接手上身绘制，键盘和上盖始终在前景。捧腹时的点击先逆向消除旋转与起伏，再按每张图的耳罩和头部位置判断。

[Performance.swift](../Sources/Motion/Performance.swift) 按经过的时间选择姿势。[CompanionView.swift](../Sources/App/CompanionView.swift) 和 [Gestures.swift](../Sources/Motion/Gestures.swift) 分别承担原生窗口和视频绘制。两者共用相同的状态、转轴和图集。改动作时需要两边都检查，尤其是被打断后旧手臂、原头部和电脑的显示顺序。

## 修改时的检查顺序

1. 看 [Artwork.swift](../Sources/Motion/Artwork.swift) 和 [FoundationArt.swift](../Sources/Motion/FoundationArt.swift) 的轮廓、遮挡和底图。改变镜头时，先校正裁剪区域和阴影。
2. 在 [Keybed.swift](../Sources/Motion/Keybed.swift) 调整 16 个落点。左右手按奶蛙自身的方向定义。Q、A、Z 对应近侧左手，P 对应远侧右手。
3. 在 [Gestures.swift](../Sources/Motion/Gestures.swift) 和 [FoldMotion.swift](../Sources/Motion/FoldMotion.swift) 检查手肘与腕部连接。抱臂的手臂与打字的手臂共用显示逻辑，避免同时出现。
4. 执行 `zsh build.zsh` 和 `zsh verify.zsh --built`。之后可以用 `zsh Scripts/desktop-check.zsh --gesture-test` 检查不同尺寸的窗口画面。

[ExpressionChecks.swift](../Tests/ExpressionChecks.swift) 在五档帧率下核对转头与笑的顺序，并逐段打断动作。它还对照原画检查两侧肩膀、下巴和耳罩周边的颜色，验证六个朝向的眼皮与嘴型、按键表情和触控板恢复。[FoldCheck.swift](../Tests/FoldCheck.swift) 会抽样检查右肘下方到肚皮之间的颜色变化、手掌透明度和动作切换。若大幅改变角色、镜头或配色，应同步更新测试的取样位置与期望值。

## 使用范围

代码的 MIT 许可不涵盖形象、原画、图标、演示图像与视频、动作图像缓存及第三方标志。其他用途请先核对[素材与标志说明](../ASSET-NOTICE.txt)。
