# Dart 优化案例清单

以 Folio 的一次角色横滑为例。手指移动了 20 像素，角色、背景、前景都要平移。此时背景上的阴影没动，模糊半径也没变。**只在外层更新位移，里面的图可以继续用。** 如果同时倾斜手机，图层之间的相对位置变了，需要重画视差，仍然可以复用每一层的模糊结果。

下面按一次交互的执行顺序，拆解默认项目 `2d7f433` 和宿主 `4706f23` 中的 Dart 改动。日常审查直接用 [开发自检清单](performance-check.md)。代码片段省略了与当前问题无关的分支。

| 开发时遇到的问题 | 先读哪里 |
|---|---|
| 拖动一开始就忙，松手偶尔选错目标 | 1. 输入立即生效，通知按帧合并 |
| 只移动角色，整页和画布都跟着更新 | 2. 限制构建范围，3. 分开平移和重绘 |
| 加了缓存，滑动时仍重复做滤镜 | 4. 先查最终图，5. 稳定缓存尺寸 |
| 首次切换卡，预热后内存又偏高 | 6. 预热与释放，7. 压缩源纹理 |
| 遮住壁纸还在跑，或两层跟手不一致 | 8. 遮挡停绘，9. 双层同步 |
| 关了 Today 还在刷新，放两张卡片就请求两次 | 10. 保留卡片状态，按可见需求刷新 |

## 1. 输入立即生效，通知按帧合并

[home.dart 的 move 和 end](../lib/folio/home.dart) · [motion.dart 的 dragTo、jump、_animate](../lib/folio/motion.dart)

原先每次 MOVE 调 `jump`，经过 `refresh` 检查传感器订阅、通知监听者并发送状态。多次输入挤在同一个显示帧里，重复做了 UI 工作。现在角色横滑、Today 拖回和普通面板拖动都走 `dragTo`。

```dart
void dragTo(PageId route, double value) {
  if (!visible || LayerClock.stepped) return jump(route, value);
  if (!running && route == page && position == value) return;
  _positionAt(route, value);
  _dragFrames.wake();
  _send(force: true);
}
```

- `_positionAt` 同步更新模型。如果进度从 0.48 变成 0.52 后马上松手，低速时 `end` 必须按 0.52 判断目标。把赋值一起推迟到下一帧会读到旧值。
- `FramePump` 合并本地通知。连续调用 `wake()` 只挂一个待执行回调，回调里有新输入才调用 `notifyListeners()`。松手转入 `_animate` 前先停泵，防止旧的拖动通知插进新动画。
- `_send` 仍立即发布最新位置。远端的采样频率由读端控制，见第 9 节。

**用到其他功能**：音量滑杆、时间轴、视差目标都可以只消费最新值。画笔轨迹需要保留中间采样点，可以合并绘制请求，但要先存下每个点。

## 2. 拖动时复用外层，内部自己跟手

[home.dart 的 _HomeState.build](../lib/folio/home.dart) · [river.dart 的 CharacterSlide](../lib/folio/river.dart)

原先每次 `Motion` 通知都会重新计算 `Framing`，再创建包含封面、面板和手势区域的 Widget 树。角色切换只改场景位移，`CharacterSlide` 已经自己监听 `Motion`。这次在外层 `build` 的局部变量中保留本次切换的布局。

```dart
// 声明在外层 build 内、AnimatedBuilder.builder 外。
({bool local, Widget layout})? slide;

// 以下在 builder 内，放在构造 Framing 和整页之前。
final current = slide;
if (m.changingCharacter && current != null && current.local == m.localRiver) {
  return current.layout;
}
// 正常构建 layout 后再保存。
slide = m.changingCharacter ? (local: m.localRiver, layout: layout) : null;
return layout;
```

这里缓存的是 Widget 实例。外层重新 build 时闭包自然换新。退出角色切换、壁纸接管或退回本地绘制时，也会重新构建。若页面只是一个稳定子树随动画移动，优先使用 `AnimatedBuilder.child`，把 `Transform` 放在 builder 里。只有稳定范围取决于当前交互阶段时，才需要上面的条件。

**容易漏掉**：给横滑加一个跟手的页码指示器时，让它自己监听进度。若在被复用的外层直接读取进度，指示器会停在切换第一帧。

## 3. 分开「整块图平移」和「图里像素变化」

[river.dart 的 _PaintRiver 构造函数与 shouldRepaint](../lib/folio/river.dart)

之前已经有 `RepaintBoundary` 和 `FractionalTranslation`，但 painter 同时监听整个 `Motion` 和 `tilt`，且 `shouldRepaint` 总返回 true。容器平移也会要求重画内部。修复需要同时处理两条路径。

| 触发路径 | 这次怎么改 |
|---|---|
| 旧 painter 还在，监听对象发通知 | 从 `Listenable.merge([m, m.tilt])` 改为 `super(repaint: m.tilt)`。倾斜直接重画，角色位移留给外层。 |
| 父组件重建，传来新的 painter | 在构造时保存绘制输入的不可变快照，`shouldRepaint` 对比新旧快照、场景、图集、缓存对象和像素比。 |

```dart
// 两个 painter 都可能持有同一个可变 Motion。构造时就要取值。
_home = m.page == PageId.home || m.changingCharacter
    ? (m.near, m.shadows, m.sun, m.canopy, m.amount, lighting.generation)
    : null;
```

直接比较 `old.m.sun != m.sun` 容易漏掉变化，因为两次读取可能都指向更新后的值。这里把横滑进度排除在快照外，只有首页和角色切换使用这个判断。面板展开会改变场景几何，`_home == null` 时允许重绘。尺寸变化和其他绘制请求仍可能触发 `paint`。

**新增参数时**：例如让背景色随日期变化，应把颜色或其版本加入快照。若只是外层的横向偏移，就让父层消费。若原地修改同一张 Map，单靠 `images != old.images` 看不到变化，需要替换对象或记录版本。

## 4. 先查最终模糊图，再决定是否生成阴影

[river.dart 的 _Lighting.focus、_PaintRiver._source 和 paint](../lib/folio/river.dart)

旧版已经缓存了受光图，但每次画失焦平面还会给 `Paint` 挂上 `ImageFilter.blur`。新版把光影和模糊保存在图层自身坐标中。每帧仍按实时姿态计算透视、偏移和裁剪，最终画的是已经处理好的图。

```dart
// _Lighting.focus 内部，index 选择一个固定槽位。
final entry = _focused[index];
if (entry != null &&
    identical(entry.source, original) &&
    entry.light == light &&
    entry.image.width == pixels) {
  return entry.image;
}
// 未命中时才调用 sourceFor。它可能要创建一张全尺寸阴影图。
final source = sourceFor(index);
```

这里传入的是函数 `_source`。如果写成 `focus(..., _source(i), ...)`，Dart 会先求参数值。即使最终缓存命中，也可能把刚释放的大阴影图重新生成一遍。

| 改动 | 哪些缓存受影响 |
|---|---|
| 角色平移、手机倾斜 | 复用各层模糊结果，实时改变变换矩阵 |
| Ibuki 的太阳位置或树冠参数 | 开启阴影时，仅第 1、2 层的光照键变化，第 0 层继续用 |
| 换素材、目标像素尺寸变化 | 释放对应槽位的旧图，重新生成 |
| 打开抽屉或 Edition，场景尺度改变 | 使用实时滤镜，避免沿动画进度不断创建新尺寸的缓存 |

当前模糊强度由角色、场景类型和层号固定决定。**如果新增可调景深滑杆**，要把有效半径纳入失效判断。连续调节时可以先实时预览，松手后只保留最终结果，避免给每个浮点值留一张纹理。

## 5. 让缓存尺寸独立于动画中的显示尺寸

[river.dart 的 _pixels、_detailSide、_focused](../lib/folio/river.dart)

桌面左下角小图会展开成 Today 顶图。它与主图走不同的绘制路径。即使主图已命中缓存，小图仍可能在每帧重复模糊。这个案例适合复用到可展开的封面、卡片和背景。

1. 分清源图、滤镜输出、屏幕目标矩形。清晰层继续采样 960 像素的源图。仅给失焦层生成 640² 的派生图。
2. 预热和正式绘制共用同一计算。滤镜参考宽度取 `_detailSide(.5)`，实际目标矩形按 `_detailSide(f.w)` 变化。这样展开过程中只改变绘制尺寸。
3. 用收起和展开两个端点的截图校准。Folio 小图半径乘以 1.75，来自 vivo 上的画面对照。其他素材、模糊实现或像素比需要重新比较。

**验证一次缓存有没有真的复用**：在 [river_focus_test.dart](../test/river_focus_test.dart) 中查找 `detailCreated`。预热后记录累计创建数，切换角色，再将 Today 进度走过 0.1、0.5、1、1.5、2 和 0.4，回到首页后创建数必须不变。仅比较缓存最终有 4 张图，会漏掉中途反复重建。

同一套面板和素材下，vivo 120 Hz 开启景深，24 次横滑的桌面帧间隔 P95 从 16.70 降至 8.44 ms，超过 24 ms 的间隔从 4/855 降至 0/921。这个对照只衡量小图路径的变化，首次打开 Today 仍需另测。

## 6. 预热下一幕，并让过期任务失效

[river.dart 的 _RiverState、warmFocus 和 _Lighting.dispose](../lib/folio/river.dart)

当前角色在正常绘制中填充缓存。只有开启景深、允许左滑、正在首页且备用角色素材已就绪时，才在帧后准备备用角色。帧后回调仍使用 UI 线程，适合移开首个拖动帧的工作，耗时仍要测量。

```dart
final generation = lighting.generation;
WidgetsBinding.instance.addPostFrameCallback((_) {
  if (!mounted || !_warmStandby ||
      generation != lighting.generation || painter.images != images) {
    return;
  }
  final size = context.size;
  if (size != null && !size.isEmpty) painter.warmFocus(size);
});
```

为什么除了 `mounted` 还要比较代号？内存压力可能发生在排队后、回调前。组件还在，但旧回调若继续执行，就会立刻把刚清空的缓存填回去。释放缓存时递增 `generation` 可以使旧回调失效。

- 备用场景预热完成后清掉全尺寸阴影中间图，只保留下一次滑动需要的派生结果和源图。
- 景深关闭时启动 3 秒回收计时，快速重开则取消。内存压力和场景销毁立即释放派生缓存。源图由场景单独管理。
- 主图每角色最多 3 张 1280² RGBA8，约 18.75 MiB。两角色小图共 4 张 640²，约 6.25 MiB。另计源图、临时绘制目标和引擎缓冲。

## 7. 分开计算源图与派生图的成本

[river.dart 的 _RiverState.load](../lib/folio/river.dart) · 宿主 `packages/launcher_sdk/lib/astc.dart`

主图优先从 `package:launcher_sdk/astc.dart` 调用 `loadAstcImage`。SDK 检查格式支持和数据长度，创建压缩纹理后通过 `Texture.asImage()` 返回普通 `ui.Image`。项目继续用 `Canvas.drawImageRect`。设备不支持或某一层加载失败时，这一层走 WebP 解码。小图仍按目标宽度解码 WebP。

压缩影响源纹理。用 `Picture.toImageSync` 生成的光影图、模糊图需要独立预算。换图时在宿主运行 `python tools/folio_textures.py`，同步提交两种资源，检查透明边缘。异步加载结束后核对请求代号，未采用的图也要 `dispose()`。

## 8. 完全遮挡时，沿着绘制请求找到 ticker

[motion.dart 的 _covered、_frame、_advance](../lib/folio/motion.dart) · [river.dart 的 Framing.fade](../lib/folio/river.dart)

原先 `paint` 发现完全遮挡就返回，但动画和姿态回调还会继续请求帧。这次让配对壁纸和绘制端共用 `Motion.fadeFactor`，只在 Today 或搜索完全遮挡时停止姿态 ticker。面板动画还需判断方向。

```dart
final animate = running && !(_covered && target >= position);
```

继续向遮挡方向时，壁纸可以等待桌面传来结束或反向命令。开始返回时即使仍被遮住，也必须恢复推进，否则可能永远到不了露出背景的那一帧。独立壁纸和仍露出背景的抽屉保持更新。增加新面板时先确认其透明度、覆盖范围和恢复信号。

## 9. 跨引擎只同步需要共享的状态

[motion.dart 的 _connect、_snapshot、_accept](../lib/folio/motion.dart) · 宿主 `packages/launcher_runtime/lib/src/layer_session.dart`

| 阶段 | 项目 Dart 要做的事 | 运行时负责的事 |
|---|---|---|
| 拖动 | 写最新位置，用 `continuous` 标记连续输入 | 共享读端由首条信号唤醒，帧开始时读最新值，暂时关闭逐次通知 |
| 手指停住 | 保留最后位置 | 连续 3 个空帧后停止采样，恢复通知并补查最后的写入 |
| 松手 | 发送起点、目标、起始时间和时长，双方使用同一条曲线 | 退出拖动采样。共享时钟可用时，`LayerClock.frameUs` 把帧时间换算到同一时间轴 |
| 静止、隐藏和恢复 | 可选用 `LauncherSensors.watch(..., adaptive: true)` 过滤静止样本，传递可见性 | 隐藏时停止采样，恢复时读最新记录。项目重新校准时间 |

**高频数据的所有权**也影响开销。`_snapshot` 以前每次构造列表再 `setAll`，现在直接写已有的 `Float64List`。同步写缓冲时 `LayerSession` 复用数据包。需要异步发送时保留独立快照，防止下一次写入覆盖尚未消费的数据。新增字段时同步修改写入、校验和读取逻辑，协议改变时一起升级两端。

帧时间用于动画求值，包排序仍用会话和序号。固定时间录制使用录制时钟。普通项目可以沿用运行时的 `FramePump` 和 `LayerSession`，无需另写常驻定时器。

## 10. 保留卡片状态，按可见需求刷新

Today 关闭后还会保留卡片，下次打开能沿用原来的页码和布局。只在 `dispose` 里取消订阅，会让隐藏的卡片继续工作。加卡片时，先决定谁能停止数据源，再决定谁需要重绘。

| 场景 | 什么时候工作 | 重新显示时怎么补 |
|---|---|---|
| [分钟时钟](../lib/folio/home.dart) | 桌面可见时用单次 `Timer` 等到下一个整分钟 | 重新读系统时间，再计算下次延迟 |
| [音乐进度](../lib/folio/playback.dart) | 封面或 Today 有播放器可见、桌面在前台、正在播放且有位置时，共用一个秒定时器 | 用上次播放位置和 `Stopwatch` 算当前进度 |
| [电池](../lib/folio/playback.dart) | 单独订阅电池广播，只在电量或状态改变时通知卡片 | 重新订阅，由宿主返回当前值 |
| [天气](../lib/folio/weather.dart) | [每张卡片](../lib/folio/weather_card.dart)用自身作为标识登记可见性。第一张启动定时器，最后一张隐藏时取消 | 保留到期时间，成功后 30 分钟刷新，失败后 5 分钟重试。已过期才立即请求 |

例如给音乐卡片加一个小号版本，两个版本都用 `PanelListenableBuilder(listenable: playback, ...)`。在数据源的 `addListener`、`removeListener`、前后台切换和播放状态变化后，都调用同一个 `sync()`。这样既能处理「正在播放时打开卡片」，也能处理「卡片已打开时开始播放」。

```dart
// _Playback.sync() 的核心条件。重复收到可见通知也只启动一次。
if (needed && playing && track['position'] != null) {
  timer ??= Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
} else {
  timer?.cancel();
  timer = null;
}
```

`needed` 同时检查前台状态和 `hasListeners`。如果还有常驻监听者只需要歌名，就把它和进度监听拆开，否则即使进度条全隐藏了，定时器也不会停。可在[面板测试](../test/panel_motion_test.dart)里参考 `checkWeatherTimers`，用 `ZoneSpecification.createTimer` 统计任务和检查取消，无需等待半小时。
