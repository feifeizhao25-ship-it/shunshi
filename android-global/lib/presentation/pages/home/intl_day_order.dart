import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/solar_term/solar_term_en.dart';

/// Daylight, then one seasonal note, then a two-minute outdoor step.
/// Clock times are not invented.
class IntlDayOrder extends StatelessWidget {
  const IntlDayOrder({super.key, this.seasonNote});

  final String? seasonNote;

  @override
  Widget build(BuildContext context) {
    final note = seasonNote ??
        currentSolarTermEn()?.$2 ??
        'The season note is not on the calendar for this day.';
    return Column(
      key: const Key('intl-day-order'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Daylight', key: Key('intl-order-daylight')),
        const Text('Follow local sunrise and sunset. This screen does not invent a clock time.'),
        const SizedBox(height: 8),
        const Text('One seasonal thing', key: Key('intl-order-season')),
        Text(note),
        const SizedBox(height: 8),
        const Text('Two minutes', key: Key('intl-order-move')),
        TextButton(
          key: const Key('intl-order-move-outdoors'),
          onPressed: () => context.go('/library'),
          child: const Text('Move Outdoors'),
        ),
      ],
    );
  }
}
