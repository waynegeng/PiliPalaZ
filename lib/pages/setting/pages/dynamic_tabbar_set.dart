import 'package:flutter/material.dart';
import '../categories.dart';

// Keep old links working without exposing the retired tab editor.
class DynamicTabbarSetPage extends StatelessWidget {
  const DynamicTabbarSetPage({super.key});
  @override
  Widget build(BuildContext context) =>
      const SettingsCategoryPage(category: 'dynamic');
}
