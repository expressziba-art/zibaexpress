import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

// Flutter does not ship Sorani framework strings. App content is Sorani;
// framework date pickers and accessibility controls currently fall back to Arabic.
class SoraniMaterialDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const SoraniMaterialDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ckb';
  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      GlobalMaterialLocalizations.delegate.load(const Locale('ar'));
  @override
  bool shouldReload(SoraniMaterialDelegate old) => false;
}

class SoraniCupertinoDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const SoraniCupertinoDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ckb';
  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      GlobalCupertinoLocalizations.delegate.load(const Locale('ar'));
  @override
  bool shouldReload(SoraniCupertinoDelegate old) => false;
}

class SoraniWidgetsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const SoraniWidgetsDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ckb';
  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      GlobalWidgetsLocalizations.delegate.load(const Locale('ar'));
  @override
  bool shouldReload(SoraniWidgetsDelegate old) => false;
}
