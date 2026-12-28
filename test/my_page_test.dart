import 'package:cookie_jar/cookie_jar.dart' show CookieJar;
import 'package:dio_cookie_manager/dio_cookie_manager.dart' show CookieManager;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:pilipalaz/utils/event_bus.dart';
import 'preview.dart';
import 'package:pilipalaz/pages/fav/index.dart';
import 'package:pilipalaz/pages/later/index.dart';
import 'package:pilipalaz/models/model_hot_video_item.dart';
import 'package:pilipalaz/common/widgets/video_card_h.dart' show VideoCardH;
import 'package:pilipalaz/pages/about/index.dart';
import 'package:dio/dio.dart' as dio;
import 'package:pilipalaz/models/model_owner.dart';
import 'package:pilipalaz/http/init.dart';
import 'package:pilipalaz/http/api.dart';
import 'package:pilipalaz/pages/fav_search/view.dart';
import 'package:pilipalaz/pages/dynamics/view.dart';
import 'package:pilipalaz/pages/fav_detail/widget/fav_video_card.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:pilipalaz/models/user/info.dart';
import 'package:pilipalaz/models/user/fav_folder.dart';
import 'package:pilipalaz/models/user/fav_detail.dart';
import 'package:pilipalaz/pages/media/controller.dart';
import 'package:pilipalaz/pages/media/view.dart';
import 'package:pilipalaz/pages/dynamics/controller.dart';
import 'package:pilipalaz/pages/setting/view.dart';
import 'package:pilipalaz/pages/setting/categories.dart';
import 'package:pilipalaz/utils/storage.dart';

class _TestAboutController extends AboutController {
  @override
  Future<void> getCurrentApp() async {
    currentVersion.value = '1.2.4+114519';
  }

  @override
  Future<void> getRemoteApp() async {
    isLoading.value = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  setUpAll(() async {
    await loadPreviewFonts();
    temp = await Directory.systemTemp.createTemp('pilipalaz_my');
    Hive.init(temp.path);
    Hive.registerAdapter(UserInfoDataAdapter());
    GStorage.setting = await Hive.openBox('setting');
    GStorage.userInfo = await Hive.openBox('user');
    GStorage.localCache = await Hive.openBox('local');
  });
  bool messagesRead = false;
  final requested = <String>[];
  bool laterEmpty = false;
  setUp(() async {
    messagesRead = false;
    laterEmpty = false;
    requested.clear();
    await GStorage.setting.clear();
    await GStorage.userInfo.clear();
    Request();
    Request.dio.interceptors.clear();
    Request.dio.interceptors
        .add(dio.InterceptorsWrapper(onRequest: (options, handler) {
      final mid = GStorage.userInfo.get('userInfoCache')?.mid;
      requested.add(options.path);
      final responses = {
        Api.seeYouLater: {
          'count': laterEmpty ? 0 : 2,
          'list': [
            if (!laterEmpty) ...[
              {
                'aid': 170001,
                'bvid': 'BV17x411w7KC',
                'cid': 123,
                'title': '稍后再看的视频',
                'pic': 'https://example.test/cover.jpg',
                'duration': 365,
                'owner': {'mid': 7, 'name': '视频作者'},
                'stat': {'view': 12345, 'danmaku': 76},
              },
              {'aid': 2, 'state': -100, 'title': '已失效视频'},
            ],
          ],
        },
        Api.userInfo: {
          'mid': mid,
          'uname': '测试用户',
          'level_info': {
            'current_level': 6,
            'current_exp': 30000,
            'next_exp': '--'
          },
          'money': 12.5
        },
        Api.userStatOwner: {'following': 2, 'follower': 3, 'dynamic_count': 4},
        Api.msgFeedUnread: messagesRead
            ? <String, dynamic>{}
            : {'at': 2, 'like': 96, 'reply': 1, 'sys_msg': 1},
        Api.privateUnread: {
          'follow_unread': messagesRead ? 0 : 2,
          'unfollow_unread': messagesRead ? 0 : 1
        },
        Api.userFavFolderDetail: {
          'has_more': false,
          'medias': [
            if (options.queryParameters['type'] == 1 &&
                options.queryParameters['media_id'] == 1 &&
                options.queryParameters['keyword'] == '默认')
              {
                'id': 170001,
                'title': '只在默认收藏夹',
                'cover': 'https://example.test/video.jpg',
                'page': 1,
                'bvid': 'BV17x411w7KC',
                'ugc': {'first_cid': 123}
              }
          ]
        },
      };
      handler.resolve(dio.Response(
          requestOptions: options,
          data: {'code': 0, 'data': responses[options.path] ?? {}}));
    }));
  });
  tearDown(() async {
    await Get.deleteAll(force: true);
    Get.reset();
  });
  tearDownAll(() async {
    await Hive.close();
    await temp.delete(recursive: true);
  });
  Future<void> login(int? id) => GStorage.userInfo
      .put('userInfoCache', id == null ? null : UserInfoData(mid: id));
  Map<String, dynamic> folderResponse(int page) => {
        'status': true,
        'data': FavFolderData(hasMore: page < 3, list: [
          for (int i = (page - 1) * 10; i < (page == 3 ? 23 : page * 10); i++)
            FavFolderItemData(id: i + 1, title: '收藏夹 ${i + 1}')
        ])
      };
  Map<String, dynamic> videos(int page) => {
        'status': true,
        'data': FavDetailData(hasMore: page < 2, medias: [
          for (int i = 0; i < 20; i++)
            FavDetailItemData(id: page * 100 + i, title: '收藏视频 $page-$i')
        ])
      };

  test('all folder pages load; video pages are lazy and isolated', () async {
    await login(1);
    final folderPages = <int>[];
    final videoCalls = <String>[];
    final controller = Get.put(FavController(
      folderRequest: ({required pn, required ps, required mid}) async {
        folderPages.add(pn);
        return folderResponse(pn);
      },
      favoriteRequest: ({required mediaId, required pn, required ps}) async {
        expect(ps, 20);
        videoCalls.add('$mediaId/$pn');
        return videos(pn);
      },
    ));
    await controller.ensureLoaded();
    expect(folderPages, [1, 2, 3]);
    expect(controller.folders.length, 23);
    expect(videoCalls, ['1/1']);
    await controller.loadVideos(1);
    expect(controller.current!.videos.length, 40);
    expect(controller.current!.hasMore, isFalse);
    controller.current!.scrollOffset = 321;
    controller.selectFolder(2);
    await Future<void>.delayed(Duration.zero);
    expect(controller.current!.videos.length, 20);
    controller.selectFolder(1);
    expect(controller.current!.scrollOffset, 321);
    expect(controller.current!.videos.length, 40);
    await controller.ensureLoaded();
    expect(folderPages, [1, 2, 3]);
  });

  test('failed page retries the same page and duplicate requests are ignored',
      () async {
    await login(1);
    int calls = 0;
    final pending = Completer<dynamic>();
    final controller = Get.put(FavController(
      folderRequest: ({required pn, required ps, required mid}) async => {
        'status': true,
        'data': FavFolderData(list: [FavFolderItemData(id: 1)], hasMore: false)
      },
      favoriteRequest: ({required mediaId, required pn, required ps}) async {
        calls++;
        expect(pn, 1);
        if (calls == 1) return {'status': false};
        return await pending.future;
      },
    ));
    await controller.ensureLoaded();
    expect(controller.current!.error, isNotNull);
    final retry = controller.loadVideos(1);
    await controller.loadVideos(1);
    expect(calls, 2);
    pending.complete(videos(1));
    await retry;
    expect(controller.current!.error, isNull);
    expect(controller.current!.nextPage, 2);
  });

  test('logout discards late video responses and clears cached data', () async {
    await login(1);
    final pending = Completer<dynamic>();
    final controller = Get.put(FavController(
      folderRequest: ({required pn, required ps, required mid}) async => {
        'status': true,
        'data': FavFolderData(list: [FavFolderItemData(id: 1)], hasMore: false)
      },
      favoriteRequest: ({required mediaId, required pn, required ps}) =>
          pending.future,
    ));
    final loading = controller.ensureLoaded();
    await Future<void>.delayed(Duration.zero);
    await login(null);
    controller.syncAccount();
    pending.complete(videos(1));
    await loading;
    expect(controller.folders, isEmpty);
    expect(controller.folderStates, isEmpty);
    expect(controller.loggedIn, isFalse);
  });

  test('watch later clears empty results, ignores stale accounts and retries',
      () async {
    await login(1);
    final pending = Completer<dynamic>();
    int calls = 0;
    final controller = LaterController(request: () async {
      calls++;
      if (calls == 1) return pending.future;
      if (calls == 3) return {'status': false};
      return {
        'status': true,
        'data': {
          'list': [if (calls == 2) HotVideoItemModel(aid: 2)]
        }
      };
    });
    addTearDown(controller.dispose);
    final old = controller.load();
    await login(2);
    await Future<void>.delayed(Duration.zero);
    expect(controller.videos.single.aid, 2);
    pending.complete({
      'status': true,
      'data': {
        'list': [HotVideoItemModel(aid: 1)]
      }
    });
    await old;
    expect(controller.videos.single.aid, 2);
    await controller.load();
    expect(controller.failed, isTrue);
    expect(controller.videos.single.aid, 2);
    await controller.load();
    expect(controller.failed, isFalse);
    expect(controller.videos, isEmpty);
    await login(null);
    await Future<void>.delayed(Duration.zero);
    expect(controller.loggedIn, isFalse);
    expect(calls, 4);
  });

  testWidgets('old hidden configuration cannot hide the category menu',
      (tester) async {
    late DynamicsController controller;
    await tester.runAsync(() async {
      await GStorage.setting.putAll({
        SettingBoxKey.dynamicTabs: <String>[],
        SettingBoxKey.defaultDynamicTab: 'up',
        SettingBoxKey.showDynamicUpList: false,
      });
      controller = Get.put(DynamicsController());
    });
    expect(controller.visibleTabs, ['all', 'video', 'pgc', 'article']);
    expect(controller.currentTab, 'all');
    expect(controller.showUpPanel, isFalse);
  });

  testWidgets('category title and menu remain present and switch content',
      (tester) async {
    Request();
    Request.dio.interceptors.clear();
    Request.dio.interceptors
        .add(dio.InterceptorsWrapper(onRequest: (options, handler) {
      handler.resolve(dio.Response(requestOptions: options, data: {
        'code': 0,
        'data': {'items': [], 'offset': ''}
      }));
    }));
    late DynamicsController controller;
    await tester.runAsync(() async {
      await GStorage.setting.putAll({
        SettingBoxKey.dynamicTabs: <String>[],
        SettingBoxKey.defaultDynamicTab: 'video'
      });
      controller = Get.put(DynamicsController());
    });
    await tester.pumpWidget(const GetMaterialApp(home: DynamicsPage()));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.byType(TabBar), findsNothing);
    expect(find.text('投稿'), findsOneWidget);
    controller.animateToTop();
    await tester.pumpAndSettle();
    expect(find.byType(TabBar), findsNothing);
    expect(find.text('投稿'), findsOneWidget);
    await tester.runAsync(() => tester.tap(find.byTooltip('切换动态类型')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('动态'));
    });
    await tester.pumpAndSettle();
    expect(controller.currentTab, 'all');
    expect(find.text('动态'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('horizontal UP list filters current type and fits large text',
      (tester) async {
    final requests = <Map<String, dynamic>>[];
    Request();
    Request.dio.interceptors.clear();
    Request.dio.interceptors
        .add(dio.InterceptorsWrapper(onRequest: (options, handler) {
      if (options.path == Api.followDynamic) {
        requests.add(Map.of(options.queryParameters));
      }
      handler.resolve(dio.Response(requestOptions: options, data: {
        'code': 0,
        'data': options.path == Api.followUp
            ? {
                'up_list': List.generate(20,
                    (i) => {'mid': i + 7, 'uname': '作者${i + 1}', 'face': ''}),
              }
            : {'items': [], 'offset': ''},
      }));
    }));
    late DynamicsController controller;
    await tester.runAsync(() async {
      await login(1);
      await GStorage.setting.put(SettingBoxKey.defaultDynamicTab, 'video');
      controller = Get.put(DynamicsController());
    });
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Widget page(double scale, Brightness brightness) => GetMaterialApp(
          theme: ThemeData(brightness: brightness),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!),
          home: RepaintBoundary(key: key, child: const DynamicsPage()),
        );
    await tester.pumpWidget(page(1, Brightness.light));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
    expect(tester.widget<ListView>(find.byType(ListView)).scrollDirection,
        Axis.horizontal);
    expect(tester.getTopLeft(find.text('投稿')).dy,
        lessThan(tester.getTopLeft(find.text('作者1')).dy));
    await tester.runAsync(() async {
      await tester.tap(find.text('作者1'));
      await Future<void>.delayed(const Duration(milliseconds: 30));
    });
    await tester.pump();
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
    expect(controller.currentTab, 'video');
    expect(controller.mid.value, 7);
    expect(requests.last['type'], 'video');
    expect(requests.last['host_mid'], 7);
    await screenshot(tester, key, 'dynamic-portrait');
    await tester.binding.setSurfaceSize(const Size(320, 640));
    await tester.pumpWidget(page(2, Brightness.dark));
    await tester.pumpAndSettle();
    await screenshot(tester, key, 'dynamic-large-text');
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(const Size(844, 390));
    await tester.pumpWidget(page(1, Brightness.light));
    await tester.pumpAndSettle();
    await screenshot(tester, key, 'dynamic-landscape');
    controller.setShowUpList(false);
    await tester.pump();
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
    expect(find.byType(ListView), findsNothing);
    expect(controller.mid.value, -1);
    expect(find.text('投稿'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('favorite video tap opens player with its identifiers',
      (tester) async {
    final video = FavDetailItemData(
        id: 170001,
        title: '点击播放测试',
        pic: 'https://example.test/cover.jpg',
        bvid: 'BV17x411w7KC',
        cid: 123,
        page: 1);
    await tester.pumpWidget(GetMaterialApp(
        home: Scaffold(
            body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                    height: 120,
                    width: 390,
                    child:
                        FavVideoCardH(videoItem: video, callFn: () async {})))),
        getPages: [
          GetPage(name: '/video', page: () => const Scaffold(body: Text('播放器')))
        ]));
    await tester.tap(find.text('点击播放测试'));
    await tester.pumpAndSettle();
    expect(find.text('播放器'), findsOneWidget);
    expect(Get.parameters['bvid'], 'BV17x411w7KC');
    expect(Get.parameters['cid'], '123');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'My shows watch later and opens favorites with retained tab and search',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late FavController controller;
    int folderRequests = 0;
    await tester.runAsync(() async {
      await login(1);
      controller = Get.put(FavController(
        folderRequest: ({required pn, required ps, required mid}) async {
          folderRequests++;
          return {
            'status': true,
            'data': FavFolderData(hasMore: false, list: [
              FavFolderItemData(id: 1, title: '默认收藏夹'),
              FavFolderItemData(id: 2, title: '学习')
            ])
          };
        },
        favoriteRequest: ({required mediaId, required pn, required ps}) async =>
            {
          'status': true,
          'data': FavDetailData(hasMore: false, medias: [
            FavDetailItemData(
                id: 1,
                title: '收藏视频示例',
                duration: 186,
                pubdate: 1700000000,
                owner: Owner(name: '视频作者'),
                cntInfo: {'play': 12345, 'danmaku': 76}),
            FavDetailItemData(id: 2, title: '已失效视频')
          ])
        },
      ));
    });
    final key = GlobalKey();
    final favKey = GlobalKey();
    await tester.pumpWidget(GetMaterialApp(
        home: RepaintBoundary(key: key, child: const MediaPage()),
        getPages: [
          GetPage(
              name: '/fav',
              page: () => RepaintBoundary(key: favKey, child: const FavPage())),
          GetPage(name: '/favSearch', page: () => const FavSearchPage()),
          for (final name in ['follow', 'fan', 'member'])
            GetPage(
                name: '/$name', page: () => Scaffold(body: Text('列表 $name'))),
          GetPage(
              name: '/video', page: () => const Scaffold(body: Text('播放器'))),
          GetPage(
              name: '/whisper', page: () => const Scaffold(body: Text('消息页'))),
        ]));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('观看记录')).dy,
        tester.getTopLeft(find.text('我的订阅')).dy);
    expect(tester.getTopLeft(find.text('我的收藏')).dy,
        tester.getTopLeft(find.text('消息通知')).dy);
    expect(folderRequests, 0);
    expect(find.byType(FavVideoCardH), findsNothing);
    expect(find.byType(VideoCardH), findsOneWidget);
    expect(find.text('稍后再看 (2)'), findsOneWidget);
    expect(find.text('视频暂不可用'), findsOneWidget);
    expect(requested.where((path) => path == Api.seeYouLater), hasLength(1));
    await tester.tap(find.text('稍后再看的视频'));
    await tester.pumpAndSettle();
    expect(find.text('播放器'), findsOneWidget);
    expect(Get.parameters['cid'], '123');
    Get.back();
    await tester.pumpAndSettle();
    await tester.longPress(find.text('稍后再看的视频'));
    await tester.pumpAndSettle();
    expect(find.text('确认移除'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('稍后再看操作'));
    await tester.pumpAndSettle();
    expect(find.text('移除已看'), findsOneWidget);
    await tester.tap(find.text('一键清空'));
    await tester.pumpAndSettle();
    expect(find.text('确认清空'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('管理'), findsNothing);
    expect(find.text('我的'), findsNothing);
    expect(find.bySemanticsLabel('PiliPalaZ'), findsNothing);
    expect(find.text('测试用户'), findsOneWidget);
    expect(find.textContaining('已满级'), findsOneWidget);
    expect(find.text('99+'), findsOneWidget);
    expect(Get.find<MediaController>().unreadCount(true), 7);
    await tester.tap(find.text('测试用户'));
    await tester.pumpAndSettle();
    expect(find.byType(MediaPage), findsOneWidget);
    for (final entry in {'关注': 'follow', '粉丝': 'fan', '动态': 'member'}.entries) {
      await tester.tap(find.text(entry.key));
      await tester.pumpAndSettle();
      expect(find.text('列表 ${entry.value}'), findsOneWidget);
      expect(Get.parameters['mid'], '1');
      Get.back();
      await tester.pumpAndSettle();
    }
    await tester.runAsync(
        () => GStorage.setting.put(SettingBoxKey.dynamicBadgeMode, 0));
    await tester.pumpAndSettle();
    expect(find.text('99+'), findsOneWidget);
    for (final mode in [1, 0, 2]) {
      await tester.runAsync(
          () => GStorage.setting.put(SettingBoxKey.messageBadgeMode, mode));
      await tester.pumpAndSettle();
      final badge = tester.widget<Badge>(find.byType(Badge));
      expect(badge.isLabelVisible, mode != 0);
      expect(badge.label != null, mode == 2);
    }
    await tester.tap(find.text('消息通知'));
    await tester.pumpAndSettle();
    expect(find.text('消息页'), findsOneWidget);
    messagesRead = true;
    Get.back();
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    await screenshot(tester, key, 'my-light');
    await tester.tap(find.text('我的收藏'));
    await tester.pumpAndSettle();
    expect(folderRequests, 1);
    expect(find.text('收藏视频示例'), findsOneWidget);
    expect(find.byType(FavVideoCardH), findsWidgets);
    await screenshot(tester, favKey, 'favorites');
    await tester.tap(find.byKey(const ValueKey('folder-2')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(controller.selectedFolderId, 2);
    await tester.tap(find.byTooltip('搜索全部收藏夹'));
    await tester.pumpAndSettle();
    expect(Get.parameters['searchType'], '1');
    expect(Get.parameters['mediaId'], '1');
    await tester.enterText(find.byType(TextField), '默认');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('只在默认收藏夹'));
    await tester.pumpAndSettle();
    expect(find.text('播放器'), findsOneWidget);
    Get.back();
    await tester.pumpAndSettle();
    Get.back();
    await tester.pumpAndSettle();
    expect(controller.selectedFolderId, 2);
    Get.back();
    await tester.pumpAndSettle();
    expect(find.text('稍后再看的视频'), findsOneWidget);
    laterEmpty = true;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 420));
    await tester.pumpAndSettle();
    expect(find.text('稍后再看的视频'), findsNothing);
    expect(find.text('稍后再看里还没有视频'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'global favorite search discards late replies and retries the same page',
      (tester) async {
    await tester.runAsync(() => login(1));
    final oldReply = Completer<void>();
    final requests = <String>[];
    bool fail = true;
    Request.dio.interceptors.clear();
    Request.dio.interceptors
        .add(dio.InterceptorsWrapper(onRequest: (options, handler) async {
      if (options.path != Api.userFavFolderDetail) {
        handler
            .resolve(dio.Response(requestOptions: options, data: {'code': -1}));
        return;
      }
      final args = options.queryParameters;
      final query = args['keyword'];
      final page = args['pn'];
      requests.add('$query/$page');
      expect(args['type'], 1);
      expect(args['media_id'], 42);
      expect(args['ps'], 20);
      if (query == 'old') await oldReply.future;
      final code = (page == 2 && fail) ? -1 : 0;
      handler.resolve(dio.Response(requestOptions: options, data: {
        'code': code,
        'data': {
          'has_more': page == 1,
          'medias': [
            {'id': page, 'title': '$query result $page'}
          ]
        }
      }));
    }));
    await tester.pumpWidget(GetMaterialApp(home: const Scaffold(), getPages: [
      GetPage(name: '/favSearch', page: () => const FavSearchPage())
    ]));
    Get.toNamed('/favSearch', parameters: {'searchType': '1', 'mediaId': '42'});
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.enterText(field, 'old');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.enterText(field, 'new');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    oldReply.complete();
    await tester.pumpAndSettle();
    expect(find.text('old result 1'), findsNothing);
    expect(find.text('new result 1'), findsOneWidget);
    await tester.tap(find.text('加载更多'));
    await tester.pumpAndSettle();
    fail = false;
    await tester.tap(find.text('加载失败，点击重试'));
    await tester.pumpAndSettle();
    expect(find.text('new result 2'), findsOneWidget);
    expect(requests, ['old/1', 'new/1', 'new/2', 'new/2']);
    await tester.runAsync(() => login(2));
    await tester.pumpAndSettle();
    expect(find.text('new result 1'), findsNothing);
    expect(find.textContaining('账号已切换'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'watch later fits narrow large text and landscape, resets on logout',
      (tester) async {
    await tester.runAsync(() => login(1));
    final key = GlobalKey();
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Widget page(double scale) => GetMaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: RepaintBoundary(key: key, child: const MediaPage()),
        );
    await tester.binding.setSurfaceSize(const Size(320, 640));
    await tester.pumpWidget(page(2));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await screenshot(tester, key, 'later-dark-large');
    expect(
        tester.getSize(find.text('稍后再看的视频')).height, greaterThanOrEqualTo(78));
    expect(find.text('稍后再看的视频'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(const Size(844, 390));
    await tester.pumpWidget(page(1));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await screenshot(tester, key, 'later-landscape');
    expect(tester.takeException(), isNull);
    await tester.runAsync(() => login(null));
    await tester.pumpAndSettle();
    expect(find.text('稍后再看的视频'), findsNothing);
    expect(find.text('登录'), findsOneWidget);
    expect(find.text('99+'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'later actions send the intended requests and stop listening on disposal',
      (tester) async {
    await tester.runAsync(() => login(1));
    Request.cookieManager = CookieManager(CookieJar());
    final edits = <dio.RequestOptions>[];
    Request.dio.interceptors.insert(0,
        dio.InterceptorsWrapper(onRequest: (options, handler) {
      if (options.method == 'POST') edits.add(options);
      handler.next(options);
    }));
    await tester.pumpWidget(GetMaterialApp(
        builder: (_, child) => FlutterSmartDialog(child: child!),
        home: const LaterPage()));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('稍后再看的视频'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认移除'));
    await tester.pumpAndSettle();
    expect(edits.single.path, Api.toViewDel);
    expect(edits.single.queryParameters['aid'], 170001);
    expect(edits.single.queryParameters.containsKey('viewed'), isFalse);
    expect(find.text('稍后再看的视频'), findsNothing);
    EventBus().emit(EventName.laterAdded);
    await tester.pumpAndSettle();
    expect(find.text('稍后再看的视频'), findsOneWidget);
    for (final action in ['移除已看', '一键清空']) {
      await tester.tap(find.byTooltip('稍后再看操作'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      await tester.tap(find.text(action == '移除已看' ? '确认移除' : '确认清空'));
      await tester.pumpAndSettle();
    }
    expect(edits.length, 3);
    expect(edits[1].path, Api.toViewDel);
    expect(edits[1].queryParameters['viewed'], true);
    expect(edits[1].queryParameters.containsKey('aid'), isFalse);
    expect(edits.last.path, Api.toViewClear);
    expect(find.text('稍后再看里还没有视频'), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    expect(EventBus().getSubscriberCount(EventName.laterAdded), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('favorites retain scroll position and fit large type',
      (tester) async {
    await tester.runAsync(() => login(1));
    final controller = Get.put(FavController(
      folderRequest: ({required pn, required ps, required mid}) async =>
          folderResponse(pn),
      favoriteRequest: ({required mediaId, required pn, required ps}) async =>
          videos(pn),
    ));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final key = GlobalKey();
    await tester.pumpWidget(GetMaterialApp(
      theme: ThemeData.dark(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: RepaintBoundary(key: key, child: const FavPage()),
    ));
    await tester.pumpAndSettle();
    await screenshot(tester, key, 'favorites-large');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    final position = controller.scrollController.offset;
    expect(position, greaterThan(200));
    await tester.tap(find.byKey(const ValueKey('folder-2')));
    await tester.pumpAndSettle();
    expect(controller.scrollController.offset, 0);
    await tester.tap(find.byKey(const ValueKey('folder-1')));
    await tester.pumpAndSettle();
    expect(controller.scrollController.offset, closeTo(position, 1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('narrow dark My page supports large type without overflow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final key = GlobalKey();
    await tester.pumpWidget(GetMaterialApp(
        theme: ThemeData.dark(),
        getPages: [
          GetPage(
              name: '/loginPage',
              page: () => const Scaffold(body: Text('账号登录')))
        ],
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!),
        home: RepaintBoundary(key: key, child: const MediaPage())));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('登录'), findsOneWidget);
    await screenshot(tester, key, 'my-dark-large');
    expect(requested, isNot(contains(Api.seeYouLater)));
    await tester.ensureVisible(find.text('我的收藏'));
    await tester.tap(find.text('我的收藏'));
    await tester.pumpAndSettle();
    expect(find.text('账号登录'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'settings restore icons and home category contains direct controls',
      (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(GetMaterialApp(
        home: RepaintBoundary(key: key, child: const SettingPage())));
    expect(find.byType(ListTile), findsNWidgets(5));
    expect(find.byType(Icon), findsNWidgets(5));
    await tester.pumpAndSettle();
    await screenshot(tester, key, 'settings');
    await tester.pumpWidget(
        const GetMaterialApp(home: SettingsCategoryPage(category: 'home')));
    await tester.pumpAndSettle();
    expect(find.text('纯净首页'), findsOneWidget);
    expect(find.text('首页推荐类型'), findsOneWidget);
    expect(find.text('推荐'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('general settings directly contain former About information',
      (tester) async {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => temp.path);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Get.put<AboutController>(_TestAboutController());
    await tester.pumpWidget(
        const GetMaterialApp(home: SettingsCategoryPage(category: 'general')));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('当前版本'), 400);
    expect(find.text('1.2.4+114519'), findsOneWidget);
    expect(find.text('关于'), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(find.text('最新版本'), findsOneWidget);
    expect(find.text('开源仓库⭐'), findsOneWidget);
    expect(find.text('错误日志'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
