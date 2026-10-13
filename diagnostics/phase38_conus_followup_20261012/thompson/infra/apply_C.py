"""phase38 change C (dead work for no_micro columns) in mp_thompson: move the early return
`if (no_micro) return` ahead of the wet-bulb refinement (compT_fr_The Newton solver) and move the
90-array process-rate zeroing loop to just after that return. Nothing between the old zeroing position and
the return reads those arrays, and no_micro columns never read them or tw_twet's refinement afterwards."""
import sys
p = sys.argv[1]
s = open(p).read().split('\n')
# zeroing loop: first '      do k = kts, kte' whose next line is '         tw_tten(islot,k) = 0.'
z0 = next(i for i in range(len(s) - 1) if s[i] == '      do k = kts, kte' and s[i + 1] == '         tw_tten(islot,k) = 0.')
z1 = next(i for i in range(z0, len(s)) if s[i] == '      enddo')
assert s[z1 - 1] == '         tw_pnb_gcb(islot,k) = 0.', s[z1 - 1]
assert s[z1 + 1] == '#if ( WRF_CHEM == 1 )'
zero = s[z0:z1 + 1]
assert len([l for l in zero if l.strip().startswith('tw_')]) == 90
r = s.index('      if (no_micro) return')
km = next(i for i in range(z1, r) if s[i] == '      if (k_melting .gt. 0) then')
assert s.count('      if (no_micro) return') == 1
new = (s[:z0]
       + ['!..phase38 C: the process-rate zeroing loop moved below the no_micro return (dead for no_micro columns).']
       + s[z1 + 1:km]
       + ['!..phase38 C: no_micro is final here; the early return moved ahead of the wet-bulb refinement',
          '!.. (compT_fr_The Newton solver) and of the rate zeroing, whose results only cloudy columns read.',
          '      if (no_micro) return', '']
       + zero + ['']
       + s[km:r]
       + ['!..phase38 C: early return moved above (before the wet-bulb refinement).']
       + s[r + 1:])
open(p, 'w').write('\n'.join(new))
print('zero loop', z0 + 1, z1 + 1, 'k_melting', km + 1, 'return', r + 1)
