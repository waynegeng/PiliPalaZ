import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import '../../http/user.dart';
import '../../models/model_hot_video_item.dart';
import '../../utils/event_bus.dart';
import '../../utils/storage.dart';

enum LaterAction { remove, watched, clear }

class LaterController extends ChangeNotifier {
  LaterController({Future<dynamic> Function()? request})
      : _request = request ?? UserHttp.seeYouLater;

  final Future<dynamic> Function() _request;
  StreamSubscription? _accountSubscription;
  int? _mid;
  int _generation = 0;
  bool _disposed = false;
  bool _editing = false;
  bool loading = false;
  bool failed = false;
  List<HotVideoItemModel> videos = [];
  bool get loggedIn => _mid != null;
  int? get _currentAccount => GStorage.userInfo.get('userInfoCache')?.mid;

  void _added(dynamic _) {
    if (hasListeners) load();
  }

  Future<void> load() async {
    if (_disposed) return;
    if (_accountSubscription == null) {
      _accountSubscription =
          GStorage.userInfo.watch(key: 'userInfoCache').listen((_) {
        if (_currentAccount != _mid) load();
      });
      EventBus().on(EventName.laterAdded, _added);
    }
    final account = _currentAccount;
    if (account != _mid) {
      _mid = account;
      videos = [];
      _editing = false;
    }
    final ticket = ++_generation;
    failed = false;
    loading = account != null;
    notifyListeners();
    if (account == null) return;
    try {
      final res = await _request();
      if (ticket != _generation || account != _currentAccount) return;
      if (res['status'] != true) throw StateError('加载失败');
      videos = List<HotVideoItemModel>.from(res['data']['list']);
    } catch (_) {
      if (ticket == _generation) failed = true;
    } finally {
      if (ticket == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> confirm(BuildContext context, LaterAction action,
      {int? aid}) async {
    final account = _mid;
    final single = action == LaterAction.remove;
    final clear = action == LaterAction.clear;
    if (_editing || account == null || (single && (aid ?? 0) <= 0)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(clear
            ? '清空稍后再看'
            : single
                ? '移除视频'
                : '移除已看'),
        content: Text(clear
            ? '确定要清空你的稍后再看列表吗？'
            : single
                ? '确定从稍后再看中移除这个视频吗？'
                : '确定移除所有已观看视频吗？此操作不可恢复。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(clear ? '确认清空' : '确认移除')),
        ],
      ),
    );
    bool current() =>
        !_disposed && account == _mid && account == _currentAccount;
    if (confirmed != true || !current() || _editing) return;
    _editing = true;
    try {
      final res = clear
          ? await UserHttp.toViewClear()
          : await UserHttp.toViewDel(aid: single ? aid : null);
      if (!current()) return;
      if (res['status'] == true) {
        if (action == LaterAction.watched) {
          await load();
        } else {
          // Invalidate any list fetched before this removal completed.
          _generation++;
          loading = false;
          if (clear) {
            videos = [];
            failed = false;
          } else {
            videos.removeWhere((video) => video.aid == aid);
          }
          notifyListeners();
        }
      }
      if (current()) SmartDialog.showToast(res['msg'] ?? '操作失败');
    } catch (_) {
      if (current()) SmartDialog.showToast('操作失败，请重试');
    } finally {
      if (current()) _editing = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _accountSubscription?.cancel();
    EventBus().off(EventName.laterAdded, _added);
    super.dispose();
  }
}
