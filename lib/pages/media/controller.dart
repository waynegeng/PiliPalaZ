import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../http/user.dart';
import '../../http/msg.dart';
import '../../models/user/info.dart';
import '../../models/user/stat.dart';
import '../../models/msg/msgfeed_unread.dart';
import '../../utils/storage.dart';
import '../later/controller.dart';

class MediaController extends GetxController {
  final scrollController = ScrollController();
  final later = LaterController();
  StreamSubscription? _accountSubscription;
  int? get mid => profile?.mid;
  bool get loggedIn => mid != null;
  UserInfoData? profile;
  UserStat? stats;
  MsgFeedUnread? feed;
  int? privateUnread;
  int _accountRequest = 0;

  int unreadCount(bool disableLikes) =>
      (feed?.reply ?? 0) +
      (feed?.at ?? 0) +
      (disableLikes ? 0 : feed?.like ?? 0) +
      (feed?.sys_msg ?? 0) +
      (privateUnread ?? 0);

  Future<void> refreshPage() => Future.wait([later.load(), refreshAccount()]);

  Future<void> refreshAccount() async {
    final account = mid;
    if (account == null) return;
    final ticket = ++_accountRequest;
    bool current() =>
        !isClosed &&
        ticket == _accountRequest &&
        account == GStorage.userInfo.get('userInfoCache')?.mid;
    Future<void> fetch<T>(
        Future<T> Function() load, void Function(T) apply) async {
      try {
        final value = await load();
        if (current()) {
          apply(value);
          update();
        }
      } catch (error) {
        debugPrint('账号信息刷新失败: $error');
      }
    }

    await Future.wait([
      fetch(UserHttp.userInfo, (res) {
        if (res['status'] == true && res['data'].mid == account) {
          profile = res['data'];
        }
      }),
      fetch(UserHttp.userStatOwner, (res) {
        if (res['status'] == true) stats = res['data'];
      }),
      fetch(MsgHttp.msgFeedUnread, (res) {
        if (res['status'] == true) feed = MsgFeedUnread.fromJson(res['data']);
      }),
      fetch(MsgHttp.privateUnreadCount, (value) {
        if (value != null) privateUnread = value;
      }),
    ]);
  }

  Future<void> openMessages() async {
    if (mid == null) {
      await Get.toNamed('/loginPage');
      return;
    }
    await Get.toNamed('/whisper');
    if (!isClosed) await refreshAccount();
  }

  late final List list = [
    {
      'icon': Icons.history,
      'title': '观看记录',
      'onTap': () => Get.toNamed('/history'),
    },
    {
      'icon': Icons.subscriptions_outlined,
      'title': '我的订阅',
      'onTap': () => Get.toNamed('/subscription'),
    },
    {
      'icon': Icons.bookmarks_outlined,
      'title': '我的收藏',
      'onTap': () => Get.toNamed(loggedIn ? '/fav' : '/loginPage'),
    },
    {
      'icon': Icons.notifications_none,
      'title': '消息通知',
      'onTap': openMessages,
    },
  ];

  @override
  void onInit() {
    super.onInit();
    profile = GStorage.userInfo.get('userInfoCache');
    _accountSubscription = GStorage.userInfo
        .watch(key: 'userInfoCache')
        .listen((_) => syncAccount());
  }

  void syncAccount() {
    final int? next = GStorage.userInfo.get('userInfoCache')?.mid;
    if (next == mid) return;
    _accountRequest++;
    profile = GStorage.userInfo.get('userInfoCache');
    stats = null;
    feed = null;
    privateUnread = null;
    if (scrollController.hasClients) scrollController.jumpTo(0);
    update();
    if (next != null && scrollController.hasClients) refreshAccount();
  }

  @override
  void onClose() {
    _accountSubscription?.cancel();
    later.dispose();
    scrollController.dispose();
    super.onClose();
  }
}
