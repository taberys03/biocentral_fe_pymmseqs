import 'dart:io';

import 'package:bio_flutter/bio_flutter.dart';
import 'package:biocentral/plugins/proteins/domain/protein_repository.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:flutter_test/flutter_test.dart';

ProteinRepository _repositoryWith(List<Protein> proteins) {
  return ProteinRepository(null)
    ..clearDatabase()
    ..addAllEntities(proteins);
}

void main() {
  final loaded = Protein(
    'P1',
    sequence: AminoAcidSequence('MKTAYIAK'),
    taxonomy: const Taxonomy(id: 9606, name: 'Homo sapiens', family: 'Hominidae'),
    attributes: const CustomAttributes({'MMseqs2-Cluster-30%': 'P1', 'TARGET': 'old'}),
  );

  Future<Map<String, Protein>> import(String fasta, DatabaseImportMode mode) async {
    final update = await _repositoryWith([loaded])
        .importEntitiesFromFile(LoadedFileData(content: fasta, name: 'new', extension: 'fasta'), mode);
    return update.result;
  }

  group('Merge import', () {
    test('keeps columns that exist only in the loaded data', () async {
      final result = await import('>P1 NEW=x\nMKTAYIAK\n', DatabaseImportMode.merge);
      expect(result['P1']!.attributes['MMseqs2-Cluster-30%'], 'P1');
      expect(result['P1']!.attributes['TARGET'], 'old');
      expect(result['P1']!.attributes['NEW'], 'x');
    });

    test('uses the new value for columns in both files', () async {
      final result = await import('>P1 TARGET=new\nMKTAYIAK\n', DatabaseImportMode.merge);
      expect(result['P1']!.attributes['TARGET'], 'new');
    });

    test('keeps the taxonomy if the new file has none, otherwise the new one wins', () async {
      final kept = await import('>P1 TARGET=new\nMKTAYIAK\n', DatabaseImportMode.merge);
      expect(kept['P1']!.taxonomy.id, 9606);
      expect(kept['P1']!.taxonomy.name, 'Homo sapiens');
      expect(kept['P1']!.taxonomy.family, 'Hominidae');
      final replaced = await import('>P1 OX=10090\nMKTAYIAK\n', DatabaseImportMode.merge);
      expect(replaced['P1']!.taxonomy.id, 10090);
    });

    test('adds new proteins and keeps proteins that are only in the loaded data', () async {
      final result = await import('>P2 TARGET=new\nMKKK\n', DatabaseImportMode.merge);
      expect(result.keys, unorderedEquals(['P1', 'P2']));
      expect(result['P1'], loaded);
    });
  });

  test('hasUserData ignores the example proteins', () {
    expect(ProteinRepository(null).hasUserData, isFalse);
    expect(_repositoryWith([]).hasUserData, isFalse);
    expect(_repositoryWith([loaded]).hasUserData, isTrue);
  });

  test('exampleProteinIDs matches the proteins of a new repository', () {
    expect(ProteinRepository(null).databaseToMap().keys.toSet(), ProteinRepository.exampleProteinIDs);
  });

  // Their columns contain train/val/test, while columns from Split data contain Training/Validation/Test (S-05)
  for (final path in ['amylase_pet.fasta', 'mixed_split_meltome_flip.fasta']) {
    test('hasSplitData recognises the split of the example dataset $path', () async {
      final content = File('assets/example_datasets/protein/$path').readAsStringSync();
      final update = await _repositoryWith([]).importEntitiesFromFile(
        LoadedFileData(content: content, name: path, extension: 'fasta'),
        DatabaseImportMode.overwrite,
      );
      final repository = _repositoryWith(update.result.values.toList());
      expect(repository.hasSplitData, isTrue);
      final setColumn = repository.getColumn('SET')!;
      printOnFailure('${setColumn.values.values.toSet()}');
      expect(setColumn.values.values.toSet(), {'train', 'val', 'test'});
    });
  }

  test('hasSplitData needs split values, not only a name with "set"', () {
    Protein withColumn(String name, String value) => Protein('P', attributes: CustomAttributes({name: value}));
    expect(_repositoryWith([withColumn('ExtractedDataset', 'Exo-Tox')]).hasSplitData, isFalse);
    expect(_repositoryWith([withColumn('SET', 'train')]).hasSplitData, isTrue);
    expect(_repositoryWith([withColumn('SET_EXISTINGCLUSTER', 'Training')]).hasSplitData, isTrue);
  });
}
