// lib/features/sample/presentation/sample_page.dart
//
// EXAMPLE — part of the sample feature (see `../domain/sample_repository.dart`).
// Shows that the app and its backend talk. No model for a screen: it is plain,
// and in English only.
import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di/di.dart';
import 'cubit/add_sample_item_cubit.dart';
import 'cubit/add_sample_item_state.dart';
import 'cubit/sample_cubit.dart';
import 'cubit/sample_state.dart';

@RoutePage()
class SamplePage extends StatelessWidget {
  const SamplePage({super.key});

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) {
          final cubit = getIt<SampleCubit>();
          unawaited(cubit.load());
          return cubit;
        },
      ),
      BlocProvider(create: (_) => getIt<AddSampleItemCubit>()),
    ],
    child: BlocListener<AddSampleItemCubit, AddSampleItemState>(
      listenWhen: (before, now) => before.added != now.added,
      listener: (context, _) => unawaited(context.read<SampleCubit>().load()),
      child: const _SampleView(),
    ),
  );
}

class _SampleView extends StatelessWidget {
  const _SampleView();

  @override
  Widget build(BuildContext context) {
    final list = context.watch<SampleCubit>().state;
    final adding = context.watch<AddSampleItemCubit>().state;
    return Scaffold(
      appBar: AppBar(title: const Text('Sample items')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: adding.isLoading
            ? null
            : () => unawaited(
                context.read<AddSampleItemCubit>().add(
                  'Item ${list.items.length + 1}',
                ),
              ),
        label: Text(adding.isLoading ? 'Adding…' : 'Add'),
      ),
      body: ListView(
        children: [
          for (final error in [?adding.error, ?list.error])
            ListTile(title: Text(error)),
          for (final item in list.items)
            ListTile(
              title: Text(item.name),
              subtitle: Text('${item.createdAt}'),
            ),
          _footer(context, list),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context, SampleState list) {
    if (list.isLoading) return const ListTile(title: Text('Loading…'));
    final cubit = context.read<SampleCubit>();
    if (list.error != null) {
      return TextButton(onPressed: cubit.load, child: const Text('Try again'));
    }
    if (list.hasMore) {
      return TextButton(onPressed: cubit.loadMore, child: const Text('More'));
    }
    return ListTile(
      title: Text(list.items.isEmpty ? 'None yet' : 'That is all'),
    );
  }
}
