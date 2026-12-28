import 'dart:convert';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:hive/hive.dart';
import '../models/bangumi/info.dart';
import '../models/common/search_type.dart';
import '../models/search/hot.dart';
import '../models/search/result.dart';
import '../models/search/suggest.dart';
import '../utils/storage.dart';
import '../utils/wbi_sign.dart';
import 'index.dart';

class SearchHttp {
  static Box onlineCache = GStorage.onlineCache;
  static Future hotSearchList() async {
    var res = await Request().get(Api.hotSearchList);
    if (res.data is String) {
      Map<String, dynamic> resultMap = json.decode(res.data);
      if (resultMap['code'] == 0) {
        return {
          'status': true,
          'data': HotSearchModel.fromJson(resultMap),
        };
      }
    } else if (res.data is Map<String, dynamic> && res.data['code'] == 0) {
      return {
        'status': true,
        'data': HotSearchModel.fromJson(res.data),
      };
    }

    return {
      'status': false,
      'data': [],
      'msg': '请求错误 🙅',
    };
  }

  // 获取搜索建议
  static Future<List<SearchSuggestItem>> searchSuggest(
      {required String term}) async {
    final response = await Request().get(Api.searchSuggest,
        data: {'term': term, 'main_ver': 'v1', 'highlight': term});
    final data =
        response.data is String ? jsonDecode(response.data) : response.data;
    if (data is! Map || data['code'] != 0) return const [];
    return SearchSuggestItem.fromResult(data['result']);
  }

  // 分类搜索
  static Future<Map<String, dynamic>> searchByType({
    required SearchType searchType,
    required String keyword,
    required int page,
    String? order,
    int? duration,
  }) async {
    Map<String, dynamic> failure(String message) =>
        {'status': false, 'msg': message};

    final params = await WbiSign().makSign({
      'search_type': searchType.type,
      'keyword': keyword,
      'page': page,
      if (order != null) 'order': order,
      if (duration != null) 'duration': duration,
    });
    final response = await Request().get(Api.searchByType, data: params);
    final body = response.data;
    if (body is! Map) return failure('搜索请求失败，请稍后重试');
    final data = body['data'];
    // A verification challenge may arrive with code 0 and no search fields.
    if (body['code'] == -352 || (data is Map && data['v_voucher'] != null)) {
      return failure('搜索需要安全验证，请检查登录状态或稍后重试');
    }
    if (body['code'] != 0) {
      final message = body['message'];
      return failure(
          message is String && message.isNotEmpty ? message : '搜索请求失败，请稍后重试');
    }
    if (data is! Map<String, dynamic>) return failure('搜索数据异常，请稍后重试');
    if (data['numPages'] == 0) return failure('没有相关数据');
    final items = data['result'];
    if (items is! List) return failure('搜索数据异常，请稍后重试');
    if (items.isEmpty) return failure('没有相关数据');

    Object results;
    switch (searchType) {
      case SearchType.video:
        final blocked = onlineCache
            .get(OnlineCacheKey.blackMidsList, defaultValue: const <int>[]);
        for (final item in items) {
          item['available'] = !blocked.contains(item['mid']);
        }
        results = SearchVideoModel.fromJson(data);
        break;
      case SearchType.live_room:
        results = SearchLiveModel.fromJson(data);
        break;
      case SearchType.bili_user:
        results = SearchUserModel.fromJson(data);
        break;
      case SearchType.media_bangumi:
        results = SearchMBangumiModel.fromJson(data);
        break;
      case SearchType.article:
        results = SearchArticleModel.fromJson(data);
        break;
    }
    final pages = data['numPages'];
    return {
      'status': true,
      'data': results,
      'hasMore': pages is! int || page < pages
    };
  }

  static Future<int> ab2c({int? aid, String? bvid}) async {
    Map<String, dynamic> data = {};
    if (aid != null) {
      data['aid'] = aid;
    } else if (bvid != null) {
      data['bvid'] = bvid;
    }
    final dynamic res =
        await Request().get(Api.ab2c, data: <String, dynamic>{...data});
    if (res.data['code'] == 0) {
      return res.data['data'].first['cid'];
    } else {
      SmartDialog.showToast("ab2c error: ${res.data['message']}");
      return -1;
    }
  }

  static Future<Map<String, dynamic>> bangumiInfo(
      {int? seasonId, int? epId}) async {
    final Map<String, dynamic> data = {};
    if (seasonId != null) {
      data['season_id'] = seasonId;
    } else if (epId != null) {
      data['ep_id'] = epId;
    }
    final dynamic res =
        await Request().get(Api.bangumiInfo, data: <String, dynamic>{...data});
    if (res.data['code'] == 0) {
      return {
        'status': true,
        'data': BangumiInfoModel.fromJson(res.data['result']),
      };
    } else {
      return {
        'status': false,
        'data': [],
        'msg': res.data['message'],
      };
    }
  }
}
