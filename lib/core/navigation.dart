import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Handles the happy path (a pushed route) and deep links (no stack).
void popOrGo(BuildContext context, {String fallback = '/ai'}) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}
