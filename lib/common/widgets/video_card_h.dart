import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import '../../http/search.dart';
import '../../utils/grid.dart';
import '../../utils/utils.dart';
import '../constants.dart';
import 'badge.dart';
import 'my_dialog.dart';
import 'network_img_layer.dart';
import 'overlay_pop.dart';
import 'stat/danmu.dart';
import 'stat/view.dart';
import 'video_popup_menu.dart';

// 视频卡片 - 水平布局
class VideoCardH extends StatelessWidget {
  const VideoCardH({
    super.key,
    required this.videoItem,
    this.longPress,
    this.source = 'normal',
    this.showOwner = true,
    this.showView = true,
    this.showDanmaku = true,
    this.showPubdate = false,
  });
  // ignore: prefer_typing_uninitialized_variables
  final videoItem;
  final Function()? longPress;
  final String source;
  final bool showOwner;
  final bool showView;
  final bool showDanmaku;
  final bool showPubdate;

  @override
  Widget build(BuildContext context) {
    final int aid = videoItem.aid;
    final String bvid = videoItem.bvid;
    String type = 'video';
    try {
      type = videoItem.type;
    } catch (_) {}
    List<VideoCustomAction> actions =
        VideoCustomActions(videoItem, context).actions;
    final String heroTag = Utils.makeHeroTag(aid);
    return Stack(children: [
      Semantics(
          label: Utils.videoItemSemantics(videoItem),
          excludeSemantics: true,
          customSemanticsActions: <CustomSemanticsAction, void Function()>{
            for (var item in actions)
              CustomSemanticsAction(label: item.title): item.onTap!,
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPress: longPress,
            onTap: () async {
              if (type == 'ketang') {
                SmartDialog.showToast('课堂视频暂不支持播放');
                return;
              }
              try {
                final int cid = videoItem.cid ??
                    await SearchHttp.ab2c(aid: aid, bvid: bvid);
                Get.toNamed('/video?bvid=$bvid&cid=$cid',
                    arguments: {'videoItem': videoItem, 'heroTag': heroTag});
              } catch (err) {
                SmartDialog.showToast(err.toString());
              }
            },
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints boxConstraints) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ConstrainedBox(
                        constraints: BoxConstraints(
                            maxWidth: source == 'later'
                                ? boxConstraints.maxWidth *
                                    Grid.horizontalCoverFraction
                                : double.infinity),
                        child: AspectRatio(
                          aspectRatio: StyleString.aspectRatio,
                          child: LayoutBuilder(
                            builder: (BuildContext context,
                                BoxConstraints boxConstraints) {
                              final double maxWidth = boxConstraints.maxWidth;
                              final double maxHeight = boxConstraints.maxHeight;
                              // print('heroTagH: $heroTag');
                              return Stack(
                                children: [
                                  GestureDetector(
                                    onLongPress: () {
                                      // 弹窗显示封面
                                      MyDialog.show(context,
                                          OverlayPop(videoItem: videoItem));
                                    },
                                    behavior: HitTestBehavior.translucent,
                                    child: Hero(
                                      tag: heroTag,
                                      child: NetworkImgLayer(
                                        src: videoItem.pic as String,
                                        width: maxWidth,
                                        height: maxHeight,
                                      ),
                                    ),
                                  ),
                                  if (videoItem.duration != null &&
                                      videoItem.duration != 0)
                                    PBadge(
                                      text:
                                          Utils.timeFormat(videoItem.duration!),
                                      right: 6.0,
                                      bottom: 6.0,
                                      type: 'gray',
                                    ),
                                  if (type != 'video')
                                    PBadge(
                                      text: type,
                                      left: 6.0,
                                      bottom: 6.0,
                                      type: 'primary',
                                    ),
                                ],
                              );
                            },
                          ),
                        )),
                    VideoContent(
                      videoItem: videoItem,
                      source: source,
                      showOwner: showOwner,
                      showView: showView,
                      showDanmaku: showDanmaku,
                      showPubdate: showPubdate,
                    )
                  ],
                );
              },
            ),
          )),
      if (source == 'normal')
        Positioned(
          bottom: 0,
          right: 10,
          child: VideoPopupMenu(size: 29, iconSize: 17, actions: actions),
        ),
    ]);
  }
}

class VideoContent extends StatelessWidget {
  // ignore: prefer_typing_uninitialized_variables
  final videoItem;
  final String source;
  final bool showOwner;
  final bool showView;
  final bool showDanmaku;
  final bool showPubdate;

  const VideoContent({
    super.key,
    required this.videoItem,
    this.source = 'normal',
    this.showOwner = true,
    this.showView = true,
    this.showDanmaku = true,
    this.showPubdate = false,
  });

  @override
  Widget build(BuildContext context) {
    String pubdate = showPubdate
        ? Utils.dateFormat(videoItem.pubdate!, formatType: 'day')
        : '';
    if (pubdate != '') pubdate += ' ';
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 6, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (videoItem.title is String) ...[
              Expanded(
                child: Text(
                  videoItem.title as String,
                  textAlign: TextAlign.start,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: Theme.of(context).textTheme.bodyMedium!.fontSize,
                    height: 1.42,
                    letterSpacing: 0.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ] else ...[
              Expanded(
                child: RichText(
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                  text: TextSpan(
                    children: [
                      for (final i in videoItem.title) ...[
                        TextSpan(
                          text: i['text'] as String,
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: Theme.of(context)
                                .textTheme
                                .bodyMedium!
                                .fontSize,
                            letterSpacing: 0.3,
                            color: i['type'] == 'em'
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ]
                    ],
                  ),
                ),
              ),
            ],
            if (showOwner || showPubdate)
              Expanded(
                flex: 0,
                child: Text(
                  "$pubdate ${showOwner ? videoItem.owner.name : ''}",
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: Theme.of(context).textTheme.labelSmall!.fontSize,
                    height: 1,
                    color: Theme.of(context).colorScheme.outline,
                    overflow: TextOverflow.clip,
                  ),
                ),
              ),
            if (showView || showDanmaku) ...[
              const SizedBox(height: 3),
              Padding(
                padding: EdgeInsets.only(right: source == 'normal' ? 24 : 0),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (showView) ...[
                        StatView(
                          theme: 'gray',
                          view: videoItem.stat.view as int,
                        ),
                        if (showDanmaku) const SizedBox(width: 8),
                      ],
                      if (showDanmaku)
                        StatDanMu(
                          theme: 'gray',
                          danmu: videoItem.stat.danmu as int,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
