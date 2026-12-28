import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'controller.dart';
import 'widgets/hot_keyword.dart';
import 'widgets/search_text.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, this.pureHome = false});
  final bool pureHome;
  static final routeObserver = RouteObserver<PageRoute<dynamic>>();

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> with RouteAware {
  late final SearchEntryController search;
  PageRoute<dynamic>? _route;

  @override
  void initState() {
    super.initState();
    search = SearchEntryController(pureHome: widget.pureHome);
    final keyword = widget.pureHome ? null : Get.parameters['keyword'];
    if (keyword != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) search.submit(keyword);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is! PageRoute || route == _route) return;
    SearchPage.routeObserver.unsubscribe(this);
    _route = route;
    SearchPage.routeObserver.subscribe(this, route);
  }

  @override
  void didPushNext() {
    // Clear focus before the navigator saves it for the return trip.
    search.focus.unfocus();
    search.cancelSuggestions();
  }

  @override
  void didPopNext() {
    if (!widget.pureHome) search.focus.requestFocus();
  }

  @override
  void dispose() {
    SearchPage.routeObserver.unsubscribe(this);
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.pureHome,
        shape: Border(
            bottom: BorderSide(color: theme.dividerColor.withOpacity(.08))),
        titleSpacing: widget.pureHome ? 16 : 0,
        actions: [
          IconButton(
            tooltip: '搜索',
            onPressed: search.submit,
            icon: const Icon(CupertinoIcons.search, size: 22),
          ),
          const SizedBox(width: 10),
        ],
        title: TextField(
          autofocus: !widget.pureHome,
          focusNode: search.focus,
          controller: search.field,
          textInputAction: TextInputAction.search,
          onChanged: search.onChanged,
          onSubmitted: (_) => search.submit(),
          onTap: () {
            if (search.suggestions.isEmpty && search.field.text.isNotEmpty) {
              search.onChanged(search.field.text);
            }
          },
          textAlignVertical: TextAlignVertical.center,
          decoration: InputDecoration(
            hintText: search.defaultTerm.isEmpty ? '搜索' : search.defaultTerm,
            border: InputBorder.none,
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
              valueListenable: search.field,
              builder: (_, value, __) => value.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: '清空',
                      onPressed: search.clear,
                      icon: Icon(Icons.clear,
                          size: 22, color: theme.colorScheme.outline)),
            ),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: search,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.only(top: 12, bottom: 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              for (final item in search.suggestions)
                InkWell(
                  onTap: () => search.submit(item.term),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 11),
                    child: _suggestion(item.name, theme.colorScheme.primary),
                  ),
                ),
              if (!widget.pureHome && search.history.isNotEmpty)
                _history(theme),
              if (search.showHot) _hotSearch(theme),
            ],
          ),
        ),
      ),
    );
  }

  static final _highlight =
      RegExp(r'<em class="suggest_high_light">(.*?)</em>');

  Widget _suggestion(String label, Color accent) {
    final spans = <TextSpan>[];
    int start = 0;
    for (final match in _highlight.allMatches(label)) {
      spans.add(TextSpan(text: label.substring(start, match.start)));
      spans.add(TextSpan(
          text: match.group(1),
          style: TextStyle(fontWeight: FontWeight.bold, color: accent)));
      start = match.end;
    }
    spans.add(TextSpan(text: label.substring(start)));
    return Text.rich(TextSpan(children: spans),
        maxLines: 2, overflow: TextOverflow.ellipsis);
  }

  Widget _history(ThemeData theme) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 6, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const SizedBox(width: 6),
            Expanded(
                child: Text('搜索历史',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold))),
            TextButton(
                onPressed: search.removeHistory, child: const Text('清空')),
          ]),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final word in search.history)
              SearchText(
                  searchText: word,
                  onSelect: search.submit,
                  onLongSelect: search.removeHistory),
          ]),
        ]),
      );

  Widget _hotSearch(ThemeData theme) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 14, 4, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const SizedBox(width: 6),
            Expanded(
                child: Text('大家都在搜',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold))),
            TextButton.icon(
                onPressed: search.refreshHot,
                icon: const Icon(Icons.refresh_outlined, size: 18),
                label: const Text('刷新')),
          ]),
          if (search.hotFailed)
            TextButton(
                onPressed: search.refreshHot, child: const Text('加载失败，点击重试')),
          if (search.hot.isNotEmpty)
            LayoutBuilder(
                builder: (context, constraints) => HotKeyword(
                    width: constraints.maxWidth,
                    hotSearchList: search.hot,
                    onClick: search.submit)),
        ]),
      );
}
