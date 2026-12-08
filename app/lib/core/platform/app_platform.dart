import 'package:flutter/foundation.dart';

/// The platform names accepted by the license and seller-feed APIs.
class AppPlatform {
  const AppPlatform._();

  static String get apiName => kIsWeb
      ? 'web'
      : switch (defaultTargetPlatform) {
          TargetPlatform.iOS => 'ios',
          _ => 'android',
        };

  static String get deviceLabel => switch (apiName) {
    'web' => 'Web browser',
    'ios' => 'iPhone or iPad',
    _ => 'Android device',
  };
}
