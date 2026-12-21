# Folio 01B

写手势、面板和壁纸时，先用 [Dart 性能自检清单](docs/performance-check.md) 判断哪些工作需要逐帧执行。[Dart 优化案例](docs/performance-cases.md) 用角色横滑和 Today 展开讲解如何合并通知、限制重绘、设计缓存键和释放图像。

[桌面开发经验与复用边界](docs/desktop-engineering.md) 记录 Android 宿主与壁纸同步、Dart UI 性能优化、复测方法和后续 Dart 包的接口建议。

[桌面设计工作流经验与可复用资产](work/readme.md) 收录 AI 辅助设计过程中保留的样本和制作经验。

这是本地私有主题仓库。主题图像含商业动画素材，发布前请单独核对授权与隐私。

- `lib/`、`assets/`、`launcher.json`、`l10n.yaml`、`pubspec.yaml` 和锁文件构成默认 Flutter 桌面和动态壁纸。
- `android-res/` 提供 Android 系统选择器使用的预览图。
- `work/restoration/` 保留制作样本和脚本。旧脚本中的外部路径按制作时的环境保留。
- `work/skills/launcher-art-direction/` 存放设计技能和分层参考。

通过宿主的 `default-project` 子模块构建。宿主提供桥接包 `packages/launcher_sdk`、纯 Dart 包 `packages/launcher_runtime` 和小组件画布 `packages/launcher_widget_canvas`。在宿主根目录运行 `python tools/prepare_theme.py` 后再使用 Flutter。单独开发时可以在此仓库根目录创建忽略的 `pubspec_overrides.yaml`，在 `dependency_overrides` 下将三个包的 path 分别指向本机宿主的对应目录。

Today 在 [today.dart](lib/folio/today.dart) 用 `CanvasWidget` 注册天气、日历、音乐、电池和健康卡片，与系统组件共用同一画布。面板语言跟随 Menus，由 `CanvasStrings.delegate` 提供。通过 `pagerBuilder` 取得小组件页面。项目在 [today_widget_deck.dart](lib/folio/today_widget_deck.dart) 自行处理横向拖动、卡片叠放和松手判定。去掉 `pagerBuilder` 即恢复画布包的默认翻页。

Notes 和 Menus 分别控制注释和菜单。新增语言时参照 `lib/l10n/app_en.arb` 新增 ARB，填写 `@@locale` 和 `languageName`，再运行 `flutter gen-l10n`。
