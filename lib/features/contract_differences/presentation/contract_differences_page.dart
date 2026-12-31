// lib/features/contract_differences/presentation/contract_differences_page.dart
//
// Each way in which the backend was different from `api.openapi.yaml`, as seen on
// this phone. For the people who build the app and its backend, so plain and in
// English only. Link to it from the app's own developer menu.
import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di/di.dart';
import '../../../domain/contract/contract_difference.dart';
import '../../../domain/contract/contract_differences.dart';
import 'cubit/contract_differences_cubit.dart';
import 'cubit/contract_differences_state.dart';

@RoutePage()
class ContractDifferencesPage extends StatelessWidget {
  const ContractDifferencesPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => getIt<ContractDifferencesCubit>(),
    child: const _ContractDifferencesView(),
  );
}

class _ContractDifferencesView extends StatelessWidget {
  const _ContractDifferencesView();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ContractDifferencesCubit, ContractDifferencesState>(
        builder: (context, state) => Scaffold(
          appBar: AppBar(
            title: const Text('Backend differences'),
            actions: [
              if (state.seen?.isNotEmpty ?? false)
                TextButton(
                  onPressed: () => unawaited(
                    context.read<ContractDifferencesCubit>().clear(),
                  ),
                  child: const Text('Clear'),
                ),
            ],
          ),
          body: ListView(
            children: [
              if (state.error case final error?) ListTile(title: Text(error)),
              if (state.seen?.isEmpty ?? false)
                const ListTile(
                  title: Text('None'),
                  subtitle: Text('All the backend sent is as the YAML says.'),
                ),
              for (final seen in state.seen ?? const <SeenDifference>[])
                _Difference(seen: seen),
            ],
          ),
        ),
      );
}

class _Difference extends StatelessWidget {
  const _Difference({required this.seen});

  final SeenDifference seen;

  @override
  Widget build(BuildContext context) {
    final SeenDifference(:difference, :lastSeenAt, :launches) = seen;
    final ContractDifference(:kind, :place, :field, :detail) = difference;
    return ListTile(
      title: Text(_said(kind)),
      subtitle: Text(
        [
          place,
          if (field.isNotEmpty || detail != null)
            [if (field.isNotEmpty) field, ?detail].join(': '),
          'Last seen $lastSeenAt',
          'Launches: $launches, YAML ${difference.contractVersion}',
        ].join('\n'),
      ),
    );
  }

  static String _said(DifferenceKind kind) => switch (kind) {
    DifferenceKind.missingEndpoint => 'Endpoint is not there',
    DifferenceKind.unknownStatus => 'Status is not in the YAML',
    DifferenceKind.unknownCode => 'Error code is not in the YAML',
    DifferenceKind.missingField => 'Field is missing',
    DifferenceKind.wrongType => 'Field has another type',
    DifferenceKind.unknownValue => 'Value is not in the YAML',
    DifferenceKind.unknownField => 'Field is not in the YAML',
    DifferenceKind.outOfRange => 'Value is out of bounds',
  };
}
