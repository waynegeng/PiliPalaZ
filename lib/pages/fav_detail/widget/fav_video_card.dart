import '../../../utils/grid.dart';
import 'favorite_actions.dart';
import 'package:flutter/material.dart';
import 'package:pilipalaz/common/constants.dart';
import 'package:pilipalaz/common/widgets/stat/danmu.dart';
import 'package:pilipalaz/common/widgets/stat/view.dart';
import 'package:pilipalaz/utils/utils.dart';
import 'package:pilipalaz/common/widgets/network_img_layer.dart';
import '../../../common/widgets/badge.dart';

// 收藏视频卡片 - 水平布局
class FavVideoCardH extends StatelessWidget {
  final dynamic videoItem;
  final Future<void> Function()? callFn;
  final int? searchType;

  const FavVideoCardH({
    super.key,
    required this.videoItem,
    this.callFn,
    this.searchType,
  });

  @override
  Widget build(BuildContext context) {
    int id = videoItem.id ?? 0;
    final playable = id > 0 &&
        videoItem.pic?.isNotEmpty == true &&
        !['已失效视频', '视频已失效', '视频已删除'].contains(videoItem.title);
    String heroTag = Utils.makeHeroTag(id);
    return InkWell(
      onTap: playable ? () => openFavoriteVideo(videoItem, heroTag) : null,
      child: LayoutBuilder(
        builder: (context, boxConstraints) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: boxConstraints.maxWidth *
                          Grid.horizontalCoverFraction),
                  child: AspectRatio(
                    aspectRatio: StyleString.aspectRatio,
                    child: LayoutBuilder(
                      builder: (context, boxConstraints) {
                        double maxWidth = boxConstraints.maxWidth;
                        double maxHeight = boxConstraints.maxHeight;
                        return Stack(
                          children: [
                            Hero(
                              tag: heroTag,
                              child: NetworkImgLayer(
                                src: videoItem.pic ?? '',
                                width: maxWidth,
                                height: maxHeight,
                              ),
                            ),
                            if (videoItem.duration != null)
                              PBadge(
                                text: Utils.timeFormat(videoItem.duration!),
                                right: 6.0,
                                bottom: 6.0,
                                type: 'gray',
                              ),
                            if (videoItem.ogv != null) ...[
                              PBadge(
                                text: videoItem.ogv['type_name'],
                                top: 6.0,
                                right: 6.0,
                                bottom: null,
                                left: null,
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  )),
              VideoContent(
                videoItem: videoItem,
                callFn: callFn,
                searchType: searchType,
              )
            ],
          );
        },
      ),
    );
  }
}

class VideoContent extends StatelessWidget {
  final dynamic videoItem;
  final Future<void> Function()? callFn;
  final int? searchType;
  const VideoContent({
    super.key,
    required this.videoItem,
    this.callFn,
    this.searchType,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 2, 6, 0),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  videoItem.title ?? '视频暂不可用',
                  textAlign: TextAlign.start,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (videoItem.ogv != null)
                  Expanded(
                      child: Text(
                    videoItem.intro ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize:
                          Theme.of(context).textTheme.labelMedium!.fontSize,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ))
                else
                  const Spacer(),
                Padding(
                    padding: EdgeInsets.only(right: searchType == 1 ? 0 : 28),
                    child: Text(
                      "${videoItem.pubdate == null ? '' : Utils.dateFormat(videoItem.pubdate!, formatType: 'day')} ${videoItem.owner?.name ?? ''}",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize:
                              Theme.of(context).textTheme.labelMedium!.fontSize,
                          color: Theme.of(context).colorScheme.outline),
                    )),
                if (videoItem.cntInfo?['play'] != null ||
                    videoItem.cntInfo?['danmaku'] != null)
                  Padding(
                    padding: EdgeInsets.only(
                        top: 2, right: searchType == 1 ? 0 : 28),
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (videoItem.cntInfo?['play'] != null)
                              StatView(
                                theme: 'gray',
                                view: videoItem.cntInfo['play'],
                              ),
                            if (videoItem.cntInfo?['play'] != null &&
                                videoItem.cntInfo?['danmaku'] != null)
                              const SizedBox(width: 8),
                            if (videoItem.cntInfo?['danmaku'] != null)
                              StatDanMu(
                                  theme: 'gray',
                                  danmu: videoItem.cntInfo['danmaku']),
                          ],
                        )),
                  ),
              ],
            ),
            if (searchType != 1 && videoItem.id != null && callFn != null)
              Positioned(
                right: 0,
                bottom: -6,
                width: 28,
                height: 28,
                child: IconButton(
                  tooltip: '取消收藏',
                  style: ButtonStyle(
                    padding: WidgetStateProperty.all(EdgeInsets.zero),
                  ),
                  onPressed: () => confirmRemoveFavorite(context, callFn!),
                  icon: Icon(
                    Icons.clear_outlined,
                    color: Theme.of(context).colorScheme.outline,
                    size: 18,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
