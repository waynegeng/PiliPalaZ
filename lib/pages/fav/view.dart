import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../common/constants.dart';
import '../../utils/grid.dart';
import '../fav_detail/widget/fav_video_card.dart';
import 'controller.dart';

class FavPage extends StatefulWidget {
  const FavPage({super.key});

  @override
  State<FavPage> createState() => _FavPageState();
}

class _FavPageState extends State<FavPage> {
  late final FavController controller;
  bool _restoring = false;

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<FavController>()
        ? Get.find<FavController>()
        : Get.put(FavController());
    controller.scrollController.addListener(_onScroll);
    controller.ensureLoaded();
  }

  void _onScroll() {
    final scroll = controller.scrollController;
    final id = controller.selectedFolderId;
    if (_restoring || !scroll.hasClients || id == null) return;
    if (scroll.position.extentAfter < 350 &&
        controller.current?.error == null) {
      controller.loadVideos(id);
    }
  }

  void _select(int id) {
    if (id == controller.selectedFolderId) return;
    final scroll = controller.scrollController;
    _restoring = true;
    controller.selectFolder(id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _restoring = false;
      if (controller.selectedFolderId != id) return;
      if (scroll.hasClients) {
        scroll.jumpTo((controller.current?.scrollOffset ?? 0)
            .clamp(0.0, scroll.position.maxScrollExtent));
      }
    });
  }

  @override
  void dispose() {
    controller.scrollController.removeListener(_onScroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GetBuilder<FavController>(
        builder: (controller) => Scaffold(
          appBar: AppBar(
            centerTitle: false,
            titleSpacing: 0,
            title: Text('我的收藏', style: Theme.of(context).textTheme.titleMedium),
            actions: [
              IconButton(
                tooltip: '搜索全部收藏夹',
                icon: const Icon(Icons.search_outlined),
                onPressed: controller.loggedIn &&
                        (controller.foldersLoading ||
                            controller.folders.isEmpty)
                    ? null
                    : controller.openSearch,
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (controller.folders.isNotEmpty &&
                        !controller.foldersLoading)
                      _folderBar(),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: controller.queryFavFolder,
                        child: CustomScrollView(
                          controller: controller.scrollController,
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: _content(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _folderBar() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
        child: Row(children: [
          for (final folder in controller.folders)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: ValueKey('folder-${folder.id}'),
                label: Text(folder.title ?? '未命名收藏夹'),
                selected: folder.id == controller.selectedFolderId,
                onSelected: (_) => _select(folder.id!),
              ),
            ),
        ]),
      );

  List<Widget> _content(BuildContext context) {
    final state = controller.current;
    final id = controller.selectedFolderId;
    if (!controller.loggedIn) {
      return [
        _message('登录后查看收藏夹',
            action: '登录', onTap: () => Get.toNamed('/loginPage'))
      ];
    }
    if (controller.foldersLoading) return [_loading];
    return [
      if (controller.foldersError != null)
        _message(controller.foldersError!,
            action: '重试', onTap: controller.queryFavFolder)
      else if (controller.folders.isEmpty)
        _message('还没有收藏夹'),
      if (state != null && id != null) ...[
        SliverPadding(
          padding:
              const EdgeInsets.symmetric(horizontal: StyleString.safeSpace),
          sliver: SliverGrid(
            gridDelegate: Grid.horizontalVideo(context),
            delegate: SliverChildBuilderDelegate((context, index) {
              final video = state.videos[index];
              return FavVideoCardH(
                key: ValueKey('$id-${video.id}-$index'),
                videoItem: video,
                callFn: () => controller.cancelFavorite(id, video.id!),
              );
            }, childCount: state.videos.length),
          ),
        ),
        if (state.loading)
          _loading
        else if (state.error != null)
          _message(state.error!,
              action: '重试', onTap: () => controller.loadVideos(id))
        else if (state.videos.isEmpty)
          _message('这个收藏夹还没有视频')
        else if (state.hasMore)
          _message('继续向下浏览',
              action: '加载更多', onTap: () => controller.loadVideos(id))
        else
          _message('已显示全部视频'),
      ],
    ];
  }

  static const _loading = SliverToBoxAdapter(
      child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator())));

  Widget _message(String text, {String? action, VoidCallback? onTap}) =>
      SliverToBoxAdapter(
          child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(children: [
          Text(text, textAlign: TextAlign.center),
          if (action != null) TextButton(onPressed: onTap, child: Text(action)),
        ]),
      ));
}
