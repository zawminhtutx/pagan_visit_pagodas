import 'package:flutter/material.dart';

class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.error});
  final String error;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text('Data ဖတ်၍မရပါ။\n$error', textAlign: TextAlign.center),
      ),
    ),
  );
}
