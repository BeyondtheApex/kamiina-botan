# Folio 性能自检

修改图层、手势、面板动画或同步代码后，先跑本地检查，再用 Release 包复测受影响的动作。[优化案例清单](performance-cases.md) 给出了当前实现和实测参考值。

## 本地检查

在宿主仓库根目录执行。新工作区先运行 `python tools/prepare_theme.py`、`flutter pub get` 和 `flutter precache`，已有依赖时直接执行下列命令。

```sh
python default-project/tool/check_performance.py
```

脚本从项目的包配置定位 Flutter SDK，在临时目录编译检查程序，直接读取本次检出的素材。也可以在已配置宿主依赖的独立项目中运行 `python tool/check_performance.py`。出现错误时返回非零退出码。

| 检查项 | 通过条件 |
|---|---|
| [资源与遮挡](../test/gpu_art_test.dart) | 两角色各 6 对 ASTC 与 WebP 尺寸一致，ASTC 块规格和长度合法。Today、搜索完全遮挡后仅已配对壁纸停绘，反向动画立即恢复。 |
| [景深缓存](../test/river_focus_test.dart) | 角色切换与 Today 展开过程中不重复生成已预热的模糊图。光照变化只更新受影响的图层。关闭景深 3 秒后回收，内存压力下立即释放，重绘能恢复。 |
| [壁纸就绪](../test/wallpaper_readiness_test.dart) | 首帧与素材都就绪后才交接，重连、隐藏和 Surface 重建时状态正确。 |
| [返回桌面](../test/return_home_test.dart) | 重复 Home 不重启动画，退到后台时正确收尾，恢复后没有残留的半开面板。 |

桌面测试器可能走 WebP 回退。真机还要核对 ASTC 上传、画面和呈现间隔。修改共享同步协议时，在宿主的 `packages/launcher_runtime` 目录额外执行 `dart test`。

## 真机复测清单

- [ ] 记录机型、包版本、刷新率、导航速度、省电状态、温度和景深设置。用相同机型与设置比较改动前后，单独记录首次打开 Today。
- [ ] 确认桌面与壁纸各自打印 `FOLIO paired=true`，两角色都有 `FOLIO ASTC loaded`。检查有无 fallback 日志。冷启动、回桌面和切换壁纸后检查黑帧。
- [ ] 打开近景景深与左滑切换，从 Ibuki 开始。每轮打开 Today 6 次，点击返回和系统 Home 各 3 次。再做 12 次横滑，快甩、常速、慢拖各 4 次。重复两轮。另测短拖回弹、中途反向和停住再拖。
- [ ] 固定手机姿态，对比两角色的左下角小图、Today 顶图、主图边缘和阴影。倾斜手机，检查视差跟手、分层错位和接缝。关闭景深再检查清晰度。
- [ ] 分别在动作结束和静置后取桌面、壁纸、宿主的 PSS。关闭左滑、关闭景深后按相同等待时间复测。Graphics 单列，避免重复相加。记录是否有持续增长。
- [ ] 恢复原有角色、景深、手势、刷新率和接电常亮设置。

## 读取轨迹

Perfetto 采集要包含 input、gfx 和 `android.surfaceflinger.frametimeline`。在装有 Python `perfetto` 包的宿主目录运行，传入仅包含待比较横滑手势的轨迹。

```sh
python tools/layer_trace.py --startup-ms 150 run1.pftrace run2.pftrace
```

分别看按下后 150 ms、完整拖动和松手后 225 ms。桌面统计实际呈现，壁纸统计缓冲可用，两者口径不同。120 Hz 的单帧预算约 8.33 ms。记录 P95、超过 12.5 ms 和 24 ms 的次数及总间隔数。Today 的点击和按键需要在轨迹中单独检查，尤其要看最慢的一次。
