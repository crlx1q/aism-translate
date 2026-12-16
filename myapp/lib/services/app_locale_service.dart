import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLocaleService extends ChangeNotifier {
  static const String _prefKey = 'app_language';
  static const String _defaultLanguage = 'ru';

  static const List<String> supportedLanguageCodes = ['ru', 'en', 'kz'];
  static const List<Locale> supportedLocales = [
    Locale('ru', 'RU'),
    Locale('en', 'US'),
    Locale('kk', 'KZ'),
  ];

  static const Map<String, Locale> _materialLocales = {
    'ru': Locale('ru', 'RU'),
    'en': Locale('en', 'US'),
    'kz': Locale('kk', 'KZ'),
  };

  static const Map<String, String> _intlLocales = {
    'ru': 'ru',
    'en': 'en',
    'kz': 'kk',
  };

  final Map<String, Map<String, dynamic>> _cache = {};
  String _languageCode = _defaultLanguage;

  String get languageCode => _languageCode;
  String get intlLocaleCode => _intlLocales[_languageCode] ?? 'ru';
  String get aiLanguageCode => _languageCode == 'kz' ? 'kk' : _languageCode;
  Locale get locale => _materialLocales[_languageCode] ?? const Locale('ru', 'RU');

  static String normalizeLanguageCode(String? code) {
    final value = (code ?? _defaultLanguage).toLowerCase().trim();
    if (value == 'kk') return 'kz';
    if (supportedLanguageCodes.contains(value)) return value;
    return _defaultLanguage;
  }

  Future<void> init() async {
    await _loadStringsFor('ru');
    await _loadStringsFor('en');

    final prefs = await SharedPreferences.getInstance();
    final saved = normalizeLanguageCode(prefs.getString(_prefKey));
    await _setLanguageInternal(saved, persist: false, shouldNotify: false);
  }

  Future<void> setLanguage(String code) async {
    await _setLanguageInternal(normalizeLanguageCode(code));
  }

  Future<void> _setLanguageInternal(
    String code, {
    bool persist = true,
    bool shouldNotify = true,
  }) async {
    await _loadStringsFor(code);
    _languageCode = code;

    if (persist) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, code);
    }

    if (shouldNotify) {
      notifyListeners();
    }
  }

  Future<void> _loadStringsFor(String code) async {
    if (_cache.containsKey(code)) {
      return;
    }

    try {
      final raw = await rootBundle.loadString('assets/locales/$code.json');
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        _cache[code] = decoded;
      } else {
        _cache[code] = {};
      }
    } catch (_) {
      _cache[code] = {};
    }
  }

  String tr(String key, {Map<String, String> params = const {}}) {
    final value = _resolve(key);
    return _replaceParams(value, params);
  }

  String _resolve(String key) {
    final current = _cache[_languageCode]?[key];
    if (current is String && current.isNotEmpty) {
      return current;
    }

    final en = _cache['en']?[key];
    if (en is String && en.isNotEmpty) {
      return en;
    }

    final ru = _cache['ru']?[key];
    if (ru is String && ru.isNotEmpty) {
      return ru;
    }

    return key;
  }

  String _replaceParams(String value, Map<String, String> params) {
    var result = value;
    params.forEach((key, paramValue) {
      result = result.replaceAll('{$key}', paramValue);
    });
    return result;
  }
}

