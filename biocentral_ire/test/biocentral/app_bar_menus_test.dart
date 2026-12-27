import 'package:biocentral/biocentral/bloc/biocentral_sidebar_bloc.dart';
import 'package:biocentral/biocentral/presentation/widgets/biocentral_app_bar_menus.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/domain/biocentral_command_log_repository.dart';
import 'package:event_bus/event_bus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// Same content as BiocentralAPIConnectivityWidget, which needs a server repository of its own
class _Connectivity extends StatelessWidget {
  const _Connectivity({this.showLabel = true});

  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final Widget icon = Icon(Icons.cloud_off, size: showLabel ? 14 : 18);
    if (!showLabel) {
      return icon;
    }
    return Row(
      children: [
        icon,
        const SizedBox(width: 4),
        Text('Biocentral API - Not connected', style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

/// The app bar of the main view: title with version and connectivity, then the menus
Future<List<String>> _pumpAppBar(
  WidgetTester tester,
  double width, {
  required bool iconOnly,
  bool compactTitle = false,
  bool useDrawer = false,
}) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(Size(width, 800));
  final projectRepository = BiocentralProjectRepository('');
  await tester.pumpWidget(
    MaterialApp(
      theme: BiocentralStyle.lightTheme,
      home: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => BiocentralSideBarBloc()),
          BlocProvider(
            create: (_) => BiocentralCommandBloc(EventBus(), BiocentralCommandLogRepository(projectRepository)),
          ),
        ],
        child: Scaffold(
          appBar: AppBar(
            leading: useDrawer ? IconButton(icon: const Icon(Icons.menu), onPressed: () {}) : null,
            title: Builder(
              builder: (context) => Row(
                children: [
                  if (!compactTitle)
                    Flexible(
                      child: Text(
                        'Biocentral IRE - v0.4.0',
                        style: Theme.of(context).textTheme.labelSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  const Spacer(),
                  _Connectivity(showLabel: !compactTitle),
                ],
              ),
            ),
            actions: [
              BiocentralAppBarMenus(iconOnly: iconOnly, includeActivity: useDrawer),
              const SizedBox(width: BiocentralSpacing.s),
            ],
          ),
        ),
      ),
    ),
  );
  final List<String> overflows = [];
  for (dynamic error = tester.takeException(); error != null; error = tester.takeException()) {
    overflows.add(error.toString().split('\n').first);
  }
  return overflows;
}

/// True if the app name and version had to be shortened with an ellipsis
bool _titleIsTruncated(WidgetTester tester) =>
    tester.renderObject<RenderParagraph>(find.text('Biocentral IRE - v0.4.0')).didExceedMaxLines;

void main() {
  group('B6: the app bar does not overflow', () {
    testWidgets('with labels at the width where they still fit', (tester) async {
      expect(await _pumpAppBar(tester, Constants.compactMenuWidth, iconOnly: false), isEmpty);
    });

    testWidgets('with icons only below that width', (tester) async {
      expect(await _pumpAppBar(tester, Constants.compactMenuWidth - 1, iconOnly: true), isEmpty);
      expect(await _pumpAppBar(tester, 900, iconOnly: true), isEmpty);
    });

    testWidgets('below the threshold the labels would cut off the title, so the switch is needed', (tester) async {
      // The title text can shrink (B8), so menu labels no longer overflow the app bar: they squeeze the app name
      // and version until it is truncated. The menus lose their labels first, the title keeps its text
      await _pumpAppBar(tester, Constants.compactMenuWidth - 10, iconOnly: false);
      expect(_titleIsTruncated(tester), isTrue);

      await _pumpAppBar(tester, Constants.compactMenuWidth - 10, iconOnly: true);
      expect(_titleIsTruncated(tester), isFalse);
    });
  });

  group('B8: the app bar holds down to the narrowest window', () {
    // Measured: with labels the menus need 1188 px, with icons the full title holds to about 700 px,
    // and the narrow layout drops the title text at 775 px
    testWidgets('icon menus with the full title, just below the menu threshold', (tester) async {
      expect(await _pumpAppBar(tester, Constants.compactMenuWidth - 1, iconOnly: true), isEmpty);
      expect(await _pumpAppBar(tester, 900, iconOnly: true), isEmpty);
    });

    testWidgets('icon menus with the full title, down to the drawer threshold', (tester) async {
      expect(await _pumpAppBar(tester, 850, iconOnly: true), isEmpty);
      expect(await _pumpAppBar(tester, Constants.drawerWidth, iconOnly: true), isEmpty);
    });

    testWidgets('the narrow layout, where only the connection icon is left', (tester) async {
      for (final width in [Constants.drawerWidth - 1, 600.0, 500.0, 400.0, 320.0]) {
        expect(
          await _pumpAppBar(tester, width, iconOnly: true, compactTitle: true, useDrawer: true),
          isEmpty,
          reason: 'the app bar should hold at \$width px',
        );
      }
    });

    testWidgets('keeping the title text in the narrow layout really would overflow', (tester) async {
      expect(await _pumpAppBar(tester, 400, iconOnly: true, useDrawer: true), isNotEmpty);
    });
  });

  group('the menus stay usable without labels', () {
    testWidgets('every icon-only menu has a tooltip', (tester) async {
      await _pumpAppBar(tester, 900, iconOnly: true);

      for (final label in ['Help', 'Settings', 'Project', 'About']) {
        expect(find.text(label), findsNothing, reason: '$label should be an icon only');
        expect(find.byTooltip(label), findsOneWidget, reason: '$label needs a tooltip');
      }
    });

    testWidgets('with labels they are text buttons', (tester) async {
      await _pumpAppBar(tester, 1400, iconOnly: false);

      for (final label in ['Help', 'Settings', 'Project', 'About']) {
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('the Activity button is only here when the tab row cannot hold it', (tester) async {
      await _pumpAppBar(tester, 1400, iconOnly: false);
      expect(find.byTooltip('Activity'), findsNothing);
    });
  });
}
