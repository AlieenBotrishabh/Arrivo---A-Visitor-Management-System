import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Rebuilds every second with the seconds left until [deadline].
/// Used for the host's 5-minute reply timer.
class CountdownBuilder extends StatefulWidget {
  const CountdownBuilder({super.key, required this.deadline, required this.builder});

  final DateTime? deadline;
  final Widget Function(BuildContext context, int secondsLeft) builder;

  @override
  State<CountdownBuilder> createState() => _CountdownBuilderState();
}

class _CountdownBuilderState extends State<CountdownBuilder> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deadline = widget.deadline;
    // No deadline: treat it as "plenty of time left".
    final secondsLeft = deadline == null ? 1 << 30 : deadline.difference(DateTime.now()).inSeconds;
    return widget.builder(context, secondsLeft);
  }
}
