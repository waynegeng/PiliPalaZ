import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import '../main/controller.dart';
import 'controller.dart';
import 'account_header.dart';
import '../../models/common/dynamic_badge_mode.dart';
import '../../utils/storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../later/view.dart';

class MediaPage extends StatefulWidget {
  const MediaPage({super.key});
  @override
  State<MediaPage> createState() => _MediaPageState();
}

class _MediaPageState extends State<MediaPage>
    with AutomaticKeepAliveClientMixin {
  late final MediaController controller;
  @override
  bool get wantKeepAlive => true;
  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<MediaController>()
        ? Get.find<MediaController>()
        : Get.put(MediaController());
    controller.scrollController.addListener(_onScroll);
    controller.refreshPage();
  }

  void _onScroll() {
    final scroll = controller.scrollController;
    if (!scroll.hasClients) return;
    if (Get.isRegistered<MainController>()) {
      final direction = scroll.position.userScrollDirection;
      if (direction != ScrollDirection.idle) {
        Get.find<MainController>()
            .bottomBarStream
            .add(direction == ScrollDirection.forward);
      }
    }
  }

  @override
  void dispose() {
    controller.scrollController.removeListener(_onScroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return LayoutBuilder(builder: (context, viewport) {
      final theme = Theme.of(context);
      final scale = MediaQuery.textScalerOf(context);
      final available = math.min(
          1000.0, viewport.maxWidth - MediaQuery.paddingOf(context).horizontal);
      final textWidth = math.max(1.0, (available - 44) / 2 - 24);
      double buttonHeight = 88;
      for (final entry in controller.list) {
        final painter = TextPainter(
            text: TextSpan(
                text: entry['title'], style: theme.textTheme.titleMedium),
            textDirection: Directionality.of(context),
            textScaler: scale)
          ..layout(maxWidth: textWidth);
        buttonHeight = math.max(buttonHeight, painter.height + 60);
        painter.dispose();
      }
      return Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false, actions: [
          IconButton(
              tooltip: '设置',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Get.toNamed('/setting')),
          const SizedBox(width: 8),
        ]),
        body: SafeArea(
            top: false,
            child: Center(
                child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: GetBuilder<MediaController>(builder: (controller) {
                return RefreshIndicator(
                  onRefresh: controller.refreshPage,
                  child: CustomScrollView(
                    controller: controller.scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                          child: AccountHeader(controller: controller)),
                      SliverPadding(
                          padding: const EdgeInsets.all(16),
                          sliver: SliverGrid(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                    mainAxisExtent: buttonHeight),
                            delegate:
                                SliverChildBuilderDelegate((context, index) {
                              final entry = controller.list[index];
                              return Material(
                                color: theme.colorScheme.secondaryContainer
                                    .withOpacity(.5),
                                borderRadius: BorderRadius.circular(16),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                    onTap: entry['onTap'],
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            if (index == 3)
                                              _messageIcon(theme)
                                            else
                                              Icon(entry['icon'],
                                                  size: 28,
                                                  color: theme
                                                      .colorScheme.primary),
                                            const SizedBox(height: 8),
                                            Text(entry['title'],
                                                style:
                                                    theme.textTheme.titleMedium,
                                                textAlign: TextAlign.center),
                                          ]),
                                    )),
                              );
                            }, childCount: 4),
                          )),
                      LaterList(controller: controller.later),
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                  ),
                );
              }),
            ))),
      );
    });
  }

  Widget _messageIcon(ThemeData theme) => ValueListenableBuilder(
      valueListenable: GStorage.setting.listenable(
          keys: [SettingBoxKey.messageBadgeMode, SettingBoxKey.disableLikeMsg]),
      builder: (context, box, _) {
        final mode = box.get(SettingBoxKey.messageBadgeMode,
            defaultValue: DynamicBadgeMode.number.index);
        final count = controller.unreadCount(
            box.get(SettingBoxKey.disableLikeMsg, defaultValue: false));
        return Badge(
            isLabelVisible: count > 0 && mode != DynamicBadgeMode.hidden.index,
            label: mode == DynamicBadgeMode.number.index &&
                    controller.feed != null &&
                    controller.privateUnread != null
                ? Text(count > 99 ? '99+' : '$count')
                : null,
            child: Icon(Icons.notifications_none,
                size: 28, color: theme.colorScheme.primary));
      });
}
