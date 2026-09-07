#!/usr/bin/env python3
"""Prove that s9wrf_tree differs from s9_tree only by W2A re-index edits."""

from __future__ import annotations

import argparse
import collections
import difflib
import hashlib
import json
import os
import re
import stat
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable


STAGE_NAMES = ("s1", "s2", "s3v2", "s4", "s5", "s6", "s7", "s8", "s9")
TRANSFER_RE = re.compile(r"[^/]+Var(?:In|Out)TransferMod[.]F90$", re.IGNORECASE)
CAPTURE_RE = re.compile(
    r"\bsoa_icol_\s*=\s*(?:noahmp\s*%\s*config\s*%\s*domain\s*%\s*)?"
    r"(?P<index>GridIndexI|ColumnIndex)\b",
    re.IGNORECASE,
)
INLINE_SOA_INDEX_RE = re.compile(
    r"\b(?:forcing|biochem|config|energy|water)_soa\b[^\n]*?"
    r"noahmp\s*%\s*config\s*%\s*domain\s*%\s*"
    r"(?P<index>GridIndexI|ColumnIndex)\b",
    re.IGNORECASE,
)
NORMAL_CAPTURE_RE = re.compile(
    r"^\s*soa_icol_\s*=\s*noahmp\s*%\s*config\s*%\s*domain\s*%\s*"
    r"(?P<index>GridIndexI|ColumnIndex)\s*$",
    re.IGNORECASE,
)
SPECIAL_CAPTURE_RE = re.compile(
    r"^\s*soa_icol_\s*=\s*(?P<index>GridIndexI|ColumnIndex)\s*$",
    re.IGNORECASE,
)
DECLARATION_RE = re.compile(r"^\s*integer\s*::\s*soa_icol_\s*$", re.IGNORECASE)
SHA256_RE = re.compile(r"[0-9a-f]{64}$")


@dataclass
class Tally:
    old: int = 0
    new: int = 0

    @property
    def total(self) -> int:
        return self.old + self.new


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_json(path: Path) -> dict[str, object]:
    document = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(document, dict):
        raise ValueError(f"{path}: JSON document is not an object")
    return document


def file_inventory(root: Path) -> dict[str, tuple[str, int]]:
    result: dict[str, tuple[str, int]] = {}
    for path in sorted(root.rglob("*")):
        if path.is_symlink():
            result[path.relative_to(root).as_posix()] = ("symlink:" + os.readlink(path), 0)
        elif path.is_file():
            result[path.relative_to(root).as_posix()] = (
                sha256_file(path),
                path.stat().st_mode & 0o111,
            )
    return result


def recursive_json_differences(
    left: object, right: object, path: str = ""
) -> list[tuple[str, object, object]]:
    differences: list[tuple[str, object, object]] = []
    if type(left) is not type(right):
        return [(path, left, right)]
    if isinstance(left, dict):
        assert isinstance(right, dict)
        for key in sorted(set(left) | set(right)):
            child = f"{path}/{key}"
            if key not in left or key not in right:
                differences.append((child, left.get(key), right.get(key)))
            else:
                differences.extend(recursive_json_differences(left[key], right[key], child))
        return differences
    if isinstance(left, list):
        assert isinstance(right, list)
        if path.endswith("/files") and all(
            isinstance(item, dict) and isinstance(item.get("path"), str)
            for item in left + right
        ):
            left_records = {str(item["path"]): item for item in left}
            right_records = {str(item["path"]): item for item in right}
            if len(left_records) != len(left) or len(right_records) != len(right):
                differences.append((path + "/duplicate-path", len(left), len(right)))
            for key in sorted(set(left_records) | set(right_records)):
                child = f"{path}[{key}]"
                if key not in left_records or key not in right_records:
                    differences.append((child, left_records.get(key), right_records.get(key)))
                else:
                    differences.extend(
                        recursive_json_differences(
                            left_records[key], right_records[key], child
                        )
                    )
            return differences
        if len(left) != len(right):
            differences.append((path + "/length", len(left), len(right)))
        for index, (left_item, right_item) in enumerate(zip(left, right)):
            differences.extend(
                recursive_json_differences(
                    left_item, right_item, f"{path}[{index}]"
                )
            )
        return differences
    if left != right:
        differences.append((path, left, right))
    return differences


def validate_new_stage_manifest(
    soa_dir: Path,
    manifest_path: Path,
    document: dict[str, object],
    problems: list[str],
) -> None:
    source_name = document.get("source_tree")
    output_name = document.get("output_tree")
    records = document.get("files")
    if not isinstance(source_name, str) or not isinstance(output_name, str):
        problems.append(f"{manifest_path.name}: source/output tree labels are not strings")
        return
    if not isinstance(records, list):
        problems.append(f"{manifest_path.name}: files is not a list")
        return
    source_root = soa_dir / source_name
    output_root = soa_dir / output_name
    if not source_root.is_dir() or not output_root.is_dir():
        problems.append(
            f"{manifest_path.name}: recorded source/output tree is missing: "
            f"{source_root}, {output_root}"
        )
        return
    seen: set[str] = set()
    for record in records:
        if not isinstance(record, dict) or not isinstance(record.get("path"), str):
            problems.append(f"{manifest_path.name}: malformed files record: {record!r}")
            continue
        relative = str(record["path"])
        if relative in seen:
            problems.append(f"{manifest_path.name}: duplicate record: {relative}")
            continue
        seen.add(relative)
        for key, root in (("input_sha256", source_root), ("output_sha256", output_root)):
            recorded = record.get(key)
            target = root / relative
            if not isinstance(recorded, str) or not SHA256_RE.fullmatch(recorded):
                problems.append(
                    f"{manifest_path.name}:{relative}: invalid {key}={recorded!r}"
                )
            elif not target.is_file():
                problems.append(
                    f"{manifest_path.name}:{relative}: {key} target is missing: {target}"
                )
            else:
                actual = sha256_file(target)
                if actual != recorded:
                    problems.append(
                        f"{manifest_path.name}:{relative}: {key}={recorded}, actual={actual}"
                    )


def validate_manifest_differences(
    accepted: Path,
    reindexed: Path,
    soa_dir: Path,
    problems: list[str],
) -> set[str]:
    changed: set[str] = set()
    tree_map = {
        "c0b_tree": "c0bwrf_tree",
        "s1_tree": "s1wrf_tree",
        "s2_tree": "s2wrf_tree",
        "s3v2_tree": "s3v2wrf_tree",
        "s4_tree": "s4wrf_tree",
        "s5_tree": "s5wrf_tree",
        "s6_tree": "s6wrf_tree",
        "s7_tree": "s7wrf_tree",
        "s8_tree": "s8wrf_tree",
        "s9_tree": "s9wrf_tree",
    }
    exact_nonhash = {
        "s3v2": {
            "/component_inventory/scalar_fields": (78, 79),
            "/files[phys/noahmp/drivers/hrldas/ConfigVarInTransferMod.F90]/index_references": (2, 3),
            "/files[phys/noahmp/drivers/hrldas/NoahmpDriverMainMod.F90]/index_references": (0, 1),
            "/totals/index_references": (551, 553),
        },
        "s7": {"/component_inventory/scalar_fields": (78, 79)},
    }
    for stage in STAGE_NAMES:
        relative = f"{stage}_manifest.json"
        accepted_path = accepted / relative
        reindexed_path = reindexed / relative
        old = load_json(accepted_path)
        new = load_json(reindexed_path)
        validate_new_stage_manifest(soa_dir, reindexed_path, new, problems)
        for json_path, old_value, new_value in recursive_json_differences(old, new):
            allowed = False
            leaf = json_path.rsplit("/", 1)[-1]
            if leaf in {"input_sha256", "output_sha256"}:
                allowed = True
            elif json_path in {"/source_tree", "/output_tree"}:
                if isinstance(old_value, str):
                    allowed = new_value == tree_map.get(old_value)
            elif json_path in exact_nonhash.get(stage, {}):
                allowed = (old_value, new_value) == exact_nonhash[stage][json_path]
            if not allowed:
                problems.append(
                    f"{relative}: unclassified parsed-JSON difference at {json_path}: "
                    f"accepted={old_value!r}, reindexed={new_value!r}"
                )
        if accepted_path.read_bytes() != reindexed_path.read_bytes():
            changed.add(relative)
    return changed


def opcode_override(
    relative: str, old_lines: list[str], new_lines: list[str]
) -> str | None:
    combined = "".join(old_lines + new_lines)
    if relative.endswith("/ConfigVarInTransferMod.F90"):
        stripped = [line.strip() for line in old_lines + new_lines]
        if all(CAPTURE_RE.search(line) for line in stripped if line):
            return "soa_capture_rewrite"
        if (
            "subroutine ConfigVarInTransfer(" in combined
            or ("intent(in)" in combined and "IndicatorIceSfc" in combined)
            or "noahmp%config%domain%ColumnIndex" in combined
        ):
            return "transfer_column_dummy"
    if relative.endswith("/NoahmpDriverMainMod.F90") and (
        "ConfigVarInTransfer(" in combined
        or "noahmp%config%domain%ColumnIndex" in combined
    ):
        return "legacy_driver_column_init"
    if relative.endswith("/ConfigVarType.F90") and ":: ColumnIndex" in combined:
        return "config_domain_field"
    if (
        relative.endswith("/ConfigSoaVarType.F90")
        or relative.endswith("/SoaAllocMod.F90")
    ) and "ColumnIndex" in combined:
        return "config_soa_field"
    return None


def classify_source_line(line: str) -> str | None:
    if CAPTURE_RE.search(line):
        return "soa_capture_rewrite"
    if INLINE_SOA_INDEX_RE.search(line):
        if "=>" in line:
            return "inline_associate_subscript_rewrite"
        return "inline_direct_subscript_rewrite"
    return None


def add_changed_line(
    edit_class: str | None,
    relative: str,
    side: str,
    line_number: int,
    line: str,
    class_tallies: dict[str, Tally],
    file_tallies: dict[str, Tally],
    problems: list[str],
    unclassified: list[str],
) -> None:
    if edit_class is None:
        literal = line.rstrip("\r\n")
        message = f"{relative}:{side}:{line_number}:{literal}"
        unclassified.append(message)
        problems.append("unclassified changed line: " + message)
        return
    class_tally = class_tallies.setdefault(edit_class, Tally())
    file_tally = file_tallies.setdefault(relative, Tally())
    if side == "old":
        class_tally.old += 1
        file_tally.old += 1
    else:
        class_tally.new += 1
        file_tally.new += 1


def classify_changed_file(
    relative: str,
    accepted_path: Path,
    reindexed_path: Path,
    class_tallies: dict[str, Tally],
    file_tallies: dict[str, Tally],
    problems: list[str],
    unclassified: list[str],
) -> None:
    old_lines = accepted_path.read_text(encoding="utf-8").splitlines(keepends=True)
    new_lines = reindexed_path.read_text(encoding="utf-8").splitlines(keepends=True)
    matcher = difflib.SequenceMatcher(None, old_lines, new_lines, autojunk=False)
    for tag, old_start, old_stop, new_start, new_stop in matcher.get_opcodes():
        if tag == "equal":
            continue
        old_block = old_lines[old_start:old_stop]
        new_block = new_lines[new_start:new_stop]
        override = (
            "stage_manifest_provenance"
            if relative.endswith("_manifest.json")
            else opcode_override(relative, old_block, new_block)
        )
        for offset, line in enumerate(old_block):
            add_changed_line(
                override or classify_source_line(line),
                relative,
                "old",
                old_start + offset + 1,
                line,
                class_tallies,
                file_tallies,
                problems,
                unclassified,
            )
        for offset, line in enumerate(new_block):
            add_changed_line(
                override or classify_source_line(line),
                relative,
                "new",
                new_start + offset + 1,
                line,
                class_tallies,
                file_tallies,
                problems,
                unclassified,
            )


def mask_fortran(text: str) -> str:
    chars = list(text)
    quote: str | None = None
    index = 0
    while index < len(chars):
        char = chars[index]
        if quote is not None:
            if char == quote:
                if index + 1 < len(chars) and chars[index + 1] == quote:
                    chars[index] = chars[index + 1] = " "
                    index += 2
                    continue
                quote = None
            if char != "\n":
                chars[index] = " "
        elif char in {"'", '"'}:
            quote = char
            chars[index] = " "
        elif char == "!":
            while index < len(chars) and chars[index] != "\n":
                chars[index] = " "
                index += 1
            continue
        index += 1
    return "".join(chars)


def split_top_level(arguments: str) -> tuple[str, ...]:
    pieces: list[str] = []
    depth = 0
    start = 0
    for index, char in enumerate(arguments):
        if char == "(":
            depth += 1
        elif char == ")":
            depth -= 1
        elif char == "," and depth == 0:
            pieces.append(arguments[start:index])
            start = index + 1
    pieces.append(arguments[start:])
    return tuple(re.sub(r"\s+", "", piece).lower() for piece in pieces)


def io_address_sites(root: Path, problems: list[str]) -> list[tuple[str, str, tuple[str, ...]]]:
    transfer_root = root / "phys/noahmp/drivers/hrldas"
    sites: list[tuple[str, str, tuple[str, ...]]] = []
    start_re = re.compile(
        r"\bNoahmpIO\s*%\s*(?P<field>[A-Za-z][A-Za-z0-9_]*)\s*\(",
        re.IGNORECASE,
    )
    for path in sorted(transfer_root.glob("*.F90")):
        if not TRANSFER_RE.fullmatch(path.name):
            continue
        relative = path.relative_to(root).as_posix()
        text = mask_fortran(path.read_text(encoding="utf-8"))
        for match in start_re.finditer(text):
            open_paren = match.end() - 1
            depth = 0
            close_paren: int | None = None
            for index in range(open_paren, len(text)):
                if text[index] == "(":
                    depth += 1
                elif text[index] == ")":
                    depth -= 1
                    if depth == 0:
                        close_paren = index
                        break
            if close_paren is None:
                problems.append(f"{relative}: unterminated NoahmpIO subscript")
                continue
            arguments = split_top_level(text[open_paren + 1 : close_paren])
            if len(arguments) >= 2 and arguments[0] == "i" and arguments[-1] == "j":
                sites.append((relative, match.group("field").lower(), arguments))
    return sites


def check_residual_indices(reindexed: Path, problems: list[str]) -> tuple[int, int, int]:
    declarations = 0
    captures = 0
    inline = 0
    for path in sorted((reindexed / "phys/noahmp").rglob("*.F90")):
        relative = path.relative_to(reindexed).as_posix()
        for line_number, raw_line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            code = mask_fortran(raw_line)
            if DECLARATION_RE.fullmatch(code):
                declarations += 1
            capture = NORMAL_CAPTURE_RE.fullmatch(code) or SPECIAL_CAPTURE_RE.fullmatch(code)
            if capture:
                captures += 1
                if capture.group("index").lower() != "columnindex":
                    problems.append(
                        f"{relative}:{line_number}: residual generated GridIndexI capture: {raw_line}"
                    )
            for match in INLINE_SOA_INDEX_RE.finditer(code):
                inline += 1
                if match.group("index").lower() != "columnindex":
                    problems.append(
                        f"{relative}:{line_number}: residual generated GridIndexI SoA subscript: {raw_line}"
                    )
    if declarations != captures:
        problems.append(
            f"soa_icol_ declarations/captures differ: declarations={declarations}, captures={captures}"
        )
    return declarations, captures, inline


def validate_c0b_overlay(
    manifest_path: Path,
    accepted: Path,
    problems: list[str],
) -> tuple[Path | None, int]:
    document = load_json(manifest_path)
    if document.get("conversion") != "c0b_soa_index_overlay":
        problems.append(f"{manifest_path}: unexpected conversion")
    if document.get("soa_index_component") != "ColumnIndex":
        problems.append(f"{manifest_path}: overlay component is not ColumnIndex")
    tree_name = document.get("tree")
    tree_root = manifest_path.parent / str(tree_name)
    records = document.get("files")
    expected_tree_files = {
        "phys/noahmp/drivers/hrldas/ConfigVarInTransferMod.F90",
        "phys/noahmp/drivers/hrldas/NoahmpDriverMainMod.F90",
        "phys/noahmp/src/ConfigSoaVarType.F90",
        "phys/noahmp/src/ConfigVarType.F90",
        "phys/noahmp/src/SoaAllocMod.F90",
    }
    if not isinstance(records, list):
        problems.append(f"{manifest_path}: files is not a list")
        records = []
    actual_tree_files = {
        str(record.get("path")) for record in records if isinstance(record, dict)
    }
    if actual_tree_files != expected_tree_files:
        problems.append(
            f"{manifest_path}: overlay tree paths differ: {sorted(actual_tree_files)}"
        )
    accepted_c0b = accepted.parent / "c0b_tree"
    for record in records:
        if not isinstance(record, dict) or not isinstance(record.get("path"), str):
            continue
        relative = str(record["path"])
        before = accepted_c0b / relative
        after = tree_root / relative
        if not before.is_file() or record.get("input_sha256") != sha256_file(before):
            problems.append(f"{manifest_path}:{relative}: overlay input hash mismatch")
        if not after.is_file() or record.get("output_sha256") != sha256_file(after):
            problems.append(f"{manifest_path}:{relative}: overlay output hash mismatch")

    project_value = document.get("project")
    project = Path(project_value) if isinstance(project_value, str) else None
    project_records = document.get("project_files")
    if project is None or not project.is_dir():
        problems.append(f"{manifest_path}: recorded project is missing: {project_value!r}")
        return project, 0
    if not isinstance(project_records, list):
        problems.append(f"{manifest_path}: project_files is not a list")
        return project, 0
    expected_project_files = {
        "src/StandaloneC6DriverMod.F90",
        "src/noahmp_c5_gpu.F90",
        "src/noahmp_c6_gpu.F90",
    }
    actual_project_files = {
        str(record.get("path"))
        for record in project_records
        if isinstance(record, dict)
    }
    if actual_project_files != expected_project_files:
        problems.append(
            f"{manifest_path}: project overlay paths differ: {sorted(actual_project_files)}"
        )
    for record in project_records:
        if not isinstance(record, dict) or not isinstance(record.get("path"), str):
            continue
        relative = str(record["path"])
        target = project / relative
        if not target.is_file() or record.get("output_sha256") != sha256_file(target):
            problems.append(f"{manifest_path}:{relative}: project output hash mismatch")

    initializer = (project / "src/StandaloneC6DriverMod.F90").read_text(encoding="utf-8")
    start = initializer.find("subroutine NoahmpC6InitializeColumnConfig")
    stop = initializer.find("end subroutine NoahmpC6InitializeColumnConfig", start)
    body = initializer[start:stop]
    assignment = body.find("noahmp%config%domain%ColumnIndex = grid_i")
    init_call = body.find("call ConfigVarInitDefault(noahmp)")
    transfer_call = body.find("call ConfigVarInTransfer(")
    if min(start, stop, assignment, init_call, transfer_call) < 0 or not (
        assignment < init_call < transfer_call
    ):
        problems.append(
            "StandaloneC6DriverMod.F90: ColumnIndex is not established before converted config calls"
        )
    if "noahmp%config%domain%GridIndexI = grid_i" not in body or (
        "noahmp%config%domain%GridIndexJ = grid_j" not in body
    ):
        problems.append(
            "StandaloneC6DriverMod.F90: GridIndexI/J assignments did not survive"
        )

    guard_source = (project / "src/noahmp_c6_gpu.F90").read_text(encoding="utf-8")
    guard_start = guard_source.find("subroutine pack_guard_column")
    guard_stop = guard_source.find("end subroutine pack_guard_column", guard_start)
    guard = guard_source[guard_start:guard_stop]
    guard_assignment = guard.find("noahmp%config%domain%ColumnIndex = grid_i")
    guard_init = guard.find("call ConfigVarInitDefault(noahmp)")
    if min(guard_start, guard_stop, guard_assignment, guard_init) < 0 or not (
        guard_assignment < guard_init
    ):
        problems.append(
            "noahmp_c6_gpu.F90: guard ColumnIndex is not established before ConfigVarInitDefault"
        )
    return project, 1 if assignment >= 0 and assignment < init_call else 0


def parse_arguments(repo_root: Path) -> argparse.Namespace:
    soa = repo_root / "diagnostics/noahmp_standalone/soa_c10"
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--accepted", type=Path, default=soa / "s9_tree")
    parser.add_argument("--reindexed", type=Path, default=soa / "s9wrf_tree")
    parser.add_argument(
        "--stage-dir",
        type=Path,
        default=soa,
        help="directory containing the WRF-indexed intermediate stage trees",
    )
    parser.add_argument(
        "--c0b-manifest", type=Path, default=soa / "c0bwrf_manifest.json"
    )
    return parser.parse_args()


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    args = parse_arguments(repo_root)
    accepted = args.accepted.resolve()
    reindexed = args.reindexed.resolve()
    problems: list[str] = []
    unclassified: list[str] = []
    class_tallies: dict[str, Tally] = {}
    file_tallies: dict[str, Tally] = {}

    try:
        accepted_inventory = file_inventory(accepted)
        reindexed_inventory = file_inventory(reindexed)
        accepted_paths = set(accepted_inventory)
        reindexed_paths = set(reindexed_inventory)
        for relative in sorted(accepted_paths - reindexed_paths):
            problems.append(f"reindexed tree is missing file: {relative}")
        for relative in sorted(reindexed_paths - accepted_paths):
            problems.append(f"reindexed tree has extra file: {relative}")
        common = accepted_paths & reindexed_paths
        for relative in sorted(common):
            if accepted_inventory[relative][1] != reindexed_inventory[relative][1]:
                problems.append(f"executable mode changed: {relative}")

        manifest_changes = validate_manifest_differences(
            accepted, reindexed, args.stage_dir.resolve(), problems
        )
        changed = {
            relative
            for relative in common
            if accepted_inventory[relative][0] != reindexed_inventory[relative][0]
        }
        expected_non_source = manifest_changes
        actual_non_source = {
            relative for relative in changed if not relative.endswith(".F90")
        }
        if actual_non_source != expected_non_source:
            problems.append(
                "changed non-F90 files are not exactly the nine stage manifests: "
                f"{sorted(actual_non_source)}"
            )
        for relative in sorted(changed):
            if not (relative.endswith(".F90") or relative in manifest_changes):
                continue
            classify_changed_file(
                relative,
                accepted / relative,
                reindexed / relative,
                class_tallies,
                file_tallies,
                problems,
                unclassified,
            )

        declarations, captures, inline_sites = check_residual_indices(reindexed, problems)
        accepted_io = io_address_sites(accepted, problems)
        reindexed_io = io_address_sites(reindexed, problems)
        io_unchanged = accepted_io == reindexed_io
        if not io_unchanged:
            old_counter = collections.Counter(accepted_io)
            new_counter = collections.Counter(reindexed_io)
            for site in sorted((old_counter - new_counter).elements()):
                problems.append(f"transfer IO address removed/changed: {site}")
            for site in sorted((new_counter - old_counter).elements()):
                problems.append(f"transfer IO address added/changed: {site}")

        project, initializer_sites = validate_c0b_overlay(
            args.c0b_manifest.resolve(), accepted, problems
        )
    except (OSError, UnicodeError, ValueError, json.JSONDecodeError) as exc:
        print(f"REINDEX_AUDIT_ERROR={exc}")
        print("REINDEX_AUDIT_STATUS=FAIL")
        return 2

    for item in unclassified:
        print(f"REINDEX_UNCLASSIFIED={item}")
    for edit_class in sorted(class_tallies):
        tally = class_tallies[edit_class]
        print(
            f"REINDEX_EDIT_CLASS={edit_class} OLD_LINES={tally.old} "
            f"NEW_LINES={tally.new} TOTAL_LINES={tally.total}"
        )
    print(
        "REINDEX_EDIT_CLASS=c6_initializer_assignment "
        f"SITES={initializer_sites}"
    )
    for relative in sorted(file_tallies):
        tally = file_tallies[relative]
        print(
            f"REINDEX_FILE={relative} OLD_LINES={tally.old} "
            f"NEW_LINES={tally.new} TOTAL_LINES={tally.total}"
        )
    print(f"REINDEX_CHANGED_FILES={len(file_tallies)}")
    print(f"REINDEX_UNCLASSIFIED_LINES={len(unclassified)}")
    print(f"SOA_ICOL_DECLARATIONS={declarations}")
    print(f"SOA_ICOL_COLUMNINDEX_CAPTURES={captures}")
    print(f"INLINE_COLUMNINDEX_SOA_SUBSCRIPTS={inline_sites}")
    print(f"TRANSFER_IO_SUBSCRIPT_SITES_ACCEPTED={len(accepted_io)}")
    print(f"TRANSFER_IO_SUBSCRIPT_SITES_SURVIVING={len(reindexed_io)}")
    print(
        "TRANSFER_IO_ADDRESSING_UNCHANGED=" + ("PASS" if io_unchanged else "FAIL")
    )
    print(
        "C6_INITIALIZER_COLUMNINDEX_BEFORE_CONVERTED="
        + ("PASS" if initializer_sites == 1 else "FAIL")
    )
    if project is not None:
        print(f"C0B_WRF_PROJECT={project}")
    if problems:
        for problem in problems:
            print(f"REINDEX_AUDIT_PROBLEM={problem}")
        print("REINDEX_AUDIT_STATUS=FAIL")
        return 1
    print("REINDEX_AUDIT_STATUS=PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
