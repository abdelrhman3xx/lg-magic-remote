import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'controllers/remote_controller.dart';
import 'screens/remote_screen.dart';
import 'widgets/remote_tokens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: RemoteColors.backdropBottom,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const LgMagicRemoteApp());
}

class LgMagicRemoteApp extends StatefulWidget {
  const LgMagicRemoteApp({
    super.key,
    this.controller,
    this.autoInit = true,
  });

  final RemoteController? controller;
  final bool autoInit;

  @override
  State<LgMagicRemoteApp> createState() => _LgMagicRemoteAppState();
}

class _LgMagicRemoteAppState extends State<LgMagicRemoteApp> {
  late final RemoteController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? RemoteController();
    if (widget.autoInit) {
      unawaited(_controller.init());
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ريموت LG',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: RemoteColors.backdropBottom,
        colorScheme: ColorScheme.fromSeed(
          seedColor: RemoteColors.violetAccent,
          brightness: Brightness.dark,
        ),
      ),
      home: RemoteScreen(controller: _controller),
    );
  }
}
