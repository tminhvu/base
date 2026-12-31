// lib/features/home/presentation/home_page.dart
//
// PLACEHOLDER route so the template boots. The base ships no UI — replace
// this with the app's real first screen (and its cubit under
// `features/home/presentation/cubit/`). In the dev flavor it leads to the
// pages for developers, which move to the app's own developer menu then.

import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';

import '../../../app/di/di.dart';
import '../../../app/navigation/app_router.dart';
import '../../../core/enum/env_enum.dart';

@RoutePage()
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: getIt<Env>() == Env.dev ? const _DeveloperLinks() : null);
}

class _DeveloperLinks extends StatelessWidget {
  const _DeveloperLinks();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton(
          onPressed: () => unawaited(context.pushRoute(const SampleRoute())),
          child: const Text('Sample items'),
        ),
        TextButton(
          onPressed: () =>
              unawaited(context.pushRoute(const ContractDifferencesRoute())),
          child: const Text('Backend differences'),
        ),
      ],
    ),
  );
}
