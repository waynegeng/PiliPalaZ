import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:pilipalaz/common/skeleton/media_bangumi.dart';
import 'package:pilipalaz/common/skeleton/video_card_h.dart';
import 'package:pilipalaz/common/widgets/http_error.dart';
import 'package:pilipalaz/models/common/search_type.dart';

import '../../utils/grid.dart';
import 'controller.dart';
import 'widgets/article_panel.dart';
import 'widgets/live_panel.dart';
import 'widgets/media_bangumi_panel.dart';
import 'widgets/user_panel.dart';
import 'widgets/video_panel.dart';

class SearchPanel extends StatefulWidget {
  const SearchPanel({
    required this.keyword,
    required this.searchType,
    required this.tag,
    super.key,
  });
  final String keyword;
  final SearchType searchType;
  final String tag;

  @override
  State<SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<SearchPanel>
    with AutomaticKeepAliveClientMixin {
  late final controller = SearchPanelController(
    keyword: widget.keyword,
    searchType: widget.searchType,
  );

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return GetBuilder<SearchPanelController>(
      init: controller,
      tag: widget.tag,
      builder: (ctr) => RefreshIndicator(
        displacement: 10,
        edgeOffset: 10,
        onRefresh: ctr.onRefresh,
        child: _content(ctr),
      ),
    );
  }

  Widget _content(SearchPanelController ctr) {
    final list = ctr.resultList;
    if (list.isEmpty) {
      final placeholder = CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (ctr.loading)
            SliverGrid(
              gridDelegate: Grid.horizontalVideo(context),
              delegate: SliverChildBuilderDelegate(
                (_, __) => widget.searchType == SearchType.media_bangumi
                    ? const MediaBangumiSkeleton()
                    : const VideoCardHSkeleton(),
                childCount: 15,
              ),
            )
          else
            HttpError(errMsg: ctr.error ?? '没有相关数据', fn: ctr.onRefresh),
        ],
      );
      if (widget.searchType == SearchType.video &&
          (ctr.order.isNotEmpty || ctr.duration != 0)) {
        return SearchVideoPanel(ctr: ctr, placeholder: placeholder);
      }
      return placeholder;
    }
    switch (widget.searchType) {
      case SearchType.video:
        return SearchVideoPanel(ctr: ctr);
      case SearchType.media_bangumi:
        return searchBangumiPanel(context, ctr, list);
      case SearchType.bili_user:
        return searchUserPanel(context, ctr, list);
      case SearchType.live_room:
        return searchLivePanel(context, ctr, list);
      case SearchType.article:
        return searchArticlePanel(context, ctr, list);
    }
  }
}
