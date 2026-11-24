from typing import Any, Callable, Dict, List, Optional, Tuple

from .hbi_service import HBICancelled, compute_hbi_cluster_metrics, compute_seed_scan
from ..proteins.proteins_task import run_pymmseqs_clustering
from ..server_management import (
    TaskInterface,
    TaskDTO,
    TaskStatus,
    TaskManager,
    HBIProgress,
    HBILeakageResult,
    SeedHBIResult,
)


class HBILeakageCheckTask(TaskInterface):
    """
    Leakage check of a planned split as a background task: cluster HBI and split HBI for several seeds.
    Only the newest check of a client runs to the end; older ones stop at the next step
    """

    KIND = "hbi_leakage_check"

    def __init__(
        self,
        task_id: str,
        user_id: str,
        sequences: Dict[str, str],
        labels: Dict[str, Any],
        clusters: Optional[Dict[str, List[str]]],
        sequence_identity_threshold: float,
        splits: Dict[int, Tuple[List[str], List[str]]],
        evalue_cutoff: float,
        min_seq_id: float,
        is_numeric: bool,
        iterations: int,
    ):
        self.task_id = task_id
        self.user_id = user_id
        self.sequences = sequences
        self.labels = labels
        self.clusters = clusters
        self.sequence_identity_threshold = sequence_identity_threshold
        self.splits = splits
        self.evalue_cutoff = evalue_cutoff
        self.min_seq_id = min_seq_id
        self.is_numeric = is_numeric
        self.iterations = iterations

    def run_task(self, update_dto_callback: Callable) -> TaskDTO:
        task_manager = TaskManager()

        def should_continue() -> bool:
            return task_manager.is_latest_task(self.KIND, self.user_id, self.task_id)

        def check_cancelled():
            if not should_continue():
                raise HBICancelled()

        def report(phase: str, message: str, current: int, total: int):
            update_dto_callback(
                TaskDTO(
                    status=TaskStatus.RUNNING,
                    hbi_progress=HBIProgress(phase=phase, message=message, current=current, total=total),
                )
            )

        def report_seed_scan(phase: str, current: int, total: int):
            if phase == "search":
                report(phase, "Searching for similar sequences", current, total)
            else:
                report(phase, f"Comparing splits: seed {current + 1} of {total}", current, total)

        try:
            check_cancelled()
            clusters = self.clusters
            new_clusters = None
            if clusters is None:
                report("clustering", "Clustering sequences", 0, 1)
                new_clusters = run_pymmseqs_clustering(
                    sequence_data=self.sequences,
                    sequence_identity_threshold=self.sequence_identity_threshold,
                )
                clusters = new_clusters
                check_cancelled()

            cluster_metrics = compute_hbi_cluster_metrics(
                clusters=clusters,
                labels=self.labels,
                is_numeric=self.is_numeric,
                iterations=self.iterations,
            )
            check_cancelled()

            scan_results = compute_seed_scan(
                sequences=self.sequences,
                labels=self.labels,
                splits=self.splits,
                evalue_cutoff=self.evalue_cutoff,
                min_seq_id=self.min_seq_id,
                is_numeric=self.is_numeric,
                iterations=self.iterations,
                on_progress=report_seed_scan,
                should_continue=should_continue,
            )
        except HBICancelled:
            return TaskDTO.errored("Replaced by a newer leakage check")
        except Exception as e:
            return TaskDTO.errored(f"Leakage check failed: {str(e)}")

        return TaskDTO(
            status=TaskStatus.FINISHED,
            hbi_result=HBILeakageResult(
                cluster_metrics=cluster_metrics,
                clusters=new_clusters,
                seed_results=[
                    SeedHBIResult(
                        seed=seed,
                        metrics=metrics,
                        hits_found=hits_found,
                        evaluated_queries=metrics[0].sample_size if metrics else 0,
                    )
                    for seed, (metrics, hits_found) in scan_results.items()
                ],
            ),
        )
