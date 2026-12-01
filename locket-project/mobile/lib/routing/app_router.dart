import 'package:flutter/material.dart';

/// Router trung tâm. Hiện tại AuthGate lo điều hướng theo trạng thái,
/// nên [onGenerateRoute] để trống (trả về null).
/// Khi cần thêm route có tên, khai báo tại đây.
class AppRouter {
  AppRouter._();

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    // TODO: switch (settings.name) { case RouteNames.xxx: ... }
    return null;
  }
}
