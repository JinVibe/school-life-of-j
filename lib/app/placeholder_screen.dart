import 'package:flutter/material.dart';

import '../core/widgets.dart';

/// 아직 구현되지 않은 탭(이후 Phase 에서 교체).
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: const CenteredMessage('준비 중입니다.'),
    );
  }
}
