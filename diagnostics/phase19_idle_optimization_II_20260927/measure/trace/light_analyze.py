#!/usr/bin/env python3
"""Analyze p1_clean p2_mpi p3_cudampi p4_clean directories, using only stdlib.

Writes results/light_<jobid>.md and each pass's analysis/*.csv. Inputs may be
read-only symlinks; all output directories must be in this authorized workspace.
No clock offsets are fitted to the observations. MPI call times are host API
durations, not GPU-idle durations and not request completion latencies.
"""
import argparse
import bisect
import collections
import csv
import math
import re
import sqlite3
import statistics
import sys
from dataclasses import dataclass
from pathlib import Path

sys.dont_write_bytecode = True
AUTHORIZED = Path(__file__).resolve().parent
PHASE18 = AUTHORIZED.parents[2] / 'phase18_full_optimization_20260923' / 'measure' / 'nsys'
sys.path.insert(0, str(PHASE18))
from analyze_steps import MAIN, TIMING
from trace_common import Reader, StepIndex, table
from analyze_nsys import KERNEL_TABLES, UnionIndex, duration

MS = 1_000_000
ROLES = ('p1_clean', 'p2_mpi', 'p3_cudampi', 'p4_clean')
WAIT_NAMES = {'MPI_Wait', 'MPI_Waitall', 'MPI_Waitany', 'MPI_Waitsome'}


def mean(values):
    values = list(values)
    return statistics.mean(values) if values else None


def percentile(values, fraction):
    """Linear interpolation between sorted observations, including endpoints."""
    values = sorted(values)
    if not values:
        return None
    pos = (len(values) - 1) * fraction
    i = int(pos)
    return values[i] + (values[min(i + 1, len(values) - 1)] - values[i]) * (pos - i)


def fmt(value, digits=6):
    return 'N/A' if value is None else f'{value:.{digits}f}'


def local_output(path):
    path = Path(path).absolute()
    if not path.resolve().is_relative_to(AUTHORIZED):
        raise ValueError(f'Output outside authorized folder: {path}')
    for part in (path, *path.parents):
        if part == AUTHORIZED:
            break
        if part.is_symlink():
            raise ValueError(f'Refusing output through symlink: {part}')
    return path


def write_csv(path, fields, rows):
    path = local_output(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open('w', newline='') as stream:
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)


def q(identifier):
    return '"' + identifier.replace('"', '""') + '"'


def session_epoch(reader):
    # The inspected exports use this exact integer-ns column. Accommodate
    # spelling changes, but never guess the units of an arbitrary timestamp.
    candidates = []
    for name, columns in reader.db.columns.items():
        if 'SESSION' not in name.upper():
            continue
        for column in columns:
            if column.lower().replace('_', '') == 'utcepochns':
                candidates.append((name, column))
    candidates.sort(key=lambda pair: pair[0] != 'TARGET_INFO_SESSION_START_TIME')
    for name, column in candidates:
        values = {r[0] for r in reader.db.connection.execute(
            f'SELECT {q(column)} FROM {q(name)}') if r[0] is not None}
        if len(values) == 1:
            epoch = values.pop()
            if isinstance(epoch, int) and epoch > 100_000_000_000_000_000:
                return epoch, f'{name}.{column}'
    raise ValueError(f'{reader.path}: no unique integer UTC session-start epoch in ns; '
                     'cannot align ranks safely')


def mpi_tables(reader):
    return sorted(name for name in reader.db.columns
                  if name.startswith('MPI_') and reader.db.has(name, 'start', 'end'))


def validate_sqlite(path, trace_set, expected_rank):
    if not path.is_file() or not path.stat().st_size:
        raise ValueError(f'Missing SQLite: {path}')
    reader = Reader(path)
    try:
        result = reader.db.connection.execute('PRAGMA quick_check').fetchall()
        if result != [('ok',)]:
            raise ValueError(f'Invalid SQLite: {path}: {result}')
        if reader.rank() != expected_rank:
            raise ValueError(f'{path}: rank metadata != {expected_rank}')
        steps = reader.steps()
        if len(steps) < 4:
            raise ValueError(f'{path}: too few solve_em_step ranges')
        session_epoch(reader)
        tables = mpi_tables(reader)
        if not tables or not any(reader.db.connection.execute(
                f'SELECT 1 FROM {q(t)} LIMIT 1').fetchone() for t in tables):
            raise ValueError(f'{path}: no MPI activity')
        kernels = sum(reader.db.connection.execute(f'SELECT count(*) FROM {q(t)}').fetchone()[0]
                      for t in KERNEL_TABLES if reader.db.has(t, 'start', 'end'))
        if 'cuda' in trace_set.split(',') and not kernels:
            raise ValueError(f'{path}: CUDA trace has no kernels')
        print(f'SQLITE_OK rank={expected_rank} steps={len(steps)} mpi_tables={len(tables)} '
              f'kernels={kernels} required_trace={trace_set}')
    finally:
        reader.close()


@dataclass
class Timing:
    role: str
    directory: Path
    path: Path
    wall: list
    median: float
    ordinary: list

    @property
    def average_ms(self):
        return statistics.mean(self.wall[s - 1] * 1000 for s in self.ordinary)


def load_timing(directory, role):
    directory = local_output(directory)
    found = []
    for filename in ('rsl.error.0000', 'rsl.out.0000'):
        path = directory / filename
        if not path.is_file():
            continue
        values = []
        with path.open(errors='replace') as stream:
            for lineno, line in enumerate(stream, 1):
                match = TIMING.search(line)
                if match:
                    value = float(match[1].replace('D', 'E').replace('d', 'e'))
                    if not math.isfinite(value) or value <= 0:
                        raise ValueError(f'{path}:{lineno}: invalid elapsed seconds')
                    values.append(value)
                elif MAIN.search(line):
                    raise ValueError(f'{path}:{lineno}: unrecognized main timing')
        if values:
            found.append((path, values))
    if not found:
        raise ValueError(f'{directory}: no Timing for main records in either rank-0 RSL file')
    if len(found) == 2 and found[0][1] != found[1][1]:
        raise ValueError(f'{directory}: conflicting main-step timings in stdout and stderr')
    path, wall = found[0]
    if len(wall) <= 3:
        raise ValueError(f'{directory}: no steps after warmup')
    median = statistics.median(wall[3:])
    ordinary = [s for s in range(4, len(wall) + 1) if wall[s - 1] <= 2 * median]
    timing = Timing(role, directory, path, wall, median, ordinary)
    write_csv(directory / 'analysis/step_wall.csv',
              ['pass', 'step', 'class', 'wall_ms', 'median_ms', 'threshold_ms', 'rsl'],
              (dict(zip(
                  ['pass', 'step', 'class', 'wall_ms', 'median_ms', 'threshold_ms', 'rsl'],
                  [role, s, 'warmup' if s <= 3 else 'ordinary' if s in ordinary else 'radiation',
                   seconds * 1000, median * 1000, 2 * median * 1000, str(path)]))
               for s, seconds in enumerate(wall, 1)))
    return timing


@dataclass
class Event:
    start: int
    end: int
    tid: int
    name: str
    table: str
    group: str
    section: str = ''

    @property
    def ms(self):
        return (self.end - self.start) / MS


class Sections:
    """Thread-local range index; full-call enclosure takes precedence over after."""
    def __init__(self, rows):
        groups = collections.defaultdict(list)
        for start, end, name, tid in rows:
            if name != 'solve_em_step' and end is not None and end > start:
                groups[tid].append((start, end, name))
        self.groups = {}
        for tid, ranges in groups.items():
            ranges.sort()
            maximum = -1
            prefix = []
            for start, end, name in ranges:
                maximum = max(maximum, end)
                prefix.append(maximum)
            ended = sorted(ranges, key=lambda row: (row[1], row[0]))
            self.groups[tid] = (ranges, [r[0] for r in ranges], prefix,
                                ended, [r[1] for r in ended])

    def at(self, event):
        group = self.groups.get(event.tid)
        if group is None:
            return 'unattributed'
        ranges, starts, prefix, ended, ends = group
        i = bisect.bisect_right(starts, event.start) - 1
        candidates = []
        while i >= 0 and prefix[i] >= event.end:
            start, end, name = ranges[i]
            if end >= event.end:
                candidates.append((end - start, -start, name))
            i -= 1
        if candidates:
            return min(candidates)[2]
        i = bisect.bisect_right(ends, event.start) - 1
        return 'after ' + ended[i][2] if i >= 0 else 'unattributed'


@dataclass
class RankTrace:
    rank: int
    path: Path
    epoch: int
    epoch_source: str
    steps: list
    events: dict
    gpu: list
    notes: list


def read_trace(path, rank, timing, with_gpu):
    reader = Reader(path)
    try:
        if reader.rank() != rank:
            raise ValueError(f'{path}: expected rank {rank}, found {reader.rank()}')
        steps = reader.steps()
        if len(steps) != len(timing.wall):
            raise ValueError(f'{path}: NVTX/log count mismatch {len(steps)} vs {len(timing.wall)}; '
                             'full-run model-step alignment required')
        epoch, epoch_source = session_epoch(reader)
        index = StepIndex(steps)
        sections = Sections((r['start'], r['end'], r['text'] or reader.name(r['textId']), r['globalTid'])
                            for r in reader.rows('NVTX_EVENTS',
                                ['start', 'end', 'text', 'textId', 'globalTid']))
        events = {s: [] for s in timing.ordinary}
        notes = []
        tables = mpi_tables(reader)
        if not tables:
            raise ValueError(f'{path}: MPI event tables absent')
        crossing = 0
        for name in tables:
            columns = ['start', 'end', 'globalTid', 'text', 'textId', 'nameId', 'name']
            for row in reader.rows(name, columns):
                step = index.at(row['start'])
                if step is None or step['step'] not in events:
                    continue
                if row['end'] is None or row['end'] < row['start']:
                    raise ValueError(f'{path}: incomplete MPI event in ordinary step {step["step"]}')
                label = (row['text'] or reader.name(row['textId']) or
                         reader.name(row['nameId']) or row['name'])
                if not label:
                    raise ValueError(f'{path}: MPI call name cannot be decoded in {name}')
                group = ('wait' if label in WAIT_NAMES else
                         'isend' if label == 'MPI_Isend' else
                         'irecv' if label == 'MPI_Irecv' else
                         'collective' if 'COLLECTIVE' in name else 'other')
                event = Event(row['start'], row['end'], row['globalTid'], label, name, group)
                event.section = sections.at(event)
                events[step['step']].append(event)
                crossing += int(event.end > step['end_ns'])
        for rows in events.values():
            rows.sort(key=lambda event: (event.start, event.end, event.table))
        if not any(e.group == 'wait' for rows in events.values() for e in rows):
            raise ValueError(f'{path}: no ordinary-step MPI wait-family events')
        notes.append(f'{crossing} MPI calls extend beyond their assigned step; full durations retained.')
        extra = [t for t in reader.db.columns if 'OPENACC' in t and not t.startswith('ENUM_')]
        if extra:
            notes.append('OpenACC activity tables present: this input has more tracing than the light job requests.')
        gpu = []
        if with_gpu:
            kernel_tables = [t for t in KERNEL_TABLES if reader.db.has(t, 'start', 'end')]
            if not kernel_tables:
                raise ValueError(f'{path}: missing CUPTI kernel tables')
            activities = []
            kernel_starts = []
            lo, hi = steps[0]['start_ns'], steps[-1]['end_ns']
            for name in (*kernel_tables, 'CUPTI_ACTIVITY_KIND_MEMCPY', 'CUPTI_ACTIVITY_KIND_MEMSET'):
                if not reader.db.has(name, 'start', 'end'):
                    notes.append(f'{name} absent: no recorded intervals of this type; trace coverage is not provable.')
                    continue
                for row in reader.rows(name, ['start', 'end'], lo, hi):
                    if row['end'] is None or row['end'] < row['start']:
                        raise ValueError(f'{path}: invalid GPU interval in {name}')
                    activities.append((row['start'], row['end']))
                    if name in kernel_tables:
                        kernel_starts.append(row['start'])
            if not kernel_starts:
                raise ValueError(f'{path}: no kernels in solve_em_step ranges')
            union = UnionIndex(activities)
            kernel_starts.sort()
            for s in timing.ordinary:
                step = steps[s - 1]
                lo, hi = step['start_ns'], step['end_ns']
                busy = duration(union.clip([(lo, hi)])) / MS
                count = bisect.bisect_left(kernel_starts, hi) - bisect.bisect_left(kernel_starts, lo)
                gpu.append(dict(rank=rank, step=s, nvtx_wall_ms=(hi - lo) / MS,
                                gpu_busy_ms=busy, kernel_count=count))
        return RankTrace(rank, path, epoch, epoch_source, steps, events, gpu, notes)
    finally:
        reader.close()


def selected_events(trace):
    return [e for rows in trace.events.values() for e in rows if e.group != 'other']


def mpi_outputs(timing, traces):
    out = timing.directory / 'analysis'
    names = sorted({e.name for t in traces for e in selected_events(t)})
    per_step, summary, waits, sections = [], [], [], []
    nsteps = len(timing.ordinary)
    for trace in traces:
        by_name = collections.defaultdict(list)
        by_section = collections.defaultdict(list)
        for step, events in trace.events.items():
            grouped = collections.defaultdict(list)
            for event in events:
                if event.group != 'other':
                    grouped[event.name].append(event.ms)
                    by_name[event.name].append(event.ms)
                if event.group == 'wait':
                    by_section[event.section].append(event.ms)
            for name in names:
                values = grouped[name]
                per_step.append(dict(rank=trace.rank, step=step, api=name, count=len(values),
                                     total_ms=sum(values)))
        for name in names:
            values = by_name[name]
            summary.append(dict(rank=trace.rank, api=name, steps=nsteps, count=len(values),
                                total_ms=sum(values), calls_per_step=len(values) / nsteps,
                                ms_per_step=sum(values) / nsteps, mean_call_ms=mean(values)))
        wait_values = [e.ms for e in selected_events(trace) if e.group == 'wait']
        waits.append(dict(rank=trace.rank, steps=nsteps, count=len(wait_values),
                          calls_per_step=len(wait_values) / nsteps,
                          ms_per_step=sum(wait_values) / nsteps,
                          median_ms=percentile(wait_values, .5), p90_ms=percentile(wait_values, .9),
                          p99_ms=percentile(wait_values, .99),
                          share_time_over_1ms=sum(x for x in wait_values if x > 1) / sum(wait_values)))
        for section, values in by_section.items():
            sections.append(dict(rank=trace.rank, section=section, steps=nsteps, waits=len(values),
                                 ms_per_step=sum(values) / nsteps, waits_per_step=len(values) / nsteps,
                                 mean_wait_ms=mean(values)))
    write_csv(out / 'mpi_step.csv', ['rank', 'step', 'api', 'count', 'total_ms'], per_step)
    write_csv(out / 'mpi_summary.csv',
              ['rank', 'api', 'steps', 'count', 'total_ms', 'calls_per_step', 'ms_per_step', 'mean_call_ms'], summary)
    write_csv(out / 'wait_distribution.csv',
              ['rank', 'steps', 'count', 'calls_per_step', 'ms_per_step', 'median_ms', 'p90_ms', 'p99_ms',
               'share_time_over_1ms'], waits)
    write_csv(out / 'wait_sections.csv',
              ['rank', 'section', 'steps', 'waits', 'ms_per_step', 'waits_per_step', 'mean_wait_ms'], sections)
    write_csv(out / 'mpi_events.csv',
              ['rank', 'step', 'table', 'api', 'group', 'section', 'global_tid', 'start_ns', 'end_ns',
               'duration_ms', 'absolute_start_ns', 'absolute_end_ns'],
              (dict(rank=t.rank, step=s, table=e.table, api=e.name, group=e.group, section=e.section,
                    global_tid=e.tid, start_ns=e.start, end_ns=e.end, duration_ms=e.ms,
                    absolute_start_ns=t.epoch + e.start, absolute_end_ns=t.epoch + e.end)
               for t in traces for s, events in t.events.items() for e in events if e.group != 'other'))
    return summary, waits, sections


def clock_alignment(timing, traces):
    out = timing.directory / 'analysis'
    write_csv(out / 'clock_offsets.csv', ['rank', 'session_epoch_ns', 'source', 'sqlite'],
              (dict(rank=t.rank, session_epoch_ns=t.epoch, source=t.epoch_source, sqlite=str(t.path)) for t in traces))
    rows, skipped = [], []
    for step in timing.ordinary:
        calls = [[e for e in t.events[step] if e.group == 'collective'] for t in traces]
        signatures = [tuple(e.name for e in call) for call in calls]
        if len(set(signatures)) != 1 or not signatures[0]:
            skipped.append(dict(step=step, reason='collective counts/names differ or no collectives',
                                signatures='; '.join(f'r{t.rank}={sig}' for t, sig in zip(traces, signatures))))
            continue
        for k in range(len(calls[0])):
            ends = [call[k].end + t.epoch for t, call in zip(traces, calls)]
            raw = [call[k].end for call in calls]
            row = dict(step=step, ordinal=k + 1, api=calls[0][k].name,
                       spread_ms=(max(ends) - min(ends)) / MS,
                       unaligned_spread_ms=(max(raw) - min(raw)) / MS)
            row.update({f'end_rank{t.rank}_absolute_ns': end for t, end in zip(traces, ends)})
            rows.append(row)
    write_csv(out / 'collective_alignment.csv',
              ['step', 'ordinal', 'api', 'spread_ms', 'unaligned_spread_ms'] +
              [f'end_rank{t.rank}_absolute_ns' for t in traces], rows)
    write_csv(out / 'collective_alignment_skipped.csv', ['step', 'reason', 'signatures'], skipped)
    if not rows:
        raise ValueError('No matching cross-rank collectives to validate clock alignment')
    summaries = []
    for name in ['ALL'] + sorted({r['api'] for r in rows}):
        chosen = rows if name == 'ALL' else [r for r in rows if r['api'] == name]
        values = [r['spread_ms'] for r in chosen]
        summaries.append(dict(api=name, calls=len(chosen), median_spread_ms=percentile(values, .5),
                              p90_spread_ms=percentile(values, .9), max_spread_ms=max(values),
                              unaligned_median_spread_ms=percentile([r['unaligned_spread_ms'] for r in chosen], .5)))
    write_csv(out / 'collective_alignment_summary.csv',
              ['api', 'calls', 'median_spread_ms', 'p90_spread_ms', 'max_spread_ms',
               'unaligned_median_spread_ms'], summaries)
    residuals = []
    for trace in traces:
        diffs = [(r[f'end_rank{trace.rank}_absolute_ns'] - r['end_rank0_absolute_ns']) / MS for r in rows]
        residuals.append(dict(rank=trace.rank, median_end_minus_rank0_ms=percentile(diffs, .5),
                              p10_end_minus_rank0_ms=percentile(diffs, .1),
                              p90_end_minus_rank0_ms=percentile(diffs, .9)))
    write_csv(out / 'clock_rank_residuals.csv',
              ['rank', 'median_end_minus_rank0_ms', 'p10_end_minus_rank0_ms', 'p90_end_minus_rank0_ms'], residuals)
    return summaries, skipped, residuals


def skew_probe(timing, traces):
    samples, details, skipped = [], [], []
    included = []
    section_counts = collections.Counter()
    for step in timing.ordinary:
        sends = [[e for e in t.events[step] if e.group == 'isend'] for t in traces]
        counts = [len(events) for events in sends]
        if len(set(counts)) != 1 or not counts[0]:
            skipped.append(dict(step=step, reason='unequal Isend counts' if len(set(counts)) != 1 else 'no Isends',
                                **{f'rank{t.rank}_isends': n for t, n in zip(traces, counts)}))
            continue
        included.append(step)
        wait_indices = []
        for trace in traces:
            by_tid = collections.defaultdict(list)
            for e in trace.events[step]:
                if e.group == 'wait':
                    by_tid[e.tid].append(e)
            wait_indices.append({tid: (events, [e.start for e in events]) for tid, events in by_tid.items()})
        for k in range(counts[0]):
            starts = [events[k].start + t.epoch for t, events in zip(traces, sends)]
            last = {t.rank for t, start in zip(traces, starts) if start == max(starts)}
            skew_ms = (max(starts) - min(starts)) / MS
            following = []
            for t, events, start, wait_index in zip(traces, sends, starts, wait_indices):
                send = events[k]
                section_counts[k + 1, t.rank, send.section] += 1
                waits, wait_starts = wait_index.get(send.tid, ([], []))
                i = bisect.bisect_left(wait_starts, send.end)
                wait = waits[i] if i < len(waits) else None
                is_last = t.rank in last
                if not is_last and wait is not None:
                    following.append(wait.ms)
                details.append(dict(step=step, exchange=k + 1, rank=t.rank, section=send.section,
                                    isend_absolute_start_ns=start, skew_ms=skew_ms,
                                    last_rank_weight=1 / len(last) if is_last else 0,
                                    next_wait_api=wait.name if wait else '',
                                    next_wait_start_ns=wait.start if wait else None,
                                    next_wait_ms=wait.ms if wait else None,
                                    included_in_nonlast_wait_mean=int(not is_last and wait is not None)))
            samples.append(dict(step=step, exchange=k + 1, skew_ms=skew_ms, last=last,
                                following_waits=following))
    out = timing.directory / 'analysis'
    write_csv(out / 'skew_skipped_steps.csv', ['step', 'reason'] + [f'rank{t.rank}_isends' for t in traces], skipped)
    write_csv(out / 'skew_samples.csv',
              ['step', 'exchange', 'rank', 'section', 'isend_absolute_start_ns', 'skew_ms',
               'last_rank_weight', 'next_wait_api', 'next_wait_start_ns', 'next_wait_ms',
               'included_in_nonlast_wait_mean'], details)
    summaries = []
    groups = collections.defaultdict(list)
    for row in samples:
        groups[row['exchange']].append(row)
    for k, chosen in groups.items():
        skews = [row['skew_ms'] for row in chosen]
        waits = [w for row in chosen for w in row['following_waits']]
        sections = collections.Counter()
        for (exchange, rank, section), count in section_counts.items():
            if exchange == k:
                sections[section] += count
        section, nsection = sections.most_common(1)[0]
        row = dict(exchange=k, observed_steps=len(chosen), analyzed_steps=len(included),
                   mean_skew_ms=mean(skews), p90_skew_ms=percentile(skews, .9),
                   total_skew_ms_per_step=sum(skews) / len(included),
                   section=section, section_fraction=nsection / sum(sections.values()),
                   nonlast_next_wait_mean_ms=mean(waits), nonlast_wait_samples=len(waits))
        row.update({f'last_rank{t.rank}_fraction': sum(1 / len(r['last']) for r in chosen if t.rank in r['last']) / len(chosen)
                    for t in traces})
        summaries.append(row)
    summaries.sort(key=lambda row: (-row['total_skew_ms_per_step'], row['exchange']))
    write_csv(out / 'skew_exchanges.csv',
              ['exchange', 'observed_steps', 'analyzed_steps', 'mean_skew_ms', 'p90_skew_ms',
               'total_skew_ms_per_step', 'section', 'section_fraction', 'nonlast_next_wait_mean_ms',
               'nonlast_wait_samples'] + [f'last_rank{t.rank}_fraction' for t in traces], summaries)
    write_csv(out / 'skew_sections.csv', ['exchange', 'rank', 'section', 'count', 'fraction'],
              (dict(exchange=k, rank=r, section=s, count=n, fraction=n / len(groups[k]))
               for (k, r, s), n in sorted(section_counts.items())))
    per_step = [sum(r['skew_ms'] for r in samples if r['step'] == s) for s in included]
    all_waits = [v for r in samples for v in r['following_waits']]
    totals = dict(ordinary_steps=len(timing.ordinary), analyzed_steps=len(included), skipped_steps=len(skipped),
                  exchanges=len(summaries), observations=len(samples),
                  total_skew_ms_per_step=mean(per_step), p90_total_skew_ms_per_step=percentile(per_step, .9),
                  nonlast_next_wait_mean_ms=mean(all_waits), nonlast_wait_samples=len(all_waits))
    write_csv(out / 'skew_totals.csv', list(totals), [totals])
    return summaries, totals, skipped


def gpu_outputs(timing, traces, clean_ms):
    rows = [dict(**row, clean_step_ms=clean_ms, clean_idle_upper_bound_ms=clean_ms - row['gpu_busy_ms'])
            for trace in traces for row in trace.gpu]
    write_csv(timing.directory / 'analysis/gpu_step.csv',
              ['rank', 'step', 'nvtx_wall_ms', 'gpu_busy_ms', 'kernel_count', 'clean_step_ms',
               'clean_idle_upper_bound_ms'], rows)
    summaries = []
    for rank in [t.rank for t in traces] + ['ALL']:
        chosen = rows if rank == 'ALL' else [r for r in rows if r['rank'] == rank]
        busy = mean(r['gpu_busy_ms'] for r in chosen)
        summaries.append(dict(rank=rank, rank_steps=len(chosen), gpu_busy_ms=busy,
                              kernel_count=mean(r['kernel_count'] for r in chosen),
                              nvtx_wall_ms=mean(r['nvtx_wall_ms'] for r in chosen),
                              clean_step_ms=clean_ms, clean_idle_upper_bound_ms=clean_ms - busy))
    write_csv(timing.directory / 'analysis/gpu_summary.csv',
              ['rank', 'rank_steps', 'gpu_busy_ms', 'kernel_count', 'nvtx_wall_ms', 'clean_step_ms',
               'clean_idle_upper_bound_ms'], summaries)
    return summaries


def analyze(args):
    timings = [load_timing(directory, role) for directory, role in zip(args.passes, ROLES)]
    clean_ms = (timings[0].average_ms + timings[3].average_ms) / 2
    noise = timings[3].average_ms - timings[0].average_ms
    fixture = args.verification_fixture or len({t.path.resolve() for t in timings}) < 4
    jobid = args.jobid or timings[0].directory.parent.name
    if not re.fullmatch(r'[A-Za-z0-9_][A-Za-z0-9_.-]*', jobid):
        raise ValueError('Invalid jobid')
    if len({t.directory for t in timings}) != 4:
        raise ValueError('Supply four distinct pass directories in p1, p2, p3, p4 order')
    traces = {}
    mpi = {}
    for timing in timings[1:3]:
        ranks = []
        for rank in range(4):
            path = timing.directory / 'traces' / f'rank{rank}.sqlite'
            print(f'READ {timing.role} rank={rank} {path}', flush=True)
            ranks.append(read_trace(path, rank, timing, timing.role == 'p3_cudampi'))
        traces[timing.role] = ranks
        mpi[timing.role] = mpi_outputs(timing, ranks)
    align, align_skipped, residuals = clock_alignment(timings[1], traces['p2_mpi'])
    skew, skew_totals, skew_skipped = skew_probe(timings[1], traces['p2_mpi'])
    gpu = gpu_outputs(timings[2], traces['p3_cudampi'], clean_ms)
    comparison = []
    for timing in timings:
        comparison.append({'pass': timing.role, 'directory': str(timing.directory), 'steps': len(timing.wall),
                           'ordinary_steps': len(timing.ordinary), 'median_ms': timing.median * 1000,
                           'threshold_ms': timing.median * 2000, 'ordinary_mean_ms': timing.average_ms,
                           'inflation': timing.average_ms / clean_ms})
    write_csv(timings[0].directory / 'analysis/pass_comparison.csv', list(comparison[0]), comparison)
    lines = [f'# Light-trace comparison: {jobid}', '']
    if fixture:
        lines += ['**VERIFICATION FIXTURE:** pass roles reuse existing full-trace inputs. '
                  'Clean roles are timing proxies. Inflation, noise, and the clean-idle calculation below '
                  'do not measure clean-run behavior in this fixture.', '']
    lines += ['Ordinary model steps: discard 1–3, then retain wall ≤ 2 × the median of steps 4 onward. '
              'Wall comes from rank-0 `Timing for main` records, with the phase-18 adaptive-dt parser. '
              'Each pass is classified independently. This timing heuristic can retain a radiation step. '
              'NVTX `solve_em_step` ordinals must match the full RSL step count on every rank.', '']
    lines += table(['Pass', 'Steps', 'Ordinary', 'Median ms', 'Cutoff ms', 'Ordinary mean ms', 'Inflation'],
                   [(r['pass'], r['steps'], r['ordinary_steps'], fmt(r['median_ms']), fmt(r['threshold_ms']),
                     fmt(r['ordinary_mean_ms']), fmt(r['inflation'])) for r in comparison]) + ['']
    lines += [f'Clean reference = mean(p1, p4) = **{clean_ms:.6f} ms**. '
              f'p4 − p1 = {noise:.6f} ms; absolute noise = {abs(noise):.6f} ms '
              f'({100 * abs(noise) / clean_ms:.3f}% of the clean reference).', '']
    for t in timings:
        lines += [f'- {t.role}: `{t.directory}`; RSL `{t.path.name}`; ordinary steps ' + ', '.join(map(str, t.ordinary)) + '.']
    lines += ['', '## p2 MPI calls', '',
              'Counts and full API durations are assigned by call start to half-open NVTX step ranges. '
              'Calls at a step boundary belong to the next step. These durations include time overlapping '
              'GPU activity; they are not the phase-18 `idle_in_mpi` budget. Zero-count rows are retained.', '']
    summary, waits, sections = mpi['p2_mpi']
    lines += table(['Rank', 'API', 'Calls/step', 'ms/step', 'Mean call µs'],
                   [(r['rank'], r['api'], fmt(r['calls_per_step'], 3), fmt(r['ms_per_step']),
                     fmt(r['mean_call_ms'] * 1000 if r['mean_call_ms'] is not None else None, 3)) for r in summary]) + ['']
    lines += ['Wait-family distributions pool individual MPI_Wait/Waitall/Waitany/Waitsome calls over ordinary '
              'steps. Percentiles use linear interpolation. The >1 ms share is weighted by duration.', '']
    lines += table(['Rank', 'Waits/step', 'Wait ms/step', 'Median µs', 'p90 µs', 'p99 µs', 'Time in waits >1 ms %'],
                   [(r['rank'], fmt(r['calls_per_step'], 3), fmt(r['ms_per_step']), fmt(r['median_ms'] * 1000, 3),
                     fmt(r['p90_ms'] * 1000, 3), fmt(r['p99_ms'] * 1000, 3), fmt(100 * r['share_time_over_1ms'], 3))
                    for r in waits]) + ['']
    lines += ['## p2 NVTX wait attribution', '',
              'Choose the innermost same-thread range enclosing the full call, excluding `solve_em_step`. '
              'Otherwise choose the same-thread range with the latest end at or before call start, also excluding '
              '`solve_em_step`, and prefix `after `. That fallback may refer to a previous step. '
              'The table averages over all four ranks and all ordinary steps; per-rank results are in `wait_sections.csv`.', '']
    grouped_sections = collections.defaultdict(lambda: [0.0, 0.0, 0])
    for row in sections:
        rec = grouped_sections[row['section']]
        rec[0] += row['ms_per_step'] / 4
        rec[1] += row['waits_per_step'] / 4
        rec[2] += row['waits']
    lines += table(['Section', 'ms/rank/step', 'Waits/rank/step', 'Mean wait µs'],
                   [(name, fmt(v[0]), fmt(v[1], 3), fmt(v[0] / v[1] * 1000, 3))
                    for name, v in sorted(grouped_sections.items(), key=lambda pair: -pair[1][0])]) + ['']
    lines += ['## p2 clock alignment', '',
              'Absolute time = integer `session utcEpochNs + event timestamp`, without floating-point epoch '
              'conversion or fitted offsets. Pair collectives by ordinal within each ordinary step, requiring '
              'equal counts and identical API-name sequences across ranks. End-time spread is an empirical '
              'alignment check: collective returns need not be simultaneous. The spread includes real MPI '
              'completion/scheduling differences and clock uncertainty, so it is not an exact clock-error estimate.', '']
    lines += table(['Rank', 'Session epoch ns', 'Source'],
                   [(t.rank, t.epoch, t.epoch_source) for t in traces['p2_mpi']]) + ['']
    lines += table(['API', 'Paired calls', 'Median end spread ms', 'p90 ms', 'Max ms', 'Unaligned median ms'],
                   [(r['api'], r['calls'], fmt(r['median_spread_ms']), fmt(r['p90_spread_ms']),
                     fmt(r['max_spread_ms']), fmt(r['unaligned_median_spread_ms'])) for r in align]) + ['']
    lines += table(['Rank', 'Median end − rank0 ms', 'p10 ms', 'p90 ms'],
                   [(r['rank'], fmt(r['median_end_minus_rank0_ms']), fmt(r['p10_end_minus_rank0_ms']),
                     fmt(r['p90_end_minus_rank0_ms'])) for r in residuals]) + ['']
    lines += [f'Collective validation skipped {len(align_skipped)} steps. '
              'Treat send skews comparable to these residual spreads cautiously; no corrective offset is applied.', '']
    if align_skipped:
        lines += table(['Step', 'Reason', 'Signatures'], [(r['step'], r['reason'], r['signatures']) for r in align_skipped]) + ['']
    lines += ['## p2 Isend ordinal skew (top 30)', '',
              'The k-th Isend in each rank’s step is exchange k. Steps with unequal Isend counts are skipped. '
              'Equal counts do not prove message/request identity across ranks. Rank-last fractions split exact '
              'ties equally; all tied last ranks are excluded from the non-last wait mean. The following wait '
              'is the first wait-family call starting at or after the Isend ends, on the same thread and within '
              'the same step. It is a temporal probe, not request-handle matching. A wait may follow multiple '
              'Isends, so these wait means are not additive.', '',
              'Total skew-ms/step for k = summed spreads for k / number of analyzed equal-count steps. '
              'Mean and p90 skew use only steps where k exists. Sections show the modal attribution across '
              'ranks/steps and its fraction; `skew_sections.csv` retains every rank/section. Summed exchange '
              'spreads can overlap in time and are not recoverable wall time.', '']
    lines += table(['k', 'Steps', 'Total skew ms/step', 'Mean skew ms', 'p90 ms', 'Last r0/r1/r2/r3 fractions',
                    'Section (fraction)', 'Non-last next wait ms'],
                   [(r['exchange'], r['observed_steps'], fmt(r['total_skew_ms_per_step']), fmt(r['mean_skew_ms']),
                     fmt(r['p90_skew_ms']), '/'.join(fmt(r[f'last_rank{k}_fraction'], 3) for k in range(4)),
                     f'{r["section"]} ({r["section_fraction"]:.3f})', fmt(r['nonlast_next_wait_mean_ms']))
                    for r in skew[:30]]) + ['']
    lines += [f'Analyzed {skew_totals["analyzed_steps"]}/{skew_totals["ordinary_steps"]} ordinary steps; '
              f'{skew_totals["exchanges"]} distinct ordinals, {skew_totals["observations"]} exchange observations. '
              f'All-ordinal total skew = **{fmt(skew_totals["total_skew_ms_per_step"])} ms/analyzed step**; '
              f'p90 step total = {fmt(skew_totals["p90_total_skew_ms_per_step"])} ms. '
              f'Pooled non-last next wait = {fmt(skew_totals["nonlast_next_wait_mean_ms"])} ms '
              f'({skew_totals["nonlast_wait_samples"]} samples).', '']
    lines += [f'Skipped {len(skew_skipped)} Isend steps; full counts are in `skew_skipped_steps.csv`.', '']
    if skew_skipped:
        lines += table(['Step', 'Reason', 'Isends r0/r1/r2/r3'],
                       [(r['step'], r['reason'], '/'.join(str(r[f'rank{k}_isends']) for k in range(4))) for r in skew_skipped]) + ['']
    lines += ['## p3 GPU busy and MPI comparison', '',
              'GPU busy is the union of all recorded CUPTI kernel, memcpy and memset intervals across streams, '
              'clipped to each ordinary NVTX step. Kernel count uses starts inside the step. '
              '**Clean idle upper bound = mean(p1,p4) ordinary step − p3 GPU busy**; values are not clamped. '
              'This requested estimate assumes traced GPU busy transfers to clean execution; profiler-induced '
              'changes to GPU durations mean it is not a proven mathematical bound.', '']
    lines += table(['Rank', 'GPU busy ms/step', 'Kernels/step', 'NVTX wall ms', 'Clean step ms', 'Clean idle upper bound ms'],
                   [(r['rank'], fmt(r['gpu_busy_ms']), fmt(r['kernel_count'], 3), fmt(r['nvtx_wall_ms']),
                     fmt(r['clean_step_ms']), fmt(r['clean_idle_upper_bound_ms'])) for r in gpu]) + ['']
    lines += table(['Rank', 'p2 MPI_Wait ms/step', 'p3 MPI_Wait ms/step', 'p2 all wait-family ms/step', 'p3 all wait-family ms/step'],
                   [(rank,
                     fmt(next((r['ms_per_step'] for r in mpi['p2_mpi'][0] if r['rank'] == rank and r['api'] == 'MPI_Wait'), 0)),
                     fmt(next((r['ms_per_step'] for r in mpi['p3_cudampi'][0] if r['rank'] == rank and r['api'] == 'MPI_Wait'), 0)),
                     fmt(mpi['p2_mpi'][1][rank]['ms_per_step']), fmt(mpi['p3_cudampi'][1][rank]['ms_per_step']))
                    for rank in range(4)]) + ['']
    lines += ['## Data notes and CSVs', '',
              '`analysis/step_wall.csv` records the selection for every pass. p1 also contains `pass_comparison.csv`. '
              'p2/p3 contain `mpi_step.csv`, `mpi_summary.csv`, `mpi_events.csv`, `wait_distribution.csv`, and '
              '`wait_sections.csv`. p2 adds clock/collective and skew CSVs; p3 adds `gpu_step.csv` and `gpu_summary.csv`. '
              'Every database is opened read-only and immutable, with SQLite temporary storage in memory.', '']
    for role, records in traces.items():
        for trace in records:
            lines += [f'- {role} rank {trace.rank}: {note}' for note in trace.notes]
    report = local_output(AUTHORIZED / 'results' / f'light_{jobid}.md')
    report.parent.mkdir(parents=True, exist_ok=True)
    report.write_text('\n'.join(lines) + '\n')
    r0wait = waits[0]
    print(f'ORDINARY steps={len(timings[1].ordinary)} rsl_mean_ms={timings[1].average_ms:.6f}')
    print(f'RANK0_WAIT ms_per_step={r0wait["ms_per_step"]:.6f} calls_per_step={r0wait["calls_per_step"]:.3f} '
          f'median_us={r0wait["median_ms"] * 1000:.3f} over_1ms_pct={r0wait["share_time_over_1ms"] * 100:.3f}')
    print(f'GPU_BUSY rank0_ms={gpu[0]["gpu_busy_ms"]:.6f} all_rank_mean_ms={gpu[-1]["gpu_busy_ms"]:.6f}')
    print(f'CLOCK_ALIGNMENT pairs={align[0]["calls"]} median_ms={align[0]["median_spread_ms"]:.6f} '
          f'p90_ms={align[0]["p90_spread_ms"]:.6f} unaligned_median_ms={align[0]["unaligned_median_spread_ms"]:.6f}')
    print(f'ANALYSIS_OK {report}')
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('passes', nargs='*', type=Path, metavar='PASS_DIR')
    parser.add_argument('--jobid', help='Report identifier; defaults to the first pass parent directory name')
    parser.add_argument('--verification-fixture', action='store_true', help='Label clean roles as full-trace proxies')
    parser.add_argument('--validate-sqlite', type=Path, help='Export validation mode (no analysis outputs)')
    parser.add_argument('--trace-set', choices=['mpi,nvtx', 'cuda,mpi,nvtx'])
    parser.add_argument('--rank', type=int, choices=range(4))
    args = parser.parse_args()
    try:
        if args.validate_sqlite:
            if args.passes or args.trace_set is None or args.rank is None:
                parser.error('--validate-sqlite requires --trace-set and --rank, without pass directories')
            validate_sqlite(args.validate_sqlite, args.trace_set, args.rank)
        else:
            if len(args.passes) != 4:
                parser.error('Supply p1_clean p2_mpi p3_cudampi p4_clean directories in that order')
            analyze(args)
    except (OSError, ValueError, sqlite3.Error) as exc:
        parser.exit(1, f'FAILED: {exc}\n')


if __name__ == '__main__':
    main()
