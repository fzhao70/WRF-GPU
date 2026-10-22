#!/usr/bin/env python3
"""Build a deterministic Noah-MP GPU port patch and hash manifest.

The patch's pre-state is pinned upstream after the existing profiler carrier has
been applied.  Therefore prepare_noahmp_gpu_sources.sh can use the mandated
order: upstream -> profiler -> port.  The ported input must be the intended
combined final state, including the regenerated profiler treatment selected for
the two shared files.
"""

from __future__ import annotations

import argparse
import csv
from dataclasses import dataclass
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile
from typing import Any


PINNED_NOAHMP_COMMIT = "5da0b241e48ecfd9a2a1bd667ed554765856d589"
TREE_PREFIX = "phys/noahmp/"
CRLF_NORMALIZED = "drivers/wrf/NoahmpDriverMainMod.F90"
NEW_SENTINEL = "NEW"
SHA256_RE = re.compile(r"^[0-9a-f]{64}$")


class CarrierError(Exception):
    """The requested carrier cannot be proven safe to generate."""


@dataclass(frozen=True)
class Provenance:
    input_sha256: str
    output_sha256: str | None
    origin: str


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def normalize_crlf(data: bytes) -> bytes:
    return data.replace(b"\r\n", b"\n")


def command(
    arguments: list[str],
    *,
    cwd: Path | None = None,
    input_bytes: bytes | None = None,
) -> subprocess.CompletedProcess[bytes]:
    environment = os.environ.copy()
    environment["LC_ALL"] = "C"
    return subprocess.run(
        arguments,
        cwd=cwd,
        input=input_bytes,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
        env=environment,
    )


def require_sha256(value: str, description: str) -> str:
    value = value.lower()
    if not SHA256_RE.fullmatch(value):
        raise CarrierError(f"invalid {description}: {value!r}")
    return value


def normalized_relative(raw: str) -> str:
    value = raw.replace("\\", "/")
    if value.startswith("./"):
        value = value[2:]
    if value.startswith(TREE_PREFIX):
        value = value[len(TREE_PREFIX) :]
    path = PurePosixPath(value)
    if not value or path.is_absolute() or ".." in path.parts:
        raise CarrierError(f"unsafe manifest path: {raw!r}")
    return path.as_posix()


def find_noahmp_root(argument: Path, description: str) -> Path:
    resolved = argument.resolve()
    nested = resolved / "phys/noahmp"
    if nested.is_dir():
        return nested
    if resolved.is_dir() and (resolved / "src").is_dir():
        return resolved
    raise CarrierError(
        f"{description} is neither a Noah-MP root nor a tree containing phys/noahmp: {argument}"
    )


def regular_files(root: Path) -> tuple[dict[str, Path], dict[str, str]]:
    """Collect regular files, and separately the symlinks, under root.

    A unified patch cannot express a symlink, so symlinks are excluded from the
    patch set and returned to the caller instead.  The caller must prove that the
    ported tree's symlinks are identical to upstream's; a symlink that the port
    added, removed or retargeted still aborts the carrier.
    """
    result: dict[str, Path] = {}
    links: dict[str, str] = {}
    for path in sorted(root.rglob("*")):
        if ".git" in path.relative_to(root).parts:
            continue
        relative = path.relative_to(root).as_posix()
        if path.is_symlink():
            links[relative] = os.readlink(path)
            continue
        if path.is_file():
            result[relative] = path
        elif not path.is_dir():
            raise CarrierError(f"ported source contains a special entry: {relative}")
    return result, links


def git_head(upstream: Path) -> str:
    result = command(["git", "-C", str(upstream), "rev-parse", "HEAD"])
    if result.returncode != 0:
        raise CarrierError(
            "cannot read upstream HEAD: "
            + (result.stderr or result.stdout).decode("utf-8", "replace").strip()
        )
    return result.stdout.decode().strip()


def git_clean(upstream: Path) -> None:
    result = command(
        ["git", "-C", str(upstream), "status", "--porcelain", "--untracked-files=all"]
    )
    if result.returncode != 0:
        raise CarrierError("cannot inspect upstream worktree")
    dirty = result.stdout.decode("utf-8", "replace").strip()
    if dirty:
        raise CarrierError(f"upstream reference is not pristine: {dirty!r}")


def locate_input_manifest(
    explicit: Path | None, original_argument: Path, ported_root: Path
) -> Path:
    if explicit is not None:
        candidate = explicit.resolve()
        if not candidate.is_file():
            raise CarrierError(f"input manifest does not exist: {candidate}")
        return candidate

    original = original_argument.resolve()
    candidates = [
        original / "manifest.json",
        original / "source_manifest.tsv",
        ported_root / "manifest.json",
        ported_root.parent.parent / "manifest.json",
        ported_root.parent.parent / "source_manifest.tsv",
    ]
    seen: set[Path] = set()
    for candidate in candidates:
        if candidate not in seen and candidate.is_file():
            return candidate.resolve()
        seen.add(candidate)
    raise CarrierError(
        "the ported tree has no discoverable provenance manifest; pass --input-manifest"
    )


def resolve_manifest_token(token: str, ported_paths: set[str]) -> str:
    normalized = normalized_relative(token)
    if normalized in ported_paths:
        return normalized
    if "/" not in normalized:
        matches = sorted(path for path in ported_paths if PurePosixPath(path).name == normalized)
        if len(matches) == 1:
            return matches[0]
        if len(matches) > 1:
            raise CarrierError(
                f"ambiguous basename-only manifest path {token!r}: {matches}"
            )
    return normalized


def add_provenance(
    records: dict[str, Provenance],
    path_token: str,
    input_hash: Any,
    output_hash: Any,
    origin: str,
    ported_paths: set[str],
) -> None:
    if not isinstance(input_hash, str):
        raise CarrierError(f"non-string input_sha256 at {origin}")
    relative = resolve_manifest_token(path_token, ported_paths)
    input_value = input_hash.strip()
    if input_value.lower() == "new" or input_value == "-":
        input_value = NEW_SENTINEL
    else:
        input_value = require_sha256(input_value, f"input_sha256 at {origin}")
    output_value: str | None = None
    if output_hash is not None and str(output_hash).strip() not in ("", "-"):
        output_value = require_sha256(str(output_hash).strip(), f"output_sha256 at {origin}")
    record = Provenance(input_value, output_value, origin)
    previous = records.get(relative)
    if previous is not None:
        outputs_conflict = (
            previous.output_sha256 is not None
            and record.output_sha256 is not None
            and previous.output_sha256 != record.output_sha256
        )
        if previous.input_sha256 != record.input_sha256 or outputs_conflict:
            raise CarrierError(
                f"conflicting provenance records for {relative}: {previous.origin} and {origin}"
            )
        if previous.output_sha256 is not None:
            return
    records[relative] = record


def json_provenance(path: Path, ported_paths: set[str]) -> tuple[dict[str, Provenance], str | None]:
    try:
        document = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as error:
        raise CarrierError(f"cannot parse JSON input manifest {path}: {error}") from error
    if not isinstance(document, dict):
        raise CarrierError(f"JSON input manifest must have an object at top level: {path}")

    records: dict[str, Provenance] = {}

    def visit(value: Any, location: str) -> None:
        if isinstance(value, dict):
            if "path" in value and "input_sha256" in value:
                add_provenance(
                    records,
                    str(value["path"]),
                    value["input_sha256"],
                    value.get("output_sha256"),
                    location,
                    ported_paths,
                )
            for key, child in value.items():
                child_location = f"{location}/{key}"
                if (
                    isinstance(child, dict)
                    and "input_sha256" in child
                    and "path" not in child
                    and ("." in key or "/" in key)
                ):
                    add_provenance(
                        records,
                        key,
                        child["input_sha256"],
                        child.get("output_sha256"),
                        child_location,
                        ported_paths,
                    )
                visit(child, child_location)
        elif isinstance(value, list):
            for index, child in enumerate(value):
                visit(child, f"{location}[{index}]")

    visit(document, path.name)
    commit = document.get("upstream_commit")
    if commit is not None and not isinstance(commit, str):
        raise CarrierError(f"upstream_commit is not a string in {path}")
    return records, commit


def tsv_provenance(path: Path, ported_paths: set[str]) -> tuple[dict[str, Provenance], str | None]:
    comments: dict[str, str] = {}
    data_lines: list[str] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("#"):
            if ":" in line:
                key, value = line[1:].split(":", 1)
                comments[key.strip()] = value.strip()
        elif line.strip():
            data_lines.append(line)
    reader = csv.DictReader(data_lines, delimiter="\t")
    fields = set(reader.fieldnames or [])
    input_field = "input_sha256" if "input_sha256" in fields else "raw_pre_sha256"
    output_field = "output_sha256" if "output_sha256" in fields else "post_sha256"
    if "path" not in fields or input_field not in fields:
        raise CarrierError(
            f"TSV input manifest needs path plus input_sha256 or raw_pre_sha256: {path}"
        )
    records: dict[str, Provenance] = {}
    for line_number, row in enumerate(reader, start=2):
        add_provenance(
            records,
            row["path"],
            row[input_field],
            row.get(output_field),
            f"{path.name}:{line_number}",
            ported_paths,
        )
    commit = comments.get("phys/noahmp gitlink") or comments.get("upstream_commit")
    return records, commit


def load_provenance(path: Path, ported_paths: set[str]) -> tuple[dict[str, Provenance], str | None]:
    if path.suffix.lower() == ".json":
        return json_provenance(path, ported_paths)
    return tsv_provenance(path, ported_paths)


def validate_provenance(
    records: dict[str, Provenance],
    manifest_commit: str | None,
    ported_files: dict[str, Path],
    upstream: Path,
) -> None:
    if manifest_commit is not None and manifest_commit != PINNED_NOAHMP_COMMIT:
        raise CarrierError(
            "ported-tree manifest upstream commit mismatch: "
            f"expected {PINNED_NOAHMP_COMMIT}, actual {manifest_commit}"
        )
    missing_records = sorted(set(ported_files) - set(records))
    if missing_records:
        preview = ", ".join(missing_records[:8])
        suffix = f" (and {len(missing_records) - 8} more)" if len(missing_records) > 8 else ""
        raise CarrierError(
            f"ported-tree manifest has no generator input hash for {preview}{suffix}"
        )

    for relative, ported_path in sorted(ported_files.items()):
        record = records[relative]
        upstream_path = upstream / relative
        if upstream_path.is_symlink():
            raise CarrierError(
                f"unified carrier cannot safely replace upstream symlink {TREE_PREFIX}{relative}"
            )
        if upstream_path.is_file():
            actual_upstream = sha256_file(upstream_path)
            if record.input_sha256 != actual_upstream:
                raise CarrierError(
                    f"provenance mismatch for {TREE_PREFIX}{relative}: "
                    f"manifest_input_sha256={record.input_sha256}; "
                    f"upstream_actual_sha256={actual_upstream}; record={record.origin}"
                )
        elif record.input_sha256 != NEW_SENTINEL:
            raise CarrierError(
                f"new file {TREE_PREFIX}{relative} must record input_sha256={NEW_SENTINEL}; "
                f"actual record is {record.input_sha256} at {record.origin}"
            )
        if record.output_sha256 is not None:
            actual_output = sha256_file(ported_path)
            if record.output_sha256 != actual_output:
                raise CarrierError(
                    f"ported output mismatch for {TREE_PREFIX}{relative}: "
                    f"manifest_output_sha256={record.output_sha256}; "
                    f"ported_actual_sha256={actual_output}; record={record.origin}"
                )


def parse_profile_manifest(path: Path) -> tuple[list[dict[str, str]], dict[str, str]]:
    comments: dict[str, str] = {}
    data_lines: list[str] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("#"):
            if ":" in line:
                key, value = line[1:].split(":", 1)
                comments[key.strip()] = value.strip()
        elif line.strip():
            data_lines.append(line)
    reader = csv.DictReader(data_lines, delimiter="\t")
    required = ["path", "raw_pre_sha256", "normalized_pre_sha256", "post_sha256"]
    if reader.fieldnames != required:
        raise CarrierError(f"unexpected profiler manifest columns: {reader.fieldnames}")
    return list(reader), comments


def build_profiled_baseline(
    upstream: Path,
    profile_patch: Path,
    profile_manifest: Path,
    temporary_root: Path,
) -> Path:
    baseline = temporary_root / "phys/noahmp"
    baseline.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(
        upstream,
        baseline,
        symlinks=True,
        ignore=shutil.ignore_patterns(".git"),
    )
    rows, comments = parse_profile_manifest(profile_manifest)
    patch_sha = sha256_file(profile_patch)
    if comments.get("noahmp_profile.patch sha256") != patch_sha:
        raise CarrierError(
            "profiler patch self-hash mismatch: "
            f"manifest={comments.get('noahmp_profile.patch sha256', 'MISSING')} actual={patch_sha}"
        )
    if comments.get("phys/noahmp gitlink") != PINNED_NOAHMP_COMMIT:
        raise CarrierError("profiler manifest does not pin the required Noah-MP gitlink")

    for row in rows:
        relative = normalized_relative(row["path"])
        source = baseline / relative
        actual_raw = sha256_file(source) if source.is_file() else "MISSING"
        if actual_raw != row["raw_pre_sha256"]:
            raise CarrierError(
                f"profiler raw pre-hash mismatch for {row['path']}: "
                f"manifest={row['raw_pre_sha256']} actual={actual_raw}"
            )
    crlf_path = baseline / CRLF_NORMALIZED
    crlf_path.write_bytes(normalize_crlf(crlf_path.read_bytes()))
    for row in rows:
        relative = normalized_relative(row["path"])
        actual_normal = sha256_file(baseline / relative)
        if actual_normal != row["normalized_pre_sha256"]:
            raise CarrierError(
                f"profiler normalized pre-hash mismatch for {row['path']}: "
                f"manifest={row['normalized_pre_sha256']} actual={actual_normal}"
            )

    result = command(
        ["patch", "--batch", "--silent", "-p1"],
        cwd=temporary_root,
        input_bytes=profile_patch.read_bytes(),
    )
    if result.returncode != 0:
        detail = (result.stdout + result.stderr).decode("utf-8", "replace").strip()
        raise CarrierError(f"cannot apply profiler carrier to generator baseline: {detail}")
    for row in rows:
        relative = normalized_relative(row["path"])
        actual_post = sha256_file(baseline / relative)
        if actual_post != row["post_sha256"]:
            raise CarrierError(
                f"profiler post-hash mismatch for {row['path']}: "
                f"manifest={row['post_sha256']} actual={actual_post}"
            )
    return baseline


def diff_one(relative: str, before: Path | None, after: Path) -> bytes:
    if b"\x00" in after.read_bytes() or (before is not None and b"\x00" in before.read_bytes()):
        raise CarrierError(
            f"unified carrier cannot encode binary change: {TREE_PREFIX}{relative}"
        )
    label = TREE_PREFIX + relative
    if before is None:
        if after.stat().st_size == 0:
            raise CarrierError(f"unified carrier cannot create an empty new file: {label}")
        arguments = [
            "diff",
            "-u",
            "--label",
            "/dev/null",
            "--label",
            f"b/{label}",
            "/dev/null",
            str(after),
        ]
    else:
        arguments = [
            "diff",
            "-u",
            "--label",
            f"a/{label}",
            "--label",
            f"b/{label}",
            str(before),
            str(after),
        ]
    result = command(arguments)
    if result.returncode != 1:
        detail = (result.stdout + result.stderr).decode("utf-8", "replace").strip()
        raise CarrierError(
            f"diff failed for {label} with status {result.returncode}: {detail}"
        )
    if not result.stdout.startswith(b"--- "):
        raise CarrierError(f"diff did not emit a usable unified hunk for {label}")
    return result.stdout


def validate_generated_patch(
    baseline: Path,
    ported_files: dict[str, Path],
    changed: list[str],
    patch_bytes: bytes,
    temporary_parent: Path,
) -> None:
    validation_root = temporary_parent / "validation"
    validation_tree = validation_root / "phys/noahmp"
    validation_tree.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(baseline, validation_tree, symlinks=True)
    for relative in changed:
        if not (baseline / relative).exists():
            (validation_tree / relative).parent.mkdir(parents=True, exist_ok=True)
    result = command(
        ["patch", "--batch", "--silent", "-p1"],
        cwd=validation_root,
        input_bytes=patch_bytes,
    )
    if result.returncode != 0:
        detail = (result.stdout + result.stderr).decode("utf-8", "replace").strip()
        raise CarrierError(f"generated patch fails its own application test: {detail}")
    for relative in changed:
        expected = sha256_file(ported_files[relative])
        actual_path = validation_tree / relative
        actual = sha256_file(actual_path) if actual_path.is_file() else "MISSING"
        if actual != expected:
            raise CarrierError(
                f"generated patch post-hash mismatch for {TREE_PREFIX}{relative}: "
                f"expected={expected} actual={actual}"
            )


def forty_hex(value: str, description: str) -> str:
    lowered = value.lower()
    if not re.fullmatch(r"[0-9a-f]{40}", lowered):
        raise CarrierError(f"invalid {description}: {value!r}")
    return lowered


def parse_args() -> argparse.Namespace:
    script = Path(__file__).resolve()
    repo_root = script.parents[2]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ported_tree", type=Path)
    parser.add_argument("upstream_reference", type=Path)
    parser.add_argument("--input-manifest", type=Path)
    parser.add_argument("--output-dir", type=Path, default=script.parent)
    parser.add_argument("--repo-root", type=Path, default=repo_root)
    parser.add_argument("--parent-wrf-commit")
    parser.add_argument(
        "--profile-patch",
        type=Path,
        default=repo_root / "diagnostics/noahmp_baseline/carrier/noahmp_profile.patch",
    )
    parser.add_argument(
        "--profile-manifest",
        type=Path,
        default=repo_root / "diagnostics/noahmp_baseline/carrier/source_manifest.tsv",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    try:
        repo_root = args.repo_root.resolve()
        ported_root = find_noahmp_root(args.ported_tree, "ported tree")
        upstream = find_noahmp_root(args.upstream_reference, "upstream reference")
        if git_head(upstream) != PINNED_NOAHMP_COMMIT:
            raise CarrierError(
                f"upstream HEAD is not pinned commit {PINNED_NOAHMP_COMMIT}"
            )
        git_clean(upstream)

        ported_files, ported_links = regular_files(ported_root)
        _, upstream_links = regular_files(upstream)
        if ported_links != upstream_links:
            differing = sorted(
                set(ported_links) ^ set(upstream_links)
                | {
                    key
                    for key in set(ported_links) & set(upstream_links)
                    if ported_links[key] != upstream_links[key]
                }
            )
            raise CarrierError(
                "ported tree changes symlinks, which a unified patch cannot reproduce: "
                + ", ".join(differing)
            )
        if not ported_files:
            raise CarrierError(f"ported source tree contains no files: {ported_root}")
        input_manifest = locate_input_manifest(
            args.input_manifest, args.ported_tree, ported_root
        )
        records, manifest_commit = load_provenance(input_manifest, set(ported_files))
        validate_provenance(records, manifest_commit, ported_files, upstream)

        if args.parent_wrf_commit:
            parent_commit = forty_hex(args.parent_wrf_commit, "parent WRF commit")
        else:
            parent_result = command(["git", "-C", str(repo_root), "rev-parse", "HEAD"])
            if parent_result.returncode != 0:
                raise CarrierError(f"cannot determine parent WRF commit from {repo_root}")
            parent_commit = forty_hex(
                parent_result.stdout.decode().strip(), "parent WRF commit"
            )
        gitlink_result = command(
            ["git", "-C", str(repo_root), "ls-files", "--stage", "--", "phys/noahmp"]
        )
        gitlink_fields = gitlink_result.stdout.decode().split()
        if (
            gitlink_result.returncode != 0
            or len(gitlink_fields) < 2
            or gitlink_fields[0] != "160000"
            or gitlink_fields[1] != PINNED_NOAHMP_COMMIT
        ):
            actual = " ".join(gitlink_fields[:2]) if gitlink_fields else "MISSING"
            raise CarrierError(
                "parent WRF gitlink mismatch for phys/noahmp: "
                f"expected=160000 {PINNED_NOAHMP_COMMIT}; actual={actual}"
            )
        output_dir = args.output_dir.resolve()
        output_dir.mkdir(parents=True, exist_ok=True)
        patch_path = output_dir / "noahmp_gpu_port.patch"
        manifest_path = output_dir / "source_manifest.tsv"
        if input_manifest in (patch_path, manifest_path):
            raise CarrierError("input manifest would be overwritten by carrier output")

        with tempfile.TemporaryDirectory(prefix="noahmp-port-carrier-") as temporary:
            temporary_root = Path(temporary)
            baseline = build_profiled_baseline(
                upstream,
                args.profile_patch.resolve(),
                args.profile_manifest.resolve(),
                temporary_root / "baseline",
            )
            changed = sorted(
                relative
                for relative, ported_path in ported_files.items()
                if not (baseline / relative).is_file()
                or sha256_file(baseline / relative) != sha256_file(ported_path)
            )
            if not changed:
                raise CarrierError("ported tree has no changes relative to the profiled baseline")
            patch_bytes = b"".join(
                diff_one(
                    relative,
                    baseline / relative if (baseline / relative).is_file() else None,
                    ported_files[relative],
                )
                for relative in changed
            )
            validate_generated_patch(
                baseline,
                ported_files,
                changed,
                patch_bytes,
                temporary_root,
            )

            patch_sha = sha256_bytes(patch_bytes)
            rows: list[str] = []
            new_count = 0
            for relative in changed:
                before = baseline / relative
                if before.is_file():
                    raw_pre = sha256_file(before)
                    normalized_pre = sha256_bytes(normalize_crlf(before.read_bytes()))
                    if raw_pre != normalized_pre and relative != CRLF_NORMALIZED:
                        raise CarrierError(
                            "refusing undocumented newline normalization for "
                            f"{TREE_PREFIX}{relative}"
                        )
                else:
                    raw_pre = NEW_SENTINEL
                    normalized_pre = NEW_SENTINEL
                    new_count += 1
                rows.append(
                    "\t".join(
                        [
                            TREE_PREFIX + relative,
                            raw_pre,
                            normalized_pre,
                            sha256_file(ported_files[relative]),
                        ]
                    )
                )
            manifest_text = "\n".join(
                [
                    f"# Noah-MP GPU port carrier for parent WRF commit {parent_commit}",
                    f"# phys/noahmp gitlink: {PINNED_NOAHMP_COMMIT}",
                    f"# noahmp_gpu_port.patch sha256: {patch_sha}",
                    "path\traw_pre_sha256\tnormalized_pre_sha256\tpost_sha256",
                    *rows,
                    "",
                ]
            )

            patch_temp = output_dir / f".{patch_path.name}.tmp"
            manifest_temp = output_dir / f".{manifest_path.name}.tmp"
            patch_temp.write_bytes(patch_bytes)
            manifest_temp.write_text(manifest_text, encoding="utf-8", newline="\n")
            os.replace(patch_temp, patch_path)
            os.replace(manifest_temp, manifest_path)

        print(f"Input provenance manifest: {input_manifest}")
        print(f"Pinned upstream HEAD: {PINNED_NOAHMP_COMMIT}")
        print(
            "Port baseline: pinned upstream + profiler carrier "
            "(NoahmpDriverMainMod.F90 explicitly normalized CRLF -> LF)"
        )
        print(f"Changed files: {len(changed)} ({new_count} new)")
        print(f"Wrote {patch_path} sha256={patch_sha}")
        print(f"Wrote {manifest_path}")
        return 0
    except (CarrierError, OSError, csv.Error) as error:
        print(f"NOAHMP PORT CARRIER BUILD ABORT: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
