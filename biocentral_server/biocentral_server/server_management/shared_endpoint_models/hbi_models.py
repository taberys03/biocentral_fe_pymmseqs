from typing import Dict, List, Optional

from biotrainer_core.data_classes.metrics import BootstrappedMetric
from pydantic import BaseModel, Field


class SeedHBIResult(BaseModel):
    seed: int = Field(..., description="Seed that generated the split")
    metrics: List[BootstrappedMetric] = Field(..., description="Bootstrapped evaluation metrics")
    hits_found: int = Field(..., description="Number of queries with homologous hits in train")
    evaluated_queries: int = Field(..., description="Number of queries successfully evaluated")


class HBIProgress(BaseModel):
    phase: str = Field(..., description="Current step: clustering, search or seeds")
    message: str = Field(..., description="Readable description of the current step")
    current: int = Field(..., description="Finished units of the current step")
    total: int = Field(..., description="Total units of the current step")


class HBILeakageResult(BaseModel):
    cluster_metrics: List[BootstrappedMetric] = Field(..., description="Cluster HBI (cluster representative -> member)")
    clusters: Optional[Dict[str, List[str]]] = Field(
        default=None, description="Clusters computed for the request (rep_id -> members), if it asked for a new clustering"
    )
    seed_results: List[SeedHBIResult] = Field(..., description="Split HBI per seed, empty if no splits were sent")
