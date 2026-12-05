import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Theme mode provider — Settings toggles light/dark.
/// Lives here (not in main.dart) so feature screens can import it.
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);
