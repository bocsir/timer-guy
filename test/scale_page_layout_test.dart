import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:hive_ce/hive.dart';
import 'package:timer_guy/hive/hive_boxes.dart';
import 'package:timer_guy/hive/register_adapters.dart';
import 'package:timer_guy/models/workout.dart';
import 'package:timer_guy/theme/theme.dart';
import 'package:timer_guy/workout_list.dart';

void main() {
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('timer_guy_scale_test');
    Hive.init(directory.path);
    registerAdapters();
    await Hive.openBox<Workout>(workoutBox);
    await Hive.openBox<double>(scaleBox);
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('the Scale tab opens and shows the live chart', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => FTheme(data: zincDark, child: child!),
        home: const WorkoutList(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Scale'), findsOneWidget);
    await tester.tap(find.text('Scale'));
    await tester.pumpAndSettle();

    expect(find.text('Live readings'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('on the scale'), findsOneWidget);
  });
}
