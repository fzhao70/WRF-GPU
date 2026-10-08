# NTK_port audit: t2_batch for New Tiedtke (cu_physics=16) and the host statements on its data

Line numbers: this track's tree (`tree/WRFV4.8.0`). Base = phase 27 TK_C sources, where Tiedtke (6) and KF-Eta (1) were
audited and enabled (`../../../phase27_tiedtke_20261007/tracks/TK_F1F3/AUDIT.md`; that audit's section 2 table of the
batched call tree is reused here). Question (phase 23 rule): inside the t2_batch regions, does any host statement read or
write managed data that a queue-1 kernel launched earlier in the batch may still be using?

## 1. What cu_physics=16 adds to the batched call tree (relative to the audited cu_physics=6 tree)

Search: every `cu_physics` reference in dyn_em/, share/, frame/ (list of TK_F1F3 AUDIT section 4, re-run on this tree:
same hits) and every RTHFTEN reference (`grep -n -i rthften dyn_em/*.F phys/module_cumulus_driver.F phys/module_physics_addtendc.F`).

| file:line | statement | batched? | cu=16 | verdict |
|---|---|---|---|---|
| module_em.F:633-645 | `IF (cu_physics == GD/GF/G3/NTIEDTKE) CALL set_tend(RTHFTEN, t_tend, msfty)` (rk_tendency) | yes (RK stage batch) | taken, once per RK stage | **clean**: `set_tend` (module_big_step_utilities_em.F:6196-6238) is `!$acc parallel loop collapse(3) async(1)` + unconditional `!$acc wait(1)`; `t_tend` is produced by the queue-1 advection kernels (advect_scalar, module_em.F:604) of the same rk_tendency call; no host statement |
| module_em.F:1361-1371 | `set_tend(RQVFTEN, advect_tend, msfty)` (NTiedtke is in this list) | yes | taken | same device kernel, already audited for 6/1 (TK_F1F3) |
| solve_em.F:957 / 3832 | grid%rthften passed to rk_tendency / phy_prep_part2 | argument only | - | - |

No other statement in the batched regions depends on cu_physics=16 (module_physics_addtendc.F:1583 `CASE (TIEDTKESCHEME,
NTIEDTKESCHEME)` is phy_cu_ten, called from update_phy_ten in first_rk_step_part2: unbatched, device add_a2a/add_a2c,
same path as Tiedtke). **Verdict: clean; NTIEDTKESCHEME removed from the t2_batch exclusion (solve_em.F:632-635).**
GD/G3/GF/MSKF keep their exclusion (not audited).

## 2. Readers/writers of RTHFTEN/RQVFTEN outside the batches (all now device code for cu=16)

| file:line | statement | where | before | after (this track) |
|---|---|---|---|---|
| module_cumulus_driver.F:878-900 | `RTHFTEN=(RTHFTEN+RTHRATEN+RTHBLTEN)*pi; RQVFTEN=RQVFTEN+RQVBLTEN` (G3, NTiedtke) | first_rk_step_part1 (unbatched) | host | `!$acc parallel loop gang vector collapse(3)` (synchronous, same form as the phase 27 akpbl loop); a sum times pi: no contraction possible |
| module_big_step_utilities_em.F:5681-5710 | RTHFTEN decoupling `/(c1*MUT+c2)` + use_theta_m loop (th_phy, rthften) (GD/GF/G3/NTiedtke) | phy_prep_part2, after the RK-stage drain | host | two `!$acc parallel loop collapse(3) async(1)` + one `!$acc wait(1)`, same form as the RQVFTEN loop just above (TK_F1F3 F1) |
| module_cumulus_driver.F:779-795, 1641-1652 | tmppratec = pratec / pratec = tmppratec | cumulus driver | host for cu/=6 | device loops for cu=6 and 16 (phase 27 F2 form) |

FMA check for the use_theta_m loop (the only statements with a multiply feeding an add): host object of the base
(`-gopt` recompile of module_big_step_utilities_em.f90 with the production flags, `objdump -dl`): line 5520 (th_phy)
is `vfmadd132ps/ss` (1 + (R_v/R_d)*qv contracted), line 5521 (rthften) is `vmul` (R_v/R_d * th_phy) then
`vfnmadd213` (rthften - that*rqvften) then `vmul`. The device kernel contracts the same way (`nvdisasm -g` of
the build object, kernel `phy_prep_part2_5519_gpu`): line 5523 one `FFMA` (1 + c*qv) + `FADD` + IEEE division; line 5524
two `FMUL` + one `FFMA` (rthften - (c*th_phy)*rqvften) + division; the RTHFTEN line one `FFMA` (c1*MUT+c2) + division.
Confirmed on the gates: cu=16 dry ocean/coast (use_theta_m=1) byte identical to base (7765521/7765522 vs 7763481/7763482).
