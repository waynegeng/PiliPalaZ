import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../http/search.dart';
import '../../models/search/hot.dart';
import '../../models/search/suggest.dart';
import '../../utils/storage.dart';

/// Each search surface owns its input and pending requests, even when a
/// regular search route is pushed over a kept-alive clean home.
class SearchEntryController extends ChangeNotifier {
  SearchEntryController({required this.pureHome}) {
    if (pureHome) return;
    defaultTerm = Get.parameters['hintText']?.trim() ?? '';
    history = List<String>.from(GStorage.historyWord.get('cacheList') ?? []);
    showHot =
        GStorage.setting.get(SettingBoxKey.enableHotKey, defaultValue: true);
    if (showHot) refreshHot();
  }

  final bool pureHome;
  final field = TextEditingController();
  final focus = FocusNode();
  String defaultTerm = '';
  List<String> history = [];
  List<SearchSuggestItem> suggestions = const [];
  List<HotSearchItem> hot = const [];
  bool showHot = false;
  bool hotFailed = false;
  bool _loadingHot = false;
  bool _disposed = false;
  int _generation = 0;
  Timer? _timer;

  void cancelSuggestions() {
    _timer?.cancel();
    _generation++;
  }

  void onChanged(String value) {
    cancelSuggestions();
    if (suggestions.isNotEmpty) {
      suggestions = const [];
      notifyListeners();
    }
    final term = value.trim();
    if (term.isEmpty) return;
    final ticket = _generation;
    _timer = Timer(const Duration(milliseconds: 200), () async {
      try {
        final items = await SearchHttp.searchSuggest(term: term);
        if (_disposed || ticket != _generation) return;
        suggestions = items;
        notifyListeners();
      } catch (_) {
        // Suggestions are optional. Enter still searches the typed keyword.
      }
    });
  }

  void clear() {
    field.clear();
    onChanged('');
    focus.requestFocus();
  }

  void submit([String? selected]) {
    final input = selected ?? field.text;
    final keyword = input.isEmpty ? defaultTerm : input.trim();
    if (keyword.isEmpty) return;
    cancelSuggestions();
    if (selected != null) {
      field.value = TextEditingValue(
          text: keyword,
          selection: TextSelection.collapsed(offset: keyword.length));
      suggestions = const [];
    }
    if (!pureHome) {
      history.removeWhere((word) => word == keyword);
      history.insert(0, keyword);
      _saveHistory();
    } else if (selected != null) {
      notifyListeners();
    }
    focus.unfocus();
    Get.toNamed('/searchResult', parameters: {'keyword': keyword});
  }

  void removeHistory([String? word]) {
    if (pureHome) return;
    if (word == null) {
      history.clear();
    } else {
      history.remove(word);
    }
    _saveHistory();
  }

  void _saveHistory() {
    GStorage.historyWord.put('cacheList', List<String>.of(history));
    notifyListeners();
  }

  Future<void> refreshHot() async {
    if (!showHot || _loadingHot) return;
    _loadingHot = true;
    try {
      final result = await SearchHttp.hotSearchList();
      if (result['status'] != true) throw StateError('热搜加载失败');
      final HotSearchModel data = result['data'];
      hot = data.list
              ?.where((item) => item.keyword?.isNotEmpty == true)
              .toList() ??
          [];
      hotFailed = false;
    } catch (_) {
      hotFailed = true;
    } finally {
      _loadingHot = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    cancelSuggestions();
    field.dispose();
    focus.dispose();
    super.dispose();
  }
}
