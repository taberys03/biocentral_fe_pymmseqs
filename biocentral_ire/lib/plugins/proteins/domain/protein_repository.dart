import 'dart:async';
import 'dart:convert';

import 'package:bio_flutter/bio_flutter.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/domain/biocentral_database_column.dart';
import 'package:biocentral/sdk/model/split_set.dart';
import 'package:biocentral_api/biocentral_api.dart';
import 'package:crypto/crypto.dart';

class ProteinRepository extends BiocentralDatabase<Protein> {
  final Map<String, Protein> _proteins = {};
  final Map<String, Set<String>> _sequenceHashToIDs = {};

  /// IDs of the example proteins added in the constructor
  static const Set<String> exampleProteinIDs = {'P05067', 'P17715', 'Q56H28', 'Q9SS80'};

  ProteinRepository(super.biocentralProjectRepository) : super() {
    // EXAMPLE DATA
    final Protein p1 = Protein(
      'P05067',
      sequence: AminoAcidSequence(
        'MLPGLALLLLAAWTARALEVPTDGNAGLLAEPQIAMFCGRLNMHMNVQNGKWDSDPSGTKTCIDTKEGILQYCQEVYPELQITNVVEANQPVTIQNWCKRGRKQCKTHPHFVIPYRCLVGEFVSDALLVPDKCKFLHQERMDVCETHLHWHTVAKETCSEKSTNLHDYGMLLPCGIDKFRGVEFVCCPLAEESDNVDSADAEEDDSDVWWGGADTDYADGSEDKVVEVAEEEEVAEVEEEEADDDEDDEDGDEVEEEAEEPYEEATERTTSIATTTTTTTESVEEVVREVCSEQAETGPCRAMISRWYFDVTEGKCAPFFYGGCGGNRNNFDTEEYCMAVCGSAMSQSLLKTTQEPLARDPVKLPTTAASTPDAVDKYLETPGDENEHAHFQKAKERLEAKHRERMSQVMREWEEAERQAKNLPKADKKAVIQHFQEKVESLEQEAANERQQLVETHMARVEAMLNDRRRLALENYITALQAVPPRPRHVFNMLKKYVRAEQKDRQHTLKHFEHVRMVDPKKAAQIRSQVMTHLRVIYERMNQSLSLLYNVPAVAEEIQDEVDELLQKEQNYSDDVLANMISEPRISYGNDALMPSLTETKTTVELLPVNGEFSLDDLQPWHSFGADSVPANTENEVEPVDARPAADRGLTTRPGSGLTNIKTEEISEVKMDAEFRHDSGYEVHHQKLVFFAEDVGSNKGAIIGLMVGGVVIATVIVITLVMLKKKQYTSIHHGVVEVDAAVTPEERHLSKMQQNGYENPTYKFFEQMQN',
      ),
      taxonomy: const Taxonomy(id: 9606),
    );
    final Protein p2 = Protein(
      'P17715',
      sequence: AminoAcidSequence(
        'MAPWMHLLTVLALLALWGPNSVQAYSSQHLCGSNLVEALYMTCGRSGFYRPHDRRELEDLQVEQAELGLEAGGLQPSALEMILQKRGIVDQCCNNICTFNQLQNYCNVP',
      ),
      taxonomy: const Taxonomy(id: 10160),
    );
    final Protein p3 = Protein(
      'Q56H28',
      sequence: AminoAcidSequence(
        'MSGSFWLLLSFAALTAAQSTTEELAKTFLEKFNHEAEELSYQSSLASWNYNTNITDENVQKMNEAGAKWSAFYEEQSKLAKTYPLAEIHNTTVKRQLQALQQSGSSVLSADKSQRLNTILNAMSTIYSTGKACNPNNPQECLLLEPGLDDIMENSKDYNERLWAWEGWRAEVGKQLRPLYEEYVALKNEMARANNYEDYGDYWRGDYEEEWTDGYNYSRSQLIKDVEHTFTQIKPLYQHLHAYVRAKLMDTYPSRISPTGCLPAHLLGDMWGRFWTNLYPLTVPFGQKPNIDVTDAMVNQSWDARRIFKEAEKFFVSVGLPNMTQGFWENSMLTEPGDSRKVVCHPTAWDLGKGDFRIKMCTKVTMDDFLTAHHEMGHIQYDMAYAVQPFLLRNGANEGFHEAVGEIMSLSAATPNHLKTIGLLSPGFSEDSETEINFLLKQALTIVGTLPFTYMLEKWRWMVFKGEIPKEQWMQKWWEMKREIVGVVEPVPHDETYCDPASLFHVANDYSFIRYYTRTIYQFQFQEALCRIAKHEGPLHKCDISNSSEAGKKLLQMLTLGKSKPWTLALEHVVGEKKMNVTPLLKYFEPLFTWLKEQNRNSFVGWNTDWRPYADQSIKVRISLKSALGDEAYEWNDNEMYLFRSSVAYAMREYFSKVKNQTIPFVEDNVWVSNLKPRISFNFFVTASKNVSDVIPRSEVEEAIRMSRSRINDAFRLDDNSLEFLGIQPTLSPPYQPPVTIWLIVFGVVMGVVVVGIVLLIVSGIRNRRKNNQARSEENPYASVDLSKGENNPGFQHADDVQTSF',
      ),
      taxonomy: const Taxonomy(id: 9685),
    );
    final Protein p4 = Protein(
      'Q9SS80',
      sequence: AminoAcidSequence(
        'MNPATDPVSAAAAALAPPPQPPQPHRLSTSCNRHPEERFTGFCPSCLCERLSVLDQTNNGGSSSSSKKPPTISAAALKALFKPSGNNGVGGVNTNGNGRVKPGFFPELRRTKSFSASKNNEGFSGVFEPQRRSCDVRLRSSLWNLFSQDEQRNLPSNVTGGEIDVEPRKSSVAEPVLEVNDEGEAESDDEELEEEEEEDYVEAGDFEILNDSGELMREKSDEIVEVREEIEEAVKPTKGLSEEELKPIKDYIDLDSQTKKPSVRRSFWSAASVFSKKLQKWRQNQKMKKRRNGGDHRPGSARLPVEKPIGRQLRDTQSEIADYGYGRRSCDTDPRFSLDAGRFSLDAGRFSVDIGRISLDDPRYSFDEPRASWDGSLIGRTMFPPAARAPPPPSMLSVVEDAPPPVHRHVTRADMQFPVEEPAPPPPVVNQTNGVSDPVIIPGGSIQTRDYYTDSSSRRRKSLDRSSSSMRKTAAAVVADMDEPKLSVSSAISIDAYSGSLRDNNNYAVETADNGSFREPAMMIGDRKVNSNDNNKKSRRWGKWSILGLIYRKSVNKYEEEEEEEEDRYRRLNGGMVERSLSESWPELRNGGGGGGGPRMVRSNSNVSWRSSGGGSARKVNGLDRRNKSSRYSPKNGENGMLKFYLPHMKASRRMSGTGGAGGGGGGGWANSHGHSIARSVMRLY',
      ),
      taxonomy: const Taxonomy(id: 3702),
    );
    _proteins[p1.id] = p1;
    _proteins[p2.id] = p2;
    _proteins[p3.id] = p3;
    _proteins[p4.id] = p4;
    _sequenceHashToIDs.putIfAbsent(calculateSequenceHash(p1.sequence.seq), () => {p1.id});
    _sequenceHashToIDs.putIfAbsent(calculateSequenceHash(p2.sequence.seq), () => {p2.id});
    _sequenceHashToIDs.putIfAbsent(calculateSequenceHash(p3.sequence.seq), () => {p3.id});
    _sequenceHashToIDs.putIfAbsent(calculateSequenceHash(p4.sequence.seq), () => {p4.id});
  }

  ProteinRepository._virtual(Map<String, Protein> proteins, Map<String, Set<String>> sequenceHashToIDs) : super(null) {
    _proteins.clear();
    _sequenceHashToIDs.clear();
    _proteins.addAll(proteins);
    _sequenceHashToIDs.addAll(sequenceHashToIDs);
  }

  @override
  ProteinRepository virtualize() {
    return ProteinRepository._virtual(_proteins, _sequenceHashToIDs);
  }

  /// Matches biotrainer sequence hash calculation
  /// TODO Move to bio_flutter
  static String calculateSequenceHash(String sequence) {
    final suffix = sequence.length;
    final sequenceWithSuffix = '${sequence}_$suffix';
    final bytes = utf8.encode(sequenceWithSuffix);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  @override
  String getEntityTypeName() {
    return 'Protein';
  }

  @override
  void addEntity(Protein entity) {
    _proteins[entity.id] = entity;
    final seqHash = calculateSequenceHash(entity.sequence.seq);
    _sequenceHashToIDs.putIfAbsent(seqHash, () => {});
    _sequenceHashToIDs[seqHash]?.add(entity.id);
  }

  @override
  void addAllEntities(Iterable<Protein> entities) {
    final entityMap = Map.fromEntries(entities.map((entity) => MapEntry(entity.getID(), entity)));
    _proteins.addAll(entityMap);
    for (final entity in entities) {
      final seqHash = calculateSequenceHash(entity.sequence.seq);
      _sequenceHashToIDs.putIfAbsent(seqHash, () => {});
      _sequenceHashToIDs[seqHash]?.add(entity.id);
    }
  }

  @override
  void removeEntity(Protein? entity) {
    if (entity != null) {
      final String interactionID = entity.getID();
      _proteins.remove(interactionID);
    }
  }

  @override
  void updateEntity(String id, Protein entityUpdated) {
    if (containsEntity(id)) {
      final oldEntity = getEntityById(id)!;
      _proteins[id] = entityUpdated;
      final oldSeqHash = calculateSequenceHash(oldEntity.sequence.seq);
      final seqHash = calculateSequenceHash(entityUpdated.sequence.seq);

      _sequenceHashToIDs[oldSeqHash]?.remove(oldEntity.id);
      _sequenceHashToIDs[seqHash]?.add(entityUpdated.id);
    } else {
      addEntity(entityUpdated);
    }
  }

  /// WORKAROUND for a bug in bio_flutter (0.0.12), can be removed once it is fixed upstream:
  /// - CustomAttributes.merge(failOnConflict: false) discards the result of addAll(), so all columns that only
  ///   exist in the loaded data (e.g. cluster and split columns) are lost.
  /// - Taxonomy.merge() prefers the imported taxonomy even if it is unknown.
  ///
  /// Rule: columns that only exist in the loaded data are kept; for columns in both, the imported value wins
  @override
  Protein mergeEntities(Protein imported, Protein existing) {
    final Map<String, String> attributes = existing.attributes.toMap();
    for (final (key, value) in imported.attributes.toMap().entriesRecord) {
      if (value.isNotEmpty || !attributes.containsKey(key)) {
        attributes[key] = value;
      }
    }
    return super.mergeEntities(imported, existing).copyWith(
          attributes: CustomAttributes(attributes),
          taxonomy: imported.taxonomy.isUnknown() ? existing.taxonomy : null,
        );
  }

  /// True if data was loaded, i.e. there is more than the example proteins every new project starts with
  bool get hasUserData => _proteins.keys.any((id) => !exampleProteinIDs.contains(id));

  /// Deleting only the example proteins is no data loss, so the accept summary says so instead of
  /// "Deletes 4 proteins" (A3)
  @override
  String? describeDeletion(Set<String> ids) {
    if (ids.isEmpty || !ids.every(exampleProteinIDs.contains)) {
      return null;
    }
    return ids.length == 1
        ? 'Replaces the example protein your project started with'
        : 'Replaces the ${ids.length} example proteins your project started with';
  }

  @override
  void clearDatabase() {
    _proteins.clear();
    _sequenceHashToIDs.clear();
  }

  @override
  Map<String, String>? getSequences() {
    final result = <String, String>{};
    for (final (id, protein) in _proteins.entriesRecord) {
      result[id] = protein.sequence.seq;
    }
    return result;
  }

  @override
  List<SequenceData> getTrainingData({
    required BiocentralDatabaseColumn targetColumn,
    BiocentralDatabaseColumn? setColumn,
    String? maskColumn,
  }) {
    // TODO Improve and check set value handling
    // Split data writes readable set names ('Training', …); biotrainer needs 'train', 'val', 'test'
    String? getSetValue(Protein protein) => setColumn != null
        ? SplitSet.toBiotrainerSet(protein.attributes[setColumn.name])
        : protein.attributes[targetColumn.name] != null
            ? 'train'
            : 'pred';
    final result = <SequenceData>[];
    for (final protein in databaseToList()) {
      final trainingData = SequenceData(
        (b) => b
          ..seqId = protein.id
          ..seq = protein.sequence.seq
          ..label = protein.attributes[targetColumn.name] ?? ''
          ..set_ = getSetValue(protein)
          ..mask = protein.attributes[maskColumn],
      );
      result.add(trainingData);
    }
    return result;
  }

  @override
  Set<String> getSystemColumns() {
    // Define system columns that should be excluded from training
    return {'id', 'sequence', 'taxonomyID', 'embeddings'};
  }

  @override
  bool containsEntity(String id) {
    return _proteins.containsKey(id);
  }

  @override
  Protein? getEntityById(String id) {
    return _proteins[id];
  }

  @override
  Protein? getEntityByRow(int rowIndex) {
    if (rowIndex >= _proteins.length) {
      return null;
    }
    return _proteins.values.toList()[rowIndex];
  }

  @override
  List<Protein> databaseToList() {
    return List.from(_proteins.values);
  }

  @override
  Map<String, Protein> databaseToMap() {
    return Map.from(_proteins);
  }

  @override
  List<Map<String, dynamic>> entitiesAsMaps() {
    return _proteins.values.map((protein) => protein.toMap()).toList();
  }

  @override
  void syncFromDatabase(Map<String, BioEntity> entities, DatabaseImportMode importMode) async {
    // TODO REFACTOR
    /*
    if (entities.isEmpty) {
      return;
    }

    if (entities.entries.first.value is Protein) {
      importEntities(entities.map((id, entity) => MapEntry(id, entity as Protein)), importMode);
    } else if (entities.entries.first.value is ProteinProteinInteraction) {
      clearDatabase();
      for (BioEntity entity in entities.values) {
        final Protein interactor1 = (entity as ProteinProteinInteraction).interactor1;
        final Protein interactor2 = entity.interactor2;

        updateEntity(interactor1.getID(), interactor1);
        updateEntity(interactor2.getID(), interactor2);
      }
    }
     */
  }

  // *** SEQUENCES ***

  bool hasMissingSequences() {
    for (Protein protein in _proteins.values) {
      if (protein.sequence.isEmpty()) {
        return true;
      }
    }
    return false;
  }

  // ** TAXONOMY ***

  Future<BiocentralDatabaseUpdate<Protein>> addTaxonomyData(Map<int, Taxonomy> taxonomyData) async {
    // TODO ImportMode
    final updateBuilder = BiocentralDatabaseUpdateBuilder<Protein>(DatabaseImportMode.overwrite);
    for (MapEntry<String, Protein> proteinEntry in _proteins.entries) {
      if (taxonomyData.keys.contains(proteinEntry.value.taxonomy.id)) {
        final updatedEntry = proteinEntry.value.copyWith(taxonomy: taxonomyData[proteinEntry.value.taxonomy.id]);
        updateEntity(proteinEntry.key, updatedEntry);
        updateBuilder.addUpdate(updatedEntry.id);
      }
    }
    updateBuilder.setResult(databaseToMap());
    return updateBuilder.collect();
  }

  static Set<int> getTaxonomyIDs(Map<String, Protein> proteins) {
    final Set<int> taxonomyIDs = {};
    for (Protein protein in proteins.values) {
      if (!protein.taxonomy.isUnknown()) {
        taxonomyIDs.add(protein.taxonomy.id);
      }
    }
    return taxonomyIDs;
  }

  // *** EMBEDDINGS ***

  @override
  Map<String, Protein> updateEmbeddings(Map<String, Embedding> newEmbeddings) {
    // TODO IMPORT MODE / MOVE TO EMBEDDINGS DATABASE
    int numberUnknownProteins = 0;

    for (final (seqHash, embedding) in newEmbeddings.entriesRecord) {
      final proteinIDs = _sequenceHashToIDs[seqHash] ?? {};
      if (proteinIDs.isNotEmpty) {
        for (final proteinID in proteinIDs) {
          final protein = getEntityById(proteinID);
          _proteins[proteinID] = protein!.copyWith(embeddings: protein.embeddings.addEmbedding(embedding: embedding));
        }
      } else {
        numberUnknownProteins++;
      }
    }

    if (numberUnknownProteins > 0) {
      logger.w('Number unknown proteins from embeddings: $numberUnknownProteins');
    }
    return Map.from(_proteins);
  }
  List<String> getAvailableClusterColumns() {
    final keys = getAllCustomAttributeKeys();
    return keys.where((key) {
      if (key.startsWith('MMseqs2-Cluster')) {
        return true; // Created by the cluster command
      }
      final lower = key.toLowerCase();
      // Name-based guesses (e.g. UniRef "RepID") only count if they actually group proteins
      return (lower.contains('cluster') || lower == 'repid') && _groupsProteins(key);
    }).toList()..sort();
  }

  /// Cluster column that was added most recently (attribute insertion order; names carry no timestamp)
  String? getNewestClusterColumn() {
    final clusterColumns = getAvailableClusterColumns().toSet();
    return getAllCustomAttributeKeys().where(clusterColumns.contains).lastOrNull;
  }

  /// True if at least two proteins share a value of [key]; a column with only unique values (an ID) can't group
  bool _groupsProteins(String key) {
    final values = _proteins.values.map((protein) => protein.attributes[key]).nonNulls.where((v) => v.isNotEmpty);
    return values.toSet().length < values.length;
  }
  /// True if a split column with training/validation/test values exists. Stricter than [getSetColumns], which
  /// accepts every column with "set" in its name (e.g. "ExtractedDataset")
  bool get hasSplitData {
    final Set<String> splitValues = {
      for (final set in SplitSet.values.where((set) => set.isPartition)) ...[set.name, set.biotrainerName],
    };
    return _proteins.values.any(
      (protein) => protein.attributes
          .toMap()
          .entries
          .any((entry) => entry.key.toLowerCase().contains('set') && splitValues.contains(entry.value)),
    );
  }

  // True if at least one cluster assignment column exists in the dataset
  bool get hasClusteringData => getAvailableClusterColumns().isNotEmpty;
}

/*
  void handleGridChangedEvent(PlutoGridOnChangedEvent event) {
    int columnIndex = event.columnIdx;
    int rowIndex = event.rowIdx;
    if (event.value != event.oldValue) {
      if (isNewlyAddedRow(columnIndex, rowIndex)) {
        addProtein(Protein(event.value));
      } else {
        _updateProteinFromPlutoGrid(columnIndex, rowIndex, event.value);
      }
    }
  }
    bool isNewlyAddedRow(int columnIndex, int rowIndex) {
    return rowIndex > (_proteins.length - 1) && columnIndex == 0;
  }
    void _updateProteinFromPlutoGrid(int columnIndex, int rowIndex, String value) {
    String proteinToChangeID = _proteinIDs[rowIndex];
    Protein toChange = _proteins[proteinToChangeID]!;
    _proteins[proteinToChangeID] = _copyProteinByColumnIndex(toChange, columnIndex, value);
  }

  Protein _copyProteinByColumnIndex(Protein toChange, int columnIndex, String value) {
    Map<String, String> newAttributes = Map.from(toChange.attributes.toMap());
    switch (columnIndex) {
      case 0:
        return toChange.copyWith(id: value);
      case 1:
        return toChange.copyWith(sequence: AminoAcidSequence(value));
      case 2:
        newAttributes["TARGET"] = value;
        return toChange.copyWith(attributes: newAttributes);
      case 3:
        newAttributes["SET"] = value;
        return toChange.copyWith(attributes: newAttributes);
    }
    return toChange;
  }
  */
