import '../../models/common/dynamic_tab_config.dart';
import 'package:easy_debounce/easy_throttle.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:pilipalaz/utils/storage.dart';
import 'controller.dart';
import 'widgets/up_panel.dart';

class DynamicsPage extends StatefulWidget {
  const DynamicsPage({super.key});
  @override
  State<DynamicsPage> createState() => _DynamicsPageState();
}

class _DynamicsPageState extends State<DynamicsPage>
    with AutomaticKeepAliveClientMixin {
  final controller = Get.put(DynamicsController());
  late Future _upFuture;
  late Worker _loginWorker;
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _upFuture = controller.queryFollowUp();
    _loginWorker = ever(controller.userLogin, (_) {
      if (mounted) setState(() => _upFuture = controller.queryFollowUp());
    });
    controller.scrollController.addListener(_loadMoreUps);
  }

  void _loadMoreUps() {
    if (GStorage.setting.get(SettingBoxKey.dynamicsShowAllFollowedUp,
            defaultValue: false) &&
        controller.scrollController.position.extentAfter < 300) {
      EasyThrottle.throttle('following', const Duration(seconds: 1),
          () => controller.queryFollowing2());
    }
  }

  @override
  void dispose() {
    _loginWorker.dispose();
    controller.scrollController.removeListener(_loadMoreUps);
    EasyThrottle.cancel('following');
    super.dispose();
  }

  Widget upStrip() => SizedBox(
      height: 56 + MediaQuery.textScalerOf(context).scale(28),
      child: FutureBuilder(
        future: _upFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const UpPanelSkeleton();
          }
          if (snapshot.hasError || snapshot.data?['status'] != true) {
            return Center(
                child: TextButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('重试加载 UP 主'),
              onPressed: () =>
                  setState(() => _upFuture = controller.queryFollowUp()),
            ));
          }
          return Obx(() =>
              UpPanel(controller.upData.value, controller.scrollController));
        },
      ));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Obx(() {
      controller.tabRevision.value;
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          centerTitle: false,
          titleSpacing: 20,
          toolbarHeight: 24 + MediaQuery.textScalerOf(context).scale(32),
          backgroundColor: Colors.transparent,
          title: Text(DynamicTabConfig.labels[controller.currentTab]!,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          actions: [
            PopupMenuButton<String>(
              tooltip: '切换动态类型',
              icon: const Icon(Icons.more_horiz),
              initialValue: controller.currentTab,
              onSelected: controller.selectCategory,
              itemBuilder: (_) => [
                for (final id in DynamicTabConfig.ids)
                  PopupMenuItem(
                      value: id,
                      child: Row(children: [
                        SizedBox(
                            width: 32,
                            child: id == controller.currentTab
                                ? const Icon(Icons.check, size: 20)
                                : null),
                        Text(DynamicTabConfig.labels[id]!),
                      ]))
              ],
            ),
            const SizedBox(width: 8)
          ],
        ),
        body: Column(children: [
          if (controller.showUpPanel && controller.userLogin.value) upStrip(),
          Expanded(
              child: TabBarView(
            controller: controller.tabController,
            physics: const NeverScrollableScrollPhysics(),
            children: controller.tabsPageList,
          )),
        ]),
      );
    });
  }
}
