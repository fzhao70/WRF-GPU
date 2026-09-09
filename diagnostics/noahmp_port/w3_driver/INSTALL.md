W3 is a source staging delivery. Nothing in this directory has been installed or compiled.
A human must review the sources and the carrier before applying anything to `phys/noahmp`.
That directory has no Git recovery. The commands below compose a proposed source overlay in a
new scratch directory; they do not install it.

The destination root in this table is `phys/noahmp/`:

| Input | Destination | Treatment |
|---|---|---|
| `w3_driver/NoahmpGpuDriverMod.F90` | `drivers/wrf/NoahmpGpuDriverMod.F90` | New file defining `NoahmpGpuCapabilityMod`, `NoahmpGpuParameterPackMod`, and `NoahmpGpuDriverMod`. |
| `w3_driver/NoahmpDriverMainMod.F90` | `drivers/wrf/NoahmpDriverMainMod.F90` | Replace the dispatcher with the reviewed staging bytes, including CRLF in the pristine upstream regions. |
| `soa_c10/s9gpu_tree/phys/noahmp/src/Gpu*.F90` | `src/`, same basenames | Copy verbatim. |
| `soa_c10/s9gpu_tree/phys/noahmp/utility/Gpu*.F90` | `utility/`, same basenames | Copy verbatim. |
| `soa_c10/s9gpu_tree/phys/noahmp/drivers/hrldas/Gpu*.F90` | `drivers/wrf/`, same basenames | These files already carry the WRF transfer content. Rehome their paths. See the single wrapper exception below. |
| `soa_c10/c0b_project_gpu/generated/c4_parameters/NoahmpC4ParameterTypeMod.F90` | `drivers/wrf/GpuC4ParameterTypeMod.F90` | Copy verbatim, retaining module name `NoahmpC4ParameterTypeMod`; this is the one GPU-internal nominal payload type required by the four generated input-transfer modules. It is never passed to upstream physics. |

Here `soa_c10` means `diagnostics/noahmp_standalone/soa_c10`. Exactly **159** `Gpu*.F90`
files are selected from S9GPU. Of those, **158 remain byte-identical**. The remaining file,
`drivers/hrldas/GpuDriverMainMod.F90`, is an obsolete harness entry containing imports of
`StandaloneCapabilityMod` and `StandaloneC4ParameterPackMod`; it is not the C6 launch driver.
Installing it unchanged would violate the WRF namespace contract. At its new
`drivers/wrf/GpuDriverMainMod.F90` destination, replace its entire wrapper with this reviewed
compatibility module, which exposes only the new WRF entry:

```fortran
module NoahmpGpuDriverMainMod
  use NoahmpGpuDriverMod, only : NoahmpGpuRun
  implicit none
  private
  public :: NoahmpGpuRun
end module NoahmpGpuDriverMainMod
```

No original generated physics routine is changed by this wrapper replacement. No WRF caller
uses the obsolete module; the dispatcher uses `NoahmpGpuDriverMod` directly. Its replacement
also avoids linking unused wrappers that terminate on unsupported inputs. Do not copy any
`Standalone*` module, `C6I.F90`, `C6D.F90`, fixture, timing program, or second IO type into WRF.
`Machine`, `ConstantDefineMod`, and `NoahmpIOVarType` continue to come from canonical upstream.
The payload module above is an internal GPU dependency, not a second IO boundary.

The carrier application order is **pinned upstream → existing profiler carrier → W3 port carrier**,
using `patches/noahmp_gpu_port/build_port_carrier.py` and the hash-guarded
`patches/noahmp_gpu_port/prepare_noahmp_gpu_sources.sh` workflow. The dispatcher explicitly uses
pristine upstream commit `5da0b241e48ecfd9a2a1bd667ed554765856d589` as its retained-loop baseline.
It replaces the profiled driver, so the driver-level profiler instrumentation is removed by this
port patch. Other profiler-carrier files remain at their profiled baseline. W5/W7 must align
profiling settings before making any pre-port binary-identity claim.

A concrete carrier composition recipe follows. It emits 162 proposed source paths: the 159
projected GPU sources, the two authored sources, and the immutable payload definition. It
records original S9GPU and staging hashes separately from the carrier's upstream input hashes.
The carrier builder supplies and verifies the upstream-plus-profiler pre-state; unchanged
upstream sources need not be included in this overlay.

```bash
TASK_W3_REPO=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0
TASK_W3_SCRATCH=$(mktemp -d /glade/derecho/scratch/fzhao/tmp/w3-carrier-review.XXXXXX)
python3 - "$TASK_W3_REPO" "$TASK_W3_SCRATCH" <<'PY'
from pathlib import Path
import hashlib, json, sys
repo, work = (Path(x).resolve() for x in sys.argv[1:])
upstream = repo/'diagnostics/noahmp_port/upstream/noahmp'
stage = repo/'diagnostics/noahmp_port/w3_driver'
base = repo/'diagnostics/noahmp_standalone/soa_c10'
gpu = base/'s9gpu_tree/phys/noahmp'
proposed = work/'proposed/phys/noahmp'
assert not proposed.exists(), 'use a fresh scratch destination'
files = sorted(gpu.rglob('Gpu*.F90'))
assert len(files) == 159
sha = lambda b: hashlib.sha256(b).hexdigest()
origins = []
def emit(relative, data, source, rule):
    dest = proposed/relative
    assert not dest.exists(), f'duplicate destination: {relative}'
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(data)
    origins.append(dict(path=str(relative), origin=str(source.relative_to(repo)),
                        origin_sha256=sha(source.read_bytes()), output_sha256=sha(data), rule=rule))
for source in files:
    relative = str(source.relative_to(gpu)).replace('drivers/hrldas/', 'drivers/wrf/')
    data = source.read_bytes()
    rule = 'byte-identical; driver directory rehomed when applicable'
    if source.name == 'GpuDriverMainMod.F90':
        assert sha(data) == '1445b29ee57308add9874cb146c6d2639c1d082500f31fdf0ab9edb3beccaf0a'
        data = (b'module NoahmpGpuDriverMainMod\n'
                b'  use NoahmpGpuDriverMod, only : NoahmpGpuRun\n'
                b'  implicit none\n  private\n  public :: NoahmpGpuRun\n'
                b'end module NoahmpGpuDriverMainMod\n')
        rule = 'replace obsolete harness wrapper with reviewed WRF entry re-export'
    emit(relative, data, source, rule)
for name in ['NoahmpGpuDriverMod.F90', 'NoahmpDriverMainMod.F90']:
    source = stage/name
    emit('drivers/wrf/'+name, source.read_bytes(), source, 'W3 authored staging bytes')
source = base/'c0b_project_gpu/generated/c4_parameters/NoahmpC4ParameterTypeMod.F90'
assert sha(source.read_bytes()) == 'e94f8ed1bed1dc9370252c9ff9c37836edcf63494653caa67d7202f08d8a792c'
emit('drivers/wrf/GpuC4ParameterTypeMod.F90', source.read_bytes(), source, 'byte-identical GPU payload definition')
rows = ['path\tinput_sha256\toutput_sha256']
for source in sorted(proposed.rglob('*.F90')):
    relative = source.relative_to(proposed)
    before = upstream/relative
    rows.append(str(relative)+'\t'+(sha(before.read_bytes()) if before.is_file() else 'NEW')+'\t'+sha(source.read_bytes()))
assert len(rows)-1 == 162
(work/'composition.tsv').write_text('\n'.join(rows)+'\n')
(work/'origins.json').write_text(json.dumps(origins, indent=2)+'\n')
print('W3_CARRIER_PROPOSED_FILES=162')
print('W3_CARRIER_SCRATCH='+str(work))
PY
TMPDIR="$TASK_W3_SCRATCH" python3 "$TASK_W3_REPO/patches/noahmp_gpu_port/build_port_carrier.py" \
  "$TASK_W3_SCRATCH/proposed" \
  "$TASK_W3_REPO/diagnostics/noahmp_port/upstream/noahmp" \
  --input-manifest "$TASK_W3_SCRATCH/composition.tsv" \
  --output-dir "$TASK_W3_SCRATCH/carrier" \
  --repo-root "$TASK_W3_REPO"
```

Review the generated `noahmp_gpu_port.patch`, `source_manifest.tsv`, `origins.json`, and the
builder's independent scratch replay before promoting the carrier under `patches/` in a later
authorized task. Run the preparation script against a scratch reconstruction first. Only the
human installation step may target the live tree; no W3 command targets it. Preserve existing
live files outside the source paths approved by the carrier hash guards. Do not use recursive
replacement, deletion, wildcard compilation, or archive order to select between the two flavors.

W5 build dependency order:

1. Canonical WRF host services (`module_configure`, `module_ra_gfdleta`) and canonical upstream
   `Machine`, `ConstantDefineMod`, `NoahmpIOVarType`, plus the complete existing upstream physics.
2. `drivers/wrf/GpuC4ParameterTypeMod.F90` before every generated parameter consumer.
3. Generated GPU variable types and status, SoA types before SoA allocation modules, then the
   reachable generated physics/initialization/input/output-transfer modules in dependency order.
   Carry all 159 source paths; derive the compiled dependency closure rather than compiling
   unused specialized-out modules by wildcard.
4. `drivers/wrf/NoahmpGpuDriverMod.F90` (three modules in source order). Its pack module depends
   on the separately compiled payload type, avoiding a module dependency cycle.
5. `drivers/wrf/NoahmpDriverMainMod.F90`, then canonical `NoahmpWRFmainMod` with its unchanged
   call interface. The compatibility `GpuDriverMainMod.F90` can compile after the new driver if
   retained on the object list; it is not needed by this call graph.

Keep distinct object basenames and compile a single canonical IO module. Retain the production
managed-memory flags. No Makefile, warning gate, compiler workaround, link, carrier application,
or runtime gate is claimed by this installation document; W5 owns those checks.
