#!/usr/bin/env python3
"""Generate the N3 advance_w CUDA-Graph proof of concept in tree/WRFV4.8.0/dyn_em/module_small_step_em.F
from the HEAD copy.  advance_w -> advance_w_core (rhs3 becomes a dummy, final wait removed); a new
advance_w wrapper with the same interface keys, captures and replays a graph when WRF_GRAPH_ADVW=1."""
import pathlib, re, sys
p = pathlib.Path(sys.argv[1]); L = p.read_text().split('\n')
s = next(i for i, l in enumerate(L) if l.startswith('SUBROUTINE advance_w('))
e = next(i for i, l in enumerate(L) if l.startswith('END SUBROUTINE advance_w'))
assert L[e] == 'END SUBROUTINE advance_w' and L[e-1] == '!$acc wait(1)', (L[e-1], L[e])
hdr = L[s:s+15]
assert hdr[14].strip().startswith('its,ite, jts,jte, kts,kte  )'), hdr[14]
decl_start = next(i for i in range(s, e) if L[i].strip().startswith('IMPLICIT NONE'))
decl_end = next(i for i in range(decl_start, e) if L[i].strip().startswith('c3h, c4h, c3f, c4f'))
decl = L[decl_start:decl_end+1]
assert 'c1h, c2h, c1f, c2f' in decl[-2] and 'INTENT' in decl[-2], decl[-2:]
rhs_i = next(i for i in range(s, e) if L[i].strip() == 'REAL, DIMENSION( its:ite, kts:kte, jts:jte ) :: rhs3')
core = L[s:e+1]
core[0] = core[0].replace('SUBROUTINE advance_w(', 'SUBROUTINE advance_w_core(')
core[14] = core[14].replace('its,ite, jts,jte, kts,kte  )  ! tile   dims',
    'its,ite, jts,jte, kts,kte, & ! tile   dims\n                      rhs3 )                        ! persistent scratch (N3)')
assert 'rhs3 )' in core[14]
core[rhs_i - s] = '      REAL, DIMENSION( its:ite, kts:kte, jts:jte ), INTENT(INOUT) :: rhs3   ! was automatic; persistent so a CUDA Graph can replay its address'
core[-2] = '! (queue-1 wait moved to the advance_w wrapper)'
core[-1] = 'END SUBROUTINE advance_w_core'
flat = ' '.join(re.sub(r'!.*', '', l) for l in hdr).replace('SUBROUTINE advance_w(', '').replace(')', '').replace('&', ' ')
args = [a.strip() for a in flat.split(',') if a.strip()]
arrays = ['w','rw_tend','ww','w_save','u','v','mu1','mut','muave','muts','c1h','c2h','c1f','c2f','c3h','c4h','c3f','c4f',
          't_2ave','t_2','t_1','ph','ph_1','phb','ph_tend','ht','c2a','cqw','alt','alb','a','alpha','gamma',
          'dnw','fnm','fnp','rdnw','rdn','msftx','msfty']
reals = ['rdx','rdy','dts','t0','epssm','cf1','cf2','cf3']
dims = ['ids','ide','jds','jde','kds','kde','ims','ime','jms','jme','kms','kme','its','ite','jts','jte','kts','kte']
assert len(args) == 68 and set(arrays + reals + dims + ['config_flags','top_lid']) == set(args), (len(args), args)
def call_lines(extra):
    al = args + extra; out = ['        CALL advance_w_core( ' + al[0] + ', &']; chunk = []
    for a in al[1:]:
        chunk.append(a)
        if len(chunk) == 6: out.append('             ' + ', '.join(chunk) + ', &'); chunk = []
    if chunk: out.append('             ' + ', '.join(chunk) + ', &')
    out[-1] = out[-1][:-3] + ' )'
    return out
key = [f'      n = n + 1; key(n) = loc({a})' for a in arrays + ['advw_rhs3']]
key += [f'      n = n + 1; key(n) = transfer({r}, 0)' for r in reals]
key += ['      n = n + 1; key(n) = merge(1, 0, top_lid)'] + [f'      n = n + 1; key(n) = {d}' for d in dims]
key += ['      n = n + 1; key(n) = merge(1, 0, config_flags%periodic_x)',
        '      n = n + 1; key(n) = merge(1, 0, config_flags%specified)',
        '      n = n + 1; key(n) = merge(1, 0, config_flags%nested)',
        '      n = n + 1; key(n) = config_flags%phi_adv_z',
        '      n = n + 1; key(n) = config_flags%damp_opt',
        '      n = n + 1; key(n) = transfer(config_flags%dampcoef, 0)',
        '      n = n + 1; key(n) = transfer(config_flags%zdamp, 0)']
assert len(key) <= 80
wrap = hdr + [
"! Phase 18 N3 (CUDA Graphs proof of concept).  Same interface and results as before; the body is",
"! advance_w_core.  WRF_GRAPH_ADVW=1 replays the core's queue-1 kernels as one CUDA Graph.",
"! A graph bakes in every kernel argument (scalars, shapes, device addresses: HPC Compilers User's",
"! Guide 6.6), so each distinct argument set is keyed on the addresses of all arrays, all scalars,",
"! the tile dims and the config fields the core reads, and captured once; a changed key captures a",
"! new graph (8-entry round-robin cache).  rhs3 is persistent module scratch for the same reason.",
"! WRF_GRAPH_ADVW unset or 0: the core runs directly, exactly the HEAD kernels."] + decl + [
"      INTEGER(8) :: key(advw_nkey)",
"      INTEGER :: n, slot, istat",
"      CHARACTER(len=16) :: env",
"      IF ( advw_mode < 0 ) THEN",
"        advw_mode = 0",
"        CALL get_environment_variable('WRF_GRAPH_ADVW', env, status=istat)",
"        IF ( istat == 0 .and. env(1:1) == '1' ) advw_mode = 1",
"        WRITE(0,'(a,i2)') 'advance_w: WRF_GRAPH_ADVW mode =', advw_mode",
"      ENDIF",
"      IF ( allocated(advw_rhs3) ) THEN",
"        IF ( lbound(advw_rhs3,1) /= its .or. ubound(advw_rhs3,1) /= ite .or. &",
"             lbound(advw_rhs3,2) /= kts .or. ubound(advw_rhs3,2) /= kte .or. &",
"             lbound(advw_rhs3,3) /= jts .or. ubound(advw_rhs3,3) /= jte ) THEN",
"          !$acc wait(1)",
"          DO slot = 1, advw_ncache",
"            IF ( advw_used(slot) ) CALL accx_graph_delete(advw_graph(slot))",
"          ENDDO",
"          advw_used = .false.",
"          DEALLOCATE(advw_rhs3)",
"        ENDIF",
"      ENDIF",
"      IF ( .not. allocated(advw_rhs3) ) ALLOCATE(advw_rhs3(its:ite, kts:kte, jts:jte))",
"      IF ( advw_mode == 0 ) THEN"] + call_lines(['advw_rhs3']) + [
"        !$acc wait(1)",
"        RETURN",
"      ENDIF",
"      key = 0; n = 0"] + key + [
"      advw_ncall = advw_ncall + 1",
"      DO slot = 1, advw_ncache",
"        IF ( advw_used(slot) ) THEN",
"          IF ( all(advw_keys(:,slot) == key) ) EXIT",
"        ENDIF",
"      ENDDO",
"      IF ( slot <= advw_ncache ) THEN",
"        CALL accx_graph_launch(advw_graph(slot), 1_8)",
"        advw_nrep = advw_nrep + 1",
"      ELSE",
"        slot = advw_next",
"        advw_next = mod(advw_next, advw_ncache) + 1",
"        IF ( advw_used(slot) ) THEN",
"          !$acc wait(1)",
"          CALL accx_graph_delete(advw_graph(slot))",
"        ENDIF",
"        CALL accx_async_begin_capture(1_8)"] + call_lines(['advw_rhs3']) + [
"        CALL accx_async_end_capture(1_8, advw_graph(slot))",
"        advw_keys(:,slot) = key",
"        advw_used(slot) = .true.",
"        CALL accx_graph_launch(advw_graph(slot), 1_8)",
"        advw_ncap = advw_ncap + 1",
"        IF ( advw_ncap <= 16 ) WRITE(0,'(a,i3,a,i2,a,i10)') 'advance_w: graph capture', int(advw_ncap), &",
"                                    ' into slot', slot, ' at call', advw_ncall",
"      ENDIF",
"      IF ( mod(advw_ncall, 2048_8) == 0 ) WRITE(0,'(a,3i10)') 'advance_w: calls/captures/replays', &",
"                                    advw_ncall, advw_ncap, advw_nrep",
"!$acc wait(1)",
"END SUBROUTINE advance_w", ""]
L = L[:s] + wrap + core + L[e+1:]
t = '\n'.join(L)
old = '   USE module_configure\n   USE module_model_constants\n\nCONTAINS\n'
new = ('   USE module_configure\n   USE module_model_constants\n'
       '   USE openacc, ONLY : acc_graph_t, accx_async_begin_capture, accx_async_end_capture, &\n'
       '                       accx_graph_launch, accx_graph_delete\n\n'
       '! Phase 18 N3: CUDA Graph cache for advance_w (see advance_w).\n'
       '   INTEGER, PARAMETER, PRIVATE :: advw_nkey = 80, advw_ncache = 8\n'
       '   REAL, ALLOCATABLE, TARGET, SAVE, PRIVATE :: advw_rhs3(:,:,:)\n'
       '   INTEGER(8), SAVE, PRIVATE :: advw_keys(advw_nkey, advw_ncache) = 0\n'
       '   TYPE(acc_graph_t), SAVE, PRIVATE :: advw_graph(advw_ncache)\n'
       '   LOGICAL, SAVE, PRIVATE :: advw_used(advw_ncache) = .false.\n'
       '   INTEGER, SAVE, PRIVATE :: advw_mode = -1, advw_next = 1\n'
       '   INTEGER(8), SAVE, PRIVATE :: advw_ncall = 0, advw_ncap = 0, advw_nrep = 0\n\nCONTAINS\n')
assert t.count(old) == 1; t = t.replace(old, new)
p.write_text(t)
print('ok: args', len(args), 'key entries', len(key))
