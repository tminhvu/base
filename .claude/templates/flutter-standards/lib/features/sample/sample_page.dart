// lib/features/sample/sample_page.dart
// EXAMPLE feature — delete this folder; it documents the feature/<x>/{page,cubit,state} convention.
import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'sample_cubit.dart';
import 'sample_state.dart';

/// Sample page wired with `auto_route` (`@RoutePage()`) + `flutter_bloc`.
///
/// Register `SampleRoute` in `app_router.dart` to see it, then delete the
/// whole `lib/features/sample/` folder once you have a real feature.
@RoutePage()
class SamplePage extends StatelessWidget {
  const SamplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SampleCubit>(
      create: (_) => SampleCubit(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Sample')),
        body: Center(
          child: BlocBuilder<SampleCubit, SampleState>(
            builder: (context, state) {
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('You have pushed the button this many times:'),
                  Text(
                    '${state.counter}',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ],
              );
            },
          ),
        ),
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton(
            onPressed: () => context.read<SampleCubit>().increment(),
            tooltip: 'Increment',
            child: const Icon(Icons.add),
          ),
        ),
      ),
    );
  }
}
