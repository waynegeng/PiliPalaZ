import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' as dio;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:pilipalaz/common/widgets/video_card_h.dart';
import 'package:pilipalaz/http/api.dart';
import 'package:pilipalaz/http/init.dart';
import 'package:pilipalaz/models/common/search_type.dart';
import 'package:pilipalaz/pages/search/view.dart';
import 'package:pilipalaz/pages/search_panel/index.dart';
import 'package:pilipalaz/pages/search_result/view.dart';
import 'package:pilipalaz/utils/storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late FutureOr<Map<String, dynamic>> Function(Map<String, dynamic>) respond;
  final queries = <Map<String, dynamic>>[];

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('search_results');
    Hive.init(directory.path);
    Future<Box> box(String name) => Hive.openBox(name, bytes: Uint8List(0));
    GStorage.setting = await box('settings');
    GStorage.localCache = await box('local');
    GStorage.onlineCache = await box('online');
    GStorage.userInfo = await box('user');
    GStorage.historyWord = await box('history');
    Request();
    Request.dio.interceptors.clear();
    Request.dio.interceptors.add(dio.InterceptorsWrapper(
      onRequest: (options, handler) async {
        dynamic data;
        if (options.path.endsWith('/nav')) {
          data = {
            'data': {
              'wbi_img': {
                'img_url': 'https://example.invalid/${"a" * 32}.png',
                'sub_url': 'https://example.invalid/${"b" * 32}.png',
              }
            }
          };
        } else if (options.path == Api.ab2c) {
          data = {
            'code': 0,
            'data': [
              {'cid': 123}
            ]
          };
        } else if (options.path == Api.searchByType) {
          queries.add(Map.of(options.queryParameters));
          data = await respond(options.queryParameters);
        } else {
          data = {'code': 0, 'result': {}};
        }
        handler.resolve(dio.Response(requestOptions: options, data: data));
      },
    ));
  });
  setUp(() => queries.clear());
  tearDown(() => Get.reset());
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Map<String, dynamic> videos(int start, {int count = 1, int pages = 1}) => {
        'code': 0,
        'data': {
          'numPages': pages,
          'result': List.generate(
              count,
              (i) => {
                    'aid': start + i,
                    'bvid': 'BV${(start + i).toString().padLeft(10, '0')}',
                    'mid': 12,
                    'type': 'video',
                    'title': '视频${start + i}',
                    'author': '测试作者',
                    'pic': '',
                    'duration': '3:02',
                    'play': 30,
                    'pubdate': 1611111111,
                    'danmaku': 4,
                  }),
        }
      };

  Widget panel() => const GetMaterialApp(
        home: Scaffold(
          body: SearchPanel(
            keyword: 'dart',
            searchType: SearchType.video,
            tag: 'test',
          ),
        ),
      );

  testWidgets(
      'pure search reports a verification challenge and retries page one',
      (tester) async {
    respond = (_) => queries.length == 1
        ? {
            'code': 0,
            'data': {'v_voucher': 'test'}
          }
        : videos(1);
    await tester.pumpWidget(GetMaterialApp(
      home: const SearchPage(pureHome: true),
      navigatorObservers: [SearchPage.routeObserver],
      getPages: [
        GetPage(name: '/searchResult', page: () => const SearchResultPage()),
        GetPage(
            name: '/video',
            page: () => Scaffold(
                  body: Text(
                      '播放 ${Get.parameters["bvid"]} ${Get.parameters["cid"]}'),
                )),
      ],
    ));
    await tester.enterText(find.byType(TextField), 'dart');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.textContaining('搜索需要安全验证'), findsOneWidget);
    expect(find.text('没有相关数据'), findsNothing);
    await tester.tap(find.text('点击重试'));
    await tester.pumpAndSettle();
    expect(find.byType(VideoCardH), findsOneWidget);
    expect(queries.map((q) => q['keyword']), ['dart', 'dart']);
    expect(queries.map((q) => q['page']), [1, 1]);
    await tester.tap(find.byType(VideoCardH));
    await tester.pumpAndSettle();
    expect(find.text('播放 BV0000000001 123'), findsOneWidget);
    Get.back();
    await tester.pumpAndSettle();
    expect(find.byType(VideoCardH), findsOneWidget);
    Get.back();
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(GStorage.historyWord.get('cacheList'), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing a result page detaches a pending request',
      (tester) async {
    final pending = Completer<Map<String, dynamic>>();
    respond = (_) => pending.future;
    await tester.pumpWidget(panel());
    await tester.pump(const Duration(milliseconds: 100));
    final ctr = Get.find<SearchPanelController>(tag: 'test');
    expect(ctr.loading, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(ctr.isClosed, isTrue);
    pending.complete(videos(1));
    await tester.pumpAndSettle();
    expect(ctr.resultList, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('malformed data, empty results and recovery are distinct',
      (tester) async {
    respond = (_) {
      if (queries.length == 1) return {'code': 0, 'data': {}};
      if (queries.length == 2) return videos(1, count: 0, pages: 0);
      return videos(1);
    };
    await tester.pumpWidget(panel());
    await tester.pumpAndSettle();
    expect(find.textContaining('搜索数据异常'), findsOneWidget);
    await tester.tap(find.text('点击重试'));
    await tester.pumpAndSettle();
    expect(find.text('没有相关数据'), findsOneWidget);
    await tester.tap(find.text('点击重试'));
    await tester.pumpAndSettle();
    expect(find.byType(VideoCardH), findsOneWidget);
  });

  testWidgets(
      'a changed filter wins over a pending page and stops at the last page',
      (tester) async {
    final pending = Completer<Map<String, dynamic>>();
    respond = (q) {
      if (q['page'] == 2) return pending.future;
      if (q['order'] == 'click') return videos(100);
      return videos(1, count: 20, pages: 2);
    };
    await tester.pumpWidget(panel());
    await tester.pumpAndSettle();
    final controller = Get.find<SearchPanelController>(tag: 'test');
    final scroll = controller.scrollController;
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    expect(controller.loading, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    expect(queries.last['page'], 2);
    await tester.tap(find.text('播放多'));
    await tester.pumpAndSettle();
    expect(queries.last['order'], 'click');
    expect(queries.last['page'], 1);
    pending.complete(videos(21));
    await tester.pumpAndSettle();
    expect(controller.resultList.single.aid, 100);
    expect(queries.length, 3);
    await tester.tap(find.byTooltip('时长筛选'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10-30分钟'));
    await tester.pumpAndSettle();
    expect(queries.last['duration'], 2);
    expect(queries.last['order'], 'click');
    expect(tester.takeException(), isNull);
  });
}
