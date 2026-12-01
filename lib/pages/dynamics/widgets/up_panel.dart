import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:pilipalaz/common/widgets/network_img_layer.dart';
import 'package:pilipalaz/models/dynamics/up.dart';
import 'package:pilipalaz/models/live/item.dart';
import 'package:pilipalaz/pages/dynamics/controller.dart';
import 'package:pilipalaz/utils/feed_back.dart';
import 'package:pilipalaz/utils/storage.dart';
import 'package:pilipalaz/utils/utils.dart';

class UpPanel extends StatefulWidget {
  final FollowUpModel? upData;
  final ScrollController scrollController;
  const UpPanel(this.upData, this.scrollController, {super.key});

  @override
  State<UpPanel> createState() => _UpPanelState();
}

class _UpPanelState extends State<UpPanel> {
  int currentMid = -1;
  List<UpItem> upList = [];
  List<LiveUserItem> liveList = [];
  Box userInfoCache = GStorage.userInfo;
  var userInfo;
  bool _showLiveItems = false;
  late DynamicsController dynamicsController;

  @override
  void initState() {
    super.initState();
    userInfo = userInfoCache.get('userInfoCache');
    dynamicsController = Get.find<DynamicsController>();
  }

  @override
  Widget build(BuildContext context) {
    userInfo = userInfoCache.get('userInfoCache');
    upList = widget.upData?.upList ?? [];
    liveList = widget.upData?.liveUsers?.items ?? [];
    return Obx(() {
      currentMid = dynamicsController.mid.value;
      final items = <dynamic>[
        UpItem(face: '', uname: '全部 UP', mid: -1),
        if (userInfo != null)
          UpItem(face: userInfo.face, uname: '我', mid: userInfo.mid),
        if (_showLiveItems) ...liveList,
        ...upList,
      ];
      return ListView.builder(
        scrollDirection: Axis.horizontal,
        controller: widget.scrollController,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemExtent: 76,
        itemCount: items.length + (liveList.isEmpty ? 0 : 1),
        itemBuilder: (context, index) {
          if (index == items.length) {
            return TextButton(
                onPressed: () =>
                    setState(() => _showLiveItems = !_showLiveItems),
                child: Text(
                    '${_showLiveItems ? '收起' : '直播'}\n${liveList.length}',
                    textAlign: TextAlign.center));
          }
          return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: upItemBuild(items[index], index));
        },
      );
    });
  }

  Widget upItemBuild(data, i) {
    bool isCurrent = currentMid == data.mid || currentMid == -1;
    return InkWell(
      onTap: () {
        feedBack();
        if (data.type == 'up') {
          currentMid = data.mid;
          dynamicsController.upInfo.value = data;
          dynamicsController.onSelectUp(data.mid);
          data.hasUpdate = false;
          setState(() {});
        } else if (data.type == 'live') {
          LiveItemModel liveItem = LiveItemModel.fromJson({
            'title': data.title,
            'uname': data.uname,
            'face': data.face,
            'roomid': data.roomId,
          });
          Get.toNamed(
            '/liveRoom?roomid=${data.roomId}',
            arguments: {'liveItem': liveItem},
          );
        }
      },
      onLongPress: () {
        feedBack();
        if (data.mid == -1) {
          return;
        }
        String heroTag = Utils.makeHeroTag(data.mid);
        Get.toNamed('/member?mid=${data.mid}',
            arguments: {'face': data.face, 'heroTag': heroTag});
      },
      child: AnimatedOpacity(
        opacity: isCurrent ? 1 : 0.6,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Badge(
              smallSize: 8,
              label: data.type == 'live' ? const Text('Live') : null,
              textColor: Theme.of(context).colorScheme.onSecondaryContainer,
              alignment: data.type == 'live'
                  ? AlignmentDirectional.topCenter
                  : AlignmentDirectional.topEnd,
              padding: const EdgeInsets.only(left: 6, right: 6),
              isLabelVisible: data.type == 'live' ||
                  (data.type == 'up' && (data.hasUpdate ?? false)),
              backgroundColor: data.type == 'live'
                  ? Theme.of(context)
                      .colorScheme
                      .secondaryContainer
                      .withOpacity(0.7)
                  : Theme.of(context).colorScheme.primary,
              child: data.face != null && data.face != ''
                  ? NetworkImgLayer(
                      width: 38,
                      height: 38,
                      src: data.face,
                      type: 'avatar',
                    )
                  : const CircleAvatar(
                      radius: 19,
                      backgroundImage: AssetImage(
                        'assets/images/logo/logo_android_2.png',
                      ),
                    ),
            ),
            const SizedBox(height: 3),
            Text(
              data.uname ?? '未知 UP',
              overflow: TextOverflow.clip,
              maxLines: 2,
              softWrap: true,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: currentMid == data.mid
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.outline,
                  height: 1.1,
                  fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

class UpPanelSkeleton extends StatelessWidget {
  const UpPanelSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.onInverseSurface,
            borderRadius: BorderRadius.circular(50),
          ),
        ),
        Container(
          margin: const EdgeInsets.only(top: 6),
          width: 45,
          height: 12,
          color: Theme.of(context).colorScheme.onInverseSurface,
        ),
      ],
    );
  }
}
