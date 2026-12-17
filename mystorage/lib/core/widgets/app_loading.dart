import 'package:flutter/material.dart';

enum AppLoadingType {
  general,
  search,
  ai,
  aiWait,
  found,
  celebration,
}

extension _AppLoadingTypeExt on AppLoadingType {
  String get gifPath => switch (this) {
    AppLoadingType.general     => 'assets/images/progress_laptop_smile.gif',
    AppLoadingType.search      => 'assets/images/progress_detective.gif',
    AppLoadingType.ai          => 'assets/images/progress_laptop_happy.gif',
    AppLoadingType.aiWait      => 'assets/images/progress_laptop_look.gif',
    AppLoadingType.found       => 'assets/images/progress_found.gif',
    AppLoadingType.celebration => 'assets/images/progress_celebration.gif',
  };
}

class AppLoading extends StatelessWidget {
  final AppLoadingType type;
  final double size;

  const AppLoading({
    super.key,
    this.type = AppLoadingType.general,
    this.size = 260,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Image.asset(
        type.gifPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
      ),
    );
  }
}
