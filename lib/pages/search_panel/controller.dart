import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:pilipalaz/http/search.dart';
import 'package:pilipalaz/models/common/search_type.dart';
import 'package:pilipalaz/models/search/result.dart';
import 'package:pilipalaz/utils/extension.dart';
import 'package:pilipalaz/utils/id_utils.dart';
import 'package:pilipalaz/utils/utils.dart';

class SearchPanelController extends GetxController {
  SearchPanelController({required this.keyword, required this.searchType});

  final String keyword;
  final SearchType searchType;
  final scrollController = ScrollController();
  final List resultList = [];
  String order = '';
  int duration = 0;
  String? error;
  bool loading = false;
  bool _hasMore = false;
  int _nextPage = 1;
  int _generation = 0;

  @override
  void onInit() {
    super.onInit();
    scrollController.addListener(_onScroll);
    onRefresh();
  }

  void _onScroll() {
    if (!loading && _hasMore && scrollController.position.extentAfter < 100) {
      _load(_nextPage);
    }
  }

  Future<void> onRefresh() => _load(1);

  Future<void> _load(int page) async {
    final ticket = ++_generation;
    loading = true;
    if (error != null || (page == 1 && resultList.isNotEmpty)) {
      error = null;
      update();
    }
    try {
      final result = await SearchHttp.searchByType(
        searchType: searchType,
        keyword: keyword,
        page: page,
        order: searchType == SearchType.video ? order : null,
        duration: searchType == SearchType.video ? duration : null,
      );
      if (ticket != _generation) return;
      if (result['status'] != true) {
        _failed(page, result['msg']);
        return;
      }
      final List items = result['data'].list;
      if (page == 1) resultList.clear();
      resultList.addAll(items);
      _nextPage = page + 1;
      _hasMore = result['hasMore'] == true;
      if (page == 1 && searchType == SearchType.video && items.isNotEmpty) {
        _openExactMatch(items.first, ticket);
      }
    } catch (_) {
      if (ticket == _generation) _failed(page, '搜索失败，请稍后重试');
    } finally {
      if (ticket == _generation) {
        loading = false;
        update();
      }
    }
  }

  void _failed(int page, String message) {
    if (page == 1) {
      resultList.clear();
      _hasMore = false;
      error = message;
    } else {
      SmartDialog.showToast(message);
    }
  }

  void animateToTop() {
    if (scrollController.hasClients) scrollController.animToTop();
  }

  Future<void> _openExactMatch(SearchVideoItemModel video, int ticket) async {
    final bvid = video.bvid;
    final aid = video.aid;
    if (bvid == null || aid == null) return;
    try {
      final ids = IdUtils.matchAvorBv(input: keyword);
      if (ids['BV'] != bvid && ids['AV'] != aid && keyword != '$aid') return;
      final cid = await SearchHttp.ab2c(aid: aid, bvid: bvid);
      if (ticket != _generation || cid <= 0) return;
      Get.toNamed('/video?bvid=$bvid&cid=$cid', arguments: {
        'videoItem': video,
        'heroTag': Utils.makeHeroTag(bvid),
      });
    } catch (_) {
      // Keep the normal results available when the detail lookup fails.
    }
  }

  @override
  void onClose() {
    _generation++;
    scrollController.dispose();
    super.onClose();
  }
}
