import os

from pymmseqs.config import EasyClusterConfig, EasyLinClustConfig, EasySearchConfig
from pymmseqs.parsers import EasySearchParser


def get_mmseqs_threads() -> int:
    """
    Number of CPU threads for MMseqs2. Defaults to half of the cores, so a long search
    doesn't block the rest of the server. Can be set with the MMSEQS_THREADS environment variable
    """
    configured = os.environ.get("MMSEQS_THREADS")
    if configured:
        try:
            return max(1, int(configured))
        except ValueError:
            pass
    return max(1, (os.cpu_count() or 2) // 2)


# The pymmseqs wrapper functions (easy_search, easy_cluster, easy_linclust) always use all cores,
# so their configs are called directly here, with the same defaults plus the thread limit


def mmseqs_easy_search(
    query_fasta: str,
    target_fasta: str,
    alignment_file: str,
    tmp_dir: str,
    e: float,
    min_seq_id: float,
    max_seqs: int,
    format_output: str,
    max_accept: int = 2147483647,
    alignment_mode: int = 3,
) -> EasySearchParser:
    config = EasySearchConfig(
        query_fasta=query_fasta,
        target_fasta_or_db=target_fasta,
        alignment_file=alignment_file,
        tmp_dir=tmp_dir,
        s=5.7,
        e=e,
        min_seq_id=min_seq_id,
        c=0.0,
        max_seqs=max_seqs,
        max_accept=max_accept,
        alignment_mode=alignment_mode,
        format_mode=4,
        translate=False,
        translation_table=1,
        translation_mode=0,
        search_type=0,
        format_output=format_output,
        threads=get_mmseqs_threads(),
    )
    config.run()
    return EasySearchParser(config)


def mmseqs_easy_cluster(fasta_file: str, cluster_prefix: str, tmp_dir: str, min_seq_id: float) -> None:
    EasyClusterConfig(
        fasta_files=fasta_file,
        cluster_prefix=cluster_prefix,
        tmp_dir=tmp_dir,
        min_seq_id=min_seq_id,
        s=4.0,
        c=0.8,
        cov_mode=0,
        e=0.001,
        cluster_mode=0,
        gpu=0,
        threads=get_mmseqs_threads(),
    ).run()


def mmseqs_easy_linclust(fasta_file: str, cluster_prefix: str, tmp_dir: str, min_seq_id: float) -> None:
    EasyLinClustConfig(
        fasta_files=fasta_file,
        cluster_prefix=cluster_prefix,
        tmp_dir=tmp_dir,
        min_seq_id=min_seq_id,
        c=0.8,
        cov_mode=0,
        e=0.001,
        cluster_mode=0,
        kmer_per_seq=21,
        kmer_per_seq_scale="aa:0.000,nucl:0.200",
        gpu=0,
        threads=get_mmseqs_threads(),
    ).run()
