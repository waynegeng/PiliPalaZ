import 'dart:async';
import 'dart:typed_data';
import 'dart:convert';
import 'package:dio/dio.dart' as dio;
import 'package:pilipalaz/http/init.dart';
import 'package:pilipalaz/http/api.dart';
import 'dart:io';

import 'package:pilipalaz/pages/home/controller.dart';
import 'package:pilipalaz/pages/home/view.dart';
import 'package:pilipalaz/pages/search/view.dart';
import 'package:pilipalaz/pages/rcmd/controller.dart';
import 'package:pilipalaz/utils/storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'preview.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;

  setUpAll(() async {
    await loadPreviewFonts();
    directory = await Directory.systemTemp.createTemp('pure_home_test');
    Hive.init(directory.path);
    GStorage.setting = await Hive.openBox('setting');
    GStorage.userInfo = await Hive.openBox('userInfo');
    GStorage.historyWord = await Hive.openBox('history', bytes: Uint8List(0));
    GStorage.localCache = await Hive.openBox('local');
  });

  final requests = <String>[];
  late Completer<void> pending;

  setUp(() async {
    requests.clear();
    pending = Completer<void>();
    await GStorage.historyWord.put('cacheList', ['已有记录']);
    Request();
    Request.dio.interceptors.clear();
    Request.dio.interceptors
        .add(dio.InterceptorsWrapper(onRequest: (options, handler) async {
      final term = options.queryParameters['term'];
      requests.add(term ?? options.path);
      if (term == '旧') await pending.future;
      final data = {
        'code': 0,
        'list': [
          {'keyword': '热门示例'}
        ],
        'result': {
          'tag': [
            null,
            {'term': ''},
            {
              'name': '<em class="suggest_high_light">$term</em>预测',
              'term': '$term预测'
            },
            {'value': '$term推荐'},
          ]
        },
      };
      handler.resolve(dio.Response(
          requestOptions: options,
          data: term == '新' ? jsonEncode(data) : data));
    }));
    await GStorage.setting.clear();
    await GStorage.setting.put(SettingBoxKey.pureHome, true);
  });

  tearDown(() async => Get.reset());
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Widget app(Widget home) => GetMaterialApp(
        home: home,
        navigatorObservers: [SearchPage.routeObserver],
        getPages: [
          GetPage(name: '/search', page: () => const SearchPage()),
          GetPage(
              name: '/whisper', page: () => const Scaffold(body: Text('消息列表'))),
          GetPage(
            name: '/searchResult',
            page: () =>
                Scaffold(body: Text('result: ${Get.parameters['keyword']}')),
          ),
        ],
      );

  testWidgets('pure home mounts no recommendations and refresh is safe',
      (tester) async {
    await tester.pumpWidget(app(const HomePage()));
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);
    expect(find.byType(TabBarView), findsNothing);
    expect(Get.isRegistered<RcmdController>(), isFalse);
    final controller = Get.find<HomeController>();
    expect(find.byTooltip('消息'), findsNothing);
    expect(find.byTooltip('默认用户头像'), findsNothing);
    expect(find.bySemanticsLabel('PiliPalaZ'), findsNothing);
    expect(find.text('搜索历史'), findsNothing);
    expect(find.text('大家都在搜'), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(requests, isEmpty);
    controller.onRefresh();
    controller.animateToTop();
    expect(tester.takeException(), isNull);

    // Stand in for feed bodies so toggling the real Hive setting needs no API.
    controller.tabsPageList = List.generate(
        controller.tabs.length, (index) => Center(child: Text('feed $index')));
    await tester
        .runAsync(() => GStorage.setting.put(SettingBoxKey.pureHome, false));
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsNothing);
    expect(find.byType(TabBarView), findsOneWidget);
    await tester
        .runAsync(() => GStorage.setting.put(SettingBoxKey.pureHome, true));
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);
    expect(find.byType(TabBarView), findsNothing);
  });

  testWidgets(
      'focus stays home; empty search does nothing; Enter opens results',
      (tester) async {
    await tester.pumpWidget(app(const SearchPage(pureHome: true)));
    final field = find.byType(TextField);
    expect(tester.getCenter(field).dy, lessThan(60));
    final position = tester.getCenter(field);
    await tester.tap(field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getCenter(field), position);
    expect(find.text('搜索历史'), findsNothing);
    expect(find.byType(SearchPage), findsOneWidget);
    await tester.enterText(field, '   ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);
    await tester.enterText(field, '  Flutter 中文 & 测试  ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('result: Flutter 中文 & 测试'), findsOneWidget);
    expect(find.text('搜索历史'), findsNothing);
    Get.back();
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);
    expect(find.text('  Flutter 中文 & 测试  '), findsOneWidget);
  });

  testWidgets(
      'home predictions debounce, ignore stale replies and never read or save history',
      (tester) async {
    await tester.pumpWidget(app(const HomePage()));
    final field = find.byType(TextField);
    await tester.enterText(field, '旧');
    await tester.pump(const Duration(milliseconds: 240));
    await tester.enterText(field, '中间');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(field, '新');
    await tester.pump(const Duration(milliseconds: 240));
    await tester.pumpAndSettle();
    expect(requests, ['旧', '新']);
    expect(find.text('新预测', findRichText: true), findsOneWidget);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('旧预测', findRichText: true), findsNothing);
    expect(find.text('已有记录'), findsNothing);
    await tester.tap(find.text('新预测', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.text('result: 新预测'), findsOneWidget);
    expect(GStorage.historyWord.get('cacheList'), ['已有记录']);
    Get.back();
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(find.byTooltip('清空'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    expect(find.byType(HomePage), findsOneWidget);
    expect(requests, isNot(contains(Api.hotSearchList)));
  });

  testWidgets(
      'ordinary search keeps local history and hot words separate from home',
      (tester) async {
    await tester.pumpWidget(app(const SearchPage(pureHome: true)));
    await tester.enterText(find.byType(TextField), '首页关键词');
    Get.toNamed('/search');
    await tester.pumpAndSettle();
    expect(find.text('已有记录'), findsOneWidget);
    expect(find.text('热门示例'), findsOneWidget);
    await tester.longPress(find.text('已有记录'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '普通');
    await tester.pump(const Duration(milliseconds: 230));
    await tester.pumpAndSettle();
    await tester.tap(find.text('普通推荐', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.text('result: 普通推荐'), findsOneWidget);
    expect(GStorage.historyWord.get('cacheList'), ['普通推荐']);
    Get.back();
    await tester.pumpAndSettle();
    Get.back();
    await tester.pumpAndSettle();
    expect(find.text('首页关键词'), findsOneWidget);
    expect(find.text('搜索历史'), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets(
      'clearing input suppresses delayed predictions and disabled hot search',
      (tester) async {
    await tester.runAsync(
        () => GStorage.setting.put(SettingBoxKey.enableHotKey, false));
    await tester.pumpWidget(app(const SearchPage()));
    await tester.enterText(find.byType(TextField), '旧');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byTooltip('清空'));
    pending.complete();
    await tester.pumpAndSettle();
    expect(requests, ['旧']);
    expect(find.text('旧预测', findRichText: true), findsNothing);
    expect(find.text('大家都在搜'), findsNothing);
    expect(find.text('已有记录'), findsOneWidget);
  });

  testWidgets(
      'clean and ordinary search share the same field layout and suggestions',
      (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final key = GlobalKey();
    await tester.pumpWidget(app(
        RepaintBoundary(key: key, child: const SearchPage(pureHome: true))));
    await tester.pumpAndSettle();
    await screenshot(tester, key, 'home-empty');
    await tester.enterText(find.byType(TextField), '天气');
    await tester.pump(const Duration(milliseconds: 240));
    await tester.pumpAndSettle();
    final position = tester.getCenter(find.byType(TextField)).dy;
    await screenshot(tester, key, 'home-suggestions');
    expect(find.text('天气预测', findRichText: true), findsOneWidget);
    Get.toNamed('/search');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '天气');
    await tester.pump(const Duration(milliseconds: 240));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.byType(TextField)).dy, position);
    expect(find.text('天气预测', findRichText: true), findsOneWidget);
    expect(find.text('已有记录'), findsOneWidget);
    Get.back();
    await tester.pumpAndSettle();
    expect(find.text('已有记录'), findsNothing);
    expect(find.text('天气预测', findRichText: true), findsOneWidget);
  });

  testWidgets('search button submits and narrow landscape fits',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(568, 280));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(app(const SearchPage(pureHome: true)));
    await tester.enterText(find.byType(TextField), 'bilibili');
    await tester.tap(find.byTooltip('搜索'));
    await tester.pumpAndSettle();
    expect(find.text('result: bilibili'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'nested home keeps search position when keyboard resizes the body',
      (tester) async {
    await tester.pumpWidget(app(const Scaffold(body: HomePage())));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    final position = tester.getCenter(field);
    await tester.tap(field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getCenter(field), position);
    expect(find.byTooltip('消息'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'returning from video never restores home keyboard; explicit tap still edits',
      (tester) async {
    await tester.pumpWidget(app(const SearchPage(pureHome: true)));
    final field = find.byType(TextField);
    await tester.enterText(field, '保留关键词');
    for (var i = 0; i < 2; i++) {
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
      // Android Back hides the IME without necessarily clearing field focus.
      tester.testTextInput.hide();
      Get.to(() => const Scaffold(body: Text('视频播放页')));
      await tester.pumpAndSettle();
      Get.back();
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(find.text('保留关键词'), findsOneWidget);
    }
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.takeException(), isNull);
  });
}
