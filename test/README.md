# PiliPalaZ 回归验证

使用 Flutter 3.24.4 和 Dart 3.5.4。构建脚本见 [签名 APK 工作流](https://github.com/waynegeng/PiliPalaZ/actions/workflows/build-apk.yml)。

```sh
flutter pub get --enforce-lockfile
flutter test --no-pub
flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings
```

## 自动测试范围

- `pure_home_test.dart` 检查纯净首页与普通搜索页的共享布局、联想防抖、旧请求丢弃、清空输入、跳转和历史隔离。切换首页模式不挂载推荐页，从视频返回不会自动弹出纯净首页键盘。
- `my_page_test.dart` 检查账号信息与角标、四个入口、稍后再看的刷新与移除确认、未登录和账号切换。收藏夹使用 23 个模拟文件夹，覆盖切换、滚动恢复、分页、重试、跨夹搜索及播放参数。还覆盖动态分类、UP 筛选、设置和大字号布局。
- `pilipalaz_test.dart` 检查动态类型迁移、视频数据适配、刷新分页、设置入口和版本检查。
- `pinch_fit_test.dart` 与 `fullscreen_orientation_test.dart` 检查全屏双指手势、锁定状态、退出全屏后的方向恢复和过期任务取消。

本地 Windows 可选设置 `PILIPALAZ_PREVIEW_DIR` 导出布局截图。预览使用微软雅黑和 Flutter SDK 图标字体，常规测试无需设置该变量。

## 发布前设备检查

1. 从 1.2.5 覆盖安装，核对包名、版本、设置保留和正常启动。1.2.0 至 1.2.4 使用不同包名。
2. 开启纯净首页，不应出现推荐、历史或热搜。快速输入、清空、点联想词和回车搜索，播放后返回确认键盘保持关闭。切回普通模式检查原历史和热搜开关。
3. 登录后在“我的”直接浏览稍后再看。验证新添加、移除、清空、失败重试、切换账号以及“我的收藏”按钮。使用测试账号和可移除的测试数据。
4. 切换收藏夹并浏览第二页，搜索仅存于另一收藏夹的视频，播放返回后检查原标签与位置。检查消息角标和资料入口。
5. 选择动态或投稿后点 UP 主筛选，确认类型不变，隐藏 UP 列表后清除筛选。
6. 横竖屏、深浅主题和大字号下检查布局。验证全屏双指裁剪与自动切换、锁定状态、退出后的方向恢复。
