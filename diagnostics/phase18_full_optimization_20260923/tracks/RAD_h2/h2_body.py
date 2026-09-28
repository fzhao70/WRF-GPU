#!/usr/bin/env python3
"""Candidate H2 for the SW solver body (spcvmc_sw_gpt): fused ONLY where the RAD_oracle v2 run
(job 7619323) shows first-order identity with N16, original N16 code everywhere else.

v2 result (5 km, 25 h, 1128 call-ranks): bit-identical in every call for the clear-sky reftra
outputs (zrefc/zrefdc/ztrac/ztradc), the direct beams (zdbt/zdbtc/ztdbt/ztdbtc + nodel), the
clear-sky vrtqdr outputs (zrupc/zrupdc/zcu/zcd); differing only in the TOTAL-sky reftra/combine
outputs (zref/zrefd/ztra/ztrad) and what vrtqdr derives from them.

H2 = [fused loop: flags, clear optics, nodel direct beams, delta scaling, clear reftra per layer
      (rad3 code), storing sg_ztauc/zomcc/zgcc/lrtchkcld as the N16 loops 1-2 do]
     + N16 loop 3 (total-sky optics), N16 total-sky reftra_sw call, N16 loop 4 (combine + direct
       beams), all verbatim
     + vrtqdr_sw_f for both skies (rad3).
build_h2(orig_routine_text, rad3_routine_text) -> H2 routine text (same name/interface as rad3)."""

def build_h2(orig, rad3):
    o = orig.split("\n")
    def idx(lines, pat, start=0):
        for i in range(start, len(lines)):
            if pat in lines[i]:
                return i
        raise SystemExit(f"pattern not found: {pat}")
    # original pieces
    i_l3 = idx(o, "! Total sky optical parameters (cloud properties already delta-scaled)")
    i_clr = idx(o, "! Clear sky reflectivities", i_l3)
    i_tot = idx(o, "! Total sky reflectivities", i_clr)
    i_l4 = idx(o, "            do jk=1,klev", i_tot)
    i_vq = idx(o, "! Vertical quadrature for clear-sky fluxes", i_l4)
    loop3 = "\n".join(o[i_l3:i_clr])
    tot_reftra = "\n".join(o[i_tot:i_l4])
    loop4 = "\n".join(o[i_l4:i_vq])
    # rad3 pieces
    r = rad3.split("\n")
    j_head_end = idx(r, "      repclc = 1.e-12_rb")
    j_loop = idx(r, "            do jk=1,klev", j_head_end)
    j_l3 = idx(r, "! (original loop 3) total sky optical parameters", j_loop)
    j_reftra = idx(r, "! (original reftra_sw calls) clear sky for every layer", j_l3)
    j_l4 = idx(r, "! (original loop 4) combine clear and cloudy", j_reftra)
    j_vq = idx(r, "! Vertical quadrature for clear-sky fluxes", j_l4)
    head = "\n".join(r[:j_loop])
    loop12 = "\n".join(r[j_loop:j_l3])
    clear = """! (H2) clear-sky reftra for this layer (rad3), stored as N16's clear reftra_sw call does
               call reftra_sw_lay(.true., gcc, prmu0, tauc, omcc, refc, refdc, trac, tradc)
               sg_zrefc(islot,jk) = refc
               sg_zrefdc(islot,jk) = refdc
               sg_ztrac(islot,jk) = trac
               sg_ztradc(islot,jk) = tradc
! (H2) what N16's loop 3 and loop 4 read back from the pool
               sg_ztauc(islot,jk) = tauc
               sg_zomcc(islot,jk) = omcc
               sg_zgcc(islot,jk) = gcc
               sg_lrtchkcld(islot,jk) = lcld
            enddo
"""
    tail = "\n".join(r[j_vq:])
    body = head + "\n" + loop12 + "\n" + clear + "\n! (H2) N16 code from here to vrtqdr, verbatim\n" + \
           loop3 + "\n" + tot_reftra + "\n" + loop4 + "\n" + tail
    return body
