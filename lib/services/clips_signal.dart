import 'package:flutter/foundation.dart';

/// Bumped when the Clips feed should reload: a finished trip's
/// auto-clip appeared (finish sync succeeded) or an own clip was
/// deleted. The Clips tab listens so it never shows a stale list
/// after finishing a trip in another tab.
class ClipsSignal {
  ClipsSignal._();

  static final ValueNotifier<int> refresh = ValueNotifier(0);

  static void notifyChanged() => refresh.value++;
}
