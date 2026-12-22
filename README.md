# 上伊那ぼたん、酔へる姿は百合の花

*Botan Kamiina Fully Blossoms When Drunk* · [English](#english) · [Android 宿主 / Host](https://github.com/BeyondtheApex/flutterlauncher)

| 主屏 · Home | 应用目录 · Index | 切换场景 · Garden |
| --- | --- | --- |
| ![樱花树下的主屏与音乐进度](assets/showcase/home.webp) | ![打开目录后，壁纸拉近到人物侧面](assets/showcase/index.webp) | ![横滑切换到花园](assets/showcase/ibuki.webp) |

| 花园里的目录 · Index | 内置卡片 · Today 1 | Android 小组件 · Today 2 |
| --- | --- | --- |
| ![花园场景中的应用目录](assets/showcase/garden-index.webp) | ![天气、日历、音乐和电量](assets/showcase/today.webp) | ![vivo 日程、计步、HoYoLAB 和世界时钟](assets/showcase/widgets.webp) |

[观看 vivo V2186A 实机录屏 / Watch the screen recording (MP4, 17 s)](docs/showcase/vivo.mp4)

右滑拉开应用目录时，壁纸也沿着树枝向前推进，把人物留在目录旁边。回到主屏，镜头退回树冠上方。换到花园后，同一个手势会把人物带到画面右边，左侧正好能排下一列应用名。

截图和无声录屏均来自 vivo V2186A。长按时钟进入 Edition，在 Motion 打开 **Swipe left to switch** 即可左滑换场景。上滑打开 Today，点 Expand 后横滑翻页。演示第一页是主题自绘卡片，音乐卡片读取实际播放的《Spring Passage》。第二页是手机上添加的 Android 小组件，实际可选项取决于安装的应用。

这是 AI 使用商业动画素材设计、开发的非官方主题。6.3 Astra 负责编码，Nano Banana 3 负责生成分层素材。AI 参考了[动画官网的手机壁纸](https://kamiina-botan.com/special/wallpaper/)。作品署名为 ©塀（秋田書店）／上伊那ぼたん製作委員会。

## 从一张壁纸做起

| 想解决的问题 | 仓库里的材料 | 可以先试什么 |
| --- | --- | --- |
| 把入口放在哪里 | [桌面设计 Skill](work/skills/launcher-art-direction/SKILL.md) · [设计工作记录](work/readme.md) | 找到原画里最想保留的视线落点，再给时钟和常用应用留位置。 |
| 镜头移动后露出什么 | [分层与审稿](work/skills/launcher-art-direction/references/layers.md) · [Botan 提示词](work/restoration/botan/prompt.txt) · [Ibuki 提示词](work/restoration/ibuki/prompt.txt) | 对比两个提示词如何规定同一画布上的六层图，以及遮挡区域要补画到哪里。 |
| 怎么检查生成结果 | [制作样本](work/restoration/) · [合成](work/restoration/render.py) · [导出](work/restoration/export.py) | 先检查人物轮廓，再把镜头推到最远处检查露底。历史脚本保留了制作机路径。 |
| 桌面和壁纸怎样跟手 | [工程经验](docs/desktop-engineering.md) · [动作状态](lib/folio/motion.dart) · [壁纸绘制](lib/folio/river.dart) | 跟一次打开目录的拖动，看两个引擎如何共享进度、交接画面和停止刷新。 |
| 怎么做自己的小组件页 | [Today](lib/folio/today.dart) · [翻页手势](lib/folio/today_widget_deck.dart) | 自绘卡片和 Android 小组件共用画布。去掉 `pagerBuilder` 可对比画布默认翻页。 |
| 哪些工作不该每帧重做 | [性能自检](docs/performance-check.md) · [十个优化案例](docs/performance-cases.md) · [回归检查](tool/check_performance.py) | 用角色横滑检查景深缓存，再用 Today 展开检查不可见卡片是否仍在刷新。 |

## 运行与复用

在[宿主](https://github.com/BeyondtheApex/flutterlauncher)的 `default-project/` 中开发。宿主提供 `launcher_sdk`、`launcher_runtime` 和 `launcher_widget_canvas`。在宿主根目录运行 `python tools/prepare_theme.py`、`flutter pub get`，再运行 `python default-project/tool/check_performance.py`。脚本验证渲染和生命周期，流畅度与功耗需要另做真机测试。

[清单](launcher.json)里的 `themeName` 是主题标题，`name` 是可修改的项目名。旧文档与源码里的 Folio、01B 是开发代号。新增语言时参考 [英文 ARB](lib/l10n/app_en.arb)，再运行 `flutter gen-l10n`。

[MIT](LICENSE) 仅适用于本仓库的原创代码。角色形象、原画、生成和修复的图层、壁纸、截图、录屏、提示词等非代码内容均排除在外。详见[素材范围声明](assets/NOTICE.md)和[字体许可](assets/OFL.txt)。官网禁止未经授权使用其作品。公开分发主题、衍生素材或含这些内容的 APK 前，请先取得相应授权，或替换为有权分发的素材。

## English

Swipe right and the app index moves in as the wallpaper zooms past the branches. The figure stays in the space beside the list. Return home and the view widens again. The garden scene uses the same gesture with a different camera path.

All screenshots and the silent recording above came from a vivo V2186A. Long-press the clock and enable **Edition → Motion → Swipe left to switch** to change scenes. Swipe up, expand Today and swipe across the cards. The first page shows the theme’s weather, calendar, live music controls and battery level. The second hosts Android widgets from vivo and HoYoLAB. Widget availability depends on installed apps.

This unofficial theme was designed and developed with AI using artwork from a commercial anime. 6.3 Astra wrote the code. Nano Banana 3 generated the layers using references from the [official wallpaper page](https://kamiina-botan.com/special/wallpaper/). Original work ©塀（秋田書店）／上伊那ぼたん製作委員会.

| Starting point | What to look for |
| --- | --- |
| [Art direction skill](work/skills/launcher-art-direction/SKILL.md) and [workflow notes](work/readme.md) | Place controls around the focal point of your own artwork. |
| [Layer review](work/skills/launcher-art-direction/references/layers.md), [Botan prompt](work/restoration/botan/prompt.txt) and [Ibuki prompt](work/restoration/ibuki/prompt.txt) | Compare the six aligned layers and the instructions for filling in hidden areas. |
| [Samples](work/restoration/), [compositing](work/restoration/render.py) and [export](work/restoration/export.py) | Inspect silhouettes at the limits of camera travel. Some scripts retain local paths. |
| [Engineering notes](docs/desktop-engineering.md), [motion](lib/folio/motion.dart) and [wallpaper](lib/folio/river.dart) | Follow one drag across two engines, including the handoff on return. |
| [Today](lib/folio/today.dart) and [page gestures](lib/folio/today_widget_deck.dart) | Compare the custom card stack with the canvas’s default pager. |
| [Performance checklist](docs/performance-check.md), [ten cases](docs/performance-cases.md) and [checks](tool/check_performance.py) | Trace blur cache hits and check whether hidden cards still refresh. |

Develop inside the [host’s](https://github.com/BeyondtheApex/flutterlauncher) `default-project/` submodule. From the host root, run `python tools/prepare_theme.py`, `flutter pub get` and `python default-project/tool/check_performance.py`. Measure frame pacing and power on a device separately. In [launcher.json](launcher.json), `themeName` travels with the theme and `name` identifies your copy. Folio and 01B are development names still used in the source.

[MIT](LICENSE) covers original code only. It excludes characters, source art, generated and restored layers, wallpapers, screenshots, recordings, prompts and other non-code material. See the [scope notice](assets/NOTICE.md) and [font license](assets/OFL.txt). The official site prohibits unauthorized use. Obtain permission or replace the artwork before distributing the theme, derived assets or an APK containing them.
