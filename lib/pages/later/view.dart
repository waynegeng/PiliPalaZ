import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../common/constants.dart';
import '../../common/widgets/video_card_h.dart';
import '../../models/model_hot_video_item.dart';
import '../../utils/grid.dart';
import 'controller.dart';

class LaterPage extends StatefulWidget {
  const LaterPage({super.key});

  @override
  State<LaterPage> createState() => _LaterPageState();
}

class _LaterPageState extends State<LaterPage> {
  final controller = LaterController();

  @override
  void initState() {
    super.initState();
    controller.load();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            titleSpacing: 0,
            title: ListenableBuilder(
                listenable: controller,
                builder: (_, __) => _LaterHeading(controller: controller))),
        body: SafeArea(
          top: false,
          child: RefreshIndicator(
            onRefresh: controller.load,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [LaterList(controller: controller, showHeader: false)],
            ),
          ),
        ),
      );
}

class _LaterHeading extends StatelessWidget {
  const _LaterHeading({required this.controller, this.inline = false});
  final LaterController controller;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = controller.videos.length;
    return Row(children: [
      if (inline) ...[
        Icon(Icons.watch_later_outlined, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
      ],
      Expanded(
          child: Text(count == 0 ? '稍后再看' : '稍后再看 ($count)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium)),
      if (count > 0)
        PopupMenuButton<LaterAction>(
          tooltip: '稍后再看操作',
          onSelected: (action) => controller.confirm(context, action),
          itemBuilder: (context) => const [
            PopupMenuItem(value: LaterAction.watched, child: Text('移除已看')),
            PopupMenuItem(value: LaterAction.clear, child: Text('一键清空')),
          ],
        ),
    ]);
  }
}

class LaterList extends StatelessWidget {
  const LaterList(
      {super.key, required this.controller, this.showHeader = true});
  final LaterController controller;
  final bool showHeader;

  Widget _card(BuildContext context, HotVideoItemModel item) {
    final hasId = (item.aid ?? 0) > 0;
    void remove() =>
        controller.confirm(context, LaterAction.remove, aid: item.aid);
    if (!hasId ||
        item.bvid?.isNotEmpty != true ||
        item.title?.isNotEmpty != true ||
        item.pic?.isNotEmpty != true ||
        (item.state ?? 0) < 0 ||
        item.owner == null ||
        item.stat == null) {
      return InkWell(
        onLongPress: hasId ? remove : null,
        child: Row(children: [
          const Icon(Icons.videocam_off_outlined),
          const SizedBox(width: 12),
          const Expanded(
              child:
                  Text('视频暂不可用', maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (hasId)
            IconButton(
                tooltip: '移除视频',
                onPressed: remove,
                icon: const Icon(Icons.close)),
        ]),
      );
    }
    return VideoCardH(
      videoItem: item,
      source: 'later',
      showOwner: item.owner!.name?.isNotEmpty == true,
      showView: item.stat!.view != null,
      showDanmaku: item.stat!.danmu != null,
      longPress: remove,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final videos = controller.videos;
          return SliverMainAxisGroup(slivers: [
            if (showHeader)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: _LaterHeading(controller: controller, inline: true),
                  ),
                ),
              ),
            if (controller.failed)
              SliverToBoxAdapter(
                  child: Center(
                      child: TextButton(
                          onPressed: controller.load,
                          child: const Text('加载失败，点击重试')))),
            if (videos.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                    horizontal: StyleString.safeSpace),
                sliver: SliverGrid(
                  gridDelegate: Grid.horizontalVideo(context),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _card(context, videos[index]),
                    childCount: videos.length,
                  ),
                ),
              )
            else if (!controller.failed)
              SliverToBoxAdapter(
                  child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                    child: controller.loading
                        ? const CircularProgressIndicator()
                        : controller.loggedIn
                            ? const Text('稍后再看里还没有视频')
                            : TextButton(
                                onPressed: () => Get.toNamed('/loginPage'),
                                child: const Text('登录后查看稍后再看'))),
              )),
          ]);
        },
      );
}
