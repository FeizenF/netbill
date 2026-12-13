import 'package:flutter/material.dart';

/// Mengelola siklus hidup [TextEditingController] di dalam dialog agar baru
/// di-dispose setelah animasi penutupan route dialog selesai sepenuhnya.
class DialogControllerScope extends StatefulWidget {
  const DialogControllerScope({
    super.key,
    required this.controllers,
    required this.builder,
  });

  final List<TextEditingController> controllers;
  final WidgetBuilder builder;

  @override
  State<DialogControllerScope> createState() => _DialogControllerScopeState();
}

class _DialogControllerScopeState extends State<DialogControllerScope> {
  @override
  void dispose() {
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
