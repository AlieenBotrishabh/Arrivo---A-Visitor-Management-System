import 'dart:async';

import 'package:flutter/widgets.dart';

/// Loads the screen's data now and again every 10 seconds
/// (the design uses polling instead of WebSockets).
mixin AutoRefresh<T extends StatefulWidget> on State<T> {
  Timer? _timer;

  Future<void> refresh();

  @override
  void initState() {
    super.initState();
    refresh();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
