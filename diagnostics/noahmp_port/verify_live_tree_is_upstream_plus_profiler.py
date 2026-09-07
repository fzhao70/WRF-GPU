#!/usr/bin/env python3
"""Prove that live phys/noahmp source is pinned upstream plus the profiler.

The comparison covers every non-directory filesystem entry below the two
Noah-MP roots, including symlinks and special entries.  The upstream checkout's
own .git directory is metadata.  Regular files present only in the live tree
are reported separately, rather than treated as source, only when their names
match an explicit generated-artifact pattern.
"""

from __future__ import annotations

import argparse
import csv
import fnmatch
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


PINNED_NOAHMP_COMMIT = "5da0b241e48ecfd9a2a1bd667ed554765856d589"
PINNED_PARENT_WRF_COMMIT = "afe3c7cc4f76c54fdbeff8ba371a1a00243155d1"
EXPECTED_CHANGED = {
    "drivers/wrf/NoahmpDriverMainMod.F90",
    "drivers/wrf/NoahmpIOVarType.F90",
    "drivers/wrf/NoahmpWRFmainMod.F90",
    "src/NoahmpMainMod.F90",
}
CRLF_NORMALIZED = "drivers/wrf/NoahmpDriverMainMod.F90"
NAMED_GENERATED_ARTIFACT_PATTERNS = (
    "*.o",
    "*.tmp.f90",
    "*.mod",
    "*.a",
)
DISPLAY_LIMIT = 12


class VerificationError(Exception):
    """A carrier invariant was not satisfied."""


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


def run(command: list[str], *, cwd: Path | None = None) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        command,
        cwd=cwd,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )


def git_head_and_clean(upstream: Path) -> tuple[str, str]:
    head_result = run(["git", "-C", str(upstream), "rev-parse", "HEAD"])
    if head_result.returncode != 0:
        raise VerificationError(
            f"cannot read upstream HEAD: {head_result.stderr.strip() or head_result.stdout.strip()}"
        )
    status_result = run(
        ["git", "-C", str(upstream), "status", "--porcelain", "--untracked-files=all"]
    )
    if status_result.returncode != 0:
        raise VerificationError(
            "cannot inspect upstream worktree: "
            + (status_result.stderr.strip() or status_result.stdout.strip())
        )
    return head_result.stdout.strip(), status_result.stdout.strip()


def scan_tree(root: Path) -> dict[str, tuple[str, str]]:
    """Return relative path -> (entry kind, content/link sha256)."""
    if not root.is_dir():
        raise VerificationError(f"tree is not a directory: {root}")

    entries: dict[str, tuple[str, str]] = {}
    for current, directories, filenames in os.walk(root, topdown=True, followlinks=False):
        current_path = Path(current)
        relative_dir = current_path.relative_to(root)
        if relative_dir == Path("."):
            directories[:] = [name for name in directories if name != ".git"]

        for name in list(directories):
            path = current_path / name
            if path.is_symlink():
                relative = path.relative_to(root).as_posix()
                entries[relative] = (
                    "symlink",
                    sha256_bytes(os.readlink(path).encode("utf-8", "surrogateescape")),
                )
                directories.remove(name)

        for name in filenames:
            if relative_dir == Path(".") and name == ".git":
                continue
            path = current_path / name
            relative = path.relative_to(root).as_posix()
            if path.is_symlink():
                entries[relative] = (
                    "symlink",
                    sha256_bytes(os.readlink(path).encode("utf-8", "surrogateescape")),
                )
            elif path.is_file():
                entries[relative] = ("file", sha256_file(path))
            else:
                entries[relative] = ("special", "-")
    return entries


def load_manifest(path: Path) -> tuple[dict[str, dict[str, str]], dict[str, str]]:
    if not path.is_file():
        raise VerificationError(f"missing profiler manifest: {path}")
    comments: dict[str, str] = {}
    data_lines: list[str] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("#"):
            parent_prefix = "# Noah-MP profile carrier for parent WRF commit "
            if line.startswith(parent_prefix):
                comments["parent WRF commit"] = line[len(parent_prefix) :].strip()
            if ":" in line:
                key, value = line[1:].split(":", 1)
                comments[key.strip()] = value.strip()
        elif line.strip():
            data_lines.append(line)
    reader = csv.DictReader(data_lines, delimiter="\t")
    expected_fields = {
        "path",
        "raw_pre_sha256",
        "normalized_pre_sha256",
        "post_sha256",
    }
    if reader.fieldnames is None or set(reader.fieldnames) != expected_fields:
        raise VerificationError(
            f"profiler manifest columns differ from {sorted(expected_fields)}: {reader.fieldnames}"
        )
    rows: dict[str, dict[str, str]] = {}
    for row in reader:
        carrier_path = row["path"]
        prefix = "phys/noahmp/"
        if not carrier_path.startswith(prefix):
            raise VerificationError(f"manifest path is outside phys/noahmp: {carrier_path}")
        relative = carrier_path[len(prefix) :]
        if relative in rows:
            raise VerificationError(f"duplicate profiler manifest path: {carrier_path}")
        rows[relative] = row
    return rows, comments


def patch_paths(path: Path) -> set[str]:
    paths: set[str] = set()
    prefix = "--- a/phys/noahmp/"
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith(prefix):
            paths.add(line[len(prefix) :])
    return paths


def describe_paths(
    label: str, paths: set[str], *, limit: int | None = DISPLAY_LIMIT
) -> list[str]:
    if not paths:
        return []
    ordered = sorted(paths)
    lines = [f"{label} ({len(ordered)}):"]
    displayed = ordered if limit is None else ordered[:limit]
    lines.extend(f"  {item}" for item in displayed)
    if limit is not None and len(ordered) > limit:
        lines.append(f"  ... {len(ordered) - limit} more")
    return lines


def generated_artifact_matches(relative: str) -> tuple[str, ...]:
    """Return named patterns matching the entry's basename."""
    basename = Path(relative).name
    return tuple(
        pattern
        for pattern in NAMED_GENERATED_ARTIFACT_PATTERNS
        if fnmatch.fnmatchcase(basename, pattern)
    )


def assert_generated_artifact_exclusions(
    excluded: set[str], live_entries: dict[str, tuple[str, str]]
) -> dict[str, int]:
    """Assert that every exclusion is one regular file matching one named pattern."""
    histogram = {pattern: 0 for pattern in NAMED_GENERATED_ARTIFACT_PATTERNS}
    for relative in sorted(excluded):
        matches = generated_artifact_matches(relative)
        if live_entries.get(relative, ("missing", "-"))[0] != "file":
            raise VerificationError(
                "generated-artifact exclusion is not a regular file: " + relative
            )
        if not matches:
            raise VerificationError(
                "generated-artifact exclusion matches no named pattern: " + relative
            )
        if len(matches) != 1:
            raise VerificationError(
                "generated-artifact exclusion matches multiple named patterns: "
                f"{relative}: {list(matches)}"
            )
        histogram[matches[0]] += 1
    if sum(histogram.values()) != len(excluded):
        raise VerificationError(
            "generated-artifact pattern histogram does not cover every exclusion"
        )
    return histogram


def normalized_upstream_entry(
    upstream: Path, relative: str, entry: tuple[str, str]
) -> tuple[str, str]:
    if relative != CRLF_NORMALIZED or entry[0] != "file":
        return entry
    return ("file", sha256_bytes(normalize_crlf((upstream / relative).read_bytes())))


def parse_args() -> argparse.Namespace:
    script = Path(__file__).resolve()
    repo_root = script.parents[2]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo-root", type=Path, default=repo_root)
    parser.add_argument("--live-tree", type=Path)
    parser.add_argument("--upstream", type=Path)
    parser.add_argument("--profile-patch", type=Path)
    parser.add_argument("--profile-manifest", type=Path)
    parser.add_argument(
        "--scratch-root",
        type=Path,
        default=Path("/glade/derecho/scratch/fzhao/tmp"),
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    repo_root = args.repo_root.resolve()
    live = (args.live_tree or repo_root / "phys/noahmp").resolve()
    upstream = (
        args.upstream or repo_root / "diagnostics/noahmp_port/upstream/noahmp"
    ).resolve()
    profile_patch = (
        args.profile_patch
        or repo_root / "diagnostics/noahmp_baseline/carrier/noahmp_profile.patch"
    ).resolve()
    profile_manifest = (
        args.profile_manifest
        or repo_root / "diagnostics/noahmp_baseline/carrier/source_manifest.tsv"
    ).resolve()

    errors: list[str] = []
    try:
        head, dirty = git_head_and_clean(upstream)
        if head != PINNED_NOAHMP_COMMIT:
            errors.append(
                f"upstream HEAD mismatch: expected {PINNED_NOAHMP_COMMIT}, actual {head}"
            )
        if dirty:
            errors.append(f"upstream reference is dirty: {dirty!r}")

        manifest, comments = load_manifest(profile_manifest)
        if set(manifest) != EXPECTED_CHANGED:
            errors.append(
                "profiler manifest path set mismatch: expected "
                f"{sorted(EXPECTED_CHANGED)}, actual {sorted(manifest)}"
            )
        actual_patch_sha = sha256_file(profile_patch)
        recorded_patch_sha = comments.get("noahmp_profile.patch sha256", "MISSING")
        if actual_patch_sha != recorded_patch_sha:
            errors.append(
                "profiler patch hash mismatch: "
                f"expected {recorded_patch_sha}, actual {actual_patch_sha}"
            )
        if comments.get("phys/noahmp gitlink") != PINNED_NOAHMP_COMMIT:
            errors.append(
                "profiler manifest gitlink mismatch: expected "
                f"{PINNED_NOAHMP_COMMIT}, actual {comments.get('phys/noahmp gitlink', 'MISSING')}"
            )
        if comments.get("parent WRF commit") != PINNED_PARENT_WRF_COMMIT:
            errors.append(
                "profiler manifest parent WRF commit mismatch: expected "
                f"{PINNED_PARENT_WRF_COMMIT}, actual "
                f"{comments.get('parent WRF commit', 'MISSING')}"
            )
        named_by_patch = patch_paths(profile_patch)
        if named_by_patch != EXPECTED_CHANGED:
            errors.append(
                "profiler patch path set mismatch: expected "
                f"{sorted(EXPECTED_CHANGED)}, actual {sorted(named_by_patch)}"
            )

        upstream_entries = scan_tree(upstream)
        live_entries = scan_tree(live)

        live_only = set(live_entries) - set(upstream_entries)
        excluded_generated = {
            relative
            for relative in live_only
            if live_entries[relative][0] == "file"
            and generated_artifact_matches(relative)
        }
        exclusion_histogram = assert_generated_artifact_exclusions(
            excluded_generated, live_entries
        )
        live_source_entries = {
            relative: entry
            for relative, entry in live_entries.items()
            if relative not in excluded_generated
        }

        missing = set(upstream_entries) - set(live_source_entries)
        unexpected_live_only = set(live_source_entries) - set(upstream_entries)
        errors.extend(describe_paths("paths missing from live tree", missing))
        errors.extend(
            describe_paths(
                "unrecognized live-only paths (not generated artifacts)",
                unexpected_live_only,
                limit=None,
            )
        )

        changed = {
            relative
            for relative in set(upstream_entries) & set(live_source_entries)
            if normalized_upstream_entry(upstream, relative, upstream_entries[relative])
            != live_source_entries[relative]
        }
        if changed != EXPECTED_CHANGED:
            errors.append(
                "changed common-file set mismatch: expected "
                f"{sorted(EXPECTED_CHANGED)}, actual {sorted(changed)}"
            )

        for relative, row in manifest.items():
            source = upstream / relative
            target = live / relative
            if not source.is_file() or not target.is_file():
                continue
            raw = sha256_file(source)
            normalized = sha256_bytes(normalize_crlf(source.read_bytes()))
            post = sha256_file(target)
            for field, expected, actual in (
                ("raw_pre_sha256", row["raw_pre_sha256"], raw),
                ("normalized_pre_sha256", row["normalized_pre_sha256"], normalized),
                ("post_sha256", row["post_sha256"], post),
            ):
                if expected != actual:
                    errors.append(
                        f"manifest hash mismatch for phys/noahmp/{relative} {field}: "
                        f"expected {expected}, actual {actual}"
                    )

        args.scratch_root.mkdir(parents=True, exist_ok=True)
        reverse_applied = False
        reconstructed_changed: set[str] = set()
        with tempfile.TemporaryDirectory(
            prefix="noahmp-w0-reverse-", dir=args.scratch_root
        ) as temporary:
            reconstruction_root = Path(temporary)
            reconstructed = reconstruction_root / "phys/noahmp"
            shutil.copytree(live, reconstructed, symlinks=True)
            with profile_patch.open("rb") as patch_stream:
                reverse = subprocess.run(
                    ["patch", "--batch", "--silent", "--reverse", "-p1"],
                    cwd=reconstruction_root,
                    stdin=patch_stream,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.PIPE,
                    check=False,
                )
            if reverse.returncode != 0:
                detail = (reverse.stdout + reverse.stderr).decode(
                    "utf-8", "replace"
                ).strip()
                errors.append(f"reverse profiler patch failed: {detail}")
            else:
                reverse_applied = True
                reconstructed_entries = scan_tree(reconstructed)
                reconstructed_live_only = set(reconstructed_entries) - set(upstream_entries)
                reconstructed_excluded = {
                    relative
                    for relative in reconstructed_live_only
                    if reconstructed_entries[relative][0] == "file"
                    and generated_artifact_matches(relative)
                }
                assert_generated_artifact_exclusions(
                    reconstructed_excluded, reconstructed_entries
                )
                if reconstructed_excluded != excluded_generated:
                    errors.append(
                        "generated-artifact exclusion set changed during reverse reconstruction: "
                        f"before={sorted(excluded_generated)}, "
                        f"after={sorted(reconstructed_excluded)}"
                    )
                reconstructed_source_entries = {
                    relative: entry
                    for relative, entry in reconstructed_entries.items()
                    if relative not in reconstructed_excluded
                }
                reconstructed_missing = set(upstream_entries) - set(
                    reconstructed_source_entries
                )
                reconstructed_extra = set(reconstructed_source_entries) - set(
                    upstream_entries
                )
                reconstructed_changed = {
                    relative
                    for relative in set(upstream_entries)
                    & set(reconstructed_source_entries)
                    if normalized_upstream_entry(
                        upstream, relative, upstream_entries[relative]
                    )
                    != reconstructed_source_entries[relative]
                }
                errors.extend(
                    describe_paths(
                        "paths missing after reverse reconstruction", reconstructed_missing
                    )
                )
                errors.extend(
                    describe_paths(
                        "unrecognized paths extra after reverse reconstruction",
                        reconstructed_extra,
                        limit=None,
                    )
                )
                errors.extend(
                    describe_paths(
                        "byte mismatches after reverse reconstruction",
                        reconstructed_changed,
                    )
                )

        print(f"Pinned upstream HEAD: {head}")
        print(
            "CRLF policy: upstream phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90 "
            "is raw CRLF; only that file is normalized to LF before profiler patching and "
            "reverse-reconstruction comparison. No other byte normalization is allowed."
        )
        print(
            f"Scanned all non-directory entries: upstream={len(upstream_entries)} "
            f"live={len(live_entries)}"
        )
        print("=== GENERATED-ARTIFACT EXCLUSION SET (reported separately) ===")
        print(
            "Definition: regular files present only in live tree whose basenames match one "
            "named pattern"
        )
        print(
            "Named patterns: " + ", ".join(NAMED_GENERATED_ARTIFACT_PATTERNS)
        )
        print(f"Excluded count: {len(excluded_generated)}")
        print("Pattern histogram:")
        for pattern in NAMED_GENERATED_ARTIFACT_PATTERNS:
            print(f"  {pattern}: {exclusion_histogram[pattern]}")
        print(
            "Excluded-path assertion: PASS — every excluded path is a regular live-only "
            "file matching exactly one named pattern"
        )
        print("=== SOURCE-TREE PROPOSITION (all remaining entries) ===")
        print(
            f"Source proposition denominator: upstream={len(upstream_entries)}; "
            f"live_after_exclusions={len(live_source_entries)}"
        )
        print(
            "Changed common entries: " + ", ".join(sorted(changed))
        )
        if reverse_applied:
            print(
                "Reverse profiler patch: PASS; common-entry byte mismatches after reverse="
                f"{len(reconstructed_changed)}"
            )
        if errors:
            print(
                "RESULT: FAIL — live phys/noahmp source entries are not exactly pinned "
                "upstream + profiler"
            )
            for error in errors:
                print(f"ERROR: {error}")
            return 1
        print(
            "Reverse reconstruction: PASS — every upstream entry reproduced byte-for-byte "
            "under the stated one-file CRLF policy"
        )
        print(
            "RESULT: PASS — all source entries in live phys/noahmp are exactly pinned "
            "upstream + profiler"
        )
        if excluded_generated:
            print(
                f"LIVE BUILD OUTPUT: PRESENT — {len(excluded_generated)} generated "
                "artifacts are reported separately above"
            )
        else:
            print("LIVE BUILD OUTPUT: ABSENT — no generated artifacts were excluded")
        return 0
    except (OSError, VerificationError, csv.Error) as error:
        print(f"RESULT: FAIL — {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
