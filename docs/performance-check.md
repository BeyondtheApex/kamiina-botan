# 写 Dart 时的性能自检

写新壁纸、面板或手势时，先选一个动作，例如「手指横拖角色，同时轻微倾斜手机」。写下**哪个值在变、哪些像素要变、哪些工作只应该做一次**。下面按代码位置自查，具体写法见 [Dart 优化案例](performance-cases.md)。

## 先决定一帧要做哪些事

| 这次变化 | 把更新放在哪里 | Folio 的例子 |
|---|---|---|
| 多个输入到来，只关心最后位置 | 立即写模型，按帧通知观察者 | [Motion.dragTo](../lib/folio/motion.dart) |
| 整块内容移动，内部像素不变 | 在外层做平移，把稳定内容作为 child 复用 | [CharacterSlide](../lib/folio/river.dart) |
| 位置不变，图层内部视差在变 | `CustomPainter(repaint: ...)` 监听姿态，局部重绘 | [`_PaintRiver`](../lib/folio/river.dart) |
| 页面宽高、裁剪或命中区域在变 | 让依赖几何的部分重新布局，保留独立内容 | [Framing](../lib/folio/river.dart) |
| 源图、光照或滤镜参数改变 | 让受影响的中间图失效，按需重建 | [`_Lighting.focus`](../lib/folio/river.dart) |
| 页面完全遮住另一层 | 停掉被遮层的持续帧请求，保留恢复信号 | [`Motion._advance`](../lib/folio/motion.dart) |

## 提交前按改动位置检查

### 手势、动画和通知

- [ ] 搜索 `onPanUpdate`、`onHorizontalDragUpdate`、`addListener`、`notifyListeners`。一次 MOVE 会触发几次通知、几次订阅更新、几次跨层发送？把订阅配置移出重复的位置更新。
- [ ] 同一帧收到多次 MOVE 后立刻 UP，松手逻辑能读到最后的位置吗？只合并可覆盖的连续值。按下、松手、取消、切页仍按顺序处理。
- [ ] 检查重复值的提前返回条件。位置相同但路由变化、正在打断动画时，仍需更新模型。
- [ ] 松手、取消、隐藏、断线和 `dispose` 后，谁取消帧回调？静止时还有谁在请求下一帧？

### Widget、布局和绘制

- [ ] 顺着 `AnimatedBuilder` 或 `ListenableBuilder` 向上找。拖动时谁重新创建了整页、列表、文本或图片？把与进度无关的构造移到 builder 外或 `child`。
- [ ] 如果复用整棵子树，哪些变化必须使它失效？检查尺寸、主题、数据、场景交接和退出动画。复用期间还要跟手的子节点必须有自己的监听。
- [ ] 检查 `super(repaint: ...)` 和 `shouldRepaint` 两条更新路径。前者收到通知可以直接重绘。后者比较新旧 painter 时，保存绘制输入的值，避免两边都读同一个已被改写的模型。
- [ ] 标出 `paint` 里的 `ImageFilter.blur`、`saveLayer`、`toImageSync`。哪些结果只依赖素材？哪些确实依赖这一帧？只平移时，稳定图层不应重新生成模糊图。加了 `RepaintBoundary` 仍要检查内部是否自己请求重绘。

### 小组件和常驻面板

- [ ] 写清卡片能显示的最小变化。分钟时钟对齐下一分钟，电池只监听电量和状态。播放进度更新时，哪些无关卡片也被通知了？
- [ ] 分别检查翻到别页、关闭 Today、桌面切后台。沿着 `PanelListenableBuilder` 找到数据源，确认最后一张卡片隐藏时，定时器、广播订阅和自动刷新也停了。`TickerMode` 本身不会取消 `Timer`。
- [ ] 同时放两份相同卡片，再依次隐藏。应共享一份刷新任务，剩下一份可见时仍能更新。恢复后读取当前值，过期数据只补刷一次。参见[案例 10](performance-cases.md#10-保留卡片状态按可见需求刷新)。

### 图片、缓存和异步任务

- [ ] 为每种缓存写明所有者、键、上限和释放点。预算按实际物理像素算，RGBA8 单层约为 `宽 × 高 × 4` 字节，再乘层数、角色数和实际持有副本的引擎数。
- [ ] 先查最终结果，再创建上游阴影图或离屏图。动画进度、平移量、每帧变化的目标宽度会不会使缓存每帧都未命中？
- [ ] 加载完成或帧后预热时重新检查 `mounted`、请求代号和资源身份。场景还活着时，旧请求也可能过期。替换、取消、内存压力和销毁时，分别由谁释放 `ui.Image`、`Picture` 和 `Codec`？
- [ ] 大图和缩略图分别检查。即使共用同一份素材，两条绘制路径也可能各自执行模糊。换图后检查压缩图、回退图和带透明边缘的实际显示。

### 双引擎项目再检查

- [ ] 一次拖动需要同步哪些数值？可由两端推导的布局和动画尽量本地计算。连续位置通过现有 `LayerSession` 发送，避免又为每个 MOVE 增加平台调用。
- [ ] 共享缓冲复用时是否有异步代码持有同一块可变数据？隐藏时停止轮询，重新显示时读取最新状态。检查松手、断线重连、固定时间录制和非共享通道。
- [ ] 停绘条件与实际遮挡公式是否一致？测试刚好完全遮住时反向、半透明时停住、抽屉露出部分背景和脱离桌面的独立壁纸。

## 如何证明改动生效

先做一次可以计数的断言，再测帧率。示例见 [缓存测试](../test/river_focus_test.dart)。

| 待验证的判断 | 测试时看什么 |
|---|---|
| 合并了输入 | 一帧前连续写入 100 次，模型立即是最后值，帧回调只触发一次有效通知。松手早于回调时结果仍正确。 |
| 复用了布局或绘制 | 分别数外层 builder 和场景 paint 调用。固定姿态只横拖，再保持位置只倾斜，观察两条路径是否分开。 |
| 动画期间缓存命中 | 预热后记录 `ui.Image.onCreate` 和 `onDispose`，反复展开、收起、切角色。检查创建次数和仍存活的对象身份。只看最终数量会漏掉反复销毁重建。 |
| 失效范围正确 | 只改一个光照参数，检查未受光图层仍是同一张图。切换尺寸、关景深、模拟内存压力后，验证释放和再次绘制。 |

在宿主根目录运行本地检查。新工作区先运行 `python tools/prepare_theme.py`、`flutter pub get` 和 `flutter precache`。

```sh
python default-project/tool/check_performance.py
```

脚本覆盖[纹理和遮挡](../test/gpu_art_test.dart)、[缓存生命周期](../test/river_focus_test.dart)、[壁纸就绪](../test/wallpaper_readiness_test.dart)、[返回桌面](../test/return_home_test.dart)和[面板、卡片和定时器](../test/panel_motion_test.dart)。改了逐帧同步，再去宿主的 `packages/launcher_runtime` 运行 `dart test`。新增卡片时，补测它的监听次数、隐藏期间的任务数和恢复后的显示值。

真机用相同画面和设置跑 Release。分别看首次进入、按下后 150 ms、持续拖动、松手后 225 ms。120 Hz 一帧约 8.33 ms，记录 P95 和最慢间隔，静置后再看内存。固定姿态比较截图，再倾斜检查视差。桌面测试器可以走 WebP 回退，真机需另外确认 ASTC 加载和画面。

已有包含 input、gfx 和 android.surfaceflinger.frametimeline 的 Perfetto 横滑轨迹时，在宿主根目录运行下列命令。桌面统计呈现时间，壁纸统计缓冲可用时间。Today 点击和按键另看对应时间段。

```sh
python tools/layer_trace.py --startup-ms 150 run1.pftrace run2.pftrace
```
