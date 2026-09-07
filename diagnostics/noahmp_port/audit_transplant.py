#!/usr/bin/env python3
"""Audit the standalone Noah-MP transplant, its generator chain, and live WRF.

For files present at the generator chain's root, ``input_sha256`` is the root
file hash and must equal the pristine pinned-upstream hash.  A genuinely new
file has no root/upstream input hash; its audited creation edge and subsequent
lineage are recorded in ``reason`` instead.  The ledger's ``match`` column
compares the root hash with the live pre-port WRF file, whose four profiler
carrier differences are verified separately.
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from pathlib import Path, PurePosixPath


PINNED_UPSTREAM_COMMIT = "5da0b241e48ecfd9a2a1bd667ed554765856d589"
EXPECTED_UPSTREAM_F90_COUNT = 224
EXPECTED_CLASS_COUNTS = {
    "verbatim": 128,
    "use_rebase": 11,
    "reauthor": 1,
    "new": 8,
    "unchanged": 19,
}
EXPECTED_CHANGED_COUNT = 148
EXPECTED_NEW_BASENAMES = {
    "ForcingSoaVarType.F90",
    "ConfigSoaVarType.F90",
    "BiochemSoaVarType.F90",
    "WaterSoaVarType.F90",
    "EnergySoaVarType.F90",
    "SoaAllocMod.F90",
    "WaterSoaAllocMod.F90",
    "NoahmpStatusMod.F90",
}
REAUTHOR_PATH = PurePosixPath("drivers/hrldas/NoahmpDriverMainMod.F90")
PEDOTRANSFER_PATH = PurePosixPath("drivers/hrldas/PedoTransferSR2006Mod.F90")
TRANSFER_RE = re.compile(
    r"drivers/hrldas/[^/]+Var(?:In|Out)TransferMod\.F90\Z"
)
SHA256_RE = re.compile(r"[0-9a-f]{64}\Z")
LEDGER_COLUMNS = (
    "path",
    "class",
    "input_sha256",
    "wrf_pre_sha256",
    "match",
    "reason",
)


@dataclass(frozen=True)
class EdgeRecord:
    input_sha256: str
    output_sha256: str
    input_kind: str = "parent"
    external_source: Path | None = None


@dataclass
class ChainEdge:
    name: str
    generator: str
    source_root: Path
    target_root: Path
    records: dict[PurePosixPath, EdgeRecord]
    structural_problems: list[str]
    path_problems: dict[PurePosixPath, list[str]] = field(
        default_factory=lambda: defaultdict(list)
    )


@dataclass(frozen=True)
class ChainProof:
    proven: bool
    introduction: str
    issues: tuple[str, ...]


@dataclass(frozen=True)
class CarrierEntry:
    raw_pre_sha256: str
    normalized_pre_sha256: str
    post_sha256: str


@dataclass(frozen=True)
class LedgerRow:
    path: str
    file_class: str
    input_sha256: str
    wrf_pre_sha256: str
    match: str
    reason: str
    upstream_sha256: str


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def run_git(checkout: Path, *arguments: str) -> str:
    completed = subprocess.run(
        ["git", "-C", str(checkout), *arguments],
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )
    return completed.stdout.strip()


def verify_upstream_checkout(upstream_root: Path) -> tuple[str, int]:
    try:
        head = run_git(upstream_root, "rev-parse", "HEAD")
        status = run_git(
            upstream_root,
            "status",
            "--porcelain=v1",
            "--untracked-files=all",
        )
    except (OSError, subprocess.CalledProcessError) as error:
        raise RuntimeError(f"cannot inspect upstream checkout: {error}") from error

    if head != PINNED_UPSTREAM_COMMIT:
        raise RuntimeError(
            "upstream HEAD mismatch: "
            f"expected {PINNED_UPSTREAM_COMMIT}, found {head}"
        )
    if status:
        raise RuntimeError(
            "upstream checkout is not pristine; git status reports:\n" + status
        )

    f90_count = sum(1 for path in upstream_root.rglob("*.F90") if path.is_file())
    if f90_count != EXPECTED_UPSTREAM_F90_COUNT:
        raise RuntimeError(
            "upstream .F90 count mismatch: "
            f"expected {EXPECTED_UPSTREAM_F90_COUNT}, found {f90_count}"
        )
    return head, f90_count


def load_json_document(manifest_path: Path) -> dict[str, object]:
    try:
        document = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        raise RuntimeError(f"cannot read {manifest_path}: {error}") from error
    if not isinstance(document, dict):
        raise RuntimeError(f"manifest is not a JSON object: {manifest_path}")
    return document


def file_signature(path: Path) -> tuple[str, str, int]:
    """Return a byte-sensitive signature without following symlinks."""
    if path.is_symlink():
        return ("symlink", os.readlink(path), 0)
    if path.is_file():
        return ("file", sha256_file(path), path.stat().st_mode & 0o111)
    raise ValueError(f"not a file or symlink: {path}")


def tree_inventory(root: Path, exclude_git: bool = False) -> dict[PurePosixPath, tuple[str, str, int]]:
    inventory: dict[PurePosixPath, tuple[str, str, int]] = {}
    for path in sorted(root.rglob("*")):
        relative = PurePosixPath(path.relative_to(root).as_posix())
        if exclude_git and relative.parts and relative.parts[0] == ".git":
            continue
        if path.is_symlink() or path.is_file():
            inventory[relative] = file_signature(path)
    return inventory


def compare_source_trees(
    chain_root: Path, upstream_root: Path
) -> tuple[int, int, list[str]]:
    chain_files = tree_inventory(chain_root, exclude_git=True)
    upstream_files = tree_inventory(upstream_root, exclude_git=True)
    problems: list[str] = []
    for relative in sorted(chain_files.keys() - upstream_files.keys(), key=PurePosixPath.as_posix):
        problems.append(f"chain root has extra source file: {relative.as_posix()}")
    for relative in sorted(upstream_files.keys() - chain_files.keys(), key=PurePosixPath.as_posix):
        problems.append(f"chain root is missing upstream source file: {relative.as_posix()}")
    for relative in sorted(chain_files.keys() & upstream_files.keys(), key=PurePosixPath.as_posix):
        if chain_files[relative] != upstream_files[relative]:
            problems.append(f"chain root differs from pinned upstream: {relative.as_posix()}")
    return len(chain_files), len(upstream_files), problems


def checked_hash(value: object, label: str, problems: list[str]) -> str:
    if not isinstance(value, str) or not SHA256_RE.fullmatch(value):
        problems.append(f"{label} has invalid SHA-256 {value!r}")
        return ""
    return value


def strip_phys_noahmp(path_value: str) -> PurePosixPath | None:
    path = PurePosixPath(path_value)
    try:
        return path.relative_to("phys/noahmp")
    except ValueError:
        return None


def record_collection_items(
    collection: object, label: str, problems: list[str]
) -> list[tuple[str, dict[str, object]]]:
    if isinstance(collection, dict):
        items: list[tuple[str, dict[str, object]]] = []
        for key, value in collection.items():
            if not isinstance(key, str) or not isinstance(value, dict):
                problems.append(f"{label} has a malformed record {key!r}")
                continue
            items.append((key, value))
        return items
    if isinstance(collection, list):
        items = []
        for index, value in enumerate(collection):
            if not isinstance(value, dict) or not isinstance(value.get("path"), str):
                problems.append(f"{label}[{index}] is not a path-keyed object")
                continue
            items.append((value["path"], value))
        return items
    problems.append(f"{label} is neither an object nor an array")
    return []


def records_from_mapping(
    mapping: object,
    path_converter,
    label: str,
    problems: list[str],
    *,
    external_sources: dict[PurePosixPath, Path] | None = None,
    allow_new_token: bool = False,
) -> dict[PurePosixPath, EdgeRecord]:
    records: dict[PurePosixPath, EdgeRecord] = {}
    external_sources = external_sources or {}
    for key, value in record_collection_items(mapping, label, problems):
        relative = path_converter(key)
        if relative is None:
            continue
        if relative in records:
            problems.append(f"{label} maps duplicate path {relative.as_posix()}")
            continue
        input_value = value.get("input_sha256")
        output_hash = checked_hash(
            value.get("output_sha256"),
            f"{label}.{key}.output_sha256",
            problems,
        )
        external_source = external_sources.get(relative)
        if external_source is not None:
            input_kind = "external"
            input_hash = checked_hash(
                input_value, f"{label}.{key}.input_sha256", problems
            )
        elif allow_new_token and input_value == "new":
            input_kind = "new"
            input_hash = "new"
        else:
            input_kind = "parent"
            input_hash = checked_hash(
                input_value, f"{label}.{key}.input_sha256", problems
            )
        records[relative] = EdgeRecord(
            input_sha256=input_hash,
            output_sha256=output_hash,
            input_kind=input_kind,
            external_source=external_source,
        )
    return records


def add_path_problem(edge: ChainEdge, relative: PurePosixPath, detail: str) -> None:
    if detail not in edge.path_problems[relative]:
        edge.path_problems[relative].append(detail)


def validate_edge_record(
    edge: ChainEdge, relative: PurePosixPath, record: EdgeRecord
) -> bool:
    target = edge.target_root / relative
    valid = True
    if not target.is_file() or target.is_symlink():
        add_path_problem(edge, relative, "recorded output is missing or not a regular file")
        return False
    target_hash = sha256_file(target)
    if record.output_sha256 != target_hash:
        add_path_problem(
            edge,
            relative,
            f"recorded output_sha256={record.output_sha256} actual={target_hash}",
        )
        valid = False

    source = edge.source_root / relative
    if record.input_kind == "parent":
        if not source.is_file() or source.is_symlink():
            add_path_problem(edge, relative, "recorded parent input is missing")
            return False
        source_hash = sha256_file(source)
        if record.input_sha256 != source_hash:
            add_path_problem(
                edge,
                relative,
                f"recorded input_sha256={record.input_sha256} parent={source_hash}",
            )
            valid = False
    elif record.input_kind == "external":
        external = record.external_source
        if external is None or not external.is_file() or external.is_symlink():
            add_path_problem(edge, relative, f"external generator input is missing: {external}")
            return False
        external_hash = sha256_file(external)
        if record.input_sha256 != external_hash:
            add_path_problem(
                edge,
                relative,
                f"recorded external input_sha256={record.input_sha256} actual={external_hash}",
            )
            valid = False
    elif record.input_kind == "new":
        if source.exists() or source.is_symlink():
            add_path_problem(edge, relative, "new-file record has an existing parent file")
            valid = False
    else:
        add_path_problem(edge, relative, f"unknown input kind {record.input_kind!r}")
        valid = False
    return valid


def validate_scope_transition(edge: ChainEdge, *, allow_source_only: bool = False) -> None:
    if not edge.source_root.is_dir():
        edge.structural_problems.append(f"source tree is missing: {edge.source_root}")
        return
    if not edge.target_root.is_dir():
        edge.structural_problems.append(f"target tree is missing: {edge.target_root}")
        return
    source_files = tree_inventory(edge.source_root)
    target_files = tree_inventory(edge.target_root)

    for relative, record in edge.records.items():
        validate_edge_record(edge, relative, record)

    for relative in sorted(target_files, key=PurePosixPath.as_posix):
        source_signature = source_files.get(relative)
        target_signature = target_files[relative]
        record = edge.records.get(relative)
        if source_signature is None:
            if record is None or record.input_kind not in {"new", "external"}:
                add_path_problem(edge, relative, "target file has no parent or creation record")
        elif source_signature != target_signature and record is None:
            add_path_problem(edge, relative, "bytes changed without a manifest/generator record")

    if not allow_source_only:
        for relative in sorted(source_files.keys() - target_files.keys(), key=PurePosixPath.as_posix):
            add_path_problem(edge, relative, "parent file disappears at this edge")


def require_document_value(
    document: dict[str, object], key: str, expected: object, label: str, problems: list[str]
) -> None:
    actual = document.get(key)
    if actual != expected:
        problems.append(f"{label}.{key}: expected {expected!r}, found {actual!r}")


def require_manifest_link(
    document: dict[str, object], key: str, predecessor: Path, label: str, problems: list[str]
) -> None:
    if not predecessor.is_file():
        problems.append(f"{label}: predecessor manifest missing: {predecessor}")
        return
    require_document_value(document, key, sha256_file(predecessor), label, problems)


def require_script_tokens(
    script: Path, tokens: tuple[str, ...], label: str, problems: list[str]
) -> None:
    try:
        text = script.read_text(encoding="utf-8")
    except (OSError, UnicodeError) as error:
        problems.append(f"{label}: cannot read generator script: {error}")
        return
    missing = [token for token in tokens if token not in text]
    if missing:
        problems.append(f"{label}: generator path token(s) missing: {missing}")


def validate_full_stage_manifest(
    source_tree: Path,
    target_tree: Path,
    manifest_path: Path,
    manifest_relative: PurePosixPath,
    document: dict[str, object],
    label: str,
    problems: list[str],
    path_problems: dict[PurePosixPath, list[str]] | None = None,
) -> None:
    mapping = document.get("files")
    items = record_collection_items(mapping, f"{label}.files", problems)
    source_files = tree_inventory(source_tree)
    target_files = tree_inventory(target_tree)
    manifest_paths = {PurePosixPath(key) for key, _value in items}
    source_paths = set(source_files)
    if manifest_paths != source_paths:
        missing = sorted(source_paths - manifest_paths, key=PurePosixPath.as_posix)
        extra = sorted(manifest_paths - source_paths, key=PurePosixPath.as_posix)
        problems.append(
            f"{label}.files inventory mismatch: missing="
            f"{[path.as_posix() for path in missing]}, extra="
            f"{[path.as_posix() for path in extra]}"
        )
    expected_target_paths = source_paths | {manifest_relative}
    if set(target_files) != expected_target_paths:
        missing = sorted(expected_target_paths - set(target_files), key=PurePosixPath.as_posix)
        extra = sorted(set(target_files) - expected_target_paths, key=PurePosixPath.as_posix)
        problems.append(
            f"{label} target inventory mismatch: missing="
            f"{[path.as_posix() for path in missing]}, extra="
            f"{[path.as_posix() for path in extra]}"
        )
    for key, value in items:
        relative = PurePosixPath(key)
        if value.get("path") != str(key):
            problems.append(
                f"{label}.files.{key}.path: expected {str(key)!r}, found {value.get('path')!r}"
            )
        source = source_tree / relative
        target = target_tree / relative
        if source.is_file() and not source.is_symlink():
            expected_input = checked_hash(
                value.get("input_sha256"), f"{label}.files.{key}.input_sha256", problems
            )
            actual_input = sha256_file(source)
            if expected_input and expected_input != actual_input:
                noahmp_relative = strip_phys_noahmp(key)
                if path_problems is not None and noahmp_relative is not None:
                    detail = (
                        f"recorded input_sha256={expected_input} "
                        f"parent={actual_input}"
                    )
                    if detail not in path_problems[noahmp_relative]:
                        path_problems[noahmp_relative].append(detail)
                else:
                    detail = (
                        f"stage manifest input mismatch: manifest={expected_input}, "
                        f"actual={actual_input}"
                    )
                    problems.append(f"{label}.files.{key} {detail}")
        if target.is_file() and not target.is_symlink():
            expected_output = checked_hash(
                value.get("output_sha256"), f"{label}.files.{key}.output_sha256", problems
            )
            actual_output = sha256_file(target)
            if expected_output and expected_output != actual_output:
                noahmp_relative = strip_phys_noahmp(key)
                if path_problems is not None and noahmp_relative is not None:
                    detail = (
                        f"recorded output_sha256={expected_output} "
                        f"actual={actual_output}"
                    )
                    if detail not in path_problems[noahmp_relative]:
                        path_problems[noahmp_relative].append(detail)
                else:
                    detail = (
                        f"stage manifest output mismatch: manifest={expected_output}, "
                        f"actual={actual_output}"
                    )
                    problems.append(f"{label}.files.{key} {detail}")


def build_chain(
    repo_root: Path, chain_root: Path, *, wrf_indexed: bool = False
) -> tuple[list[ChainEdge], list[str]]:
    standalone = repo_root / "diagnostics/noahmp_standalone"
    work = standalone / ".work"
    soa = standalone / "soa_c10"
    setup_source_names = (
        "ForcingSoaVarType.F90",
        "ConfigSoaVarType.F90",
        "EnergySoaVarType.F90",
        "BiochemSoaVarType.F90",
        "WaterSoaVarType.F90",
        "WaterSoaAllocMod.F90",
        "SoaAllocMod.F90",
    )
    edges: list[ChainEdge] = []

    s4_tree = work / "s4_specialized_tree"
    s4_manifest_path = s4_tree / "manifest.json"
    s4_document = load_json_document(s4_manifest_path)
    s4_problems: list[str] = []
    require_document_value(
        s4_document,
        "schema",
        "noahmp-s4-specialized-source-v3",
        "S4 manifest",
        s4_problems,
    )
    require_document_value(
        s4_document,
        "upstream_commit",
        PINNED_UPSTREAM_COMMIT,
        "S4 manifest",
        s4_problems,
    )
    specialized_driver = standalone / "specialized/NoahmpDriverMainMod.F90"
    driver_relative = PurePosixPath("drivers/hrldas/NoahmpDriverMainMod.F90")
    dispatch_records = records_from_mapping(
        s4_document.get("dispatch_files"),
        lambda key: PurePosixPath("src") / key,
        "S4 manifest.dispatch_files",
        s4_problems,
    )
    support_records = records_from_mapping(
        s4_document.get("support_files"),
        lambda key: PurePosixPath("drivers/hrldas") / key,
        "S4 manifest.support_files",
        s4_problems,
        external_sources={driver_relative: specialized_driver},
    )
    require_script_tokens(
        standalone / "generate_s4.sh",
        (".work/noahmp", ".work/s4_specialized_tree", "--source-dir", "--output-tree"),
        "root_to_s4",
        s4_problems,
    )
    edges.append(
        ChainEdge(
            "root_to_s4",
            "generate_s4.sh -> generate_s4_specialized.py",
            chain_root,
            s4_tree / "phys/noahmp",
            {**dispatch_records, **support_records},
            s4_problems,
        )
    )

    s4c_tree = work / "s4c_specialized_tree"
    s4c_manifest_path = s4c_tree / "s4c_manifest.json"
    s4c_document = load_json_document(s4c_manifest_path)
    s4c_problems: list[str] = []
    require_document_value(
        s4c_document,
        "schema",
        "noahmp-s4c-specialized-source-v1",
        "S4c manifest",
        s4c_problems,
    )
    require_document_value(
        s4c_document,
        "upstream_commit",
        PINNED_UPSTREAM_COMMIT,
        "S4c manifest",
        s4c_problems,
    )
    require_manifest_link(
        s4c_document, "s4_manifest_sha256", s4_manifest_path, "S4c manifest", s4c_problems
    )
    require_script_tokens(
        standalone / "generate_s4c.sh",
        (".work/s4_specialized_tree", ".work/s4c_specialized_tree", "--s4-tree"),
        "s4_to_s4c",
        s4c_problems,
    )
    edges.append(
        ChainEdge(
            "s4_to_s4c",
            "generate_s4c.sh -> generate_s4c_specialized.py",
            s4_tree / "phys/noahmp",
            s4c_tree / "phys/noahmp",
            records_from_mapping(
                s4c_document.get("transfer_files"),
                lambda key: PurePosixPath("drivers/hrldas") / key,
                "S4c manifest.transfer_files",
                s4c_problems,
            ),
            s4c_problems,
        )
    )

    prior_tree = s4c_tree
    prior_manifest = s4c_manifest_path
    early_specs = (
        (
            "s4c_to_c2",
            "generate_c2.sh -> generate_c2_fixed_locals.py",
            work / "c2_fixed_locals_tree",
            "c2_manifest.json",
            "noahmp-c2-fixed-locals-v1",
            "s4c_manifest_sha256",
            "modified_files",
            "generate_c2.sh",
            (".work/s4c_specialized_tree", ".work/c2_fixed_locals_tree", "--s4c-tree"),
        ),
        (
            "c2_to_c3",
            "generate_c3.sh -> generate_c3_status.py",
            work / "c3_status_tree",
            "c3_manifest.json",
            "noahmp-c3-status-v1",
            "c2_manifest_sha256",
            "modified_files",
            "generate_c3.sh",
            (".work/c2_fixed_locals_tree", ".work/c3_status_tree", "--c2-tree"),
        ),
        (
            "c3_to_c4",
            "generate_c4.sh -> generate_c4_parameters.py",
            work / "c4_parameter_tree",
            "c4_manifest.json",
            "noahmp-c4-immutable-parameters-v1",
            "c3_manifest_sha256",
            "modified_files",
            "generate_c4.sh",
            (".work/c3_status_tree", ".work/c4_parameter_tree", "--c3-tree"),
        ),
    )
    for (
        edge_name,
        generator,
        target_tree,
        manifest_name,
        schema,
        link_key,
        mapping_key,
        wrapper_name,
        wrapper_tokens,
    ) in early_specs:
        manifest_path = target_tree / manifest_name
        document = load_json_document(manifest_path)
        problems: list[str] = []
        require_document_value(document, "schema", schema, f"{edge_name} manifest", problems)
        require_document_value(
            document,
            "upstream_commit",
            PINNED_UPSTREAM_COMMIT,
            f"{edge_name} manifest",
            problems,
        )
        require_manifest_link(document, link_key, prior_manifest, f"{edge_name} manifest", problems)
        require_script_tokens(
            standalone / wrapper_name, wrapper_tokens, edge_name, problems
        )
        edge = ChainEdge(
            edge_name,
            generator,
            prior_tree / "phys/noahmp",
            target_tree / "phys/noahmp",
            records_from_mapping(
                document.get(mapping_key),
                lambda key: PurePosixPath(key),
                f"{edge_name} manifest.{mapping_key}",
                problems,
                allow_new_token=edge_name == "c2_to_c3",
            ),
            problems,
        )
        edges.append(edge)
        prior_tree = target_tree
        prior_manifest = manifest_path

    c5_tree = work / "c5_device_tree"
    c5_manifest_path = c5_tree / "c5_manifest.json"
    c5_document = load_json_document(c5_manifest_path)
    c5_problems: list[str] = []
    require_document_value(
        c5_document, "schema", "noahmp-c5-device-v1", "C5 manifest", c5_problems
    )
    require_document_value(
        c5_document,
        "upstream_commit",
        PINNED_UPSTREAM_COMMIT,
        "C5 manifest",
        c5_problems,
    )
    require_script_tokens(
        standalone / "generate_c5.sh",
        (".work/c4_parameter_tree", ".work/c5_device_tree", "--c4-tree"),
        "c4_to_c5",
        c5_problems,
    )
    edges.append(
        ChainEdge(
            "c4_to_c5",
            "generate_c5.sh -> generate_c5_device.py",
            prior_tree / "phys/noahmp",
            c5_tree / "phys/noahmp",
            records_from_mapping(
                c5_document.get("files"),
                strip_phys_noahmp,
                "C5 manifest.files",
                c5_problems,
            ),
            c5_problems,
        )
    )

    c6_tree = work / "c6_solver_tree"
    c6_manifest_path = standalone / "generated/c6_solver/manifest.json"
    c6_document = load_json_document(c6_manifest_path)
    c6_problems: list[str] = []
    require_document_value(
        c6_document, "source_tree", str(c5_tree.resolve()), "C6 manifest", c6_problems
    )
    require_document_value(
        c6_document, "target_tree", str(c6_tree.resolve()), "C6 manifest", c6_problems
    )
    require_script_tokens(
        standalone / "generate_c6_soil_solver.py",
        ('DEFAULT_SOURCE = ROOT / ".work" / "c5_device_tree"', 'DEFAULT_TARGET = ROOT / ".work" / "c6_solver_tree"'),
        "c5_to_c6",
        c6_problems,
    )
    c6_records: dict[PurePosixPath, EdgeRecord] = {}
    changed_files = c6_document.get("changed_files")
    inputs = c6_document.get("inputs")
    if changed_files != ["phys/noahmp/src/SoilMoistureSolverMod.F90"] or not isinstance(inputs, dict):
        c6_problems.append(
            f"C6 manifest changed_files/inputs are not the reviewed single-file shape: "
            f"changed_files={changed_files!r}, inputs_type={type(inputs).__name__}"
        )
    else:
        changed_key = changed_files[0]
        c6_records[strip_phys_noahmp(changed_key)] = EdgeRecord(
            checked_hash(inputs.get(changed_key), "C6 manifest.inputs solver", c6_problems),
            checked_hash(
                c6_document.get("output_solver_sha256"),
                "C6 manifest.output_solver_sha256",
                c6_problems,
            ),
        )
        for key, expected in inputs.items():
            relative = strip_phys_noahmp(str(key))
            source = c5_tree / str(key)
            expected_hash = checked_hash(expected, f"C6 manifest.inputs.{key}", c6_problems)
            if relative is None or not source.is_file():
                c6_problems.append(f"C6 manifest input path is missing: {key}")
            elif expected_hash and sha256_file(source) != expected_hash:
                c6_problems.append(f"C6 manifest input hash mismatch: {key}")
    edges.append(
        ChainEdge(
            "c5_to_c6",
            "generate_c6_soil_solver.py",
            c5_tree / "phys/noahmp",
            c6_tree / "phys/noahmp",
            c6_records,
            c6_problems,
        )
    )

    c0b_tree = soa / ("c0bwrf_tree" if wrf_indexed else "c0b_tree")
    c0b_problems: list[str] = []
    setup_tokens = [
        ".work/c6_solver_tree",
        'tree_dir="$script_dir/c0b_tree"',
        "cp -a --",
    ]
    if wrf_indexed:
        setup_tokens.extend(
            ("--soa-index-component", "configure_c0b_index.py", "--index-manifest")
        )
    require_script_tokens(
        soa / "setup_c0b.sh",
        tuple(setup_tokens),
        "c6_to_c0b",
        c0b_problems,
    )
    c0b_records: dict[PurePosixPath, EdgeRecord] = {}
    overlay_external_names: set[str] = set()
    if wrf_indexed:
        overlay_path = soa / "c0bwrf_manifest.json"
        overlay = load_json_document(overlay_path)
        require_document_value(
            overlay, "schema_version", 1, "C0B WRF overlay manifest", c0b_problems
        )
        require_document_value(
            overlay,
            "soa_index_component",
            "ColumnIndex",
            "C0B WRF overlay manifest",
            c0b_problems,
        )
        require_document_value(
            overlay,
            "tree",
            c0b_tree.name,
            "C0B WRF overlay manifest",
            c0b_problems,
        )
        overlay_external_names = {"ConfigSoaVarType.F90", "SoaAllocMod.F90"}
        overlay_external = {
            PurePosixPath("src") / name: soa / name
            for name in overlay_external_names
        }
        c0b_records.update(
            records_from_mapping(
                overlay.get("files"),
                strip_phys_noahmp,
                "C0B WRF overlay manifest.files",
                c0b_problems,
                external_sources=overlay_external,
            )
        )
        expected_overlay = {
            PurePosixPath("drivers/hrldas/ConfigVarInTransferMod.F90"),
            PurePosixPath("drivers/hrldas/NoahmpDriverMainMod.F90"),
            PurePosixPath("src/ConfigSoaVarType.F90"),
            PurePosixPath("src/ConfigVarType.F90"),
            PurePosixPath("src/SoaAllocMod.F90"),
        }
        if set(c0b_records) != expected_overlay:
            c0b_problems.append(
                "C0B WRF overlay record inventory mismatch: "
                f"expected={sorted(path.as_posix() for path in expected_overlay)}, "
                f"actual={sorted(path.as_posix() for path in c0b_records)}"
            )
    for name in setup_source_names:
        if name in overlay_external_names:
            continue
        external = soa / name
        relative = PurePosixPath("src") / name
        if not external.is_file():
            c0b_problems.append(f"C0B injected source is missing: {external}")
            input_hash = ""
        else:
            input_hash = sha256_file(external)
        c0b_records[relative] = EdgeRecord(
            input_hash,
            input_hash,
            input_kind="external",
            external_source=external,
        )
    edges.append(
        ChainEdge(
            "c6_to_c0b",
            "soa_c10/setup_c0b.sh",
            c6_tree / "phys/noahmp",
            c0b_tree / "phys/noahmp",
            c0b_records,
            c0b_problems,
        )
    )

    suffix = "wrf" if wrf_indexed else ""
    stage_names = ("s1", "s2", "s3v2", "s4", "s5", "s6", "s7", "s8", "s9")
    generator_names = (
        "generate_s1_forcing.py",
        "generate_s2_biochem.py",
        "generate_s3v2_config.py",
        "generate_s4_water.py",
        "generate_s5_energy.py",
        "generate_s6_biochem.py",
        "generate_s7_config.py",
        "generate_s8_energy.py",
        "generate_s9_water.py",
    )
    stage_specs = []
    prior_label = c0b_tree.name
    prior_stage_tree = c0b_tree
    for stage_name, generator_name in zip(stage_names, generator_names):
        target_label = f"{stage_name}{suffix}_tree"
        target_tree = soa / target_label
        stage_specs.append(
            (
                f"{prior_label.removesuffix('_tree')}_to_{stage_name}",
                generator_name,
                prior_stage_tree,
                target_tree,
                f"{stage_name}_manifest.json",
                prior_label,
                target_label,
            )
        )
        prior_label = target_label
        prior_stage_tree = target_tree
    for edge_name, generator_name, source_tree, target_tree, manifest_name, source_label, target_label in stage_specs:
        manifest_path = target_tree / manifest_name
        document = load_json_document(manifest_path)
        problems: list[str] = []
        require_document_value(document, "source_tree", source_label, f"{edge_name} manifest", problems)
        require_document_value(document, "output_tree", target_label, f"{edge_name} manifest", problems)
        generator_tokens = (
            ("parse_stage_options", "SOA_INDEX_COMPONENT")
            if wrf_indexed
            else (
                f'SOURCE_TREE = SCRIPT_DIR / "{source_label}"',
                f'OUTPUT_TREE = SCRIPT_DIR / "{target_label}"',
            )
        )
        require_script_tokens(soa / generator_name, generator_tokens, edge_name, problems)
        stage_path_problems: dict[PurePosixPath, list[str]] = defaultdict(list)
        validate_full_stage_manifest(
            source_tree,
            target_tree,
            manifest_path,
            PurePosixPath(manifest_name),
            document,
            f"{edge_name} manifest",
            problems,
            stage_path_problems,
        )
        edges.append(
            ChainEdge(
                edge_name,
                f"soa_c10/{generator_name}",
                source_tree / "phys/noahmp",
                target_tree / "phys/noahmp",
                records_from_mapping(
                    document.get("files"),
                    strip_phys_noahmp,
                    f"{edge_name} manifest.files",
                    problems,
                ),
                problems,
                stage_path_problems,
            )
        )

    for index, edge in enumerate(edges):
        validate_scope_transition(edge, allow_source_only=index == 0)

    side_problems = validate_side_branches(repo_root)
    return edges, side_problems


def validate_side_branches(repo_root: Path) -> list[str]:
    standalone = repo_root / "diagnostics/noahmp_standalone"
    soa = standalone / "soa_c10"
    c6_noahmp = standalone / ".work/c6_solver_tree/phys/noahmp"
    problems: list[str] = []

    c10_tree = soa / "c10_soa_tree"
    c10_manifest = load_json_document(c10_tree / "c10b_manifest.json")
    require_document_value(
        c10_manifest,
        "reference_root",
        str(c6_noahmp.resolve()),
        "C10b side-branch manifest",
        problems,
    )
    require_document_value(
        c10_manifest,
        "output_root",
        str((c10_tree / "phys/noahmp").resolve()),
        "C10b side-branch manifest",
        problems,
    )
    c10_files = c10_manifest.get("files")
    if not isinstance(c10_files, dict) or len(c10_files) != 165:
        problems.append(
            f"C10b side-branch manifest expected 165 files, found "
            f"{len(c10_files) if isinstance(c10_files, dict) else 'non-object'}"
        )
    elif isinstance(c10_files, dict):
        output_root = c10_tree / "phys/noahmp"
        for key, value in c10_files.items():
            if not isinstance(value, dict):
                problems.append(f"C10b side-branch malformed file record: {key}")
                continue
            output = output_root / str(key)
            output_hash = checked_hash(
                value.get("output_sha256"), f"C10b side-branch {key} output", problems
            )
            if not output.is_file() or (output_hash and sha256_file(output) != output_hash):
                problems.append(f"C10b side-branch output mismatch: {key}")
            origin = value.get("origin")
            if origin == "reference":
                source = c6_noahmp / str(key)
            elif origin == "workspace_soa_source":
                source_value = value.get("input_source")
                source = Path(str(source_value))
            else:
                problems.append(f"C10b side-branch unknown origin for {key}: {origin!r}")
                continue
            input_hash = checked_hash(
                value.get("input_sha256"), f"C10b side-branch {key} input", problems
            )
            if not source.is_file() or (input_hash and sha256_file(source) != input_hash):
                problems.append(f"C10b side-branch input mismatch: {key}")

    s3_source = soa / "s2_tree"
    s3_target = soa / "s3_tree"
    s3_manifest_path = s3_target / "s3_manifest.json"
    s3_manifest = load_json_document(s3_manifest_path)
    require_document_value(
        s3_manifest, "source_tree", "s2_tree", "S3 side-branch manifest", problems
    )
    require_document_value(
        s3_manifest, "output_tree", "s3_tree", "S3 side-branch manifest", problems
    )
    validate_full_stage_manifest(
        s3_source,
        s3_target,
        s3_manifest_path,
        PurePosixPath("s3_manifest.json"),
        s3_manifest,
        "S3 side-branch manifest",
        problems,
    )
    return problems


def trace_chain(
    final_files: list[Path], chain_root: Path, edges: list[ChainEdge]
) -> dict[PurePosixPath, ChainProof]:
    proofs: dict[PurePosixPath, ChainProof] = {}
    for final_relative in final_files:
        relative = PurePosixPath(final_relative.as_posix())
        issues: list[str] = []
        introduction = "chain_root" if (chain_root / final_relative).is_file() else ""
        for edge in edges:
            source = edge.source_root / relative
            target = edge.target_root / relative
            source_exists = source.is_file() and not source.is_symlink()
            target_exists = target.is_file() and not target.is_symlink()
            record = edge.records.get(relative)
            path_problems = edge.path_problems.get(relative, [])
            issues.extend(f"{edge.name}: {problem}" for problem in path_problems)
            issues.extend(f"{edge.name}: {problem}" for problem in edge.structural_problems)
            if not source_exists and target_exists and not introduction:
                if record is not None and record.input_kind in {"new", "external"} and not path_problems:
                    introduction = edge.name
                else:
                    issues.append(f"{edge.name}: file appears without a proven introduction")
            if source_exists and not target_exists:
                issues.append(f"{edge.name}: file disappears")
        final_path = edges[-1].target_root / relative
        if not final_path.is_file():
            issues.append("s9_tree: final file is missing")
        if not introduction:
            issues.append("no chain-root or generated-file introduction was established")
        unique_issues = tuple(dict.fromkeys(issues))
        proofs[relative] = ChainProof(
            proven=not unique_issues,
            introduction=introduction,
            issues=unique_issues,
        )
    return proofs


def load_carrier_manifest(manifest_path: Path) -> dict[PurePosixPath, CarrierEntry]:
    try:
        lines = [
            line
            for line in manifest_path.read_text(encoding="utf-8").splitlines()
            if line and not line.startswith("#")
        ]
    except (OSError, UnicodeError) as error:
        raise RuntimeError(f"cannot read {manifest_path}: {error}") from error

    reader = csv.DictReader(lines, delimiter="\t")
    expected_fields = [
        "path",
        "raw_pre_sha256",
        "normalized_pre_sha256",
        "post_sha256",
    ]
    if reader.fieldnames != expected_fields:
        raise RuntimeError(
            f"unexpected carrier manifest columns: {reader.fieldnames!r}"
        )

    entries: dict[PurePosixPath, CarrierEntry] = {}
    for record in reader:
        manifest_path_value = PurePosixPath(record["path"])
        try:
            relative_path = manifest_path_value.relative_to("phys/noahmp")
        except ValueError as error:
            raise RuntimeError(
                f"carrier path is outside phys/noahmp: {manifest_path_value}"
            ) from error

        hashes = (
            record["raw_pre_sha256"],
            record["normalized_pre_sha256"],
            record["post_sha256"],
        )
        if not all(SHA256_RE.fullmatch(value) for value in hashes):
            raise RuntimeError(
                f"carrier manifest contains an invalid hash for {relative_path}"
            )
        if relative_path in entries:
            raise RuntimeError(f"duplicate carrier manifest path: {relative_path}")
        entries[relative_path] = CarrierEntry(*hashes)
    return entries


def verify_carrier(
    entries: dict[PurePosixPath, CarrierEntry],
    upstream_root: Path,
    live_root: Path,
) -> tuple[list[str], set[PurePosixPath], list[PurePosixPath]]:
    problems: list[str] = []
    for relative_path, entry in sorted(entries.items(), key=lambda item: item[0].as_posix()):
        upstream_path = upstream_root / relative_path
        live_path = live_root / relative_path
        if not upstream_path.is_file():
            problems.append(f"carrier upstream file missing: {relative_path}")
            continue
        if not live_path.is_file():
            problems.append(f"carrier live WRF file missing: {relative_path}")
            continue

        upstream_bytes = upstream_path.read_bytes()
        upstream_hash = sha256_bytes(upstream_bytes)
        normalized_hash = sha256_bytes(upstream_bytes.replace(b"\r\n", b"\n"))
        live_hash = sha256_file(live_path)
        if upstream_hash != entry.raw_pre_sha256:
            problems.append(
                f"carrier raw_pre_sha256 mismatch for {relative_path}: "
                f"manifest={entry.raw_pre_sha256}, upstream={upstream_hash}"
            )
        if normalized_hash != entry.normalized_pre_sha256:
            problems.append(
                f"carrier normalized_pre_sha256 mismatch for {relative_path}: "
                f"manifest={entry.normalized_pre_sha256}, computed={normalized_hash}"
            )
        if live_hash != entry.post_sha256:
            problems.append(
                f"carrier post_sha256 mismatch for {relative_path}: "
                f"manifest={entry.post_sha256}, live={live_hash}"
            )
        if upstream_hash == live_hash:
            problems.append(
                f"carrier path is not modified relative to upstream: {relative_path}"
            )

    actual_differences: set[PurePosixPath] = set()
    for upstream_path in sorted(upstream_root.rglob("*.F90")):
        if not upstream_path.is_file():
            continue
        relative_path = PurePosixPath(upstream_path.relative_to(upstream_root).as_posix())
        live_path = live_root / relative_path
        if not live_path.is_file() or sha256_file(upstream_path) != sha256_file(live_path):
            actual_differences.add(relative_path)

    carrier_paths = set(entries)
    if actual_differences != carrier_paths:
        missing_from_carrier = sorted(
            actual_differences - carrier_paths, key=PurePosixPath.as_posix
        )
        not_actually_different = sorted(
            carrier_paths - actual_differences, key=PurePosixPath.as_posix
        )
        if missing_from_carrier:
            problems.append(
                "live/upstream differences absent from carrier manifest: "
                + ", ".join(path.as_posix() for path in missing_from_carrier)
            )
        if not_actually_different:
            problems.append(
                "carrier entries not different in the live tree: "
                + ", ".join(path.as_posix() for path in not_actually_different)
            )

    crlf_paths = []
    for relative_path in sorted(entries, key=PurePosixPath.as_posix):
        data = (upstream_root / relative_path).read_bytes()
        if b"\r\n" in data:
            crlf_paths.append(relative_path)
    return problems, actual_differences, crlf_paths


def is_use_rebase_path(relative_path: PurePosixPath) -> bool:
    return (
        TRANSFER_RE.fullmatch(relative_path.as_posix()) is not None
        or relative_path == PEDOTRANSFER_PATH
    )


def classify(
    relative_path: PurePosixPath,
    standalone_path: Path,
    upstream_path: Path,
) -> tuple[str, str]:
    if not upstream_path.is_file():
        return "new", "new: no corresponding file exists in pinned upstream"
    if standalone_path.read_bytes() == upstream_path.read_bytes():
        return "unchanged", "standalone content is byte-identical to pinned upstream"
    if is_use_rebase_path(relative_path):
        return "use_rebase", "modified file selected by the plan's use-rebase path rule"
    if relative_path == REAUTHOR_PATH:
        return "reauthor", "modified HRLDAS driver selected by the plan's re-author rule"
    return "verbatim", "modified existing file selected by the plan's fallback rule"


def build_rows(
    standalone_root: Path,
    chain_root: Path,
    upstream_root: Path,
    live_root: Path,
    standalone_files: list[Path],
    chain_proofs: dict[PurePosixPath, ChainProof],
    carrier_entries: dict[PurePosixPath, CarrierEntry],
) -> tuple[list[LedgerRow], list[str]]:
    rows: list[LedgerRow] = []
    structural_problems: list[str] = []

    for relative_fs_path in standalone_files:
        relative_path = PurePosixPath(relative_fs_path.as_posix())
        standalone_path = standalone_root / relative_fs_path
        chain_root_path = chain_root / relative_fs_path
        upstream_path = upstream_root / relative_fs_path
        live_path = live_root / relative_fs_path
        file_class, class_reason = classify(
            relative_path, standalone_path, upstream_path
        )
        reasons = [class_reason]

        root_hash = sha256_file(chain_root_path) if chain_root_path.is_file() else ""
        upstream_hash = sha256_file(upstream_path) if upstream_path.is_file() else ""
        input_hash = root_hash

        proof = chain_proofs.get(relative_path)
        if proof is None:
            reasons.append("chain_unproven: no path proof was produced")
        elif proof.proven:
            reasons.append(
                f"chain_proven: introduction={proof.introduction}; "
                "all 17 directed tree edges verified"
            )
        else:
            reasons.append("chain_unproven: " + " | ".join(proof.issues))

        if root_hash and upstream_hash:
            if root_hash == upstream_hash:
                reasons.append(
                    "input_sha256 is the chain-root file hash and equals pinned upstream"
                )
            else:
                reasons.append(
                    "load-bearing failure: chain-root input_sha256 differs from pinned "
                    f"upstream_sha256={upstream_hash}"
                )
        elif file_class == "new" and not root_hash and not upstream_hash:
            reasons.append(
                "input_sha256 empty: class=new and no file exists in the chain root or "
                "pinned upstream; the creation edge is audited separately; "
                f"standalone_sha256={sha256_file(standalone_path)}"
            )
        else:
            reasons.append(
                "load-bearing failure: chain-root/upstream file availability differs; "
                f"chain_root={'present' if root_hash else 'missing'}, "
                f"upstream={'present' if upstream_hash else 'missing'}"
            )

        if live_path.is_file():
            wrf_pre_hash = sha256_file(live_path)
        else:
            wrf_pre_hash = ""
            reasons.append("wrf_pre_sha256 empty: no live pre-port WRF file exists")
            if file_class != "new":
                structural_problems.append(
                    f"non-new standalone file has no live WRF counterpart: {relative_path}"
                )

        carrier_entry = carrier_entries.get(relative_path)
        if carrier_entry is not None:
            reasons.append(
                "profiler carrier modifies the live WRF file; "
                f"upstream_sha256={upstream_hash}; wrf_pre_sha256 is the carrier post-image"
            )
        elif upstream_hash and wrf_pre_hash:
            if upstream_hash == wrf_pre_hash:
                reasons.append("live WRF pre-port content is byte-identical to upstream")
            else:
                reasons.append(
                    "live WRF pre-port content differs from upstream outside the carrier manifest; "
                    f"upstream_sha256={upstream_hash}"
                )

        hashes_match = bool(input_hash and wrf_pre_hash and input_hash == wrf_pre_hash)
        if hashes_match:
            reasons.append("chain-root input matches live WRF pre-port content")
        elif input_hash and wrf_pre_hash:
            reasons.append("chain-root input differs from live WRF pre-port content")
        else:
            reasons.append("match is no because one or both compared hashes are unavailable")

        if file_class == "verbatim":
            if input_hash == upstream_hash:
                reasons.append("verbatim chain-root input matches pinned upstream")
            elif input_hash:
                reasons.append(
                    "load-bearing failure: verbatim chain-root input differs from pinned upstream; "
                    f"upstream_sha256={upstream_hash}"
                )
            else:
                reasons.append(
                    "load-bearing failure: missing verbatim chain-root input cannot match pinned "
                    f"upstream_sha256={upstream_hash}"
                )

        rows.append(
            LedgerRow(
                path=relative_path.as_posix(),
                file_class=file_class,
                input_sha256=input_hash,
                wrf_pre_sha256=wrf_pre_hash,
                match="yes" if hashes_match else "no",
                reason="; ".join(reasons),
                upstream_sha256=upstream_hash,
            )
        )

    return rows, structural_problems


def write_ledger(output_path: Path, rows: list[LedgerRow]) -> None:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(
        mode="w",
        encoding="utf-8",
        newline="",
        prefix=f".{output_path.name}.",
        dir=output_path.parent,
        delete=False,
    ) as stream:
        temporary_path = Path(stream.name)
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(LEDGER_COLUMNS)
        for row in rows:
            writer.writerow(
                (
                    row.path,
                    row.file_class,
                    row.input_sha256,
                    row.wrf_pre_sha256,
                    row.match,
                    row.reason,
                )
            )
    temporary_path.chmod(0o644)
    temporary_path.replace(output_path)


def parse_arguments(repo_root: Path) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--chain-root",
        type=Path,
        default=repo_root / "diagnostics/noahmp_standalone/.work/noahmp",
        help="override the root checkout (used by the scratch-copy negative control)",
    )
    parser.add_argument(
        "--ledger",
        type=Path,
        default=repo_root / "diagnostics/noahmp_port/noahmp_transplant_ledger.tsv",
        help="ledger output path",
    )
    parser.add_argument(
        "--wrf-indexed-chain",
        action="store_true",
        help="audit c0bwrf_tree through s9wrf_tree instead of the accepted chain",
    )
    parser.add_argument(
        "--standalone-tree",
        type=Path,
        help="override the completed staged tree (defaults from the selected chain)",
    )
    return parser.parse_args()


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    args = parse_arguments(repo_root)
    port_root = repo_root / "diagnostics/noahmp_port"
    standalone_base = repo_root / "diagnostics/noahmp_standalone"
    standalone_tree = (
        args.standalone_tree.resolve()
        if args.standalone_tree is not None
        else standalone_base
        / "soa_c10"
        / ("s9wrf_tree" if args.wrf_indexed_chain else "s9_tree")
    )
    standalone_root = standalone_tree / "phys/noahmp"
    upstream_root = port_root / "upstream/noahmp"
    chain_root = args.chain_root.resolve()
    live_root = repo_root / "phys/noahmp"
    carrier_manifest = (
        repo_root / "diagnostics/noahmp_baseline/carrier/source_manifest.tsv"
    )
    ledger_path = args.ledger.resolve()

    try:
        upstream_head, upstream_f90_count = verify_upstream_checkout(upstream_root)
        chain_root_head = run_git(chain_root, "rev-parse", "HEAD")
        chain_root_tree = run_git(chain_root, "rev-parse", "HEAD^{tree}")
        upstream_tree = run_git(upstream_root, "rev-parse", "HEAD^{tree}")
        chain_root_f90_count = sum(
            1
            for path in chain_root.rglob("*.F90")
            if path.is_file() and ".git" not in path.relative_to(chain_root).parts
        )
        root_file_count, upstream_file_count, root_source_problems = compare_source_trees(
            chain_root, upstream_root
        )
        standalone_files = sorted(
            (
                path.relative_to(standalone_root)
                for path in standalone_root.rglob("*.F90")
                if path.is_file()
            ),
            key=lambda path: path.as_posix(),
        )
        chain_edges, side_branch_problems = build_chain(
            repo_root, chain_root, wrf_indexed=args.wrf_indexed_chain
        )
        chain_proofs = trace_chain(standalone_files, chain_root, chain_edges)
        carrier_entries = load_carrier_manifest(carrier_manifest)
        carrier_problems, live_differences, crlf_paths = verify_carrier(
            carrier_entries, upstream_root, live_root
        )
    except RuntimeError as error:
        print(f"AUDIT ERROR: {error}", file=sys.stderr)
        return 2

    rows, structural_problems = build_rows(
        standalone_root,
        chain_root,
        upstream_root,
        live_root,
        standalone_files,
        chain_proofs,
        carrier_entries,
    )
    write_ledger(ledger_path, rows)

    class_counts = Counter(row.file_class for row in rows)
    match_counts = Counter(row.match for row in rows)
    actual_new_basenames = {
        PurePosixPath(row.path).name for row in rows if row.file_class == "new"
    }
    expected_class_counts = dict(EXPECTED_CLASS_COUNTS)
    expected_changed_count = EXPECTED_CHANGED_COUNT
    count_disagreements = {
        file_class: (expected_class_counts[file_class], class_counts[file_class])
        for file_class in expected_class_counts
        if class_counts[file_class] != expected_class_counts[file_class]
    }
    new_name_disagreement = actual_new_basenames != EXPECTED_NEW_BASENAMES

    changed_rows = [row for row in rows if row.file_class != "unchanged"]
    root_existing_changed_rows = [row for row in changed_rows if row.file_class != "new"]
    expected_new_rows = [row for row in changed_rows if row.file_class == "new"]
    chain_unproven_rows = [
        row
        for row in changed_rows
        if not chain_proofs[PurePosixPath(row.path)].proven
    ]
    root_hash_failures = [
        row
        for row in root_existing_changed_rows
        if not row.input_sha256 or row.input_sha256 != row.upstream_sha256
    ]
    new_chain_failures = [
        row
        for row in expected_new_rows
        if (
            not chain_proofs[PurePosixPath(row.path)].proven
            or row.input_sha256
            or row.upstream_sha256
        )
    ]
    failed_changed_paths = {
        row.path for row in chain_unproven_rows + root_hash_failures + new_chain_failures
    }
    proven_changed_count = len(changed_rows) - len(failed_changed_paths)
    verbatim_rows = [row for row in rows if row.file_class == "verbatim"]
    verbatim_failures = [
        row
        for row in verbatim_rows
        if row.input_sha256 != row.upstream_sha256
    ]
    carrier_overlap = [
        row for row in rows if PurePosixPath(row.path) in carrier_entries
    ]

    print(f"upstream HEAD: {upstream_head} (verified pin)")
    print(f"upstream .F90 files: {upstream_f90_count}")
    print(f"chain root HEAD: {chain_root_head}")
    print(
        "chain root Git tree: "
        f"{chain_root_tree} (upstream={upstream_tree}, "
        f"{'match' if chain_root_tree == upstream_tree else 'MISMATCH'})"
    )
    print(
        "chain root source-tree comparison (all non-.git files): "
        f"root={root_file_count} upstream={upstream_file_count} "
        f"differences={len(root_source_problems)}"
    )
    print(f"chain root .F90 files: {chain_root_f90_count}")
    print(f"standalone .F90 files: {len(rows)}")
    print(f"standalone tree: {standalone_tree}")
    print(
        "SoA chain variant: "
        f"{'wrf-indexed' if args.wrf_indexed_chain else 'accepted'}"
    )
    print(f"generator chain: {len(chain_edges)} directed edges checked")
    print(
        "chain side branches inspected: c10_soa_tree (165-file manifest), s3_tree; "
        f"findings={len(side_branch_problems)}"
    )
    print(
        "profiler carrier: "
        f"{len(carrier_entries)} entries verified; "
        f"{len(live_differences)} live/upstream .F90 differences; "
        f"{len(carrier_overlap)} ledger overlap"
    )
    print(
        "upstream CRLF carrier paths: "
        + (", ".join(path.as_posix() for path in crlf_paths) or "none")
    )
    print("class histogram (actual/expected):")
    for file_class in ("verbatim", "new", "use_rebase", "reauthor", "unchanged"):
        print(
            f"  {file_class}: {class_counts[file_class]}/"
            f"{expected_class_counts[file_class]}"
        )
    print(f"match histogram: yes={match_counts['yes']} no={match_counts['no']}")
    print(
        "changed-file provenance gate: "
        f"total={len(changed_rows)} proven={proven_changed_count} "
        f"chain_unproven={len(chain_unproven_rows)} "
        f"root_existing={len(root_existing_changed_rows)} "
        f"root_upstream_matches={len(root_existing_changed_rows) - len(root_hash_failures)} "
        f"expected_new={len(expected_new_rows)}"
    )
    print(
        "verbatim upstream gate: "
        f"total={len(verbatim_rows)} failures={len(verbatim_failures)}"
    )
    try:
        ledger_display = ledger_path.relative_to(repo_root).as_posix()
    except ValueError:
        ledger_display = str(ledger_path)
    print(f"ledger: {ledger_display}")

    audit_problems: list[str] = []
    if chain_root_head != PINNED_UPSTREAM_COMMIT:
        audit_problems.append(
            f"chain root HEAD mismatch: expected={PINNED_UPSTREAM_COMMIT}, actual={chain_root_head}"
        )
    if chain_root_tree != upstream_tree:
        audit_problems.append(
            f"chain root Git tree differs from upstream: root={chain_root_tree}, upstream={upstream_tree}"
        )
    if chain_root_f90_count != EXPECTED_UPSTREAM_F90_COUNT:
        audit_problems.append(
            f"chain root .F90 count mismatch: expected={EXPECTED_UPSTREAM_F90_COUNT}, "
            f"actual={chain_root_f90_count}"
        )
    audit_problems.extend(root_source_problems)
    for edge in chain_edges:
        audit_problems.extend(
            f"{edge.name}: {problem}" for problem in edge.structural_problems
        )
        for relative, problems in sorted(
            edge.path_problems.items(), key=lambda item: item[0].as_posix()
        ):
            audit_problems.extend(
                f"chain_unproven {relative.as_posix()}: {edge.name}: {problem}"
                for problem in problems
            )
    audit_problems.extend(carrier_problems)
    audit_problems.extend(structural_problems)
    if count_disagreements:
        for file_class, (expected, actual) in count_disagreements.items():
            audit_problems.append(
                f"class-count disagreement for {file_class}: "
                f"expected={expected}, actual={actual}"
            )
    if new_name_disagreement:
        missing_names = sorted(EXPECTED_NEW_BASENAMES - actual_new_basenames)
        extra_names = sorted(actual_new_basenames - EXPECTED_NEW_BASENAMES)
        audit_problems.append(
            "new-file basename disagreement: "
            f"missing={missing_names}, extra={extra_names}"
        )
    if len(changed_rows) != expected_changed_count:
        audit_problems.append(
            f"changed-file count disagreement: expected={expected_changed_count}, "
            f"actual={len(changed_rows)}"
        )
    if chain_unproven_rows:
        audit_problems.append(
            "changed files with chain_unproven provenance: "
            + ", ".join(row.path for row in chain_unproven_rows)
        )
    if root_hash_failures:
        audit_problems.append(
            "changed existing files whose chain-root hash does not equal upstream: "
            + ", ".join(row.path for row in root_hash_failures)
        )
    if new_chain_failures:
        audit_problems.append(
            "new files with incomplete chain provenance: "
            + ", ".join(row.path for row in new_chain_failures)
        )

    for problem in side_branch_problems:
        print(f"SIDE BRANCH FINDING: {problem}", file=sys.stderr)
    for problem in audit_problems:
        print(f"AUDIT PROBLEM: {problem}", file=sys.stderr)

    if failed_changed_paths:
        print(
            "AUDIT FAIL: "
            f"changed={len(changed_rows)} proven={proven_changed_count} "
            f"chain_unproven={len(chain_unproven_rows)}",
            file=sys.stderr,
        )
    if audit_problems or failed_changed_paths or verbatim_failures:
        return 1

    print(
        "AUDIT PASS: changed-file provenance proven "
        f"({proven_changed_count}/{len(changed_rows)}; chain_unproven=0)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
