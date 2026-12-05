import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/app_router.dart';
import 'services/fcm_service.dart';

import 'core/theme/app_theme.dart';

class AdminApp extends ConsumerStatefulWidget {
  const AdminApp({super.key});

  @override
  ConsumerState<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends ConsumerState<AdminApp> {
  StreamSubscription<String>? _fcmTapSub;

  @override
  void initState() {
    super.initState();
    _fcmTapSub = FcmService.onOrderTap.listen((orderId) {
      if (!mounted) return;
      ref.read(routerProvider).go('/orders/$orderId');
    });
  }

  @override
  void dispose() {
    _fcmTapSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: '1StopMandi Admin',
      theme: AppTheme.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
