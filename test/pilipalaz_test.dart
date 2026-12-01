import 'package:pilipalaz/pages/dynamics/tab/view.dart';
import 'dart:async';
import 'package:pilipalaz/pages/setting/pages/dynamic_tabbar_set.dart';
import 'package:dio/dio.dart';
import 'package:pilipalaz/http/init.dart';
import 'package:pilipalaz/pages/about/index.dart';
import 'package:pilipalaz/pages/dynamics/tab/controller.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:hive/hive.dart';
import 'package:pilipalaz/models/common/dynamic_tab_config.dart';
import 'package:pilipalaz/models/dynamics/result.dart';
import 'package:pilipalaz/models/dynamics/video_card_adapter.dart';
import 'package:pilipalaz/pages/dynamics/controller.dart';
import 'package:pilipalaz/pages/dynamics/widgets/header_scroll.dart';
import 'package:pilipalaz/pages/setting/view.dart';
import 'package:pilipalaz/common/widgets/video_card_v.dart';
import 'package:pilipalaz/utils/storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  setUpAll(() async {
    temp = await Directory.systemTemp.createTemp('pilipalaz_test');
    Hive.init(temp.path);
    GStorage.setting = await Hive.openBox('setting');
    GStorage.userInfo = await Hive.openBox('user');
    GStorage.localCache = await Hive.openBox('local');
  });
  setUp(() async {
    await GStorage.setting.clear();
  });
  tearDown(() async {
    Get.reset();
  });
  tearDownAll(() async {
    await Hive.close();
    await temp.delete(recursive: true);
  });

  test('legacy selection migrates to a fixed content category', () {
    expect(DynamicTabConfig.selectedId(null, 1), 'video');
    expect(DynamicTabConfig.selectedId('article', 1), 'article');
    expect(DynamicTabConfig.selectedId('up', 1), 'all');
    expect(DynamicTabConfig.selectedId(null, 4), 'all');
    expect(DynamicTabConfig.selectedId(null, 999), 'all');
  });
  testWidgets('UP filter preserves category; hiding list clears only author',
      (tester) async {
    late DynamicsController controller;
    await tester.runAsync(() async {
      controller = Get.put(DynamicsController());
      controller.selectCategory('video');
    });
    controller.onSelectUp(123);
    expect(controller.currentTab, 'video');
    expect(controller.mid.value, 123);
    controller.setShowUpList(false);
    expect(controller.currentTab, 'video');
    expect(controller.mid.value, -1);
    controller.onSelectUp(456);
    expect(controller.mid.value, -1);
    controller.setShowUpList(true);
    controller.onSelectUp(456);
    expect(controller.mid.value, 456);
    expect(controller.currentTab, 'video');
    await tester.runAsync(() => GStorage.setting.flush());
    expect(GStorage.setting.get(SettingBoxKey.defaultDynamicTab), 'video');
  });
  test('late author responses cannot replace the selected author or pagination',
      () async {
    Request();
    Request.dio.interceptors.clear();
    final pending = {123: Completer<void>(), 456: Completer<void>()};
    final started = {123: Completer<void>(), 456: Completer<void>()};
    Request.dio.interceptors
        .add(InterceptorsWrapper(onRequest: (options, handler) async {
      expect(options.queryParameters['type'], 'video');
      final mid = options.queryParameters['host_mid'] as int;
      final ready = pending[mid]!;
      if (!started[mid]!.isCompleted) started[mid]!.complete();
      await ready.future;
      handler.resolve(Response(requestOptions: options, data: {
        'code': 0,
        'data': {
          'items': [
            {'id_str': '$mid'}
          ],
          'offset': 'next-$mid'
        }
      }));
    }));
    final controller = DynamicsTabController();
    final first = controller.queryFollowDynamic('init', 'video', 123);
    await started[123]!.future;
    final latest = controller.queryFollowDynamic('init', 'video', 456);
    await started[456]!.future;
    pending[456]!.complete();
    await latest;
    pending[123]!.complete();
    await first;
    expect(controller.offset, 'next-456');
    expect(controller.dynamicsList.single.idStr, '456');
    await controller.onLoad();
    expect(controller.dynamicsList.length, 2);
    expect(controller.mid, 456);
    controller.onClose();
  });
  DynamicItemModel sample({bool statistics = true}) =>
      DynamicItemModel.fromJson({
        'id_str': '123',
        'type': 'DYNAMIC_TYPE_AV',
        'modules': {
          'module_author': {'mid': 123, 'name': '示例作者'},
          'module_dynamic': {
            'major': {
              'type': 'MAJOR_TYPE_ARCHIVE',
              'archive': {
                'aid': 170001,
                'bvid': 'BV17x411w7KC',
                'cover': 'https://example.com/cover.jpg',
                'title': '投稿示例',
                'duration_text': '01:02:03',
                if (statistics) 'stat': {'play': '1.2万', 'danmaku': '25'},
              }
            }
          },
        },
      });
  test('video adapter retains API display statistics and author', () {
    final video = dynamicVideoCard(sample())!;
    expect(video.title, '投稿示例');
    expect(video.owner!.mid, 123);
    expect(video.stat!.view, '1.2万');
    expect(video.stat!.danmu, '25');
    expect(video.duration, 3723);
    expect(video.cid, isNull);
  });
  test('absent statistics stay absent and malformed videos are rejected', () {
    expect(dynamicVideoCard(sample(statistics: false))!.stat!.view, isNull);
    expect(dynamicVideoCard(DynamicItemModel()), isNull);
    final invalid = sample();
    invalid.modules!.moduleDynamic!.major!.archive!.bvid = ' ';
    expect(dynamicVideoCard(invalid), isNull);
  });
  test('empty releases and failed checks never report latest', () async {
    Request();
    Request.dio.interceptors.clear();
    dynamic response = [];
    Request.dio.interceptors
        .add(InterceptorsWrapper(onRequest: (options, handler) {
      expect(options.path, contains('waynegeng/PiliPalaZ/releases'));
      handler.resolve(Response(requestOptions: options, data: response));
    }));
    final about = AboutController();
    about.currentVersion.value = '1.2.0+114515';
    await about.getRemoteApp();
    expect(about.updateStatus.value, '暂无发布版本');
    expect(about.isUpdate.value, isFalse);
    response = {'message': 'rate limited'};
    await about.getRemoteApp();
    expect(about.updateStatus.value, contains('失败'));
    expect(about.isLoading.value, isFalse);
    about.onClose();
  });
  test('video pagination keeps type and offset; refresh replaces content',
      () async {
    Request();
    Request.dio.interceptors.clear();
    final offsets = <String>[];
    Request.dio.interceptors
        .add(InterceptorsWrapper(onRequest: (options, handler) {
      expect(options.queryParameters['type'], 'video');
      expect(options.queryParameters.containsKey('host_mid'), isFalse);
      offsets.add(options.queryParameters['offset']);
      handler.resolve(Response(requestOptions: options, data: {
        'code': 0,
        'data': {
          'items': [
            {'id_str': '${offsets.length}'}
          ],
          'offset': 'next'
        }
      }));
    }));
    final controller = DynamicsTabController();
    await controller.queryFollowDynamic('init', 'video', -1);
    await controller.onLoad();
    expect(controller.dynamicsList.length, 2);
    await controller.onRefresh();
    expect(controller.dynamicsList.length, 1);
    expect(offsets, ['', 'next', '']);
    controller.onClose();
  });
  testWidgets(
      'unavailable submission is compact and disposing it preserves shared filter',
      (tester) async {
    Request();
    Request.dio.interceptors.clear();
    Request.dio.interceptors
        .add(InterceptorsWrapper(onRequest: (options, handler) {
      handler.resolve(Response(requestOptions: options, data: {
        'code': 0,
        'data': {
          'items': [
            {'id_str': 'invalid'}
          ],
          'offset': ''
        }
      }));
    }));
    late DynamicsController controller;
    await tester.runAsync(() async {
      controller = Get.put(DynamicsController());
    });
    await tester.pumpWidget(const GetMaterialApp(
        home: Scaffold(body: DynamicsTabPage(dynamicsType: 'video'))));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expect(find.text('视频暂不可用'), findsOneWidget);
    expect(tester.getSize(find.byType(Card)).height, lessThan(100));
    await tester.pumpWidget(const SizedBox());
    expect(Get.isRegistered<DynamicsTabController>(tag: 'video'), isFalse);
    int selected = -1;
    final subscription = controller.mid.listen((mid) => selected = mid);
    controller.mid.value = 123;
    await tester.pump();
    expect(selected, 123);
    await subscription.cancel();
    expect(tester.takeException(), isNull);
  });
  testWidgets('shared card content renders missing statistics safely',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 240,
                height: 100,
                child: Column(children: [
                  VideoContent(
                      videoItem: dynamicVideoCard(sample(statistics: false))!)
                ])))));
    expect(find.text('示例作者'), findsOneWidget);
    expect(find.text('0'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'legacy editor route shows dynamic settings without tab management',
      (tester) async {
    await tester.pumpWidget(const GetMaterialApp(home: DynamicTabbarSetPage()));
    expect(find.text('显示 UP 主列表'), findsOneWidget);
    expect(find.text('动态标签页'), findsNothing);
    expect(find.text('动态页Up主显示位置'), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('settings contains exactly five primary categories',
      (tester) async {
    await tester.pumpWidget(const GetMaterialApp(home: SettingPage()));
    for (final title in ['一般设置', '播放设置', '首页设置', '动态设置', '账号设置']) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.byType(ListTile), findsNWidgets(5));
    expect(find.text('关于'), findsNothing);
  });
  testWidgets(
      'header hides on upward content scroll and restores downward or at top',
      (tester) async {
    bool visible = true;
    bool enabled = true;
    final scroll = ScrollController();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: DynamicHeaderScroll(
      enabled: () => enabled,
      onVisibilityChanged: (value) => visible = value,
      child: ListView.builder(
          controller: scroll,
          itemExtent: 60,
          itemCount: 100,
          itemBuilder: (_, i) => Text('$i')),
    ))));
    scroll.jumpTo(300);
    await tester.pump();
    expect(visible, isTrue);
    await tester.drag(find.byType(ListView), const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(visible, isFalse);
    await tester.drag(find.byType(ListView), const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(visible, isTrue);
    await tester.drag(find.byType(ListView), const Offset(0, -180));
    await tester.pumpAndSettle();
    scroll.jumpTo(0);
    await tester.pump();
    expect(visible, isTrue);
    await tester.drag(find.byType(ListView), const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(visible, isFalse,
        reason: 'a gesture starting at the top must hide the header');
    enabled = false;
    await tester.drag(find.byType(ListView), const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(visible, isTrue);
    await tester.pumpWidget(const SizedBox());
    scroll.dispose();
  });
}
