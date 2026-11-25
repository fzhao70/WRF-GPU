module NoahmpC4ParameterTypeMod
  use, intrinsic :: iso_fortran_env, only : int32
  use Machine, only : kind_noahmp
  implicit none
  private

  integer, parameter, public :: NOAHMP_C4_PARAMETER_FIELDS = 125
  integer, parameter, public :: NOAHMP_C4_PARAMETER_ELEMENTS = 2457
  integer, parameter, public :: NOAHMP_C4_PARAMETER_REAL_ELEMENTS = 2449
  integer, parameter, public :: NOAHMP_C4_PARAMETER_INTEGER_ELEMENTS = 8
  integer, parameter, public :: NOAHMP_C4_VEGETATION = 27
  integer, parameter, public :: NOAHMP_C4_SOIL = 19
  integer, parameter, public :: NOAHMP_C4_SLOPE = 9
  integer, parameter, public :: NOAHMP_C4_SOIL_COLOR = 8
  integer, parameter, public :: NOAHMP_C4_MONTH = 12
  integer, parameter, public :: NOAHMP_C4_RADIATION = 2

  type, public :: noahmp_c4_parameter_payload_type
    real(kind=kind_noahmp) :: akc_table(1:27)
    real(kind=kind_noahmp) :: ako_table(1:27)
    real(kind=kind_noahmp) :: albdry_table(1:8,1:2)
    real(kind=kind_noahmp) :: alblak_table(1:2)
    real(kind=kind_noahmp) :: albsat_table(1:8,1:2)
    real(kind=kind_noahmp) :: arm_table(1:27)
    real(kind=kind_noahmp) :: avcmx_table(1:27)
    real(kind=kind_noahmp) :: betads_table
    real(kind=kind_noahmp) :: betais_table
    real(kind=kind_noahmp) :: bexp_table(1:19)
    real(kind=kind_noahmp) :: bf_table(1:27)
    real(kind=kind_noahmp) :: bp_table(1:27)
    real(kind=kind_noahmp) :: c3_snowcompact_table
    real(kind=kind_noahmp) :: c3psn_table(1:27)
    real(kind=kind_noahmp) :: c4_snowcompact_table
    real(kind=kind_noahmp) :: c5_snowcompact_table
    real(kind=kind_noahmp) :: cbiom_table(1:27)
    real(kind=kind_noahmp) :: ch2op_table(1:27)
    real(kind=kind_noahmp) :: class_alb_new_table
    real(kind=kind_noahmp) :: class_alb_ref_table
    real(kind=kind_noahmp) :: class_sno_age_table
    real(kind=kind_noahmp) :: co2_table
    real(kind=kind_noahmp) :: csoil_table
    real(kind=kind_noahmp) :: cwpvt_table(1:27)
    real(kind=kind_noahmp) :: czil_table
    real(kind=kind_noahmp) :: den_table(1:27)
    real(kind=kind_noahmp) :: dilefc_table(1:27)
    real(kind=kind_noahmp) :: dilefw_table(1:27)
    real(kind=kind_noahmp) :: dksat_table(1:19)
    real(kind=kind_noahmp) :: dleaf_table(1:27)
    real(kind=kind_noahmp) :: dm_snowcompact_table
    real(kind=kind_noahmp) :: dwsat_table(1:19)
    integer :: eblforest_table
    real(kind=kind_noahmp) :: eg_table(1:2)
    real(kind=kind_noahmp) :: eice_table
    real(kind=kind_noahmp) :: eta0_snowcompact_table
    real(kind=kind_noahmp) :: folnmx_table(1:27)
    real(kind=kind_noahmp) :: fragr_table(1:27)
    real(kind=kind_noahmp) :: frzk_table
    real(kind=kind_noahmp) :: hvb_table(1:27)
    real(kind=kind_noahmp) :: hvt_table(1:27)
    real(kind=kind_noahmp) :: irr_frac_table
    integer :: isbarren_table
    integer :: iscrop_table
    integer :: isice_table
    integer :: iswater_table
    real(kind=kind_noahmp) :: kc25_table(1:27)
    real(kind=kind_noahmp) :: ko25_table(1:27)
    real(kind=kind_noahmp) :: laim_table(1:27,1:12)
    real(kind=kind_noahmp) :: laimin_table(1:27)
    real(kind=kind_noahmp) :: ltovrc_table(1:27)
    real(kind=kind_noahmp) :: mfsno_table(1:27)
    real(kind=kind_noahmp) :: mp_table(1:27)
    real(kind=kind_noahmp) :: mrp_table(1:27)
    real(kind=kind_noahmp) :: nroot_table(1:27)
    real(kind=kind_noahmp) :: o2_table
    real(kind=kind_noahmp) :: omegas_table(1:2)
    real(kind=kind_noahmp) :: psisat_table(1:19)
    real(kind=kind_noahmp) :: psiwlt_table
    real(kind=kind_noahmp) :: qe25_table(1:27)
    real(kind=kind_noahmp) :: quartz_table(1:19)
    real(kind=kind_noahmp) :: rc_table(1:27)
    real(kind=kind_noahmp) :: refdk_table
    real(kind=kind_noahmp) :: refkdt_table
    real(kind=kind_noahmp) :: rhol_table(1:27,1:2)
    real(kind=kind_noahmp) :: rhos_table(1:27,1:2)
    real(kind=kind_noahmp) :: rmf25_table(1:27)
    real(kind=kind_noahmp) :: rmr25_table(1:27)
    real(kind=kind_noahmp) :: rms25_table(1:27)
    real(kind=kind_noahmp) :: rsurf_exp_table
    real(kind=kind_noahmp) :: rsurf_snow_table
    real(kind=kind_noahmp) :: rswoodc_table(1:27)
    real(kind=kind_noahmp) :: rtovrc_table(1:27)
    real(kind=kind_noahmp) :: saim_table(1:27,1:12)
    real(kind=kind_noahmp) :: scffac_table(1:27)
    real(kind=kind_noahmp) :: sla_table(1:27)
    real(kind=kind_noahmp) :: slope_table(1:9)
    real(kind=kind_noahmp) :: smcmax_table(1:19)
    real(kind=kind_noahmp) :: smcref_table(1:19)
    real(kind=kind_noahmp) :: smcwlt_table(1:19)
    real(kind=kind_noahmp) :: snliqmaxfrac_table
    real(kind=kind_noahmp) :: snow_emis_table
    real(kind=kind_noahmp) :: snow_ret_fac_table
    real(kind=kind_noahmp) :: snowcompact_p1_ar24_table
    real(kind=kind_noahmp) :: snowcompact_p2_ar24_table
    real(kind=kind_noahmp) :: snowcompact_p3_ar24_table
    real(kind=kind_noahmp) :: snowcompact_up_ar24_table
    real(kind=kind_noahmp) :: snowcompactb_ar24_table
    real(kind=kind_noahmp) :: snowcompactm_ar24_table
    real(kind=kind_noahmp) :: snowden_max_table
    real(kind=kind_noahmp) :: ssi_table
    real(kind=kind_noahmp) :: swemaxgla_table
    real(kind=kind_noahmp) :: swemx_table
    real(kind=kind_noahmp) :: taul_table(1:27,1:2)
    real(kind=kind_noahmp) :: taus_table(1:27,1:2)
    real(kind=kind_noahmp) :: tdlef_table(1:27)
    real(kind=kind_noahmp) :: tmin_table(1:27)
    real(kind=kind_noahmp) :: vcmx25_table(1:27)
    real(kind=kind_noahmp) :: wdpool_table(1:27)
    real(kind=kind_noahmp) :: wrrat_table(1:27)
    real(kind=kind_noahmp) :: wslmax_table
    real(kind=kind_noahmp) :: wstrc_table(1:27)
    real(kind=kind_noahmp) :: xl_table(1:27)
    real(kind=kind_noahmp) :: xsamin_table(1:27)
    real(kind=kind_noahmp) :: z0lake_table
    real(kind=kind_noahmp) :: z0mvt_table(1:27)
    real(kind=kind_noahmp) :: z0sno_table
    real(kind=kind_noahmp) :: z0soil_table
    real(kind=kind_noahmp) :: zbot_table
    integer :: drain_layer_opt_table
    real(kind=kind_noahmp) :: timean_table
    real(kind=kind_noahmp) :: fsatmx_table
    real(kind=kind_noahmp) :: rous_table
    real(kind=kind_noahmp) :: cmic_table
    real(kind=kind_noahmp) :: bvic_table(1:19)
    real(kind=kind_noahmp) :: axaj_table(1:19)
    real(kind=kind_noahmp) :: bxaj_table(1:19)
    real(kind=kind_noahmp) :: xxaj_table(1:19)
    real(kind=kind_noahmp) :: bbvic_table(1:19)
    real(kind=kind_noahmp) :: gdvic_table(1:19)
    real(kind=kind_noahmp) :: bdvic_table(1:19)
    real(kind=kind_noahmp) :: klat_fac_table(1:19)
    integer :: isurban_table
    integer :: urbtype_beg
    real(kind=kind_noahmp) :: albice_table(1:2)
  end type noahmp_c4_parameter_payload_type

  public :: NoahmpC4PayloadEqual
  public :: NoahmpC4PayloadChecksum
  public :: NoahmpC4PayloadMutationSelfTest

contains

  pure elemental real(kind=kind_noahmp) function NoahmpC4FlipReal(value)
    real(kind=kind_noahmp), intent(in) :: value
    integer(int32) :: bits
    bits = transfer(value, bits)
    bits = ieor(bits, 1_int32)
    NoahmpC4FlipReal = transfer(bits, NoahmpC4FlipReal)
  end function NoahmpC4FlipReal

  pure logical function NoahmpC4PayloadEqual(left, right)
    type(noahmp_c4_parameter_payload_type), intent(in) :: left, right
    NoahmpC4PayloadEqual = .false.
    if (any(transfer(left%akc_table, 0_int32, 27) /= &
            transfer(right%akc_table, 0_int32, 27))) return
    if (any(transfer(left%ako_table, 0_int32, 27) /= &
            transfer(right%ako_table, 0_int32, 27))) return
    if (any(transfer(left%albdry_table, 0_int32, 16) /= &
            transfer(right%albdry_table, 0_int32, 16))) return
    if (any(transfer(left%alblak_table, 0_int32, 2) /= &
            transfer(right%alblak_table, 0_int32, 2))) return
    if (any(transfer(left%albsat_table, 0_int32, 16) /= &
            transfer(right%albsat_table, 0_int32, 16))) return
    if (any(transfer(left%arm_table, 0_int32, 27) /= &
            transfer(right%arm_table, 0_int32, 27))) return
    if (any(transfer(left%avcmx_table, 0_int32, 27) /= &
            transfer(right%avcmx_table, 0_int32, 27))) return
    if (any(transfer(left%betads_table, 0_int32, 1) /= &
            transfer(right%betads_table, 0_int32, 1))) return
    if (any(transfer(left%betais_table, 0_int32, 1) /= &
            transfer(right%betais_table, 0_int32, 1))) return
    if (any(transfer(left%bexp_table, 0_int32, 19) /= &
            transfer(right%bexp_table, 0_int32, 19))) return
    if (any(transfer(left%bf_table, 0_int32, 27) /= &
            transfer(right%bf_table, 0_int32, 27))) return
    if (any(transfer(left%bp_table, 0_int32, 27) /= &
            transfer(right%bp_table, 0_int32, 27))) return
    if (any(transfer(left%c3_snowcompact_table, 0_int32, 1) /= &
            transfer(right%c3_snowcompact_table, 0_int32, 1))) return
    if (any(transfer(left%c3psn_table, 0_int32, 27) /= &
            transfer(right%c3psn_table, 0_int32, 27))) return
    if (any(transfer(left%c4_snowcompact_table, 0_int32, 1) /= &
            transfer(right%c4_snowcompact_table, 0_int32, 1))) return
    if (any(transfer(left%c5_snowcompact_table, 0_int32, 1) /= &
            transfer(right%c5_snowcompact_table, 0_int32, 1))) return
    if (any(transfer(left%cbiom_table, 0_int32, 27) /= &
            transfer(right%cbiom_table, 0_int32, 27))) return
    if (any(transfer(left%ch2op_table, 0_int32, 27) /= &
            transfer(right%ch2op_table, 0_int32, 27))) return
    if (any(transfer(left%class_alb_new_table, 0_int32, 1) /= &
            transfer(right%class_alb_new_table, 0_int32, 1))) return
    if (any(transfer(left%class_alb_ref_table, 0_int32, 1) /= &
            transfer(right%class_alb_ref_table, 0_int32, 1))) return
    if (any(transfer(left%class_sno_age_table, 0_int32, 1) /= &
            transfer(right%class_sno_age_table, 0_int32, 1))) return
    if (any(transfer(left%co2_table, 0_int32, 1) /= &
            transfer(right%co2_table, 0_int32, 1))) return
    if (any(transfer(left%csoil_table, 0_int32, 1) /= &
            transfer(right%csoil_table, 0_int32, 1))) return
    if (any(transfer(left%cwpvt_table, 0_int32, 27) /= &
            transfer(right%cwpvt_table, 0_int32, 27))) return
    if (any(transfer(left%czil_table, 0_int32, 1) /= &
            transfer(right%czil_table, 0_int32, 1))) return
    if (any(transfer(left%den_table, 0_int32, 27) /= &
            transfer(right%den_table, 0_int32, 27))) return
    if (any(transfer(left%dilefc_table, 0_int32, 27) /= &
            transfer(right%dilefc_table, 0_int32, 27))) return
    if (any(transfer(left%dilefw_table, 0_int32, 27) /= &
            transfer(right%dilefw_table, 0_int32, 27))) return
    if (any(transfer(left%dksat_table, 0_int32, 19) /= &
            transfer(right%dksat_table, 0_int32, 19))) return
    if (any(transfer(left%dleaf_table, 0_int32, 27) /= &
            transfer(right%dleaf_table, 0_int32, 27))) return
    if (any(transfer(left%dm_snowcompact_table, 0_int32, 1) /= &
            transfer(right%dm_snowcompact_table, 0_int32, 1))) return
    if (any(transfer(left%dwsat_table, 0_int32, 19) /= &
            transfer(right%dwsat_table, 0_int32, 19))) return
    if (left%eblforest_table /= right%eblforest_table) return
    if (any(transfer(left%eg_table, 0_int32, 2) /= &
            transfer(right%eg_table, 0_int32, 2))) return
    if (any(transfer(left%eice_table, 0_int32, 1) /= &
            transfer(right%eice_table, 0_int32, 1))) return
    if (any(transfer(left%eta0_snowcompact_table, 0_int32, 1) /= &
            transfer(right%eta0_snowcompact_table, 0_int32, 1))) return
    if (any(transfer(left%folnmx_table, 0_int32, 27) /= &
            transfer(right%folnmx_table, 0_int32, 27))) return
    if (any(transfer(left%fragr_table, 0_int32, 27) /= &
            transfer(right%fragr_table, 0_int32, 27))) return
    if (any(transfer(left%frzk_table, 0_int32, 1) /= &
            transfer(right%frzk_table, 0_int32, 1))) return
    if (any(transfer(left%hvb_table, 0_int32, 27) /= &
            transfer(right%hvb_table, 0_int32, 27))) return
    if (any(transfer(left%hvt_table, 0_int32, 27) /= &
            transfer(right%hvt_table, 0_int32, 27))) return
    if (any(transfer(left%irr_frac_table, 0_int32, 1) /= &
            transfer(right%irr_frac_table, 0_int32, 1))) return
    if (left%isbarren_table /= right%isbarren_table) return
    if (left%iscrop_table /= right%iscrop_table) return
    if (left%isice_table /= right%isice_table) return
    if (left%iswater_table /= right%iswater_table) return
    if (any(transfer(left%kc25_table, 0_int32, 27) /= &
            transfer(right%kc25_table, 0_int32, 27))) return
    if (any(transfer(left%ko25_table, 0_int32, 27) /= &
            transfer(right%ko25_table, 0_int32, 27))) return
    if (any(transfer(left%laim_table, 0_int32, 324) /= &
            transfer(right%laim_table, 0_int32, 324))) return
    if (any(transfer(left%laimin_table, 0_int32, 27) /= &
            transfer(right%laimin_table, 0_int32, 27))) return
    if (any(transfer(left%ltovrc_table, 0_int32, 27) /= &
            transfer(right%ltovrc_table, 0_int32, 27))) return
    if (any(transfer(left%mfsno_table, 0_int32, 27) /= &
            transfer(right%mfsno_table, 0_int32, 27))) return
    if (any(transfer(left%mp_table, 0_int32, 27) /= &
            transfer(right%mp_table, 0_int32, 27))) return
    if (any(transfer(left%mrp_table, 0_int32, 27) /= &
            transfer(right%mrp_table, 0_int32, 27))) return
    if (any(transfer(left%nroot_table, 0_int32, 27) /= &
            transfer(right%nroot_table, 0_int32, 27))) return
    if (any(transfer(left%o2_table, 0_int32, 1) /= &
            transfer(right%o2_table, 0_int32, 1))) return
    if (any(transfer(left%omegas_table, 0_int32, 2) /= &
            transfer(right%omegas_table, 0_int32, 2))) return
    if (any(transfer(left%psisat_table, 0_int32, 19) /= &
            transfer(right%psisat_table, 0_int32, 19))) return
    if (any(transfer(left%psiwlt_table, 0_int32, 1) /= &
            transfer(right%psiwlt_table, 0_int32, 1))) return
    if (any(transfer(left%qe25_table, 0_int32, 27) /= &
            transfer(right%qe25_table, 0_int32, 27))) return
    if (any(transfer(left%quartz_table, 0_int32, 19) /= &
            transfer(right%quartz_table, 0_int32, 19))) return
    if (any(transfer(left%rc_table, 0_int32, 27) /= &
            transfer(right%rc_table, 0_int32, 27))) return
    if (any(transfer(left%refdk_table, 0_int32, 1) /= &
            transfer(right%refdk_table, 0_int32, 1))) return
    if (any(transfer(left%refkdt_table, 0_int32, 1) /= &
            transfer(right%refkdt_table, 0_int32, 1))) return
    if (any(transfer(left%rhol_table, 0_int32, 54) /= &
            transfer(right%rhol_table, 0_int32, 54))) return
    if (any(transfer(left%rhos_table, 0_int32, 54) /= &
            transfer(right%rhos_table, 0_int32, 54))) return
    if (any(transfer(left%rmf25_table, 0_int32, 27) /= &
            transfer(right%rmf25_table, 0_int32, 27))) return
    if (any(transfer(left%rmr25_table, 0_int32, 27) /= &
            transfer(right%rmr25_table, 0_int32, 27))) return
    if (any(transfer(left%rms25_table, 0_int32, 27) /= &
            transfer(right%rms25_table, 0_int32, 27))) return
    if (any(transfer(left%rsurf_exp_table, 0_int32, 1) /= &
            transfer(right%rsurf_exp_table, 0_int32, 1))) return
    if (any(transfer(left%rsurf_snow_table, 0_int32, 1) /= &
            transfer(right%rsurf_snow_table, 0_int32, 1))) return
    if (any(transfer(left%rswoodc_table, 0_int32, 27) /= &
            transfer(right%rswoodc_table, 0_int32, 27))) return
    if (any(transfer(left%rtovrc_table, 0_int32, 27) /= &
            transfer(right%rtovrc_table, 0_int32, 27))) return
    if (any(transfer(left%saim_table, 0_int32, 324) /= &
            transfer(right%saim_table, 0_int32, 324))) return
    if (any(transfer(left%scffac_table, 0_int32, 27) /= &
            transfer(right%scffac_table, 0_int32, 27))) return
    if (any(transfer(left%sla_table, 0_int32, 27) /= &
            transfer(right%sla_table, 0_int32, 27))) return
    if (any(transfer(left%slope_table, 0_int32, 9) /= &
            transfer(right%slope_table, 0_int32, 9))) return
    if (any(transfer(left%smcmax_table, 0_int32, 19) /= &
            transfer(right%smcmax_table, 0_int32, 19))) return
    if (any(transfer(left%smcref_table, 0_int32, 19) /= &
            transfer(right%smcref_table, 0_int32, 19))) return
    if (any(transfer(left%smcwlt_table, 0_int32, 19) /= &
            transfer(right%smcwlt_table, 0_int32, 19))) return
    if (any(transfer(left%snliqmaxfrac_table, 0_int32, 1) /= &
            transfer(right%snliqmaxfrac_table, 0_int32, 1))) return
    if (any(transfer(left%snow_emis_table, 0_int32, 1) /= &
            transfer(right%snow_emis_table, 0_int32, 1))) return
    if (any(transfer(left%snow_ret_fac_table, 0_int32, 1) /= &
            transfer(right%snow_ret_fac_table, 0_int32, 1))) return
    if (any(transfer(left%snowcompact_p1_ar24_table, 0_int32, 1) /= &
            transfer(right%snowcompact_p1_ar24_table, 0_int32, 1))) return
    if (any(transfer(left%snowcompact_p2_ar24_table, 0_int32, 1) /= &
            transfer(right%snowcompact_p2_ar24_table, 0_int32, 1))) return
    if (any(transfer(left%snowcompact_p3_ar24_table, 0_int32, 1) /= &
            transfer(right%snowcompact_p3_ar24_table, 0_int32, 1))) return
    if (any(transfer(left%snowcompact_up_ar24_table, 0_int32, 1) /= &
            transfer(right%snowcompact_up_ar24_table, 0_int32, 1))) return
    if (any(transfer(left%snowcompactb_ar24_table, 0_int32, 1) /= &
            transfer(right%snowcompactb_ar24_table, 0_int32, 1))) return
    if (any(transfer(left%snowcompactm_ar24_table, 0_int32, 1) /= &
            transfer(right%snowcompactm_ar24_table, 0_int32, 1))) return
    if (any(transfer(left%snowden_max_table, 0_int32, 1) /= &
            transfer(right%snowden_max_table, 0_int32, 1))) return
    if (any(transfer(left%ssi_table, 0_int32, 1) /= &
            transfer(right%ssi_table, 0_int32, 1))) return
    if (any(transfer(left%swemaxgla_table, 0_int32, 1) /= &
            transfer(right%swemaxgla_table, 0_int32, 1))) return
    if (any(transfer(left%swemx_table, 0_int32, 1) /= &
            transfer(right%swemx_table, 0_int32, 1))) return
    if (any(transfer(left%taul_table, 0_int32, 54) /= &
            transfer(right%taul_table, 0_int32, 54))) return
    if (any(transfer(left%taus_table, 0_int32, 54) /= &
            transfer(right%taus_table, 0_int32, 54))) return
    if (any(transfer(left%tdlef_table, 0_int32, 27) /= &
            transfer(right%tdlef_table, 0_int32, 27))) return
    if (any(transfer(left%tmin_table, 0_int32, 27) /= &
            transfer(right%tmin_table, 0_int32, 27))) return
    if (any(transfer(left%vcmx25_table, 0_int32, 27) /= &
            transfer(right%vcmx25_table, 0_int32, 27))) return
    if (any(transfer(left%wdpool_table, 0_int32, 27) /= &
            transfer(right%wdpool_table, 0_int32, 27))) return
    if (any(transfer(left%wrrat_table, 0_int32, 27) /= &
            transfer(right%wrrat_table, 0_int32, 27))) return
    if (any(transfer(left%wslmax_table, 0_int32, 1) /= &
            transfer(right%wslmax_table, 0_int32, 1))) return
    if (any(transfer(left%wstrc_table, 0_int32, 27) /= &
            transfer(right%wstrc_table, 0_int32, 27))) return
    if (any(transfer(left%xl_table, 0_int32, 27) /= &
            transfer(right%xl_table, 0_int32, 27))) return
    if (any(transfer(left%xsamin_table, 0_int32, 27) /= &
            transfer(right%xsamin_table, 0_int32, 27))) return
    if (any(transfer(left%z0lake_table, 0_int32, 1) /= &
            transfer(right%z0lake_table, 0_int32, 1))) return
    if (any(transfer(left%z0mvt_table, 0_int32, 27) /= &
            transfer(right%z0mvt_table, 0_int32, 27))) return
    if (any(transfer(left%z0sno_table, 0_int32, 1) /= &
            transfer(right%z0sno_table, 0_int32, 1))) return
    if (any(transfer(left%z0soil_table, 0_int32, 1) /= &
            transfer(right%z0soil_table, 0_int32, 1))) return
    if (any(transfer(left%zbot_table, 0_int32, 1) /= &
            transfer(right%zbot_table, 0_int32, 1))) return
    if (left%drain_layer_opt_table /= right%drain_layer_opt_table) return
    if (any(transfer(left%timean_table, 0_int32, 1) /= &
            transfer(right%timean_table, 0_int32, 1))) return
    if (any(transfer(left%fsatmx_table, 0_int32, 1) /= &
            transfer(right%fsatmx_table, 0_int32, 1))) return
    if (any(transfer(left%rous_table, 0_int32, 1) /= &
            transfer(right%rous_table, 0_int32, 1))) return
    if (any(transfer(left%cmic_table, 0_int32, 1) /= &
            transfer(right%cmic_table, 0_int32, 1))) return
    if (any(transfer(left%bvic_table, 0_int32, 19) /= &
            transfer(right%bvic_table, 0_int32, 19))) return
    if (any(transfer(left%axaj_table, 0_int32, 19) /= &
            transfer(right%axaj_table, 0_int32, 19))) return
    if (any(transfer(left%bxaj_table, 0_int32, 19) /= &
            transfer(right%bxaj_table, 0_int32, 19))) return
    if (any(transfer(left%xxaj_table, 0_int32, 19) /= &
            transfer(right%xxaj_table, 0_int32, 19))) return
    if (any(transfer(left%bbvic_table, 0_int32, 19) /= &
            transfer(right%bbvic_table, 0_int32, 19))) return
    if (any(transfer(left%gdvic_table, 0_int32, 19) /= &
            transfer(right%gdvic_table, 0_int32, 19))) return
    if (any(transfer(left%bdvic_table, 0_int32, 19) /= &
            transfer(right%bdvic_table, 0_int32, 19))) return
    if (any(transfer(left%klat_fac_table, 0_int32, 19) /= &
            transfer(right%klat_fac_table, 0_int32, 19))) return
    if (left%isurban_table /= right%isurban_table) return
    if (left%urbtype_beg /= right%urbtype_beg) return
    if (any(transfer(left%albice_table, 0_int32, 2) /= &
            transfer(right%albice_table, 0_int32, 2))) return
    NoahmpC4PayloadEqual = .true.
  end function NoahmpC4PayloadEqual

  pure real(kind=kind_noahmp) function NoahmpC4PayloadChecksum(payload) result(checksum)
    type(noahmp_c4_parameter_payload_type), intent(in) :: payload
    checksum = 0.0_kind_noahmp
    checksum = checksum + 1.0_kind_noahmp * sum(payload%akc_table)
    checksum = checksum + 2.0_kind_noahmp * sum(payload%ako_table)
    checksum = checksum + 3.0_kind_noahmp * sum(payload%albdry_table)
    checksum = checksum + 4.0_kind_noahmp * sum(payload%alblak_table)
    checksum = checksum + 5.0_kind_noahmp * sum(payload%albsat_table)
    checksum = checksum + 6.0_kind_noahmp * sum(payload%arm_table)
    checksum = checksum + 7.0_kind_noahmp * sum(payload%avcmx_table)
    checksum = checksum + 8.0_kind_noahmp * payload%betads_table
    checksum = checksum + 9.0_kind_noahmp * payload%betais_table
    checksum = checksum + 10.0_kind_noahmp * sum(payload%bexp_table)
    checksum = checksum + 11.0_kind_noahmp * sum(payload%bf_table)
    checksum = checksum + 12.0_kind_noahmp * sum(payload%bp_table)
    checksum = checksum + 13.0_kind_noahmp * payload%c3_snowcompact_table
    checksum = checksum + 14.0_kind_noahmp * sum(payload%c3psn_table)
    checksum = checksum + 15.0_kind_noahmp * payload%c4_snowcompact_table
    checksum = checksum + 16.0_kind_noahmp * payload%c5_snowcompact_table
    checksum = checksum + 17.0_kind_noahmp * sum(payload%cbiom_table)
    checksum = checksum + 18.0_kind_noahmp * sum(payload%ch2op_table)
    checksum = checksum + 19.0_kind_noahmp * payload%class_alb_new_table
    checksum = checksum + 20.0_kind_noahmp * payload%class_alb_ref_table
    checksum = checksum + 21.0_kind_noahmp * payload%class_sno_age_table
    checksum = checksum + 22.0_kind_noahmp * payload%co2_table
    checksum = checksum + 23.0_kind_noahmp * payload%csoil_table
    checksum = checksum + 24.0_kind_noahmp * sum(payload%cwpvt_table)
    checksum = checksum + 25.0_kind_noahmp * payload%czil_table
    checksum = checksum + 26.0_kind_noahmp * sum(payload%den_table)
    checksum = checksum + 27.0_kind_noahmp * sum(payload%dilefc_table)
    checksum = checksum + 28.0_kind_noahmp * sum(payload%dilefw_table)
    checksum = checksum + 29.0_kind_noahmp * sum(payload%dksat_table)
    checksum = checksum + 30.0_kind_noahmp * sum(payload%dleaf_table)
    checksum = checksum + 31.0_kind_noahmp * payload%dm_snowcompact_table
    checksum = checksum + 32.0_kind_noahmp * sum(payload%dwsat_table)
    checksum = checksum + 33.0_kind_noahmp * real(payload%eblforest_table,kind_noahmp)
    checksum = checksum + 34.0_kind_noahmp * sum(payload%eg_table)
    checksum = checksum + 35.0_kind_noahmp * payload%eice_table
    checksum = checksum + 36.0_kind_noahmp * payload%eta0_snowcompact_table
    checksum = checksum + 37.0_kind_noahmp * sum(payload%folnmx_table)
    checksum = checksum + 38.0_kind_noahmp * sum(payload%fragr_table)
    checksum = checksum + 39.0_kind_noahmp * payload%frzk_table
    checksum = checksum + 40.0_kind_noahmp * sum(payload%hvb_table)
    checksum = checksum + 41.0_kind_noahmp * sum(payload%hvt_table)
    checksum = checksum + 42.0_kind_noahmp * payload%irr_frac_table
    checksum = checksum + 43.0_kind_noahmp * real(payload%isbarren_table,kind_noahmp)
    checksum = checksum + 44.0_kind_noahmp * real(payload%iscrop_table,kind_noahmp)
    checksum = checksum + 45.0_kind_noahmp * real(payload%isice_table,kind_noahmp)
    checksum = checksum + 46.0_kind_noahmp * real(payload%iswater_table,kind_noahmp)
    checksum = checksum + 47.0_kind_noahmp * sum(payload%kc25_table)
    checksum = checksum + 48.0_kind_noahmp * sum(payload%ko25_table)
    checksum = checksum + 49.0_kind_noahmp * sum(payload%laim_table)
    checksum = checksum + 50.0_kind_noahmp * sum(payload%laimin_table)
    checksum = checksum + 51.0_kind_noahmp * sum(payload%ltovrc_table)
    checksum = checksum + 52.0_kind_noahmp * sum(payload%mfsno_table)
    checksum = checksum + 53.0_kind_noahmp * sum(payload%mp_table)
    checksum = checksum + 54.0_kind_noahmp * sum(payload%mrp_table)
    checksum = checksum + 55.0_kind_noahmp * sum(payload%nroot_table)
    checksum = checksum + 56.0_kind_noahmp * payload%o2_table
    checksum = checksum + 57.0_kind_noahmp * sum(payload%omegas_table)
    checksum = checksum + 58.0_kind_noahmp * sum(payload%psisat_table)
    checksum = checksum + 59.0_kind_noahmp * payload%psiwlt_table
    checksum = checksum + 60.0_kind_noahmp * sum(payload%qe25_table)
    checksum = checksum + 61.0_kind_noahmp * sum(payload%quartz_table)
    checksum = checksum + 62.0_kind_noahmp * sum(payload%rc_table)
    checksum = checksum + 63.0_kind_noahmp * payload%refdk_table
    checksum = checksum + 64.0_kind_noahmp * payload%refkdt_table
    checksum = checksum + 65.0_kind_noahmp * sum(payload%rhol_table)
    checksum = checksum + 66.0_kind_noahmp * sum(payload%rhos_table)
    checksum = checksum + 67.0_kind_noahmp * sum(payload%rmf25_table)
    checksum = checksum + 68.0_kind_noahmp * sum(payload%rmr25_table)
    checksum = checksum + 69.0_kind_noahmp * sum(payload%rms25_table)
    checksum = checksum + 70.0_kind_noahmp * payload%rsurf_exp_table
    checksum = checksum + 71.0_kind_noahmp * payload%rsurf_snow_table
    checksum = checksum + 72.0_kind_noahmp * sum(payload%rswoodc_table)
    checksum = checksum + 73.0_kind_noahmp * sum(payload%rtovrc_table)
    checksum = checksum + 74.0_kind_noahmp * sum(payload%saim_table)
    checksum = checksum + 75.0_kind_noahmp * sum(payload%scffac_table)
    checksum = checksum + 76.0_kind_noahmp * sum(payload%sla_table)
    checksum = checksum + 77.0_kind_noahmp * sum(payload%slope_table)
    checksum = checksum + 78.0_kind_noahmp * sum(payload%smcmax_table)
    checksum = checksum + 79.0_kind_noahmp * sum(payload%smcref_table)
    checksum = checksum + 80.0_kind_noahmp * sum(payload%smcwlt_table)
    checksum = checksum + 81.0_kind_noahmp * payload%snliqmaxfrac_table
    checksum = checksum + 82.0_kind_noahmp * payload%snow_emis_table
    checksum = checksum + 83.0_kind_noahmp * payload%snow_ret_fac_table
    checksum = checksum + 84.0_kind_noahmp * payload%snowcompact_p1_ar24_table
    checksum = checksum + 85.0_kind_noahmp * payload%snowcompact_p2_ar24_table
    checksum = checksum + 86.0_kind_noahmp * payload%snowcompact_p3_ar24_table
    checksum = checksum + 87.0_kind_noahmp * payload%snowcompact_up_ar24_table
    checksum = checksum + 88.0_kind_noahmp * payload%snowcompactb_ar24_table
    checksum = checksum + 89.0_kind_noahmp * payload%snowcompactm_ar24_table
    checksum = checksum + 90.0_kind_noahmp * payload%snowden_max_table
    checksum = checksum + 91.0_kind_noahmp * payload%ssi_table
    checksum = checksum + 92.0_kind_noahmp * payload%swemaxgla_table
    checksum = checksum + 93.0_kind_noahmp * payload%swemx_table
    checksum = checksum + 94.0_kind_noahmp * sum(payload%taul_table)
    checksum = checksum + 95.0_kind_noahmp * sum(payload%taus_table)
    checksum = checksum + 96.0_kind_noahmp * sum(payload%tdlef_table)
    checksum = checksum + 97.0_kind_noahmp * sum(payload%tmin_table)
    checksum = checksum + 98.0_kind_noahmp * sum(payload%vcmx25_table)
    checksum = checksum + 99.0_kind_noahmp * sum(payload%wdpool_table)
    checksum = checksum + 100.0_kind_noahmp * sum(payload%wrrat_table)
    checksum = checksum + 101.0_kind_noahmp * payload%wslmax_table
    checksum = checksum + 102.0_kind_noahmp * sum(payload%wstrc_table)
    checksum = checksum + 103.0_kind_noahmp * sum(payload%xl_table)
    checksum = checksum + 104.0_kind_noahmp * sum(payload%xsamin_table)
    checksum = checksum + 105.0_kind_noahmp * payload%z0lake_table
    checksum = checksum + 106.0_kind_noahmp * sum(payload%z0mvt_table)
    checksum = checksum + 107.0_kind_noahmp * payload%z0sno_table
    checksum = checksum + 108.0_kind_noahmp * payload%z0soil_table
    checksum = checksum + 109.0_kind_noahmp * payload%zbot_table
    checksum = checksum + 110.0_kind_noahmp * real(payload%drain_layer_opt_table, kind_noahmp)
    checksum = checksum + 111.0_kind_noahmp * payload%timean_table
    checksum = checksum + 112.0_kind_noahmp * payload%fsatmx_table
    checksum = checksum + 113.0_kind_noahmp * payload%rous_table
    checksum = checksum + 114.0_kind_noahmp * payload%cmic_table
    checksum = checksum + 115.0_kind_noahmp * sum(payload%bvic_table)
    checksum = checksum + 116.0_kind_noahmp * sum(payload%axaj_table)
    checksum = checksum + 117.0_kind_noahmp * sum(payload%bxaj_table)
    checksum = checksum + 118.0_kind_noahmp * sum(payload%xxaj_table)
    checksum = checksum + 119.0_kind_noahmp * sum(payload%bbvic_table)
    checksum = checksum + 120.0_kind_noahmp * sum(payload%gdvic_table)
    checksum = checksum + 121.0_kind_noahmp * sum(payload%bdvic_table)
    checksum = checksum + 122.0_kind_noahmp * sum(payload%klat_fac_table)
    checksum = checksum + 123.0_kind_noahmp * real(payload%isurban_table, kind_noahmp)
    checksum = checksum + 124.0_kind_noahmp * real(payload%urbtype_beg, kind_noahmp)
    checksum = checksum + 125.0_kind_noahmp * sum(payload%albice_table)
  end function NoahmpC4PayloadChecksum

  subroutine NoahmpC4PayloadMutationSelfTest(baseline, fields_tested, failures)
    type(noahmp_c4_parameter_payload_type), intent(in) :: baseline
    integer, intent(out) :: fields_tested, failures
    type(noahmp_c4_parameter_payload_type) :: candidate
    fields_tested = 0
    failures = 0
    candidate = baseline
    candidate%akc_table(1) = NoahmpC4FlipReal(candidate%akc_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%ako_table(1) = NoahmpC4FlipReal(candidate%ako_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%albdry_table(1,1) = NoahmpC4FlipReal(candidate%albdry_table(1,1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%alblak_table(1) = NoahmpC4FlipReal(candidate%alblak_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%albsat_table(1,1) = NoahmpC4FlipReal(candidate%albsat_table(1,1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%arm_table(1) = NoahmpC4FlipReal(candidate%arm_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%avcmx_table(1) = NoahmpC4FlipReal(candidate%avcmx_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%betads_table = NoahmpC4FlipReal(candidate%betads_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%betais_table = NoahmpC4FlipReal(candidate%betais_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%bexp_table(1) = NoahmpC4FlipReal(candidate%bexp_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%bf_table(1) = NoahmpC4FlipReal(candidate%bf_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%bp_table(1) = NoahmpC4FlipReal(candidate%bp_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%c3_snowcompact_table = NoahmpC4FlipReal(candidate%c3_snowcompact_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%c3psn_table(1) = NoahmpC4FlipReal(candidate%c3psn_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%c4_snowcompact_table = NoahmpC4FlipReal(candidate%c4_snowcompact_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%c5_snowcompact_table = NoahmpC4FlipReal(candidate%c5_snowcompact_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%cbiom_table(1) = NoahmpC4FlipReal(candidate%cbiom_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%ch2op_table(1) = NoahmpC4FlipReal(candidate%ch2op_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%class_alb_new_table = NoahmpC4FlipReal(candidate%class_alb_new_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%class_alb_ref_table = NoahmpC4FlipReal(candidate%class_alb_ref_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%class_sno_age_table = NoahmpC4FlipReal(candidate%class_sno_age_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%co2_table = NoahmpC4FlipReal(candidate%co2_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%csoil_table = NoahmpC4FlipReal(candidate%csoil_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%cwpvt_table(1) = NoahmpC4FlipReal(candidate%cwpvt_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%czil_table = NoahmpC4FlipReal(candidate%czil_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%den_table(1) = NoahmpC4FlipReal(candidate%den_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%dilefc_table(1) = NoahmpC4FlipReal(candidate%dilefc_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%dilefw_table(1) = NoahmpC4FlipReal(candidate%dilefw_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%dksat_table(1) = NoahmpC4FlipReal(candidate%dksat_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%dleaf_table(1) = NoahmpC4FlipReal(candidate%dleaf_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%dm_snowcompact_table = NoahmpC4FlipReal(candidate%dm_snowcompact_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%dwsat_table(1) = NoahmpC4FlipReal(candidate%dwsat_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%eblforest_table = ieor(candidate%eblforest_table, 1)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%eg_table(1) = NoahmpC4FlipReal(candidate%eg_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%eice_table = NoahmpC4FlipReal(candidate%eice_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%eta0_snowcompact_table = NoahmpC4FlipReal(candidate%eta0_snowcompact_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%folnmx_table(1) = NoahmpC4FlipReal(candidate%folnmx_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%fragr_table(1) = NoahmpC4FlipReal(candidate%fragr_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%frzk_table = NoahmpC4FlipReal(candidate%frzk_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%hvb_table(1) = NoahmpC4FlipReal(candidate%hvb_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%hvt_table(1) = NoahmpC4FlipReal(candidate%hvt_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%irr_frac_table = NoahmpC4FlipReal(candidate%irr_frac_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%isbarren_table = ieor(candidate%isbarren_table, 1)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%iscrop_table = ieor(candidate%iscrop_table, 1)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%isice_table = ieor(candidate%isice_table, 1)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%iswater_table = ieor(candidate%iswater_table, 1)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%kc25_table(1) = NoahmpC4FlipReal(candidate%kc25_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%ko25_table(1) = NoahmpC4FlipReal(candidate%ko25_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%laim_table(1,1) = NoahmpC4FlipReal(candidate%laim_table(1,1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%laimin_table(1) = NoahmpC4FlipReal(candidate%laimin_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%ltovrc_table(1) = NoahmpC4FlipReal(candidate%ltovrc_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%mfsno_table(1) = NoahmpC4FlipReal(candidate%mfsno_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%mp_table(1) = NoahmpC4FlipReal(candidate%mp_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%mrp_table(1) = NoahmpC4FlipReal(candidate%mrp_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%nroot_table(1) = NoahmpC4FlipReal(candidate%nroot_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%o2_table = NoahmpC4FlipReal(candidate%o2_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%omegas_table(1) = NoahmpC4FlipReal(candidate%omegas_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%psisat_table(1) = NoahmpC4FlipReal(candidate%psisat_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%psiwlt_table = NoahmpC4FlipReal(candidate%psiwlt_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%qe25_table(1) = NoahmpC4FlipReal(candidate%qe25_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%quartz_table(1) = NoahmpC4FlipReal(candidate%quartz_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%rc_table(1) = NoahmpC4FlipReal(candidate%rc_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%refdk_table = NoahmpC4FlipReal(candidate%refdk_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%refkdt_table = NoahmpC4FlipReal(candidate%refkdt_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%rhol_table(1,1) = NoahmpC4FlipReal(candidate%rhol_table(1,1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%rhos_table(1,1) = NoahmpC4FlipReal(candidate%rhos_table(1,1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%rmf25_table(1) = NoahmpC4FlipReal(candidate%rmf25_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%rmr25_table(1) = NoahmpC4FlipReal(candidate%rmr25_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%rms25_table(1) = NoahmpC4FlipReal(candidate%rms25_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%rsurf_exp_table = NoahmpC4FlipReal(candidate%rsurf_exp_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%rsurf_snow_table = NoahmpC4FlipReal(candidate%rsurf_snow_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%rswoodc_table(1) = NoahmpC4FlipReal(candidate%rswoodc_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%rtovrc_table(1) = NoahmpC4FlipReal(candidate%rtovrc_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%saim_table(1,1) = NoahmpC4FlipReal(candidate%saim_table(1,1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%scffac_table(1) = NoahmpC4FlipReal(candidate%scffac_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%sla_table(1) = NoahmpC4FlipReal(candidate%sla_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%slope_table(1) = NoahmpC4FlipReal(candidate%slope_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%smcmax_table(1) = NoahmpC4FlipReal(candidate%smcmax_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%smcref_table(1) = NoahmpC4FlipReal(candidate%smcref_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%smcwlt_table(1) = NoahmpC4FlipReal(candidate%smcwlt_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%snliqmaxfrac_table = NoahmpC4FlipReal(candidate%snliqmaxfrac_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%snow_emis_table = NoahmpC4FlipReal(candidate%snow_emis_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%snow_ret_fac_table = NoahmpC4FlipReal(candidate%snow_ret_fac_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%snowcompact_p1_ar24_table = NoahmpC4FlipReal(candidate%snowcompact_p1_ar24_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%snowcompact_p2_ar24_table = NoahmpC4FlipReal(candidate%snowcompact_p2_ar24_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%snowcompact_p3_ar24_table = NoahmpC4FlipReal(candidate%snowcompact_p3_ar24_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%snowcompact_up_ar24_table = NoahmpC4FlipReal(candidate%snowcompact_up_ar24_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%snowcompactb_ar24_table = NoahmpC4FlipReal(candidate%snowcompactb_ar24_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%snowcompactm_ar24_table = NoahmpC4FlipReal(candidate%snowcompactm_ar24_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%snowden_max_table = NoahmpC4FlipReal(candidate%snowden_max_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%ssi_table = NoahmpC4FlipReal(candidate%ssi_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%swemaxgla_table = NoahmpC4FlipReal(candidate%swemaxgla_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%swemx_table = NoahmpC4FlipReal(candidate%swemx_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%taul_table(1,1) = NoahmpC4FlipReal(candidate%taul_table(1,1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%taus_table(1,1) = NoahmpC4FlipReal(candidate%taus_table(1,1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%tdlef_table(1) = NoahmpC4FlipReal(candidate%tdlef_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%tmin_table(1) = NoahmpC4FlipReal(candidate%tmin_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%vcmx25_table(1) = NoahmpC4FlipReal(candidate%vcmx25_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%wdpool_table(1) = NoahmpC4FlipReal(candidate%wdpool_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%wrrat_table(1) = NoahmpC4FlipReal(candidate%wrrat_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%wslmax_table = NoahmpC4FlipReal(candidate%wslmax_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%wstrc_table(1) = NoahmpC4FlipReal(candidate%wstrc_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%xl_table(1) = NoahmpC4FlipReal(candidate%xl_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%xsamin_table(1) = NoahmpC4FlipReal(candidate%xsamin_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%z0lake_table = NoahmpC4FlipReal(candidate%z0lake_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%z0mvt_table(1) = NoahmpC4FlipReal(candidate%z0mvt_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%z0sno_table = NoahmpC4FlipReal(candidate%z0sno_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%z0soil_table = NoahmpC4FlipReal(candidate%z0soil_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%zbot_table = NoahmpC4FlipReal(candidate%zbot_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%drain_layer_opt_table = ieor(candidate%drain_layer_opt_table, 1)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%timean_table = NoahmpC4FlipReal(candidate%timean_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%fsatmx_table = NoahmpC4FlipReal(candidate%fsatmx_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%rous_table = NoahmpC4FlipReal(candidate%rous_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%cmic_table = NoahmpC4FlipReal(candidate%cmic_table)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%bvic_table(1) = NoahmpC4FlipReal(candidate%bvic_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%axaj_table(1) = NoahmpC4FlipReal(candidate%axaj_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%bxaj_table(1) = NoahmpC4FlipReal(candidate%bxaj_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%xxaj_table(1) = NoahmpC4FlipReal(candidate%xxaj_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%bbvic_table(1) = NoahmpC4FlipReal(candidate%bbvic_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%gdvic_table(1) = NoahmpC4FlipReal(candidate%gdvic_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%bdvic_table(1) = NoahmpC4FlipReal(candidate%bdvic_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%klat_fac_table(1) = NoahmpC4FlipReal(candidate%klat_fac_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%isurban_table = ieor(candidate%isurban_table, 1)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%urbtype_beg = ieor(candidate%urbtype_beg, 1)
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
    candidate = baseline
    candidate%albice_table(1) = NoahmpC4FlipReal(candidate%albice_table(1))
    fields_tested = fields_tested + 1
    if (NoahmpC4PayloadEqual(candidate, baseline)) failures = failures + 1
  end subroutine NoahmpC4PayloadMutationSelfTest

end module NoahmpC4ParameterTypeMod
