import os
import time
import torch
import shutil
import hashlib
import tempfile
from pathlib import Path
from typing import Dict, Any, List, Tuple, Callable, Optional
import pandas as pd

from ..utils.mmseqs_utils import mmseqs_easy_search
from biotrainer.shared import Bootstrapper
from biotrainer.shared.metrics import (SequenceClassificationMetricsCalculator, SequenceRegressionMetricsCalculator)
from biotrainer_core.data_classes.metrics import BootstrappedMetric

from ..utils import get_logger

logger = get_logger(__name__)


RESULT_COLUMNS = ["query", "target", "fident", "alnlen", "evalue", "bits"]

# All-vs-all search results are cached on disk per dataset, so changing seeds, ratio or target reuses them.
# The file storage is shared by the server and the worker processes
HBI_CACHE_DIR = Path(os.environ.get("FILES_DATA_DIR", "./storage/files")) / "hbi_cache"
HBI_CACHE_MAX_AGE_SECONDS = 24 * 3600
HBI_CACHE_MAX_BYTES = 2 * 1024 ** 3

# The HBI only needs the best train hit of every query, but MMseqs2 aligns every prefilter candidate,
# which dominates the runtime (Exo-Tox, 11,478 sequences: 219 s -> 13 s, same HBI on 5 seeds, see H-01).
# Alignment stops after this many accepted hits per query (prefilter order, so the best hits come first)
HBI_SEARCH_MAX_ACCEPT = 50
# 1 = score and e-value only, without the backtrace that fident and alnlen need (both unused by the HBI)
HBI_SEARCH_ALIGNMENT_MODE = 1
# The seed scan searches with a cutoff loose enough for train sets down to this fraction of the residues
HBI_SEARCH_MIN_TRAIN_FRACTION = 0.5


class HBICancelled(Exception):
    """Raised when a newer leakage check of the same client replaced this one"""


def _sequences_hash(sequences: Dict[str, str]) -> str:
    digest = hashlib.sha256()
    for seq_id, seq in sorted(sequences.items()):
        digest.update(f"{seq_id}\t{seq}\n".encode("utf-8"))
    return digest.hexdigest()


def _cache_prefix(sequences: Dict[str, str], min_seq_id: float, max_seqs: int) -> str:
    return (
        f"{_sequences_hash(sequences)}_id{min_seq_id:g}_max{max_seqs}"
        f"_acc{HBI_SEARCH_MAX_ACCEPT}_am{HBI_SEARCH_ALIGNMENT_MODE}_e"
    )


def _purge_hbi_cache() -> None:
    """Deletes cache files older than a day, then the oldest ones while the cache is larger than its limit"""
    if not HBI_CACHE_DIR.exists():
        return
    now = time.time()
    files = []
    for path in HBI_CACHE_DIR.glob("*.parquet"):
        try:
            stat = path.stat()
        except FileNotFoundError:
            continue
        if now - stat.st_mtime > HBI_CACHE_MAX_AGE_SECONDS:
            path.unlink(missing_ok=True)
        else:
            files.append((stat.st_mtime, stat.st_size, path))
    total = sum(size for _, size, _ in files)
    for _, size, path in sorted(files):
        if total <= HBI_CACHE_MAX_BYTES:
            break
        path.unlink(missing_ok=True)
        total -= size


def _read_cached_hits(prefix: str, evalue_cutoff: float) -> Optional[pd.DataFrame]:
    """
    A cached search with an equal or looser e-value cutoff contains all hits of a stricter one
    (same sequences, same database), so it is filtered instead of searching again
    """
    if not HBI_CACHE_DIR.exists():
        return None
    for path in HBI_CACHE_DIR.glob(f"{prefix}*.parquet"):
        try:
            cached_cutoff = float(path.name[len(prefix):-len(".parquet")])
        except ValueError:
            continue
        if cached_cutoff >= evalue_cutoff:
            try:
                hits = pd.read_parquet(path)
            except Exception as e:
                logger.warning(f"Unreadable HBI cache file {path.name}: {e}")
                continue
            os.utime(path)  # Recently used entries are kept longest
            return hits[hits["evalue"] <= evalue_cutoff].copy()
    return None


def get_all_vs_all_hits(
        sequences: Dict[str, str],
        evalue_cutoff: float,
        min_seq_id: float,
        max_seqs: int,
) -> Tuple[pd.DataFrame, bool]:
    """
    All-vs-all easy_search of [sequences] (identical ids excluded), from the cache if possible.
    returns the hits and whether they came from the cache
    """
    prefix = _cache_prefix(sequences, min_seq_id, max_seqs)
    try:
        cached = _read_cached_hits(prefix, evalue_cutoff)
    except Exception as e:
        logger.warning(f"HBI cache lookup failed: {e}")
        cached = None
    if cached is not None:
        return cached, True

    hits = run_easy_search_all_hits(
        train_seqs=sequences,
        query_seqs=sequences,
        evalue_cutoff=evalue_cutoff,
        min_seq_id=min_seq_id,
        exclude_identical_id=True,
        max_seqs=max_seqs,
        max_accept=HBI_SEARCH_MAX_ACCEPT,
        alignment_mode=HBI_SEARCH_ALIGNMENT_MODE,
    )
    try:
        HBI_CACHE_DIR.mkdir(parents=True, exist_ok=True)
        _purge_hbi_cache()
        # repr keeps the exact float, a rounded name could look stricter than the search was
        target = HBI_CACHE_DIR / f"{prefix}{evalue_cutoff!r}.parquet"
        temp = target.with_suffix(f".{os.getpid()}.tmp")
        hits[RESULT_COLUMNS].to_parquet(temp, index=False)
        os.replace(temp, target)  # Atomic, so parallel readers never see a half-written file
    except Exception as e:
        logger.warning(f"Could not write HBI cache: {e}")
    return hits, False


def select_top_hits(hits_df: pd.DataFrame) -> pd.DataFrame:
    """Keeps the best hit (lowest evalue, then highest bitscore) for every query"""
    if hits_df.empty:
        return pd.DataFrame(columns=RESULT_COLUMNS)
    return (
        hits_df.sort_values(by=["query", "evalue", "bits"], ascending=[True, True, False])
        .groupby("query", as_index=False)
        .first()
    )


def run_easy_search_lookup(
        train_seqs: Dict[str, str],
        query_seqs: Dict[str, str],
        evalue_cutoff: float = 10.0,
        min_seq_id: float = 0.0,
        exclude_identical_id: bool = False,
) -> pd.DataFrame:
    """
    Executes an mmseqs2 easy_search lookup

    target = train sequences
    query sequences = test or val sequences

    returns a dataframe with the best hit (according to the evalue and bitscore) for every found query sequence
    """
    return select_top_hits(
        run_easy_search_all_hits(
            train_seqs=train_seqs,
            query_seqs=query_seqs,
            evalue_cutoff=evalue_cutoff,
            min_seq_id=min_seq_id,
            exclude_identical_id=exclude_identical_id,
        )
    )


def run_easy_search_all_hits(
        train_seqs: Dict[str, str],
        query_seqs: Dict[str, str],
        evalue_cutoff: float = 10.0,
        min_seq_id: float = 0.0,
        exclude_identical_id: bool = False,
        max_seqs: int = 300,
        max_accept: int = 2147483647,
        alignment_mode: int = 3,
) -> pd.DataFrame:
    """
    Executes an mmseqs2 easy_search and returns all hits that pass the thresholds
    """

    if not train_seqs or not query_seqs:
        return pd.DataFrame(columns=RESULT_COLUMNS)

    temp_dir = tempfile.mkdtemp(prefix="mmseqs_hbi_lookup_")

    try:
        query_fasta = os.path.join(temp_dir, "query.fasta")
        target_fasta = os.path.join(temp_dir, "target.fasta")
        out_tsv = os.path.join(temp_dir, "hbi_lookup_hits.tsv")

        with open(query_fasta, "w", encoding="utf-8") as f_q:
            for seq_id, seq in query_seqs.items():
                f_q.write(f">{seq_id}\n{seq}\n")

        with open(target_fasta, "w", encoding="utf-8") as f_t:
            for seq_id, seq in train_seqs.items():
                f_t.write(f">{seq_id}\n{seq}\n")

        parser = mmseqs_easy_search(
            query_fasta=query_fasta,
            target_fasta=target_fasta,
            alignment_file=out_tsv,
            tmp_dir=temp_dir,
            e=evalue_cutoff,
            min_seq_id=min_seq_id,
            max_seqs=max_seqs,
            max_accept=max_accept,
            alignment_mode=alignment_mode,
            format_output="query,target,fident,alnlen,evalue,bits",
        )

        df_hits = parser.to_pandas()

        if df_hits.empty:
            return pd.DataFrame(columns=RESULT_COLUMNS)

        if exclude_identical_id:
            df_hits = df_hits[df_hits["query"] != df_hits["target"]].copy()
            if df_hits.empty:
                return pd.DataFrame(columns=RESULT_COLUMNS)

        df_hits["evalue"] = df_hits["evalue"].astype(float)
        df_hits["bits"] = df_hits["bits"].astype(float)
        df_hits["fident"] = df_hits["fident"].astype(float)
        return df_hits

    finally:
        shutil.rmtree(temp_dir, ignore_errors=True)


def _bootstrap_predictions(
        targets_map: Dict[str, Any],
        predictions_map: Dict[str, Any],
        valid_ids: List[str],
        is_numeric: bool,
        iterations: int,
        confidence_level: float = 0.05,
) -> List[BootstrappedMetric]:
    if not valid_ids:
        return []
    all_predictions_dict = {}
    all_targets_dict = {}

    if is_numeric:
        for seq_id in valid_ids:
            all_targets_dict[seq_id] = torch.tensor(float(targets_map[seq_id]), dtype=torch.float32)
            all_predictions_dict[seq_id] = torch.tensor(float(predictions_map[seq_id]), dtype=torch.float32)
        metrics_calc = SequenceRegressionMetricsCalculator(device="cpu", n_classes=1)
    else:
        all_unique_labels = sorted(list(set(targets_map.values()) | set(predictions_map.values())))
        label_to_idx = {label: idx for idx, label in enumerate(all_unique_labels)}
        n_classes = len(all_unique_labels)

        for seq_id in valid_ids:
            true_idx = label_to_idx[targets_map[seq_id]]
            pred_idx = label_to_idx[predictions_map[seq_id]]
            all_targets_dict[seq_id] = torch.tensor(true_idx, dtype=torch.long)
            all_predictions_dict[seq_id] = torch.tensor(pred_idx, dtype=torch.long)

        metrics_calc = SequenceClassificationMetricsCalculator(device="cpu", n_classes=n_classes)

    return Bootstrapper._do_bootstrapping(
        iterations=iterations,
        sample_size=len(valid_ids),
        confidence_level=confidence_level,
        seq_ids=valid_ids,
        all_predictions_dict=all_predictions_dict,
        all_targets_dict=all_targets_dict,
        metrics_calculator=metrics_calc.reset(),
    )


def compute_hbi_metrics_from_lookup(
        train_labels: Dict[str, Any],
        query_labels: Dict[str, Any],
        top_hits_df: pd.DataFrame,
        is_numeric: bool = False,
        iterations: int = 30,
        confidence_level: float = 0.05,
) -> List[BootstrappedMetric]:
    """
    Transfers labels from nearest training neighbor to queries and computes bootstrapped metrics across iterations using Biotrainers predefined Bootstrapper.
    """

    if top_hits_df.empty or not query_labels or not train_labels:
        return []

    hit_map = dict(zip(top_hits_df["query"], top_hits_df["target"]))
    valid_query_ids = [
        q_id for q_id in query_labels
        if q_id in hit_map and hit_map[q_id] in train_labels
    ]

    targets_map = {q_id: query_labels[q_id] for q_id in valid_query_ids}
    predictions_map = {q_id: train_labels[hit_map[q_id]] for q_id in valid_query_ids}

    return _bootstrap_predictions(
        targets_map=targets_map,
        predictions_map=predictions_map,
        valid_ids=valid_query_ids,
        is_numeric=is_numeric,
        iterations=iterations,
        confidence_level=confidence_level,
    )


def compute_seed_scan(
        sequences: Dict[str, str],
        labels: Dict[str, Any],
        splits: Dict[int, Tuple[List[str], List[str]]],
        evalue_cutoff: float = 10.0,
        min_seq_id: float = 0.0,
        is_numeric: bool = False,
        iterations: int = 30,
        on_progress: Optional[Callable[[str, int, int], None]] = None,
        should_continue: Optional[Callable[[], bool]] = None,
) -> Dict[int, Tuple[List[BootstrappedMetric], int]]:
    """
    Computes split HBI metrics for several splits of the same dataset (e.g. one per seed).

    Runs a single all-vs-all easy_search and restricts the hits to (query -> train) pairs of each split.
    E-values scale with the target database size, so they are rescaled from the full dataset to each
    train set to match a separate easy_search against the train set only.

    splits: seed -> (train_ids, query_ids)
    on_progress: called with (phase, current, total), phase is "search" or "seeds"
    should_continue: checked between the steps, raises HBICancelled if it returns False
    returns seed -> (bootstrapped metrics, number of queries with a train hit)
    """
    if not splits:
        return {}

    total_residues = sum(len(seq) for seq in sequences.values())
    train_residues = {
        seed: sum(len(sequences[seq_id]) for seq_id in train_ids if seq_id in sequences)
        for seed, (train_ids, _) in splits.items()
    }
    smallest_train_fraction = min(train_residues.values()) / total_residues if total_residues else 0
    if smallest_train_fraction == 0:
        return {seed: ([], 0) for seed in splits}

    def check_cancelled():
        if should_continue is not None and not should_continue():
            raise HBICancelled()

    # Loosen the search cutoff so that every hit passing the rescaled cutoff of any split is kept.
    # It covers train sets down to HBI_SEARCH_MIN_TRAIN_FRACTION, so ratio changes reuse the cached search.
    # max_seqs is raised so the best hit inside the train set is never truncated by the prefilter
    if on_progress:
        on_progress("search", 0, 1)
    all_hits, _ = get_all_vs_all_hits(
        sequences=sequences,
        evalue_cutoff=evalue_cutoff / min(smallest_train_fraction, HBI_SEARCH_MIN_TRAIN_FRACTION),
        min_seq_id=min_seq_id,
        max_seqs=max(300, len(sequences)),
    )
    check_cancelled()

    results = {}
    for index, (seed, (train_ids, query_ids)) in enumerate(splits.items()):
        if on_progress:
            on_progress("seeds", index, len(splits))
        split_hits = all_hits[all_hits["query"].isin(set(query_ids)) & all_hits["target"].isin(set(train_ids))].copy()
        split_hits["evalue"] = split_hits["evalue"] * (train_residues[seed] / total_residues)
        top_hits = select_top_hits(split_hits[split_hits["evalue"] <= evalue_cutoff])

        metrics = compute_hbi_metrics_from_lookup(
            train_labels={seq_id: labels[seq_id] for seq_id in train_ids if seq_id in labels},
            query_labels={seq_id: labels[seq_id] for seq_id in query_ids if seq_id in labels},
            top_hits_df=top_hits,
            is_numeric=is_numeric,
            iterations=iterations,
        )
        results[seed] = (metrics, len(top_hits))
        check_cancelled()
    return results


def compute_hbi_cluster_metrics(
        clusters: Dict[str, List[str]],
        labels: Dict[str, Any],
        is_numeric: bool = False,
        iterations: int = 30,
        confidence_level: float = 0.05,
        include_centroids_as_members: bool = False,
) -> List[BootstrappedMetric]:
    if not clusters or not labels:
        return []

    valid_member_ids = []
    predictions_map = {}
    targets_map = {}

    for centroid_id, members in clusters.items():
        if centroid_id not in labels:
            continue

        for member_id in members:
            if not include_centroids_as_members and member_id == centroid_id:
                continue

            if member_id in labels:
                valid_member_ids.append(member_id)
                targets_map[member_id] = labels[member_id]
                predictions_map[member_id] = labels[centroid_id]

    valid_member_ids = list(dict.fromkeys(valid_member_ids))

    return _bootstrap_predictions(
        targets_map=targets_map,
        predictions_map=predictions_map,
        valid_ids=valid_member_ids,
        is_numeric=is_numeric,
        iterations=iterations,
        confidence_level=confidence_level,
    )
