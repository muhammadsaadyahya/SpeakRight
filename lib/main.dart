import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/home_screen.dart';

void main() {
  // ProviderScope holds all Riverpod state for the app.
  runApp(const ProviderScope(child: SpeakRightApp()));
}

class SpeakRightApp extends StatelessWidget {
  const SpeakRightApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpeakRight',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}
