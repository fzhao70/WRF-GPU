#

LN      =       ln -sf
MAKE    =       make -i -r
RM      =       rm -f


MODULES =                 		\
        module_advect_em.o   		\
        module_ieva_em.o            \
	  module_diffusion_em.o  		\
	  module_small_step_em.o 		\
        module_big_step_utilities_em.o  \
        module_em.o         		\
        module_solvedebug_em.o    	\
        module_bc_em.o                  \
        module_init_utilities.o         \
        module_wps_io_arw.o             \
	  module_damping_em.o		\
	  module_polarfft.o		\
        module_force_scm.o              \
        module_first_rk_step_part1.o    \
        module_first_rk_step_part2.o    \
        module_avgflx_em.o              \
	  module_sfs_nba.o		\
        module_convtrans_prep.o         \
	  module_sfs_driver.o		\
	  module_stoch.o			\
	  module_after_all_rk_steps.o	\
	  $(CASE_MODULE)

# possible CASE_MODULE settings
#	module_initialize_b_wave.o      \
#	module_initialize_grav2d_x.o    \
#	module_initialize_heldsuarez.o  \
#	module_initialize_hill2d_x.o    \
#	module_initialize_quarter_ss.o  \
#	module_initialize_real.o        \
#	module_initialize_lsm_x.o       \
#	module_initialize_les.o         \
#	module_initialize_squall2d_x.o  \
#	module_initialize_squall2d_y.o 

OBJS    = 		        \
	init_modules_em.o       \
	solve_em.o              \
        start_em.o              \
        shift_domain_em.o       \
        couple_or_uncouple_em.o \
        nest_init_utils.o	\
        adapt_timestep_em.o     \
        interp_domain_em.o
 

LIBTARGET    =  dyn_em
TARGETDIR    =  ./
$(LIBTARGET) :  $(MODULES) $(OBJS)
		$(AR) $(ARFLAGS) ../main/$(LIBWRFLIB) $(MODULES) $(OBJS)

include ../configure.wrf

# ---------------------------------------------------------------------------------------
# A1 experiment (2026-07-25): move automatic arrays off the MANAGED heap.
#
# Under -gpu=mem:managed every heap allocation is managed memory.  Automatic (explicit-shape
# local) arrays are heap-allocated by default (-Mnostack_arrays), so an array like `hat` in
# cal_deform_and_div is managed, and the `!$acc data create( hat, hatavg, tmp1, mm )` that
# already wraps the routine is a no-op: the runtime sees a managed pointer, calls it present,
# and the array migrates on demand instead of living on the device.
#
# Measured on nsysprof/nophys_400_rank0.sqlite (400^3, 4xV100, physics off, 16-step steady
# window): 769 of 1964 GPU page faults/step (39.2%) land on pages the host memsets via
# __c_mset16_avx, and 674.6/step of those are paid by cal_deform_and_div_141_gpu -- the kernel
# whose only output is `hat`.
#
# -Mstack_arrays puts those automatics on the stack, which is NOT managed, so the existing
# `acc data create` clauses become real device allocations with no host page involvement.
# Requires `ulimit -s unlimited` (the automatics here are ~16.5 MB each at 400^3 on 4 ranks).
#
# Enable with:  export WRF_STACK_ARRAYS=1   before ./compile
#
# *** FALSIFIED -- DO NOT TURN THIS ON.  Measured, job 5324743, 400^3 4xV100 physics off,
# *** same node, same job, A/B against the identical baseline:
# ***
# ***                        s/step    A kernel   B gaps    C halo MPI   D memops   GPU faults
# ***   baseline            0.20989    146.0 ms   113.4 ms   179.7 ms     11.4 ms    1982/step
# ***   -Mstack_arrays      0.62813    145.2 ms   902.4 ms   134.6 ms    136.7 ms    1523/step
# ***
# *** 3.0x SLOWER.  Both halves of the hypothesis failed:
# ***  (a) faults did NOT go away -- only -23%.  __c_mset16_avx stayed at 35.6% of GPU faults;
# ***      it merely moved from cal_deform_and_div_141_gpu (647/step) to advect_scalar_pd_6681_gpu
# ***      (530/step).  The ~16.5 MB host memset is of a HEAP BLOCK that is recycled among many
# ***      routines' automatics, so taking two files' automatics off the heap just handed that
# ***      block to the next consumer.  The residual is a whole-heap property, not per-routine.
# ***  (b) making `acc data create` real costs a device alloc/free per call: bucket B 113 -> 902 ms
# ***      (8x) and bucket D 11.4 -> 136.7 ms (12x).  The migration was far cheaper.
# ***
# *** Gates also failed: kessler U/V/W rel 7.28e-2 vs tol 5e-2.  dry1step was exactly
# *** bit-identical on U,V,W,T,PH,MU,P.  Do NOT read that as "the gate failure was benign":
# *** a plain baseline rebuild (job 5324840) reaches kessler at 1.688e-2, the recorded value for
# *** the unmodified full port, from the SAME dry1step signature.  So -Mstack_arrays introduced a
# *** real difference invisible in the 1-step history fields -- most likely in a non-history field
# *** such as TKE (the tke_dissip failure mode).  The 3x slowdown rules the flag out either way.
# ---------------------------------------------------------------------------------------
ifeq ($(WRF_STACK_ARRAYS),1)
module_diffusion_em.o module_big_step_utilities_em.o: FCOPTIM += -Mstack_arrays
endif

# H100 register caps (REGCAP_* from the WRF_GPU_ARCH switch in configure.wrf; empty on every other
# target, so no override exists there).  'private' keeps the cap off prerequisites built on the way.
# Measured on 1 H100 (em_les 500x500x60, 45-step nsys; regs before->after, kernel ms before->after):
#   small_step 64:  advance_w 90->64 regs (108 B spill) 436->378 ms, advance_mu_t 80->64 226->181,
#                   advance_uv 80->59 217->183, calc_coef_w 133->64 (268 B spill) 160->99.  Step -2.1%.
#   advect 64:      advect_scalar 76->64 282->235 ms, advect_w 86->64 69->54.  Step -0.8%.
#                   56 was within run-to-run spread of 64 and spills more; not taken.
#   big_step 128:   horizontal_pressure_gradient 145->128 regs, 0 spill, 140->92 ms.  Step -0.7%.
ifneq ($(REGCAP_SMALL_STEP),)
module_small_step_em.o: private FCOPTIM := $(patsubst $(GPU_TARGET),$(GPU_TARGET)$(REGCAP_SMALL_STEP),$(FCOPTIM))
endif
ifneq ($(REGCAP_ADVECT),)
module_advect_em.o: private FCOPTIM := $(patsubst $(GPU_TARGET),$(GPU_TARGET)$(REGCAP_ADVECT),$(FCOPTIM))
endif
ifneq ($(REGCAP_BIG_STEP),)
module_big_step_utilities_em.o: private FCOPTIM := $(patsubst $(GPU_TARGET),$(GPU_TARGET)$(REGCAP_BIG_STEP),$(FCOPTIM))
endif

cio.o :
	$(CC) -c $(CFLAGS) cio.c

# phase 60: CFBM modules used directly under -DWRF_CFBM (objects built first by the top-level 'cfbm' target).
ifneq ($(findstring -DWRF_CFBM,$(ENVCOMPDEFS)),)
start_em.o : ../phys/fire_behavior/driver/initialize_mod.o
module_first_rk_step_part1.o : ../phys/fire_behavior/driver/advance_mod.o ../phys/fire_behavior/io/wrf_mod.o \
                               ../phys/fire_behavior/share/interp_mod.o ../phys/fire_behavior/io/coupling_mod.o \
                               ../phys/fire_behavior/io/fire_output_d_mod.o
endif

clean:
	@ echo 'use the clean script'

# DEPENDENCIES : only dependencies after this line (don't remove the word DEPENDENCIES)

include depend.dyn_em

# DO NOT DELETE
