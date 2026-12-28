import 'package:flutter/material.dart';
import 'package:pilipalaz/common/widgets/video_card_h.dart';
import 'package:pilipalaz/models/common/search_type.dart';

import '../../../common/constants.dart';
import '../../../utils/grid.dart';
import '../controller.dart';

class SearchVideoPanel extends StatelessWidget {
  const SearchVideoPanel({required this.ctr, this.placeholder, super.key});

  final SearchPanelController ctr;
  final Widget? placeholder;
  static const _durations = ['全部时长', '0-10分钟', '10-30分钟', '30-60分钟', '60分钟+'];

  Future<void> _selectDuration(BuildContext context) async {
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('时长筛选'),
        contentPadding: const EdgeInsets.fromLTRB(0, 15, 0, 20),
        scrollable: true,
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (int i = 0; i < _durations.length; i++)
            RadioListTile<int>(
              value: i,
              title: Text(_durations[i]),
              groupValue: ctr.duration,
              onChanged: (value) => Navigator.pop(context, value),
            ),
        ]),
      ),
    );
    if (selected == null || selected == ctr.duration || ctr.isClosed) return;
    ctr.duration = selected;
    await ctr.onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final selected =
        ctr.order.isEmpty ? ArchiveFilterType.totalrank.name : ctr.order;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.only(left: StyleString.safeSpace, right: 12),
        child: Row(children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final type in ArchiveFilterType.values)
                  FilterChip(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    labelPadding: EdgeInsets.zero,
                    label: Text(type.description,
                        style: const TextStyle(fontSize: 13)),
                    labelStyle: TextStyle(
                        color: type.name == selected
                            ? color.primary
                            : color.outline),
                    selected: type.name == selected,
                    showCheckmark: false,
                    selectedColor: Colors.transparent,
                    backgroundColor: Colors.transparent,
                    side: BorderSide.none,
                    onSelected: (checked) {
                      if (!checked) return;
                      ctr.order = type.name;
                      ctr.onRefresh();
                    },
                  ),
              ]),
            ),
          ),
          IconButton(
            tooltip: '时长筛选',
            icon: Icon(Icons.filter_list_outlined,
                size: 20,
                color: ctr.duration == 0 ? color.outline : color.primary),
            onPressed: () => _selectDuration(context),
          ),
        ]),
      ),
      if (ctr.loading && placeholder == null)
        const LinearProgressIndicator(minHeight: 2),
      Expanded(
        child: placeholder ??
            GridView.builder(
              cacheExtent: 3500,
              physics: const AlwaysScrollableScrollPhysics(),
              controller: ctr.scrollController,
              padding: const EdgeInsets.all(StyleString.safeSpace),
              gridDelegate: Grid.horizontalVideo(context),
              itemCount: ctr.resultList.length,
              itemBuilder: (_, i) =>
                  VideoCardH(videoItem: ctr.resultList[i], showPubdate: true),
            ),
      ),
    ]);
  }
}
