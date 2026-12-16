import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'app_locale_service.dart';

extension AppI18nX on BuildContext {
  String tr(String key, {Map<String, String> params = const {}}) {
    final localeService = Provider.of<AppLocaleService>(this, listen: true);
    return localeService.tr(key, params: params);
  }
}

