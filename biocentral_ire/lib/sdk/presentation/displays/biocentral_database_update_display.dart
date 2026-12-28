import 'package:bio_flutter/bio_flutter.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Summary of what accepting a database update will change, with the exact numbers in a details expander
@immutable
class BiocentralDatabaseUpdateDisplay extends StatelessWidget {
  final BiocentralDatabaseUpdate update;

  const BiocentralDatabaseUpdateDisplay({required this.update, super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: BiocentralSpacing.m),
        // "Accept" is the button below, so it is set apart from the sentence (A4). Only italic, not in the primary
        // colour: that colour means "you can click this" everywhere else in the app, and a heading is not clickable
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'What '),
              TextSpan(
                text: 'Accept',
                style: textTheme.titleSmall?.copyWith(fontStyle: FontStyle.italic),
              ),
              const TextSpan(text: ' will change:'),
            ],
          ),
          style: textTheme.titleSmall,
        ),
        const SizedBox(height: BiocentralSpacing.xs),
        ..._buildSummaryLines(context),
        ExpansionTile(
          title: Text('Show details', style: textTheme.labelLarge),
          tilePadding: EdgeInsets.zero,
          children: [
            Table(
              columnWidths: const {
                0: IntrinsicColumnWidth(),
                1: IntrinsicColumnWidth(),
              },
              children: [
                _buildDetailRow(context, 'Database length after accept', '${update.result.length}'),
                _buildDetailRow(context, 'Existing entries updated', '${update.toUpdate.length}'),
                _buildDetailRow(context, 'Existing entries deleted', '${update.toDelete.length}'),
                // Not the raw import mode: "overwrite" read as "your data is gone", even for a split that only
                // adds a column (A2)
                _buildDetailRow(context, 'Effect on your loaded data', _importModeEffect()),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// What the import mode means for the data that is already loaded, in plain words (A2)
  String _importModeEffect() {
    if (update.importMode == DatabaseImportMode.merge) {
      return 'Kept; for columns in both, the new values win';
    }
    if (update.toDelete.isEmpty) {
      return 'Kept, nothing is replaced';
    }
    return 'Replaced by the new data';
  }

  List<Widget> _buildSummaryLines(BuildContext context) {
    final entities = update.result.values.whereType<BioEntity>().toList();
    final BiocentralDatabase? database =
        entities.isEmpty ? null : context.read<BiocentralDatabaseRepository>().getFromType(entities.first.runtimeType);
    final String entityName = database?.getEntityTypeName().toLowerCase() ?? 'entries';
    String entityLabel(int count) => database == null ? entityName : '$entityName${count == 1 ? '' : 's'}';

    final List<String> addedColumns = [];
    int entitiesWithAddedColumns = 0;
    int newEntities = 0;
    if (database != null) {
      final Set<String> existingColumns = database.entitiesAsMaps().expand((map) => map.keys).toSet();
      final List<Map<String, dynamic>> resultMaps = entities.map((entity) => entity.toMap()).toList();
      addedColumns.addAll(
        resultMaps.expand((map) => map.keys).toSet().where((column) => !existingColumns.contains(column)),
      );
      entitiesWithAddedColumns = resultMaps
          .where((map) => addedColumns.any((column) => map[column] != null && map[column].toString().isNotEmpty))
          .length;
      newEntities = entities.where((entity) => !database.containsEntity(entity.getID())).length;
    }

    final List<Widget> lines = [];
    if (addedColumns.isNotEmpty) {
      final String columnLabel = addedColumns.length == 1 ? 'column' : 'columns';
      lines.add(
        _buildLine(
          context,
          'Adds $columnLabel ${addedColumns.join(', ')} to $entitiesWithAddedColumns ${entityLabel(entitiesWithAddedColumns)}',
        ),
      );
    } else if (update.toUpdate.isNotEmpty) {
      lines.add(_buildLine(context, 'Updates ${update.toUpdate.length} existing ${entityLabel(update.toUpdate.length)}'));
    }
    if (newEntities > 0) {
      lines.add(_buildLine(context, 'Adds $newEntities new ${entityLabel(newEntities)}'));
    }
    if (update.toDelete.isNotEmpty) {
      // Deleting only the example data is no loss, so the database can phrase it as a replacement (A3)
      final String? replacement = database?.describeDeletion(update.toDelete);
      lines.add(
        replacement != null
            ? _buildLine(context, replacement)
            : _buildLine(
                context,
                'Deletes ${update.toDelete.length} ${entityLabel(update.toDelete.length)}',
                color: Theme.of(context).colorScheme.error,
              ),
      );
    } else {
      lines.add(_buildLine(context, 'Nothing deleted'));
    }
    return lines;
  }

  Widget _buildLine(BuildContext context, String text, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: BiocentralSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('•  ', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color)),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color))),
        ],
      ),
    );
  }

  TableRow _buildDetailRow(BuildContext context, String label, String value) {
    final style = Theme.of(context).textTheme.bodySmall;
    return TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: BiocentralSpacing.xxs, horizontal: BiocentralSpacing.s),
          child: Text(label, style: style),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: BiocentralSpacing.xxs, horizontal: BiocentralSpacing.s),
          child: Text(value, style: style),
        ),
      ],
    );
  }
}
