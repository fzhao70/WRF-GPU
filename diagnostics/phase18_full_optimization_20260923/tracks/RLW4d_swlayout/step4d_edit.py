import sys
src, dst = sys.argv[1:]
t = open(src).read()
def rep(old, new, count=1):
    global t
    n = t.count(old); assert n == count, (old[:80], n); t = t.replace(old, new)
rep("! sp_ scratch, slot = g-point + ngptsw*(column-in-chunk - 1), g-point fastest.\n",
    "! sp_ scratch, slot = column-in-chunk + nc*(g-point - 1), COLUMN fastest (PHASE 18 R-SW 4d).\n")
# K_g: column fastest
rep("""         do icl_g = 1, nc_g
            do iw_g = 1, ngptsw
               icol_g = c0_g + icl_g - 1
               islot_g = iw_g + (icl_g - 1)*ngptsw
""", """! PHASE 18 R-SW 4d: column fastest, in both the thread order and the sg_ slot (slot = column-in-
! chunk + nc_g*(g-point - 1)). A warp now holds 32 columns of ONE g-point (one band, uniform
! branches), and K_r below reads 32 consecutive slots per g-point. Layout and thread order only.
         do iw_g = 1, ngptsw
            do icl_g = 1, nc_g
               icol_g = c0_g + icl_g - 1
               islot_g = icl_g + (iw_g - 1)*nc_g
""")
# K_r: column fastest
rep("""         do icl_g = 1, nc_g
            do jk_g = 1, nlayers+1
               icol_g = c0_g + icl_g - 1
""", """         do jk_g = 1, nlayers+1
            do icl_g = 1, nc_g
               icol_g = c0_g + icl_g - 1
""")
rep("                  islot_g = iw_g + (icl_g - 1)*ngptsw\n",
    "                  islot_g = icl_g + (iw_g - 1)*nc_g\n")
assert "(icl_g - 1)*ngptsw" not in t
open(dst, 'w').write(t); print('ok')
