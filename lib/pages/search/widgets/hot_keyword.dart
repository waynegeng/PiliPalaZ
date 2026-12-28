import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../models/search/hot.dart';

class HotKeyword extends StatelessWidget {
  final double width;
  final List<HotSearchItem> hotSearchList;
  final ValueChanged<String> onClick;
  const HotKeyword({
    required this.width,
    required this.hotSearchList,
    required this.onClick,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      runSpacing: 0.4,
      spacing: 5.0,
      children: [
        for (int index = 0; index < hotSearchList.length; index++)
          SizedBox(
            width: width / 2 - 4,
            child: Material(
              borderRadius: BorderRadius.circular(3),
              clipBehavior: Clip.hardEdge,
              child: InkWell(
                onTap: () => onClick(hotSearchList[index].keyword!),
                child: Padding(
                  padding:
                      EdgeInsets.only(left: 2, right: index.isOdd ? 10 : 0),
                  child: Tooltip(
                    message: hotSearchList[index].keyword!,
                    child: Row(
                      children: [
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(6, 5, 4, 5),
                            child: Text(
                              hotSearchList[index].keyword!,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                        ),
                        if (hotSearchList[index].icon != null &&
                            hotSearchList[index].icon != '')
                          SizedBox(
                            height: 15,
                            child: CachedNetworkImage(
                                imageUrl: hotSearchList[index].icon!,
                                height: 15.0),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
