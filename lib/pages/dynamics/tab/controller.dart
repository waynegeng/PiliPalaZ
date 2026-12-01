import 'package:pilipalaz/utils/extension.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
// import 'package:hive/hive.dart';

import '../../../http/dynamics.dart';
import '../../../models/dynamics/result.dart';
// import '../../../utils/storage.dart';

class DynamicsTabController extends GetxController {
  String offset = '';
  ScrollController scrollController = ScrollController();
  RxList<DynamicItemModel> dynamicsList = <DynamicItemModel>[].obs;
  RxBool isLoadingMore = false.obs;
  String dynamicsType = 'all';
  // Box userInfoCache = GStorage.userInfo;
  // bool userLogin = false;
  int mid = -1;
  int _requestGeneration = 0;
  bool _hasMore = true;

  Future queryFollowDynamic(String type, String dynamicsType, int? mid) async {
    final append = type == 'onLoad';
    if (append && (isLoadingMore.value || !_hasMore)) return;
    final generation = ++_requestGeneration;
    this.dynamicsType = dynamicsType;
    if (mid != null) this.mid = mid;
    if (type != 'onLoad') {
      dynamicsList.clear();
      offset = '';
      _hasMore = true;
    }
    // // 下拉刷新数据渲染时会触发onLoad
    // if (type == 'onLoad' && page == 1) {
    //   return;
    // }
    isLoadingMore.value = true;
    dynamic res;
    try {
      res = await DynamicsHttp.followDynamic(
        type: dynamicsType,
        offset: offset,
        mid: this.mid,
      );
    } catch (error) {
      res = {'status': false, 'msg': error.toString()};
    }
    if (isClosed || generation != _requestGeneration) return res;
    isLoadingMore.value = false;
    if (res['status']) {
      if (type == 'onLoad' && res['data'].items.isEmpty) {
        _hasMore = false;
        return res;
      }
      if (type == 'onLoad') {
        dynamicsList.addAll(res['data'].items);
      } else {
        dynamicsList.value = res['data'].items;
      }
      // print('dynamicsList: $dynamicsList');
      dynamicsList.refresh();
      offset = res['data'].offset;
      _hasMore = offset.isNotEmpty;
      // print("page: $page[dynamicsType]!");
    } else if (append) {
      SmartDialog.showToast('${res['msg']}，上滑重试');
    }
    return res;
  }

  // 下拉刷新
  Future onRefresh() async {
    await queryFollowDynamic('onRefresh', dynamicsType, mid);
  }

  // 上拉加载
  Future onLoad() async {
    await queryFollowDynamic('onLoad', dynamicsType, mid);
  }

  @override
  void onClose() {
    _requestGeneration++;
    scrollController.dispose();
    super.onClose();
  }

  // 返回顶部并刷新
  void animateToTop() {
    scrollController.animToTop();
  }
}
