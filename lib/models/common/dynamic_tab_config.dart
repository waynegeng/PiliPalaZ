class DynamicTabConfig {
  static const ids = ['all', 'video', 'pgc', 'article'];
  static const labels = {
    'all': '动态',
    'video': '投稿',
    'pgc': '番剧',
    'article': '专栏'
  };

  // Old Up pages become the dynamic feed; author selection is now independent.
  static String selectedId(dynamic value, dynamic legacy) {
    if (value is String) return ids.contains(value) ? value : 'all';
    return legacy is int && legacy >= 0 && legacy < ids.length
        ? ids[legacy]
        : 'all';
  }
}
