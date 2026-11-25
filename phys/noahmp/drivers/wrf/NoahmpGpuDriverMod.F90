! W3 staging: host-only capability/parameter adapters and the GPU driver.
! Only the canonical upstream IO type is shared with upstream column physics.
module NoahmpGpuCapabilityMod
  use NoahmpIOVarType, only : NoahmpIO_type, NoahmpIOdom
  use module_configure, only : model_config_rec
!$ use omp_lib, only : omp_get_num_threads
  implicit none
  private
  public :: NoahmpGpuCapable, NoahmpGpuResident, NoahmpGpuSetResident
  ! Phase 19: per-domain mirror of NoahmpGpuDriverMod residency(d)%present (set there), so the
  ! host-side callers below can choose the device path without a USE cycle.
  integer, parameter :: max_resident_domains = 64
  logical, save :: resident_flag(max_resident_domains) = .false.
  logical, save :: force_host_checked = .false., force_host = .false.
contains

  logical function NoahmpGpuResident(NoahmpIO)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    integer :: d
    NoahmpGpuResident = .false.
    do d = 1, min(size(NoahmpIOdom), max_resident_domains)
      if (loc(NoahmpIO) == loc(NoahmpIOdom(d))) NoahmpGpuResident = resident_flag(d)
    end do
  end function NoahmpGpuResident

  subroutine NoahmpGpuSetResident(d, flag)
    integer, intent(in) :: d
    logical, intent(in) :: flag
    if (d >= 1 .and. d <= max_resident_domains) resident_flag(d) = flag
  end subroutine NoahmpGpuSetResident

  logical function NoahmpGpuCapable(NoahmpIO)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    integer :: I, J, domain_id, d
    integer :: force_host_status, force_host_length
    character(len=1) :: force_host_value
    integer :: sf_surface_physics
    real :: noahmp_acc_dt
    logical :: has_urban, has_glacier, has_seaice, compiled_wrf_hydro

    NoahmpGpuCapable = .false.
    if (.not. force_host_checked) then
      call get_environment_variable('NOAHMP_GPU_FORCE_HOST', force_host_value, &
                                    length=force_host_length, status=force_host_status)
      force_host = force_host_status == 0 .and. force_host_length == 1 .and. force_host_value == '1'
      force_host_checked = .true.
    end if
    if (force_host) return
    ! IO has no domain ID or surface-scheme/accumulation-interval members.
    ! WRF calls with NoahmpIOdom(inest). Resolve that live allocation identity;
    ! an unrecognized IO instance is rejected instead of assuming domain one.
    if (.not. allocated(NoahmpIO%XLAND)) return
    domain_id = 0
    do d = 1, size(NoahmpIOdom)
      if (.not. allocated(NoahmpIOdom(d)%XLAND)) cycle
      if (loc(NoahmpIO%XLAND) == loc(NoahmpIOdom(d)%XLAND)) domain_id = d
    end do
    if (domain_id == 0) return
    sf_surface_physics = model_config_rec%sf_surface_physics(domain_id)
    noahmp_acc_dt = model_config_rec%noahmp_acc_dt
    ! The generated SoA descriptors are shared per process. Concurrent WRF
    ! host tile calls retain upstream execution until W5 validates ownership.
!$  if (omp_get_num_threads() > 1) return
#ifdef WRF_HYDRO
    ! Phase 49 H1 (carrier stage 15): the device maps carry the WRF-Hydro exchange
    ! (sfcheadrt/ZWATBLE2D in, infxsrt/soldrain/qtiledrain out: GpuWaterVarIn/OutTransferMod,
    ! NoahmpWRFmainMod input map), so a WRF_HYDRO build is no longer refused below.
    ! Tile drainage, the only WaterTableHydro reader, stays outside the envelope (IOPT_TDRN).
#else
    compiled_wrf_hydro = .false.
#endif
    if (.not. allocated(NoahmpIO%XICE)) return
    if (.not. allocated(NoahmpIO%SEAICE)) return
    if (.not. allocated(NoahmpIO%IVGTYP)) return
    has_urban = .false.
    has_glacier = .false.
    has_seaice = .false.
    if (NoahmpGpuResident(NoahmpIO)) then
      ! Phase 19: the same scan as the host loop below, as a device OR-reduction (order-independent,
      ! so identical flags); the host scan pulled XICE/SEAICE/XLAND/IVGTYP to the host every step.
      !$acc parallel loop collapse(2) gang vector present(NoahmpIO) &
      !$acc& reduction(.or.:has_seaice, has_glacier, has_urban)
      do J = NoahmpIO%JTS, NoahmpIO%JTE
        do I = NoahmpIO%ITS, NoahmpIO%ITE
          if ( NoahmpIO%XICE(I,J) >= NoahmpIO%XICE_THRESHOLD ) then
            has_seaice = .true.
          else if (NoahmpIO%SEAICE(I,J) > 0.0) then
            has_seaice = .true.
          else if ( .not. ((NoahmpIO%XLAND(I,J)-1.5) >= 0.0) ) then
            if (NoahmpIO%IVGTYP(I,J) == NoahmpIO%ISICE_TABLE) has_glacier = .true.
            if (NoahmpIO%IVGTYP(I,J) == NoahmpIO%ISURBAN_TABLE .or. &
                NoahmpIO%IVGTYP(I,J) > NoahmpIO%URBTYPE_beg) has_urban = .true.
          end if
        end do
      end do
    else
      do J = NoahmpIO%JTS, NoahmpIO%JTE
        do I = NoahmpIO%ITS, NoahmpIO%ITE
          if ( NoahmpIO%XICE(I,J) >= NoahmpIO%XICE_THRESHOLD ) then
            has_seaice = .true.
            cycle
          end if
          if (NoahmpIO%SEAICE(I,J) > 0.0) then
            has_seaice = .true.
            cycle
          end if
          if ( (NoahmpIO%XLAND(I,J)-1.5) >= 0.0 ) cycle
          if (NoahmpIO%IVGTYP(I,J) == NoahmpIO%ISICE_TABLE) has_glacier = .true.
          if (NoahmpIO%IVGTYP(I,J) == NoahmpIO%ISURBAN_TABLE .or. &
              NoahmpIO%IVGTYP(I,J) > NoahmpIO%URBTYPE_beg) has_urban = .true.
        end do
      end do
    end if

    ! Explicit positive fallback controls from the S4 contract (runoff now supported).
    if (NoahmpIO%IOPT_ALB == 3) return ! control: snicar
    if (NoahmpIO%IOPT_CROP == 1) return ! control: crop
    if (NoahmpIO%IOPT_DVEG == 2) return ! control: dynamic_vegetation
    ! VIC surface runoff stays on the CPU path: its upstream fp32 formula cancels ~1e6-fold, so the
    ! 1-ULP CUDA/host powf difference becomes a 10-100% runoff difference (phase 20, README.GPU.md 5a).
    if (NoahmpIO%IOPT_RUNSRF == 6) return ! control: vic_runoff
    if (NoahmpIO%IOPT_WETLAND == 1) return ! control: wetland
    if (NoahmpIO%IOPT_TDRN == 1) return ! control: tile_drainage
    if (NoahmpIO%IOPT_IRR == 1) return ! control: irrigation
    if (NoahmpIO%IOPT_ALB == 1) return ! control: bats_snow_albedo
    if (NoahmpIO%IOPT_SCF == 2) return ! control: ar25_snow_cover
    if (NoahmpIO%IOPT_COMPACT == 1) return ! control: anderson_snow_compaction
    if (NoahmpIO%IOPT_SFC == 2) return ! control: chen97_surface_drag
    if (NoahmpIO%IOPT_CRS == 2) return ! control: jarvis_stomata
    if (NoahmpIO%IOPT_FRZ == 2) return ! control: koren_supercool
    if (NoahmpIO%SF_URBAN_PHYSICS == 1) return ! control: urban_option
#ifndef WRF_HYDRO
    if (compiled_wrf_hydro .eqv. .true.) return ! control: wrf_hydro
#endif
    if (trim(adjustl(NoahmpIO%LLANDUSE)) == 'MODIFIED_IGBP_MODIS_NOAH') return ! control: landuse
    if (NoahmpIO%NSOIL == 5) return ! control: soil_bound
    if (sf_surface_physics == 2) return ! control: surface_scheme

    ! Require the complete 51-input envelope as well as its named controls.
    ! WRF leaves inactive SNICAR IO members and NOAHMP_OUTPUT unset; their
    ! live, initialized namelist values are read from model_config_rec.
    if (sf_surface_physics /= 4) return ! envelope: dimensions.sf_surface_physics
    if (NoahmpIO%NSOIL /= 4) return ! envelope: dimensions.num_soil_layers
    if (NoahmpIO%NSNOW /= 3) return ! envelope: dimensions.num_snow_layers
    if ((NoahmpIO%NSOIL + NoahmpIO%NSNOW) /= 7) return ! envelope: dimensions.num_snso_layers
    if (NoahmpIO%NUMRAD /= 2) return ! envelope: dimensions.num_radn_layers
    if (NoahmpIO%SF_URBAN_PHYSICS /= 0) return ! envelope: wrf.sf_urban_physics
    if (trim(adjustl(NoahmpIO%LLANDUSE)) /= 'USGS') return ! envelope: wrf.landuse_enum
#ifndef WRF_HYDRO
    if (compiled_wrf_hydro .neqv. .false.) return ! envelope: wrf.compiled_wrf_hydro
#endif
    if (NoahmpIO%IOPT_DVEG /= 4) return ! envelope: noah_mp.dveg
    if (NoahmpIO%IOPT_CRS /= 1) return ! envelope: noah_mp.opt_crs
    if (NoahmpIO%IOPT_BTR < 1 .or. NoahmpIO%IOPT_BTR > 3) return ! envelope: noah_mp.opt_btr
    if (NoahmpIO%IOPT_RUNSRF < 1 .or. NoahmpIO%IOPT_RUNSRF > 8) return ! envelope: noah_mp.opt_runsrf
    if (NoahmpIO%IOPT_RUNSUB < 1 .or. NoahmpIO%IOPT_RUNSUB > 8) return ! envelope: noah_mp.opt_runsub
    if (NoahmpIO%IOPT_COMPACT /= 2) return ! envelope: noah_mp.opt_compact
    if (NoahmpIO%IOPT_TKSNO < 1 .or. NoahmpIO%IOPT_TKSNO > 5) return ! envelope: noah_mp.opt_tksno
    if (NoahmpIO%IOPT_SCF /= 1) return ! envelope: noah_mp.opt_scf
    if (NoahmpIO%IOPT_WETLAND /= 0) return ! envelope: noah_mp.opt_wetland
    if (NoahmpIO%IOPT_SFC /= 1) return ! envelope: noah_mp.opt_sfc
    if (NoahmpIO%IOPT_FRZ /= 1) return ! envelope: noah_mp.opt_frz
    if (NoahmpIO%IOPT_INF < 1 .or. NoahmpIO%IOPT_INF > 2) return ! envelope: noah_mp.opt_inf
    if (NoahmpIO%IOPT_RAD < 1 .or. NoahmpIO%IOPT_RAD > 3) return ! envelope: noah_mp.opt_rad (1, 2, 3 on the device, phase 20)
    if (NoahmpIO%IOPT_ALB /= 2) return ! envelope: noah_mp.opt_alb
    if (NoahmpIO%IOPT_SNF < 1 .or. NoahmpIO%IOPT_SNF > 5) return ! envelope: noah_mp.opt_snf
    if (NoahmpIO%IOPT_TBOT /= 2) return ! envelope: noah_mp.opt_tbot
    if (NoahmpIO%IOPT_STC < 1 .or. NoahmpIO%IOPT_STC > 3) return ! envelope: noah_mp.opt_stc
    if (NoahmpIO%IOPT_GLA < 1 .or. NoahmpIO%IOPT_GLA > 2) return ! envelope: noah_mp.opt_gla
    if (NoahmpIO%IOPT_RSF < 1 .or. NoahmpIO%IOPT_RSF > 4) return ! envelope: noah_mp.opt_rsf
    if (NoahmpIO%IOPT_SOIL /= 1) return ! envelope: noah_mp.opt_soil
    if (NoahmpIO%IOPT_PEDO /= 1) return ! envelope: noah_mp.opt_pedo
    if (NoahmpIO%IOPT_CROP /= 0) return ! envelope: noah_mp.opt_crop
    if (NoahmpIO%IOPT_IRR /= 0) return ! envelope: noah_mp.opt_irr
    if (NoahmpIO%IOPT_IRRM /= 0) return ! envelope: noah_mp.opt_irrm
    if (NoahmpIO%IOPT_INFDV < 0 .or. NoahmpIO%IOPT_INFDV > 3) return ! envelope: noah_mp.opt_infdv
    if (NoahmpIO%IOPT_TDRN /= 0) return ! envelope: noah_mp.opt_tdrn
    if (NoahmpIO%SOILTSTEP /= 0.0) return ! envelope: noah_mp.soiltstep
    if (noahmp_acc_dt /= 0.0) return ! envelope: noah_mp.noahmp_acc_dt
    if (model_config_rec%noahmp_output /= 1) return ! envelope: noah_mp.noahmp_output
    if (model_config_rec%snicar_bandnumber_opt /= 1) return ! envelope: noah_mp.snicar_bandnumber_opt
    if (model_config_rec%snicar_solarspec_opt /= 1) return ! envelope: noah_mp.snicar_solarspec_opt
    if (model_config_rec%snicar_snowoptics_opt /= 3) return ! envelope: noah_mp.snicar_snowoptics_opt
    if (model_config_rec%snicar_dustoptics_opt /= 1) return ! envelope: noah_mp.snicar_dustoptics_opt
    if (model_config_rec%snicar_rtsolver_opt /= 2) return ! envelope: noah_mp.snicar_rtsolver_opt
    if (model_config_rec%snicar_snowshape_opt /= 3) return ! envelope: noah_mp.snicar_snowshape_opt
    if (model_config_rec%snicar_use_aerosol .neqv. .true.) return ! envelope: noah_mp.snicar_use_aerosol
    if (model_config_rec%snicar_snowbc_intmix .neqv. .true.) return ! envelope: noah_mp.snicar_snowbc_intmix
    if (model_config_rec%snicar_snowdust_intmix .neqv. .false.) return ! envelope: noah_mp.snicar_snowdust_intmix
    if (model_config_rec%snicar_use_oc .neqv. .false.) return ! envelope: noah_mp.snicar_use_oc
    if (model_config_rec%snicar_aerosol_readtable .neqv. .true.) return ! envelope: noah_mp.snicar_aerosol_readtable
    NoahmpGpuCapable = .true.
  end function NoahmpGpuCapable
end module NoahmpGpuCapabilityMod

module NoahmpGpuParameterPackMod
  use Machine, only : kind_noahmp, undefined_real
  use NoahmpIOVarType, only : NoahmpIO_type
  use NoahmpC4ParameterTypeMod, only : noahmp_c4_parameter_payload_type, NoahmpC4PayloadEqual
  implicit none
  private
  public :: NoahmpGpuPackParameters, noahmp_c4_parameter_payload_type, NoahmpC4PayloadEqual
  public :: kind_noahmp, undefined_real
  integer, parameter, public :: NOAHMP_C4_PACK_OK = 0
  integer, parameter, public :: NOAHMP_C4_PACK_LANDUSE = 1
  integer, parameter, public :: NOAHMP_C4_PACK_SOIL_DATASET = 2
  integer, parameter, public :: NOAHMP_C4_PACK_VEGETATION_COUNT = 3
  integer, parameter, public :: NOAHMP_C4_PACK_SOIL_COUNT = 4
  integer, parameter, public :: NOAHMP_C4_PACK_RADIATION_COUNT = 5

contains
  subroutine NoahmpGpuPackParameters(io, payload, status)
    type(NoahmpIO_type), intent(in) :: io
    type(noahmp_c4_parameter_payload_type), intent(out) :: payload
    integer, intent(out) :: status

    status = NOAHMP_C4_PACK_OK
    if (trim(io%llanduse) /= 'USGS') then
      status = NOAHMP_C4_PACK_LANDUSE
      return
    end if
    if (trim(io%mminsl) /= 'STAS') then
      status = NOAHMP_C4_PACK_SOIL_DATASET
      return
    end if
    if (io%slcats_table /= 19) then
      status = NOAHMP_C4_PACK_SOIL_COUNT
      return
    end if
    if (io%numrad /= 2) then
      status = NOAHMP_C4_PACK_RADIATION_COUNT
      return
    end if
    if (.not. allocated(io%akc_table)) then
      status = 1001
      return
    end if
    if (size(io%akc_table, 1) < 27) then
      status = 2001
      return
    end if
    if (.not. allocated(io%ako_table)) then
      status = 1002
      return
    end if
    if (size(io%ako_table, 1) < 27) then
      status = 2002
      return
    end if
    if (.not. allocated(io%albdry_table)) then
      status = 1003
      return
    end if
    if (size(io%albdry_table, 1) < 8) then
      status = 2003
      return
    end if
    if (size(io%albdry_table, 2) < 2) then
      status = 2003
      return
    end if
    if (.not. allocated(io%alblak_table)) then
      status = 1004
      return
    end if
    if (size(io%alblak_table, 1) < 2) then
      status = 2004
      return
    end if
    if (.not. allocated(io%albsat_table)) then
      status = 1005
      return
    end if
    if (size(io%albsat_table, 1) < 8) then
      status = 2005
      return
    end if
    if (size(io%albsat_table, 2) < 2) then
      status = 2005
      return
    end if
    if (.not. allocated(io%arm_table)) then
      status = 1006
      return
    end if
    if (size(io%arm_table, 1) < 27) then
      status = 2006
      return
    end if
    if (.not. allocated(io%avcmx_table)) then
      status = 1007
      return
    end if
    if (size(io%avcmx_table, 1) < 27) then
      status = 2007
      return
    end if
    if (.not. allocated(io%bexp_table)) then
      status = 1010
      return
    end if
    if (size(io%bexp_table, 1) < 19) then
      status = 2010
      return
    end if
    if (.not. allocated(io%bf_table)) then
      status = 1011
      return
    end if
    if (size(io%bf_table, 1) < 27) then
      status = 2011
      return
    end if
    if (.not. allocated(io%bp_table)) then
      status = 1012
      return
    end if
    if (size(io%bp_table, 1) < 27) then
      status = 2012
      return
    end if
    if (.not. allocated(io%c3psn_table)) then
      status = 1014
      return
    end if
    if (size(io%c3psn_table, 1) < 27) then
      status = 2014
      return
    end if
    if (.not. allocated(io%cbiom_table)) then
      status = 1017
      return
    end if
    if (size(io%cbiom_table, 1) < 27) then
      status = 2017
      return
    end if
    if (.not. allocated(io%ch2op_table)) then
      status = 1018
      return
    end if
    if (size(io%ch2op_table, 1) < 27) then
      status = 2018
      return
    end if
    if (.not. allocated(io%cwpvt_table)) then
      status = 1024
      return
    end if
    if (size(io%cwpvt_table, 1) < 27) then
      status = 2024
      return
    end if
    if (.not. allocated(io%den_table)) then
      status = 1026
      return
    end if
    if (size(io%den_table, 1) < 27) then
      status = 2026
      return
    end if
    if (.not. allocated(io%dilefc_table)) then
      status = 1027
      return
    end if
    if (size(io%dilefc_table, 1) < 27) then
      status = 2027
      return
    end if
    if (.not. allocated(io%dilefw_table)) then
      status = 1028
      return
    end if
    if (size(io%dilefw_table, 1) < 27) then
      status = 2028
      return
    end if
    if (.not. allocated(io%dksat_table)) then
      status = 1029
      return
    end if
    if (size(io%dksat_table, 1) < 19) then
      status = 2029
      return
    end if
    if (.not. allocated(io%dleaf_table)) then
      status = 1030
      return
    end if
    if (size(io%dleaf_table, 1) < 27) then
      status = 2030
      return
    end if
    if (.not. allocated(io%dwsat_table)) then
      status = 1032
      return
    end if
    if (size(io%dwsat_table, 1) < 19) then
      status = 2032
      return
    end if
    if (.not. allocated(io%eg_table)) then
      status = 1034
      return
    end if
    if (size(io%eg_table, 1) < 2) then
      status = 2034
      return
    end if
    if (.not. allocated(io%folnmx_table)) then
      status = 1037
      return
    end if
    if (size(io%folnmx_table, 1) < 27) then
      status = 2037
      return
    end if
    if (.not. allocated(io%fragr_table)) then
      status = 1038
      return
    end if
    if (size(io%fragr_table, 1) < 27) then
      status = 2038
      return
    end if
    if (.not. allocated(io%hvb_table)) then
      status = 1040
      return
    end if
    if (size(io%hvb_table, 1) < 27) then
      status = 2040
      return
    end if
    if (.not. allocated(io%hvt_table)) then
      status = 1041
      return
    end if
    if (size(io%hvt_table, 1) < 27) then
      status = 2041
      return
    end if
    if (.not. allocated(io%kc25_table)) then
      status = 1047
      return
    end if
    if (size(io%kc25_table, 1) < 27) then
      status = 2047
      return
    end if
    if (.not. allocated(io%ko25_table)) then
      status = 1048
      return
    end if
    if (size(io%ko25_table, 1) < 27) then
      status = 2048
      return
    end if
    if (.not. allocated(io%laim_table)) then
      status = 1049
      return
    end if
    if (size(io%laim_table, 1) < 27) then
      status = 2049
      return
    end if
    if (size(io%laim_table, 2) < 12) then
      status = 2049
      return
    end if
    if (.not. allocated(io%laimin_table)) then
      status = 1050
      return
    end if
    if (size(io%laimin_table, 1) < 27) then
      status = 2050
      return
    end if
    if (.not. allocated(io%ltovrc_table)) then
      status = 1051
      return
    end if
    if (size(io%ltovrc_table, 1) < 27) then
      status = 2051
      return
    end if
    if (.not. allocated(io%mfsno_table)) then
      status = 1052
      return
    end if
    if (size(io%mfsno_table, 1) < 27) then
      status = 2052
      return
    end if
    if (.not. allocated(io%mp_table)) then
      status = 1053
      return
    end if
    if (size(io%mp_table, 1) < 27) then
      status = 2053
      return
    end if
    if (.not. allocated(io%mrp_table)) then
      status = 1054
      return
    end if
    if (size(io%mrp_table, 1) < 27) then
      status = 2054
      return
    end if
    if (.not. allocated(io%nroot_table)) then
      status = 1055
      return
    end if
    if (size(io%nroot_table, 1) < 27) then
      status = 2055
      return
    end if
    if (.not. allocated(io%omegas_table)) then
      status = 1057
      return
    end if
    if (size(io%omegas_table, 1) < 2) then
      status = 2057
      return
    end if
    if (.not. allocated(io%psisat_table)) then
      status = 1058
      return
    end if
    if (size(io%psisat_table, 1) < 19) then
      status = 2058
      return
    end if
    if (.not. allocated(io%qe25_table)) then
      status = 1060
      return
    end if
    if (size(io%qe25_table, 1) < 27) then
      status = 2060
      return
    end if
    if (.not. allocated(io%quartz_table)) then
      status = 1061
      return
    end if
    if (size(io%quartz_table, 1) < 19) then
      status = 2061
      return
    end if
    if (.not. allocated(io%rc_table)) then
      status = 1062
      return
    end if
    if (size(io%rc_table, 1) < 27) then
      status = 2062
      return
    end if
    if (.not. allocated(io%rhol_table)) then
      status = 1065
      return
    end if
    if (size(io%rhol_table, 1) < 27) then
      status = 2065
      return
    end if
    if (size(io%rhol_table, 2) < 2) then
      status = 2065
      return
    end if
    if (.not. allocated(io%rhos_table)) then
      status = 1066
      return
    end if
    if (size(io%rhos_table, 1) < 27) then
      status = 2066
      return
    end if
    if (size(io%rhos_table, 2) < 2) then
      status = 2066
      return
    end if
    if (.not. allocated(io%rmf25_table)) then
      status = 1067
      return
    end if
    if (size(io%rmf25_table, 1) < 27) then
      status = 2067
      return
    end if
    if (.not. allocated(io%rmr25_table)) then
      status = 1068
      return
    end if
    if (size(io%rmr25_table, 1) < 27) then
      status = 2068
      return
    end if
    if (.not. allocated(io%rms25_table)) then
      status = 1069
      return
    end if
    if (size(io%rms25_table, 1) < 27) then
      status = 2069
      return
    end if
    if (.not. allocated(io%rswoodc_table)) then
      status = 1072
      return
    end if
    if (size(io%rswoodc_table, 1) < 27) then
      status = 2072
      return
    end if
    if (.not. allocated(io%rtovrc_table)) then
      status = 1073
      return
    end if
    if (size(io%rtovrc_table, 1) < 27) then
      status = 2073
      return
    end if
    if (.not. allocated(io%saim_table)) then
      status = 1074
      return
    end if
    if (size(io%saim_table, 1) < 27) then
      status = 2074
      return
    end if
    if (size(io%saim_table, 2) < 12) then
      status = 2074
      return
    end if
    if (.not. allocated(io%scffac_table)) then
      status = 1075
      return
    end if
    if (size(io%scffac_table, 1) < 27) then
      status = 2075
      return
    end if
    if (.not. allocated(io%sla_table)) then
      status = 1076
      return
    end if
    if (size(io%sla_table, 1) < 27) then
      status = 2076
      return
    end if
    if (.not. allocated(io%slope_table)) then
      status = 1077
      return
    end if
    if (size(io%slope_table, 1) < 9) then
      status = 2077
      return
    end if
    if (.not. allocated(io%smcmax_table)) then
      status = 1078
      return
    end if
    if (size(io%smcmax_table, 1) < 19) then
      status = 2078
      return
    end if
    if (.not. allocated(io%smcref_table)) then
      status = 1079
      return
    end if
    if (size(io%smcref_table, 1) < 19) then
      status = 2079
      return
    end if
    if (.not. allocated(io%smcwlt_table)) then
      status = 1080
      return
    end if
    if (size(io%smcwlt_table, 1) < 19) then
      status = 2080
      return
    end if
    if (.not. allocated(io%taul_table)) then
      status = 1094
      return
    end if
    if (size(io%taul_table, 1) < 27) then
      status = 2094
      return
    end if
    if (size(io%taul_table, 2) < 2) then
      status = 2094
      return
    end if
    if (.not. allocated(io%taus_table)) then
      status = 1095
      return
    end if
    if (size(io%taus_table, 1) < 27) then
      status = 2095
      return
    end if
    if (size(io%taus_table, 2) < 2) then
      status = 2095
      return
    end if
    if (.not. allocated(io%tdlef_table)) then
      status = 1096
      return
    end if
    if (size(io%tdlef_table, 1) < 27) then
      status = 2096
      return
    end if
    if (.not. allocated(io%tmin_table)) then
      status = 1097
      return
    end if
    if (size(io%tmin_table, 1) < 27) then
      status = 2097
      return
    end if
    if (.not. allocated(io%vcmx25_table)) then
      status = 1098
      return
    end if
    if (size(io%vcmx25_table, 1) < 27) then
      status = 2098
      return
    end if
    if (.not. allocated(io%wdpool_table)) then
      status = 1099
      return
    end if
    if (size(io%wdpool_table, 1) < 27) then
      status = 2099
      return
    end if
    if (.not. allocated(io%wrrat_table)) then
      status = 1100
      return
    end if
    if (size(io%wrrat_table, 1) < 27) then
      status = 2100
      return
    end if
    if (.not. allocated(io%wstrc_table)) then
      status = 1102
      return
    end if
    if (size(io%wstrc_table, 1) < 27) then
      status = 2102
      return
    end if
    if (.not. allocated(io%xl_table)) then
      status = 1103
      return
    end if
    if (size(io%xl_table, 1) < 27) then
      status = 2103
      return
    end if
    if (.not. allocated(io%xsamin_table)) then
      status = 1104
      return
    end if
    if (size(io%xsamin_table, 1) < 27) then
      status = 2104
      return
    end if
    if (.not. allocated(io%z0mvt_table)) then
      status = 1106
      return
    end if
    if (size(io%z0mvt_table, 1) < 27) then
      status = 2106
      return
    end if
    if (.not. allocated(io%bvic_table)) then
      status = 1115
      return
    end if
    if (size(io%bvic_table, 1) < 19) then
      status = 2115
      return
    end if
    if (.not. allocated(io%axaj_table)) then
      status = 1116
      return
    end if
    if (size(io%axaj_table, 1) < 19) then
      status = 2116
      return
    end if
    if (.not. allocated(io%bxaj_table)) then
      status = 1117
      return
    end if
    if (size(io%bxaj_table, 1) < 19) then
      status = 2117
      return
    end if
    if (.not. allocated(io%xxaj_table)) then
      status = 1118
      return
    end if
    if (size(io%xxaj_table, 1) < 19) then
      status = 2118
      return
    end if
    if (.not. allocated(io%bbvic_table)) then
      status = 1119
      return
    end if
    if (size(io%bbvic_table, 1) < 19) then
      status = 2119
      return
    end if
    if (.not. allocated(io%gdvic_table)) then
      status = 1120
      return
    end if
    if (size(io%gdvic_table, 1) < 19) then
      status = 2120
      return
    end if
    if (.not. allocated(io%bdvic_table)) then
      status = 1121
      return
    end if
    if (size(io%bdvic_table, 1) < 19) then
      status = 2121
      return
    end if
    if (.not. allocated(io%klat_fac_table)) then
      status = 1122
      return
    end if
    if (size(io%klat_fac_table, 1) < 19) then
      status = 2122
      return
    end if
    payload%akc_table = io%akc_table(1:27)
    payload%ako_table = io%ako_table(1:27)
    payload%albdry_table = io%albdry_table(1:8,1:2)
    payload%alblak_table = io%alblak_table(1:2)
    payload%albsat_table = io%albsat_table(1:8,1:2)
    payload%arm_table = io%arm_table(1:27)
    payload%avcmx_table = io%avcmx_table(1:27)
    payload%betads_table = io%betads_table
    payload%betais_table = io%betais_table
    payload%bexp_table = io%bexp_table(1:19)
    payload%bf_table = io%bf_table(1:27)
    payload%bp_table = io%bp_table(1:27)
    payload%c3_snowcompact_table = io%c3_snowcompact_table
    payload%c3psn_table = io%c3psn_table(1:27)
    payload%c4_snowcompact_table = io%c4_snowcompact_table
    payload%c5_snowcompact_table = io%c5_snowcompact_table
    payload%cbiom_table = io%cbiom_table(1:27)
    payload%ch2op_table = io%ch2op_table(1:27)
    payload%class_alb_new_table = io%class_alb_new_table
    payload%class_alb_ref_table = io%class_alb_ref_table
    payload%class_sno_age_table = io%class_sno_age_table
    payload%co2_table = io%co2_table
    payload%csoil_table = io%csoil_table
    payload%cwpvt_table = io%cwpvt_table(1:27)
    payload%czil_table = io%czil_table
    payload%den_table = io%den_table(1:27)
    payload%dilefc_table = io%dilefc_table(1:27)
    payload%dilefw_table = io%dilefw_table(1:27)
    payload%dksat_table = io%dksat_table(1:19)
    payload%dleaf_table = io%dleaf_table(1:27)
    payload%dm_snowcompact_table = io%dm_snowcompact_table
    payload%dwsat_table = io%dwsat_table(1:19)
    payload%eblforest_table = io%eblforest_table
    payload%eg_table = io%eg_table(1:2)
    payload%eice_table = io%eice_table
    payload%eta0_snowcompact_table = io%eta0_snowcompact_table
    payload%folnmx_table = io%folnmx_table(1:27)
    payload%fragr_table = io%fragr_table(1:27)
    payload%frzk_table = io%frzk_table
    payload%hvb_table = io%hvb_table(1:27)
    payload%hvt_table = io%hvt_table(1:27)
    payload%irr_frac_table = io%irr_frac_table
    payload%isbarren_table = io%isbarren_table
    payload%iscrop_table = io%iscrop_table
    payload%isice_table = io%isice_table
    payload%iswater_table = io%iswater_table
    payload%kc25_table = io%kc25_table(1:27)
    payload%ko25_table = io%ko25_table(1:27)
    payload%laim_table = io%laim_table(1:27,1:12)
    payload%laimin_table = io%laimin_table(1:27)
    payload%ltovrc_table = io%ltovrc_table(1:27)
    payload%mfsno_table = io%mfsno_table(1:27)
    payload%mp_table = io%mp_table(1:27)
    payload%mrp_table = io%mrp_table(1:27)
    payload%nroot_table = io%nroot_table(1:27)
    payload%o2_table = io%o2_table
    payload%omegas_table = io%omegas_table(1:2)
    payload%psisat_table = io%psisat_table(1:19)
    payload%psiwlt_table = io%psiwlt_table
    payload%qe25_table = io%qe25_table(1:27)
    payload%quartz_table = io%quartz_table(1:19)
    payload%rc_table = io%rc_table(1:27)
    payload%refdk_table = io%refdk_table
    payload%refkdt_table = io%refkdt_table
    payload%rhol_table = io%rhol_table(1:27,1:2)
    payload%rhos_table = io%rhos_table(1:27,1:2)
    payload%rmf25_table = io%rmf25_table(1:27)
    payload%rmr25_table = io%rmr25_table(1:27)
    payload%rms25_table = io%rms25_table(1:27)
    payload%rsurf_exp_table = io%rsurf_exp_table
    payload%rsurf_snow_table = io%rsurf_snow_table
    payload%rswoodc_table = io%rswoodc_table(1:27)
    payload%rtovrc_table = io%rtovrc_table(1:27)
    payload%saim_table = io%saim_table(1:27,1:12)
    payload%scffac_table = io%scffac_table(1:27)
    payload%sla_table = io%sla_table(1:27)
    payload%slope_table = io%slope_table(1:9)
    payload%smcmax_table = io%smcmax_table(1:19)
    payload%smcref_table = io%smcref_table(1:19)
    payload%smcwlt_table = io%smcwlt_table(1:19)
    payload%snliqmaxfrac_table = io%snliqmaxfrac_table
    payload%snow_emis_table = io%snow_emis_table
    payload%snow_ret_fac_table = io%snow_ret_fac_table
    payload%snowcompact_p1_ar24_table = io%snowcompact_p1_ar24_table
    payload%snowcompact_p2_ar24_table = io%snowcompact_p2_ar24_table
    payload%snowcompact_p3_ar24_table = io%snowcompact_p3_ar24_table
    payload%snowcompact_up_ar24_table = io%snowcompact_up_ar24_table
    payload%snowcompactb_ar24_table = io%snowcompactb_ar24_table
    payload%snowcompactm_ar24_table = io%snowcompactm_ar24_table
    payload%snowden_max_table = io%snowden_max_table
    payload%ssi_table = io%ssi_table
    payload%swemaxgla_table = io%swemaxgla_table
    payload%swemx_table = io%swemx_table
    payload%taul_table = io%taul_table(1:27,1:2)
    payload%taus_table = io%taus_table(1:27,1:2)
    payload%tdlef_table = io%tdlef_table(1:27)
    payload%tmin_table = io%tmin_table(1:27)
    payload%vcmx25_table = io%vcmx25_table(1:27)
    payload%wdpool_table = io%wdpool_table(1:27)
    payload%wrrat_table = io%wrrat_table(1:27)
    payload%wslmax_table = io%wslmax_table
    payload%wstrc_table = io%wstrc_table(1:27)
    payload%xl_table = io%xl_table(1:27)
    payload%xsamin_table = io%xsamin_table(1:27)
    payload%z0lake_table = io%z0lake_table
    payload%z0mvt_table = io%z0mvt_table(1:27)
    payload%z0sno_table = io%z0sno_table
    payload%z0soil_table = io%z0soil_table
    payload%zbot_table = io%zbot_table
    payload%drain_layer_opt_table = io%drain_layer_opt_table
    payload%timean_table = io%timean_table
    payload%fsatmx_table = io%fsatmx_table
    payload%rous_table = io%rous_table
    payload%cmic_table = io%cmic_table
    payload%bvic_table = io%bvic_table(1:19)
    payload%axaj_table = io%axaj_table(1:19)
    payload%bxaj_table = io%bxaj_table(1:19)
    payload%xxaj_table = io%xxaj_table(1:19)
    payload%bbvic_table = io%bbvic_table(1:19)
    payload%gdvic_table = io%gdvic_table(1:19)
    payload%bdvic_table = io%bdvic_table(1:19)
    payload%klat_fac_table = io%klat_fac_table(1:19)
    ! Bulk urban identifiers and glacier albedo use the same cached payload.
    payload%isurban_table = io%isurban_table
    payload%urbtype_beg = io%urbtype_beg
    if (.not. allocated(io%albice_table)) then
      status = 1125
      return
    end if
    if (size(io%albice_table, 1) < 2) then
      status = 2125
      return
    end if
    payload%albice_table = io%albice_table(1:2)
  end subroutine NoahmpGpuPackParameters

end module NoahmpGpuParameterPackMod

module NoahmpGpuDriverMod
  use NoahmpIOVarType, only : NoahmpIO_type, NoahmpIOdom
  use NoahmpGpuCapabilityMod, only : NoahmpGpuSetResident, NoahmpGpuResident
  use NoahmpGpuParameterPackMod, only : NoahmpGpuPackParameters, noahmp_c4_parameter_payload_type, &
    NoahmpC4PayloadEqual, NOAHMP_C4_PACK_OK, kind_noahmp, undefined_real
  use NoahmpGpuVarType, only : noahmp_type
  use NoahmpGpuStatusMod, only : noahmp_status_type, NOAHMP_STATUS_OK, NOAHMP_STAGE_NONE, &
    NOAHMP_STATUS_WARNING, NOAHMP_WARN_GLACIER_MELTED
  use NoahmpGpuSoaAllocMod, only : SoaAllocateAll, SoaDeallocateAll
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigVarInitMod, only : ConfigVarInitDefault
  use NoahmpGpuConfigVarInTransferMod, only : ConfigVarInTransfer
  use NoahmpGpuConfigVarOutTransferMod, only : ConfigVarOutTransfer
  use NoahmpGpuForcingVarInitMod, only : ForcingVarInitDefault
  use NoahmpGpuForcingVarInTransferMod, only : ForcingVarInTransfer
  use NoahmpGpuForcingVarOutTransferMod, only : ForcingVarOutTransfer
  use NoahmpGpuEnergyVarInitMod, only : EnergyVarInitDefault
  use NoahmpGpuEnergyVarInTransferMod, only : EnergyVarInTransfer
  use NoahmpGpuEnergyVarOutTransferMod, only : EnergyVarOutTransfer
  use NoahmpGpuWaterVarInitMod, only : WaterVarInitDefault
  use NoahmpGpuWaterVarInTransferMod, only : WaterVarInTransfer
  use NoahmpGpuWaterVarOutTransferMod, only : WaterVarOutTransfer
  use NoahmpGpuBiochemVarInitMod, only : BiochemVarInitDefault
  use NoahmpGpuBiochemVarInTransferMod, only : BiochemVarInTransfer
  use NoahmpGpuBiochemVarOutTransferMod, only : BiochemVarOutTransfer
  use NoahmpGpuMainMod, only : NoahmpMain
  use NoahmpGpuMainGlacierMod, only : NoahmpMainGlacier
  implicit none
  private
  public :: NoahmpGpuRun, NoahmpGpuResidencyInit, NoahmpGpuResidencyFinalize
  public :: NoahmpGpuIOAllocated, NoahmpGpuInputsToHost

  ! IO mappings are independent for every canonical NoahmpIOdom(inest).
  ! The generated SoA workspace remains serial and can be rebuilt on a nest
  ! switch without releasing either nest's IO mappings. Capability is unchanged.
  type :: ResidencyRecord
    logical :: present = .false.
    integer(kind=8) :: identity(7,201) = 0
  end type ResidencyRecord
  type(ResidencyRecord), save :: residency(size(NoahmpIOdom))

  ! One process owns one generated SoA allocation. A different IO allocation,
  ! tile, mask, table payload or static configuration invalidates this cache.
  integer, allocatable, save :: ColumnList(:,:) ! (1,c)=I, (2,c)=J; c is ColumnIndex
  type(noahmp_type), allocatable, save :: column_state(:)
  type(noahmp_status_type), allocatable, save :: status(:)
  type(noahmp_c4_parameter_payload_type), save :: parameters
  real(kind=kind_noahmp), allocatable, save :: mask_land(:,:), mask_ice(:,:), cached_lat(:)
  integer, allocatable, save :: cached_veg(:), cached_soil(:)
  integer, save :: bounds(4) = 0, ncol = 0, cached_slope = 0, cached_steps = 0
  integer, save :: cached_physics_options(7) = 0
  integer(kind=8), save :: owner = 0
  real(kind=kind_noahmp), save :: mask_threshold, cached_geometry(7)
  logical, save :: state_present = .false., config_valid = .false.
  ! Phase 22 item 3 (03_percol_cost): per-step host work removed from the land path. Runtime mask
  ! WRF_P22_OPT (default 31 = all on), bits: 1 skip the per-step whole-array update-self of the
  ! wrapper outputs (mem:managed: a prefetch whose pages the device output map faults back),
  ! 2 status reset/scan on the device, 4 config-cache check/refill on the device,
  ! 8 column-list mask check on the device, 16 skip the second zeroing of the ten accumulators
  ! (NoahmpDriverPrepare already zeroed them when SOIL_UPDATE_STEPS == 1).
  integer, save :: p22_opt = -1
  ! Phase 54: glacier-melted points already reported (tile bounds; upstream prints every step).
  logical, allocatable, save :: melt_reported(:,:)

  abstract interface
    subroutine HostMaskInterface(NoahmpIO)
      import :: NoahmpIO_type
      type(NoahmpIO_type), intent(inout) :: NoahmpIO
    end subroutine HostMaskInterface
    subroutine HostColumnInterface(NoahmpIO, grid_i, grid_j)
      import :: NoahmpIO_type
      type(NoahmpIO_type), intent(inout) :: NoahmpIO
      integer, intent(in) :: grid_i, grid_j
    end subroutine HostColumnInterface
  end interface
contains

  integer function NoahmpGpuDomain(NoahmpIO) result(domain_id)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    integer :: d
    domain_id = 0
    do d = 1, size(NoahmpIOdom)
      if (loc(NoahmpIO) == loc(NoahmpIOdom(d))) domain_id = d
    end do
    ! Unknown host-only IO instances have no GPU mapping to finalize.
  end function NoahmpGpuDomain

  subroutine NoahmpGpuResidencyInit(NoahmpIO)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer :: d
    integer(kind=8) :: identity(7,201)
    d = NoahmpGpuDomain(NoahmpIO)
    if (d == 0) error stop 'NOAHMP_GPU_RESIDENCY: noncanonical IO owner'
    if (.not. NoahmpGpuIOAllocated(NoahmpIO)) error stop 'NOAHMP_GPU_RESIDENCY: unallocated IO'
    call NoahmpGpuResidencyIdentity(NoahmpIO, identity)
    if (residency(d)%present) then
      if (any(identity /= residency(d)%identity)) then
        error stop 'NOAHMP_GPU_RESIDENCY: finalize BEFORE IO allocation/extent changes'
      end if
      return
    end if
    ! Guarded once per domain/allocation lifetime, including first entry after
    ! a restart or host fallback. ITIMESTEP need not start at one.
    ! The canonical parent enters before components; no whole-parent updates.
    !$acc enter data copyin(NoahmpIO)
    !$acc enter data copyin(NoahmpIO%acc_dwaterxy, NoahmpIO%acc_ecanxy, NoahmpIO%acc_edirxy, NoahmpIO%acc_etranixy)
    !$acc enter data copyin(NoahmpIO%acc_etranxy, NoahmpIO%acc_glaflwxy, NoahmpIO%acc_prcpxy, NoahmpIO%acc_qinsurxy)
    !$acc enter data copyin(NoahmpIO%acc_qsevaxy, NoahmpIO%acc_ssoilxy, NoahmpIO%acsnom, NoahmpIO%acsnow)
    !$acc enter data copyin(NoahmpIO%albedo, NoahmpIO%alboldxy, NoahmpIO%albsfcdifxy, NoahmpIO%albsfcdirxy)
    !$acc enter data copyin(NoahmpIO%albsnowdifxy, NoahmpIO%albsnowdirxy, NoahmpIO%albsoildifxy, NoahmpIO%albsoildirxy)
    !$acc enter data copyin(NoahmpIO%aparxy, NoahmpIO%bgapxy, NoahmpIO%canhsxy, NoahmpIO%canicexy)
    !$acc enter data copyin(NoahmpIO%canliqxy, NoahmpIO%canwat, NoahmpIO%chb2xy, NoahmpIO%chbxy)
    !$acc enter data copyin(NoahmpIO%chleafxy, NoahmpIO%chucxy, NoahmpIO%chv2xy, NoahmpIO%chvxy)
    !$acc enter data copyin(NoahmpIO%chxy, NoahmpIO%cmxy, NoahmpIO%coszen, NoahmpIO%cropcat)
    !$acc enter data copyin(NoahmpIO%deeprechxy, NoahmpIO%dz8w, NoahmpIO%eahxy, NoahmpIO%ecanxy)
    !$acc enter data copyin(NoahmpIO%edirxy, NoahmpIO%eflxbxy, NoahmpIO%emiss, NoahmpIO%etranxy)
    !$acc enter data copyin(NoahmpIO%evbxy, NoahmpIO%evcxy, NoahmpIO%evgxy, NoahmpIO%fastcpxy)
    !$acc enter data copyin(NoahmpIO%fifract, NoahmpIO%firaxy, NoahmpIO%forcplsm, NoahmpIO%forcqlsm)
    !$acc enter data copyin(NoahmpIO%forctlsm, NoahmpIO%forcwlsm, NoahmpIO%forczlsm, NoahmpIO%fpicexy)
    !$acc enter data copyin(NoahmpIO%fsaxy, NoahmpIO%fvegxy, NoahmpIO%fwetxy, NoahmpIO%gddxy)
    !$acc enter data copyin(NoahmpIO%ghbxy, NoahmpIO%ghvxy, NoahmpIO%glw, NoahmpIO%gppxy)
    !$acc enter data copyin(NoahmpIO%grainxy, NoahmpIO%grdflx, NoahmpIO%gvfmax, NoahmpIO%hfx)
    !$acc enter data copyin(NoahmpIO%irbxy, NoahmpIO%ircxy, NoahmpIO%ireloss, NoahmpIO%irfivol)
    !$acc enter data copyin(NoahmpIO%irfract, NoahmpIO%irgxy, NoahmpIO%irmivol, NoahmpIO%irnumfi)
    !$acc enter data copyin(NoahmpIO%irnummi, NoahmpIO%irnumsi, NoahmpIO%irrsplh, NoahmpIO%irsivol)
    !$acc enter data copyin(NoahmpIO%irwatfi, NoahmpIO%irwatmi, NoahmpIO%irwatsi, NoahmpIO%isltyp)
    !$acc enter data copyin(NoahmpIO%isnowxy, NoahmpIO%ivgtyp, NoahmpIO%lai, NoahmpIO%lfmassxy)
    !$acc enter data copyin(NoahmpIO%lh, NoahmpIO%mifract, NoahmpIO%mp_graup, NoahmpIO%mp_hail)
    !$acc enter data copyin(NoahmpIO%mp_rainc, NoahmpIO%mp_rainnc, NoahmpIO%mp_shcv, NoahmpIO%mp_snow)
    !$acc enter data copyin(NoahmpIO%neexy, NoahmpIO%nppxy, NoahmpIO%p8w, NoahmpIO%pahbxy)
    !$acc enter data copyin(NoahmpIO%pahgxy, NoahmpIO%pahvxy, NoahmpIO%pahxy, NoahmpIO%pgsxy)
    !$acc enter data copyin(NoahmpIO%pondingxy, NoahmpIO%psnxy, NoahmpIO%q2mbxy, NoahmpIO%q2mvxy)
    !$acc enter data copyin(NoahmpIO%qdewcxy, NoahmpIO%qdriprxy, NoahmpIO%qdripsxy, NoahmpIO%qevacxy)
    !$acc enter data copyin(NoahmpIO%qfrocxy, NoahmpIO%qfrzcxy, NoahmpIO%qfx, NoahmpIO%qintrxy)
    !$acc enter data copyin(NoahmpIO%qintsxy, NoahmpIO%qmeltcxy, NoahmpIO%qmeltxy, NoahmpIO%qrainxy)
    !$acc enter data copyin(NoahmpIO%qsfc, NoahmpIO%qsnbotxy, NoahmpIO%qsnfroxy, NoahmpIO%qsnowxy)
    !$acc enter data copyin(NoahmpIO%qsnsubxy, NoahmpIO%qsubcxy, NoahmpIO%qtdrain, NoahmpIO%qthrorxy)
    !$acc enter data copyin(NoahmpIO%qthrosxy, NoahmpIO%qv_curr, NoahmpIO%radswdirfrac, NoahmpIO%radswvisfrac)
    !$acc enter data copyin(NoahmpIO%rainbl, NoahmpIO%rainlsm, NoahmpIO%rechxy, NoahmpIO%rs)
    !$acc enter data copyin(NoahmpIO%rsshaxy, NoahmpIO%rssunxy, NoahmpIO%rtmassxy, NoahmpIO%runsbxy)
    !$acc enter data copyin(NoahmpIO%runsfxy, NoahmpIO%sagxy, NoahmpIO%savxy, NoahmpIO%sfcrunoff)
    !$acc enter data copyin(NoahmpIO%sh2o, NoahmpIO%shbxy, NoahmpIO%shcxy, NoahmpIO%shgxy)
    !$acc enter data copyin(NoahmpIO%sifract, NoahmpIO%smcwtdxy, NoahmpIO%smois, NoahmpIO%smoiseq)
    !$acc enter data copyin(NoahmpIO%smstav, NoahmpIO%smstot, NoahmpIO%sneqvoxy, NoahmpIO%snicexy)
    !$acc enter data copyin(NoahmpIO%snliqxy, NoahmpIO%snow, NoahmpIO%snowc, NoahmpIO%snowenergy)
    !$acc enter data copyin(NoahmpIO%snowh, NoahmpIO%snowlsm, NoahmpIO%soilenergy, NoahmpIO%sr)
    !$acc enter data copyin(NoahmpIO%stblcpxy, NoahmpIO%stmassxy, NoahmpIO%swdown, NoahmpIO%t2mbxy)
    !$acc enter data copyin(NoahmpIO%t2mvxy, NoahmpIO%t_phy, NoahmpIO%tahxy, NoahmpIO%taussxy)
    !$acc enter data copyin(NoahmpIO%td_fraction, NoahmpIO%tgbxy, NoahmpIO%tgvxy, NoahmpIO%tgxy)
    !$acc enter data copyin(NoahmpIO%tmn, NoahmpIO%tradxy, NoahmpIO%trxy, NoahmpIO%tsk)
    !$acc enter data copyin(NoahmpIO%tslb, NoahmpIO%tsnoxy, NoahmpIO%tvxy, NoahmpIO%u_phy)
    !$acc enter data copyin(NoahmpIO%udrunoff, NoahmpIO%v_phy, NoahmpIO%vegfra, NoahmpIO%waxy)
    !$acc enter data copyin(NoahmpIO%wgapxy, NoahmpIO%woodxy, NoahmpIO%wslakexy, NoahmpIO%wtxy)
    !$acc enter data copyin(NoahmpIO%xice, NoahmpIO%xland, NoahmpIO%xlat, NoahmpIO%xsaixy)
    !$acc enter data copyin(NoahmpIO%z0, NoahmpIO%znt, NoahmpIO%zsnsoxy, NoahmpIO%zsoil)
    !$acc enter data copyin(NoahmpIO%zwtxy)
#ifdef WRF_HYDRO
    ! Phase 49 H1 (carrier stage 15): the five WRF-Hydro exchange arrays join the residency set.
    !$acc enter data copyin(NoahmpIO%infxsrt, NoahmpIO%qtiledrain, NoahmpIO%sfcheadrt, NoahmpIO%soldrain)
    !$acc enter data copyin(NoahmpIO%zwatble2d)
#endif
    residency(d)%identity = identity
    residency(d)%present = .true.
    call NoahmpGpuSetResident(d, .true.)
  end subroutine NoahmpGpuResidencyInit

  subroutine NoahmpGpuResidencyFinalize(NoahmpIO, host_current, feedback_current)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    logical, optional, intent(in) :: host_current, feedback_current
    ! The capability refuses concurrent device launches. Serialize cleanup too,
    ! since host fallback may be entered by more than one WRF tile thread.
    !$omp critical(noahmp_residency_finalize)
    call NoahmpGpuResidencyFinalizeImpl(NoahmpIO, host_current, feedback_current)
    !$omp end critical(noahmp_residency_finalize)
  end subroutine NoahmpGpuResidencyFinalize

  subroutine NoahmpGpuResidencyFinalizeImpl(NoahmpIO, host_current, feedback_current)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    logical, optional, intent(in) :: host_current, feedback_current
    integer :: d
    integer(kind=8) :: identity(7,201)
    logical :: discard, feedback_on_host
    d = NoahmpGpuDomain(NoahmpIO)
    if (d == 0) return
    if (.not. residency(d)%present) return
    if (.not. NoahmpGpuIOAllocated(NoahmpIO)) error stop 'NOAHMP_GPU_RESIDENCY: finalized after deallocation'
    call NoahmpGpuResidencyIdentity(NoahmpIO, identity)
    if (any(identity /= residency(d)%identity)) error stop 'NOAHMP_GPU_RESIDENCY: finalized after reallocation'
    discard = .false.
    if (present(host_current)) discard = host_current
    feedback_on_host = .false.
    if (present(feedback_current)) feedback_on_host = feedback_current
    if (.not. discard) call NoahmpGpuInputsToHost(NoahmpIO, .true.)
    if (discard) then
      ! WRF input remapping does not own these two internal fractions.
      ! Capability/packing fallback needs them before the CPU input transfer;
      ! a completed host replay already synchronized and then updated them.
      if (.not. feedback_on_host) then
        !$acc update self(NoahmpIO%radswdirfrac, NoahmpIO%radswvisfrac)
      end if
      ! Exceptional host fallback/replay already owns current WRF inputs.
      ! Copying old device values over them would corrupt host execution.
    !$acc exit data delete(NoahmpIO%acc_dwaterxy, NoahmpIO%acc_ecanxy, NoahmpIO%acc_edirxy, NoahmpIO%acc_etranixy)
    !$acc exit data delete(NoahmpIO%acc_etranxy, NoahmpIO%acc_glaflwxy, NoahmpIO%acc_prcpxy, NoahmpIO%acc_qinsurxy)
    !$acc exit data delete(NoahmpIO%acc_qsevaxy, NoahmpIO%acc_ssoilxy, NoahmpIO%acsnom, NoahmpIO%acsnow)
    !$acc exit data delete(NoahmpIO%albedo, NoahmpIO%alboldxy, NoahmpIO%albsfcdifxy, NoahmpIO%albsfcdirxy)
    !$acc exit data delete(NoahmpIO%albsnowdifxy, NoahmpIO%albsnowdirxy, NoahmpIO%albsoildifxy, NoahmpIO%albsoildirxy)
    !$acc exit data delete(NoahmpIO%aparxy, NoahmpIO%bgapxy, NoahmpIO%canhsxy, NoahmpIO%canicexy)
    !$acc exit data delete(NoahmpIO%canliqxy, NoahmpIO%canwat, NoahmpIO%chb2xy, NoahmpIO%chbxy)
    !$acc exit data delete(NoahmpIO%chleafxy, NoahmpIO%chucxy, NoahmpIO%chv2xy, NoahmpIO%chvxy)
    !$acc exit data delete(NoahmpIO%chxy, NoahmpIO%cmxy, NoahmpIO%coszen, NoahmpIO%cropcat)
    !$acc exit data delete(NoahmpIO%deeprechxy, NoahmpIO%dz8w, NoahmpIO%eahxy, NoahmpIO%ecanxy)
    !$acc exit data delete(NoahmpIO%edirxy, NoahmpIO%eflxbxy, NoahmpIO%emiss, NoahmpIO%etranxy)
    !$acc exit data delete(NoahmpIO%evbxy, NoahmpIO%evcxy, NoahmpIO%evgxy, NoahmpIO%fastcpxy)
    !$acc exit data delete(NoahmpIO%fifract, NoahmpIO%firaxy, NoahmpIO%forcplsm, NoahmpIO%forcqlsm)
    !$acc exit data delete(NoahmpIO%forctlsm, NoahmpIO%forcwlsm, NoahmpIO%forczlsm, NoahmpIO%fpicexy)
    !$acc exit data delete(NoahmpIO%fsaxy, NoahmpIO%fvegxy, NoahmpIO%fwetxy, NoahmpIO%gddxy)
    !$acc exit data delete(NoahmpIO%ghbxy, NoahmpIO%ghvxy, NoahmpIO%glw, NoahmpIO%gppxy)
    !$acc exit data delete(NoahmpIO%grainxy, NoahmpIO%grdflx, NoahmpIO%gvfmax, NoahmpIO%hfx)
    !$acc exit data delete(NoahmpIO%irbxy, NoahmpIO%ircxy, NoahmpIO%ireloss, NoahmpIO%irfivol)
    !$acc exit data delete(NoahmpIO%irfract, NoahmpIO%irgxy, NoahmpIO%irmivol, NoahmpIO%irnumfi)
    !$acc exit data delete(NoahmpIO%irnummi, NoahmpIO%irnumsi, NoahmpIO%irrsplh, NoahmpIO%irsivol)
    !$acc exit data delete(NoahmpIO%irwatfi, NoahmpIO%irwatmi, NoahmpIO%irwatsi, NoahmpIO%isltyp)
    !$acc exit data delete(NoahmpIO%isnowxy, NoahmpIO%ivgtyp, NoahmpIO%lai, NoahmpIO%lfmassxy)
    !$acc exit data delete(NoahmpIO%lh, NoahmpIO%mifract, NoahmpIO%mp_graup, NoahmpIO%mp_hail)
    !$acc exit data delete(NoahmpIO%mp_rainc, NoahmpIO%mp_rainnc, NoahmpIO%mp_shcv, NoahmpIO%mp_snow)
    !$acc exit data delete(NoahmpIO%neexy, NoahmpIO%nppxy, NoahmpIO%p8w, NoahmpIO%pahbxy)
    !$acc exit data delete(NoahmpIO%pahgxy, NoahmpIO%pahvxy, NoahmpIO%pahxy, NoahmpIO%pgsxy)
    !$acc exit data delete(NoahmpIO%pondingxy, NoahmpIO%psnxy, NoahmpIO%q2mbxy, NoahmpIO%q2mvxy)
    !$acc exit data delete(NoahmpIO%qdewcxy, NoahmpIO%qdriprxy, NoahmpIO%qdripsxy, NoahmpIO%qevacxy)
    !$acc exit data delete(NoahmpIO%qfrocxy, NoahmpIO%qfrzcxy, NoahmpIO%qfx, NoahmpIO%qintrxy)
    !$acc exit data delete(NoahmpIO%qintsxy, NoahmpIO%qmeltcxy, NoahmpIO%qmeltxy, NoahmpIO%qrainxy)
    !$acc exit data delete(NoahmpIO%qsfc, NoahmpIO%qsnbotxy, NoahmpIO%qsnfroxy, NoahmpIO%qsnowxy)
    !$acc exit data delete(NoahmpIO%qsnsubxy, NoahmpIO%qsubcxy, NoahmpIO%qtdrain, NoahmpIO%qthrorxy)
    !$acc exit data delete(NoahmpIO%qthrosxy, NoahmpIO%qv_curr, NoahmpIO%radswdirfrac, NoahmpIO%radswvisfrac)
    !$acc exit data delete(NoahmpIO%rainbl, NoahmpIO%rainlsm, NoahmpIO%rechxy, NoahmpIO%rs)
    !$acc exit data delete(NoahmpIO%rsshaxy, NoahmpIO%rssunxy, NoahmpIO%rtmassxy, NoahmpIO%runsbxy)
    !$acc exit data delete(NoahmpIO%runsfxy, NoahmpIO%sagxy, NoahmpIO%savxy, NoahmpIO%sfcrunoff)
    !$acc exit data delete(NoahmpIO%sh2o, NoahmpIO%shbxy, NoahmpIO%shcxy, NoahmpIO%shgxy)
    !$acc exit data delete(NoahmpIO%sifract, NoahmpIO%smcwtdxy, NoahmpIO%smois, NoahmpIO%smoiseq)
    !$acc exit data delete(NoahmpIO%smstav, NoahmpIO%smstot, NoahmpIO%sneqvoxy, NoahmpIO%snicexy)
    !$acc exit data delete(NoahmpIO%snliqxy, NoahmpIO%snow, NoahmpIO%snowc, NoahmpIO%snowenergy)
    !$acc exit data delete(NoahmpIO%snowh, NoahmpIO%snowlsm, NoahmpIO%soilenergy, NoahmpIO%sr)
    !$acc exit data delete(NoahmpIO%stblcpxy, NoahmpIO%stmassxy, NoahmpIO%swdown, NoahmpIO%t2mbxy)
    !$acc exit data delete(NoahmpIO%t2mvxy, NoahmpIO%t_phy, NoahmpIO%tahxy, NoahmpIO%taussxy)
    !$acc exit data delete(NoahmpIO%td_fraction, NoahmpIO%tgbxy, NoahmpIO%tgvxy, NoahmpIO%tgxy)
    !$acc exit data delete(NoahmpIO%tmn, NoahmpIO%tradxy, NoahmpIO%trxy, NoahmpIO%tsk)
    !$acc exit data delete(NoahmpIO%tslb, NoahmpIO%tsnoxy, NoahmpIO%tvxy, NoahmpIO%u_phy)
    !$acc exit data delete(NoahmpIO%udrunoff, NoahmpIO%v_phy, NoahmpIO%vegfra, NoahmpIO%waxy)
    !$acc exit data delete(NoahmpIO%wgapxy, NoahmpIO%woodxy, NoahmpIO%wslakexy, NoahmpIO%wtxy)
    !$acc exit data delete(NoahmpIO%xice, NoahmpIO%xland, NoahmpIO%xlat, NoahmpIO%xsaixy)
    !$acc exit data delete(NoahmpIO%z0, NoahmpIO%znt, NoahmpIO%zsnsoxy, NoahmpIO%zsoil)
    !$acc exit data delete(NoahmpIO%zwtxy)
#ifdef WRF_HYDRO
    ! Phase 49 H1 (carrier stage 15): the five WRF-Hydro exchange arrays join the residency set.
    !$acc exit data delete(NoahmpIO%infxsrt, NoahmpIO%qtiledrain, NoahmpIO%sfcheadrt, NoahmpIO%soldrain)
    !$acc exit data delete(NoahmpIO%zwatble2d)
#endif
    else
      ! Normal shutdown/export: return final values before detaching components.
    !$acc exit data copyout(NoahmpIO%acc_dwaterxy, NoahmpIO%acc_ecanxy, NoahmpIO%acc_edirxy, NoahmpIO%acc_etranixy)
    !$acc exit data copyout(NoahmpIO%acc_etranxy, NoahmpIO%acc_glaflwxy, NoahmpIO%acc_prcpxy, NoahmpIO%acc_qinsurxy)
    !$acc exit data copyout(NoahmpIO%acc_qsevaxy, NoahmpIO%acc_ssoilxy, NoahmpIO%acsnom, NoahmpIO%acsnow)
    !$acc exit data copyout(NoahmpIO%albedo, NoahmpIO%alboldxy, NoahmpIO%albsfcdifxy, NoahmpIO%albsfcdirxy)
    !$acc exit data copyout(NoahmpIO%albsnowdifxy, NoahmpIO%albsnowdirxy, NoahmpIO%albsoildifxy, NoahmpIO%albsoildirxy)
    !$acc exit data copyout(NoahmpIO%aparxy, NoahmpIO%bgapxy, NoahmpIO%canhsxy, NoahmpIO%canicexy)
    !$acc exit data copyout(NoahmpIO%canliqxy, NoahmpIO%canwat, NoahmpIO%chb2xy, NoahmpIO%chbxy)
    !$acc exit data copyout(NoahmpIO%chleafxy, NoahmpIO%chucxy, NoahmpIO%chv2xy, NoahmpIO%chvxy)
    !$acc exit data copyout(NoahmpIO%chxy, NoahmpIO%cmxy, NoahmpIO%deeprechxy, NoahmpIO%eahxy)
    !$acc exit data copyout(NoahmpIO%ecanxy, NoahmpIO%edirxy, NoahmpIO%eflxbxy, NoahmpIO%emiss)
    !$acc exit data copyout(NoahmpIO%etranxy, NoahmpIO%evbxy, NoahmpIO%evcxy, NoahmpIO%evgxy)
    !$acc exit data copyout(NoahmpIO%fastcpxy, NoahmpIO%firaxy, NoahmpIO%forcplsm, NoahmpIO%forcqlsm)
    !$acc exit data copyout(NoahmpIO%forctlsm, NoahmpIO%forcwlsm, NoahmpIO%forczlsm, NoahmpIO%fpicexy)
    !$acc exit data copyout(NoahmpIO%fsaxy, NoahmpIO%fvegxy, NoahmpIO%fwetxy, NoahmpIO%gddxy)
    !$acc exit data copyout(NoahmpIO%ghbxy, NoahmpIO%ghvxy, NoahmpIO%gppxy, NoahmpIO%grainxy)
    !$acc exit data copyout(NoahmpIO%grdflx, NoahmpIO%hfx, NoahmpIO%irbxy, NoahmpIO%ircxy)
    !$acc exit data copyout(NoahmpIO%ireloss, NoahmpIO%irfivol, NoahmpIO%irgxy, NoahmpIO%irmivol)
    !$acc exit data copyout(NoahmpIO%irnumfi, NoahmpIO%irnummi, NoahmpIO%irnumsi, NoahmpIO%irrsplh)
    !$acc exit data copyout(NoahmpIO%irsivol, NoahmpIO%irwatfi, NoahmpIO%irwatmi, NoahmpIO%irwatsi)
    !$acc exit data copyout(NoahmpIO%isnowxy, NoahmpIO%lai, NoahmpIO%lfmassxy, NoahmpIO%lh)
    !$acc exit data copyout(NoahmpIO%neexy, NoahmpIO%nppxy, NoahmpIO%pahbxy, NoahmpIO%pahgxy)
    !$acc exit data copyout(NoahmpIO%pahvxy, NoahmpIO%pahxy, NoahmpIO%pgsxy, NoahmpIO%pondingxy)
    !$acc exit data copyout(NoahmpIO%psnxy, NoahmpIO%q2mbxy, NoahmpIO%q2mvxy, NoahmpIO%qdewcxy)
    !$acc exit data copyout(NoahmpIO%qdriprxy, NoahmpIO%qdripsxy, NoahmpIO%qevacxy, NoahmpIO%qfrocxy)
    !$acc exit data copyout(NoahmpIO%qfrzcxy, NoahmpIO%qfx, NoahmpIO%qintrxy, NoahmpIO%qintsxy)
    !$acc exit data copyout(NoahmpIO%qmeltcxy, NoahmpIO%qmeltxy, NoahmpIO%qrainxy, NoahmpIO%qsfc)
    !$acc exit data copyout(NoahmpIO%qsnbotxy, NoahmpIO%qsnfroxy, NoahmpIO%qsnowxy, NoahmpIO%qsnsubxy)
    !$acc exit data copyout(NoahmpIO%qsubcxy, NoahmpIO%qtdrain, NoahmpIO%qthrorxy, NoahmpIO%qthrosxy)
    !$acc exit data copyout(NoahmpIO%radswdirfrac, NoahmpIO%radswvisfrac, NoahmpIO%rainlsm, NoahmpIO%rechxy)
    !$acc exit data copyout(NoahmpIO%rs, NoahmpIO%rsshaxy, NoahmpIO%rssunxy, NoahmpIO%rtmassxy)
    !$acc exit data copyout(NoahmpIO%runsbxy, NoahmpIO%runsfxy, NoahmpIO%sagxy, NoahmpIO%savxy)
    !$acc exit data copyout(NoahmpIO%sfcrunoff, NoahmpIO%sh2o, NoahmpIO%shbxy, NoahmpIO%shcxy)
    !$acc exit data copyout(NoahmpIO%shgxy, NoahmpIO%smcwtdxy, NoahmpIO%smois, NoahmpIO%smstav)
    !$acc exit data copyout(NoahmpIO%smstot, NoahmpIO%sneqvoxy, NoahmpIO%snicexy, NoahmpIO%snliqxy)
    !$acc exit data copyout(NoahmpIO%snow, NoahmpIO%snowc, NoahmpIO%snowenergy, NoahmpIO%snowh)
    !$acc exit data copyout(NoahmpIO%snowlsm, NoahmpIO%soilenergy, NoahmpIO%stblcpxy, NoahmpIO%stmassxy)
    !$acc exit data copyout(NoahmpIO%t2mbxy, NoahmpIO%t2mvxy, NoahmpIO%tahxy, NoahmpIO%taussxy)
    !$acc exit data copyout(NoahmpIO%tgbxy, NoahmpIO%tgvxy, NoahmpIO%tgxy, NoahmpIO%tradxy)
    !$acc exit data copyout(NoahmpIO%trxy, NoahmpIO%tsk, NoahmpIO%tslb, NoahmpIO%tsnoxy)
    !$acc exit data copyout(NoahmpIO%tvxy, NoahmpIO%udrunoff, NoahmpIO%waxy, NoahmpIO%wgapxy)
    !$acc exit data copyout(NoahmpIO%woodxy, NoahmpIO%wslakexy, NoahmpIO%wtxy, NoahmpIO%xsaixy)
    !$acc exit data copyout(NoahmpIO%z0, NoahmpIO%znt, NoahmpIO%zsnsoxy, NoahmpIO%zwtxy)
#ifdef WRF_HYDRO
    ! Phase 49 H1 (carrier stage 15): the five WRF-Hydro exchange arrays join the residency set.
    !$acc exit data copyout(NoahmpIO%infxsrt, NoahmpIO%qtiledrain, NoahmpIO%soldrain)
    !$acc exit data delete(NoahmpIO%sfcheadrt, NoahmpIO%zwatble2d)
#endif
    !$acc exit data delete(NoahmpIO%coszen, NoahmpIO%cropcat, NoahmpIO%dz8w, NoahmpIO%fifract)
    !$acc exit data delete(NoahmpIO%glw, NoahmpIO%gvfmax, NoahmpIO%irfract, NoahmpIO%isltyp)
    !$acc exit data delete(NoahmpIO%ivgtyp, NoahmpIO%mifract, NoahmpIO%mp_graup, NoahmpIO%mp_hail)
    !$acc exit data delete(NoahmpIO%mp_rainc, NoahmpIO%mp_rainnc, NoahmpIO%mp_shcv, NoahmpIO%mp_snow)
    !$acc exit data delete(NoahmpIO%p8w, NoahmpIO%qv_curr, NoahmpIO%rainbl, NoahmpIO%sifract)
    !$acc exit data delete(NoahmpIO%smoiseq, NoahmpIO%sr, NoahmpIO%swdown, NoahmpIO%t_phy)
    !$acc exit data delete(NoahmpIO%td_fraction, NoahmpIO%tmn, NoahmpIO%u_phy, NoahmpIO%v_phy)
    !$acc exit data delete(NoahmpIO%vegfra, NoahmpIO%xice, NoahmpIO%xland, NoahmpIO%xlat)
    !$acc exit data delete(NoahmpIO%zsoil)
    end if
    !$acc exit data delete(NoahmpIO)
    residency(d)%present = .false.
    call NoahmpGpuSetResident(d, .false.)
    residency(d)%identity = 0
    if (owner == loc(NoahmpIO%XLAND)) call NoahmpGpuRelease()
    ! WRF has no shutdown call here. An integration owner can call this public
    ! routine for each initialized NoahmpIOdom(d) before deallocation/export.
    ! If never called, mappings survive to process exit (documented exit leak).
  end subroutine NoahmpGpuResidencyFinalizeImpl

  subroutine NoahmpGpuResidencyIdentity(NoahmpIO, identity)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    integer(kind=8), intent(out) :: identity(7,201)
    identity = 0
    identity(1,1) = loc(NoahmpIO%acc_dwaterxy)
    identity(2:3,1) = lbound(NoahmpIO%acc_dwaterxy)
    identity(4:5,1) = ubound(NoahmpIO%acc_dwaterxy)
    identity(1,2) = loc(NoahmpIO%acc_ecanxy)
    identity(2:3,2) = lbound(NoahmpIO%acc_ecanxy)
    identity(4:5,2) = ubound(NoahmpIO%acc_ecanxy)
    identity(1,3) = loc(NoahmpIO%acc_edirxy)
    identity(2:3,3) = lbound(NoahmpIO%acc_edirxy)
    identity(4:5,3) = ubound(NoahmpIO%acc_edirxy)
    identity(1,4) = loc(NoahmpIO%acc_etranixy)
    identity(2:4,4) = lbound(NoahmpIO%acc_etranixy)
    identity(5:7,4) = ubound(NoahmpIO%acc_etranixy)
    identity(1,5) = loc(NoahmpIO%acc_etranxy)
    identity(2:3,5) = lbound(NoahmpIO%acc_etranxy)
    identity(4:5,5) = ubound(NoahmpIO%acc_etranxy)
    identity(1,6) = loc(NoahmpIO%acc_glaflwxy)
    identity(2:3,6) = lbound(NoahmpIO%acc_glaflwxy)
    identity(4:5,6) = ubound(NoahmpIO%acc_glaflwxy)
    identity(1,7) = loc(NoahmpIO%acc_prcpxy)
    identity(2:3,7) = lbound(NoahmpIO%acc_prcpxy)
    identity(4:5,7) = ubound(NoahmpIO%acc_prcpxy)
    identity(1,8) = loc(NoahmpIO%acc_qinsurxy)
    identity(2:3,8) = lbound(NoahmpIO%acc_qinsurxy)
    identity(4:5,8) = ubound(NoahmpIO%acc_qinsurxy)
    identity(1,9) = loc(NoahmpIO%acc_qsevaxy)
    identity(2:3,9) = lbound(NoahmpIO%acc_qsevaxy)
    identity(4:5,9) = ubound(NoahmpIO%acc_qsevaxy)
    identity(1,10) = loc(NoahmpIO%acc_ssoilxy)
    identity(2:3,10) = lbound(NoahmpIO%acc_ssoilxy)
    identity(4:5,10) = ubound(NoahmpIO%acc_ssoilxy)
    identity(1,11) = loc(NoahmpIO%acsnom)
    identity(2:3,11) = lbound(NoahmpIO%acsnom)
    identity(4:5,11) = ubound(NoahmpIO%acsnom)
    identity(1,12) = loc(NoahmpIO%acsnow)
    identity(2:3,12) = lbound(NoahmpIO%acsnow)
    identity(4:5,12) = ubound(NoahmpIO%acsnow)
    identity(1,13) = loc(NoahmpIO%albedo)
    identity(2:3,13) = lbound(NoahmpIO%albedo)
    identity(4:5,13) = ubound(NoahmpIO%albedo)
    identity(1,14) = loc(NoahmpIO%alboldxy)
    identity(2:3,14) = lbound(NoahmpIO%alboldxy)
    identity(4:5,14) = ubound(NoahmpIO%alboldxy)
    identity(1,15) = loc(NoahmpIO%albsfcdifxy)
    identity(2:4,15) = lbound(NoahmpIO%albsfcdifxy)
    identity(5:7,15) = ubound(NoahmpIO%albsfcdifxy)
    identity(1,16) = loc(NoahmpIO%albsfcdirxy)
    identity(2:4,16) = lbound(NoahmpIO%albsfcdirxy)
    identity(5:7,16) = ubound(NoahmpIO%albsfcdirxy)
    identity(1,17) = loc(NoahmpIO%albsnowdifxy)
    identity(2:4,17) = lbound(NoahmpIO%albsnowdifxy)
    identity(5:7,17) = ubound(NoahmpIO%albsnowdifxy)
    identity(1,18) = loc(NoahmpIO%albsnowdirxy)
    identity(2:4,18) = lbound(NoahmpIO%albsnowdirxy)
    identity(5:7,18) = ubound(NoahmpIO%albsnowdirxy)
    identity(1,19) = loc(NoahmpIO%albsoildifxy)
    identity(2:4,19) = lbound(NoahmpIO%albsoildifxy)
    identity(5:7,19) = ubound(NoahmpIO%albsoildifxy)
    identity(1,20) = loc(NoahmpIO%albsoildirxy)
    identity(2:4,20) = lbound(NoahmpIO%albsoildirxy)
    identity(5:7,20) = ubound(NoahmpIO%albsoildirxy)
    identity(1,21) = loc(NoahmpIO%aparxy)
    identity(2:3,21) = lbound(NoahmpIO%aparxy)
    identity(4:5,21) = ubound(NoahmpIO%aparxy)
    identity(1,22) = loc(NoahmpIO%bgapxy)
    identity(2:3,22) = lbound(NoahmpIO%bgapxy)
    identity(4:5,22) = ubound(NoahmpIO%bgapxy)
    identity(1,23) = loc(NoahmpIO%canhsxy)
    identity(2:3,23) = lbound(NoahmpIO%canhsxy)
    identity(4:5,23) = ubound(NoahmpIO%canhsxy)
    identity(1,24) = loc(NoahmpIO%canicexy)
    identity(2:3,24) = lbound(NoahmpIO%canicexy)
    identity(4:5,24) = ubound(NoahmpIO%canicexy)
    identity(1,25) = loc(NoahmpIO%canliqxy)
    identity(2:3,25) = lbound(NoahmpIO%canliqxy)
    identity(4:5,25) = ubound(NoahmpIO%canliqxy)
    identity(1,26) = loc(NoahmpIO%canwat)
    identity(2:3,26) = lbound(NoahmpIO%canwat)
    identity(4:5,26) = ubound(NoahmpIO%canwat)
    identity(1,27) = loc(NoahmpIO%chb2xy)
    identity(2:3,27) = lbound(NoahmpIO%chb2xy)
    identity(4:5,27) = ubound(NoahmpIO%chb2xy)
    identity(1,28) = loc(NoahmpIO%chbxy)
    identity(2:3,28) = lbound(NoahmpIO%chbxy)
    identity(4:5,28) = ubound(NoahmpIO%chbxy)
    identity(1,29) = loc(NoahmpIO%chleafxy)
    identity(2:3,29) = lbound(NoahmpIO%chleafxy)
    identity(4:5,29) = ubound(NoahmpIO%chleafxy)
    identity(1,30) = loc(NoahmpIO%chucxy)
    identity(2:3,30) = lbound(NoahmpIO%chucxy)
    identity(4:5,30) = ubound(NoahmpIO%chucxy)
    identity(1,31) = loc(NoahmpIO%chv2xy)
    identity(2:3,31) = lbound(NoahmpIO%chv2xy)
    identity(4:5,31) = ubound(NoahmpIO%chv2xy)
    identity(1,32) = loc(NoahmpIO%chvxy)
    identity(2:3,32) = lbound(NoahmpIO%chvxy)
    identity(4:5,32) = ubound(NoahmpIO%chvxy)
    identity(1,33) = loc(NoahmpIO%chxy)
    identity(2:3,33) = lbound(NoahmpIO%chxy)
    identity(4:5,33) = ubound(NoahmpIO%chxy)
    identity(1,34) = loc(NoahmpIO%cmxy)
    identity(2:3,34) = lbound(NoahmpIO%cmxy)
    identity(4:5,34) = ubound(NoahmpIO%cmxy)
    identity(1,35) = loc(NoahmpIO%coszen)
    identity(2:3,35) = lbound(NoahmpIO%coszen)
    identity(4:5,35) = ubound(NoahmpIO%coszen)
    identity(1,36) = loc(NoahmpIO%cropcat)
    identity(2:3,36) = lbound(NoahmpIO%cropcat)
    identity(4:5,36) = ubound(NoahmpIO%cropcat)
    identity(1,37) = loc(NoahmpIO%deeprechxy)
    identity(2:3,37) = lbound(NoahmpIO%deeprechxy)
    identity(4:5,37) = ubound(NoahmpIO%deeprechxy)
    identity(1,38) = loc(NoahmpIO%dz8w)
    identity(2:4,38) = lbound(NoahmpIO%dz8w)
    identity(5:7,38) = ubound(NoahmpIO%dz8w)
    identity(1,39) = loc(NoahmpIO%eahxy)
    identity(2:3,39) = lbound(NoahmpIO%eahxy)
    identity(4:5,39) = ubound(NoahmpIO%eahxy)
    identity(1,40) = loc(NoahmpIO%ecanxy)
    identity(2:3,40) = lbound(NoahmpIO%ecanxy)
    identity(4:5,40) = ubound(NoahmpIO%ecanxy)
    identity(1,41) = loc(NoahmpIO%edirxy)
    identity(2:3,41) = lbound(NoahmpIO%edirxy)
    identity(4:5,41) = ubound(NoahmpIO%edirxy)
    identity(1,42) = loc(NoahmpIO%eflxbxy)
    identity(2:3,42) = lbound(NoahmpIO%eflxbxy)
    identity(4:5,42) = ubound(NoahmpIO%eflxbxy)
    identity(1,43) = loc(NoahmpIO%emiss)
    identity(2:3,43) = lbound(NoahmpIO%emiss)
    identity(4:5,43) = ubound(NoahmpIO%emiss)
    identity(1,44) = loc(NoahmpIO%etranxy)
    identity(2:3,44) = lbound(NoahmpIO%etranxy)
    identity(4:5,44) = ubound(NoahmpIO%etranxy)
    identity(1,45) = loc(NoahmpIO%evbxy)
    identity(2:3,45) = lbound(NoahmpIO%evbxy)
    identity(4:5,45) = ubound(NoahmpIO%evbxy)
    identity(1,46) = loc(NoahmpIO%evcxy)
    identity(2:3,46) = lbound(NoahmpIO%evcxy)
    identity(4:5,46) = ubound(NoahmpIO%evcxy)
    identity(1,47) = loc(NoahmpIO%evgxy)
    identity(2:3,47) = lbound(NoahmpIO%evgxy)
    identity(4:5,47) = ubound(NoahmpIO%evgxy)
    identity(1,48) = loc(NoahmpIO%fastcpxy)
    identity(2:3,48) = lbound(NoahmpIO%fastcpxy)
    identity(4:5,48) = ubound(NoahmpIO%fastcpxy)
    identity(1,49) = loc(NoahmpIO%fifract)
    identity(2:3,49) = lbound(NoahmpIO%fifract)
    identity(4:5,49) = ubound(NoahmpIO%fifract)
    identity(1,50) = loc(NoahmpIO%firaxy)
    identity(2:3,50) = lbound(NoahmpIO%firaxy)
    identity(4:5,50) = ubound(NoahmpIO%firaxy)
    identity(1,51) = loc(NoahmpIO%forcplsm)
    identity(2:3,51) = lbound(NoahmpIO%forcplsm)
    identity(4:5,51) = ubound(NoahmpIO%forcplsm)
    identity(1,52) = loc(NoahmpIO%forcqlsm)
    identity(2:3,52) = lbound(NoahmpIO%forcqlsm)
    identity(4:5,52) = ubound(NoahmpIO%forcqlsm)
    identity(1,53) = loc(NoahmpIO%forctlsm)
    identity(2:3,53) = lbound(NoahmpIO%forctlsm)
    identity(4:5,53) = ubound(NoahmpIO%forctlsm)
    identity(1,54) = loc(NoahmpIO%forcwlsm)
    identity(2:3,54) = lbound(NoahmpIO%forcwlsm)
    identity(4:5,54) = ubound(NoahmpIO%forcwlsm)
    identity(1,55) = loc(NoahmpIO%forczlsm)
    identity(2:3,55) = lbound(NoahmpIO%forczlsm)
    identity(4:5,55) = ubound(NoahmpIO%forczlsm)
    identity(1,56) = loc(NoahmpIO%fpicexy)
    identity(2:3,56) = lbound(NoahmpIO%fpicexy)
    identity(4:5,56) = ubound(NoahmpIO%fpicexy)
    identity(1,57) = loc(NoahmpIO%fsaxy)
    identity(2:3,57) = lbound(NoahmpIO%fsaxy)
    identity(4:5,57) = ubound(NoahmpIO%fsaxy)
    identity(1,58) = loc(NoahmpIO%fvegxy)
    identity(2:3,58) = lbound(NoahmpIO%fvegxy)
    identity(4:5,58) = ubound(NoahmpIO%fvegxy)
    identity(1,59) = loc(NoahmpIO%fwetxy)
    identity(2:3,59) = lbound(NoahmpIO%fwetxy)
    identity(4:5,59) = ubound(NoahmpIO%fwetxy)
    identity(1,60) = loc(NoahmpIO%gddxy)
    identity(2:3,60) = lbound(NoahmpIO%gddxy)
    identity(4:5,60) = ubound(NoahmpIO%gddxy)
    identity(1,61) = loc(NoahmpIO%ghbxy)
    identity(2:3,61) = lbound(NoahmpIO%ghbxy)
    identity(4:5,61) = ubound(NoahmpIO%ghbxy)
    identity(1,62) = loc(NoahmpIO%ghvxy)
    identity(2:3,62) = lbound(NoahmpIO%ghvxy)
    identity(4:5,62) = ubound(NoahmpIO%ghvxy)
    identity(1,63) = loc(NoahmpIO%glw)
    identity(2:3,63) = lbound(NoahmpIO%glw)
    identity(4:5,63) = ubound(NoahmpIO%glw)
    identity(1,64) = loc(NoahmpIO%gppxy)
    identity(2:3,64) = lbound(NoahmpIO%gppxy)
    identity(4:5,64) = ubound(NoahmpIO%gppxy)
    identity(1,65) = loc(NoahmpIO%grainxy)
    identity(2:3,65) = lbound(NoahmpIO%grainxy)
    identity(4:5,65) = ubound(NoahmpIO%grainxy)
    identity(1,66) = loc(NoahmpIO%grdflx)
    identity(2:3,66) = lbound(NoahmpIO%grdflx)
    identity(4:5,66) = ubound(NoahmpIO%grdflx)
    identity(1,67) = loc(NoahmpIO%gvfmax)
    identity(2:3,67) = lbound(NoahmpIO%gvfmax)
    identity(4:5,67) = ubound(NoahmpIO%gvfmax)
    identity(1,68) = loc(NoahmpIO%hfx)
    identity(2:3,68) = lbound(NoahmpIO%hfx)
    identity(4:5,68) = ubound(NoahmpIO%hfx)
    identity(1,69) = loc(NoahmpIO%irbxy)
    identity(2:3,69) = lbound(NoahmpIO%irbxy)
    identity(4:5,69) = ubound(NoahmpIO%irbxy)
    identity(1,70) = loc(NoahmpIO%ircxy)
    identity(2:3,70) = lbound(NoahmpIO%ircxy)
    identity(4:5,70) = ubound(NoahmpIO%ircxy)
    identity(1,71) = loc(NoahmpIO%ireloss)
    identity(2:3,71) = lbound(NoahmpIO%ireloss)
    identity(4:5,71) = ubound(NoahmpIO%ireloss)
    identity(1,72) = loc(NoahmpIO%irfivol)
    identity(2:3,72) = lbound(NoahmpIO%irfivol)
    identity(4:5,72) = ubound(NoahmpIO%irfivol)
    identity(1,73) = loc(NoahmpIO%irfract)
    identity(2:3,73) = lbound(NoahmpIO%irfract)
    identity(4:5,73) = ubound(NoahmpIO%irfract)
    identity(1,74) = loc(NoahmpIO%irgxy)
    identity(2:3,74) = lbound(NoahmpIO%irgxy)
    identity(4:5,74) = ubound(NoahmpIO%irgxy)
    identity(1,75) = loc(NoahmpIO%irmivol)
    identity(2:3,75) = lbound(NoahmpIO%irmivol)
    identity(4:5,75) = ubound(NoahmpIO%irmivol)
    identity(1,76) = loc(NoahmpIO%irnumfi)
    identity(2:3,76) = lbound(NoahmpIO%irnumfi)
    identity(4:5,76) = ubound(NoahmpIO%irnumfi)
    identity(1,77) = loc(NoahmpIO%irnummi)
    identity(2:3,77) = lbound(NoahmpIO%irnummi)
    identity(4:5,77) = ubound(NoahmpIO%irnummi)
    identity(1,78) = loc(NoahmpIO%irnumsi)
    identity(2:3,78) = lbound(NoahmpIO%irnumsi)
    identity(4:5,78) = ubound(NoahmpIO%irnumsi)
    identity(1,79) = loc(NoahmpIO%irrsplh)
    identity(2:3,79) = lbound(NoahmpIO%irrsplh)
    identity(4:5,79) = ubound(NoahmpIO%irrsplh)
    identity(1,80) = loc(NoahmpIO%irsivol)
    identity(2:3,80) = lbound(NoahmpIO%irsivol)
    identity(4:5,80) = ubound(NoahmpIO%irsivol)
    identity(1,81) = loc(NoahmpIO%irwatfi)
    identity(2:3,81) = lbound(NoahmpIO%irwatfi)
    identity(4:5,81) = ubound(NoahmpIO%irwatfi)
    identity(1,82) = loc(NoahmpIO%irwatmi)
    identity(2:3,82) = lbound(NoahmpIO%irwatmi)
    identity(4:5,82) = ubound(NoahmpIO%irwatmi)
    identity(1,83) = loc(NoahmpIO%irwatsi)
    identity(2:3,83) = lbound(NoahmpIO%irwatsi)
    identity(4:5,83) = ubound(NoahmpIO%irwatsi)
    identity(1,84) = loc(NoahmpIO%isltyp)
    identity(2:3,84) = lbound(NoahmpIO%isltyp)
    identity(4:5,84) = ubound(NoahmpIO%isltyp)
    identity(1,85) = loc(NoahmpIO%isnowxy)
    identity(2:3,85) = lbound(NoahmpIO%isnowxy)
    identity(4:5,85) = ubound(NoahmpIO%isnowxy)
    identity(1,86) = loc(NoahmpIO%ivgtyp)
    identity(2:3,86) = lbound(NoahmpIO%ivgtyp)
    identity(4:5,86) = ubound(NoahmpIO%ivgtyp)
    identity(1,87) = loc(NoahmpIO%lai)
    identity(2:3,87) = lbound(NoahmpIO%lai)
    identity(4:5,87) = ubound(NoahmpIO%lai)
    identity(1,88) = loc(NoahmpIO%lfmassxy)
    identity(2:3,88) = lbound(NoahmpIO%lfmassxy)
    identity(4:5,88) = ubound(NoahmpIO%lfmassxy)
    identity(1,89) = loc(NoahmpIO%lh)
    identity(2:3,89) = lbound(NoahmpIO%lh)
    identity(4:5,89) = ubound(NoahmpIO%lh)
    identity(1,90) = loc(NoahmpIO%mifract)
    identity(2:3,90) = lbound(NoahmpIO%mifract)
    identity(4:5,90) = ubound(NoahmpIO%mifract)
    identity(1,91) = loc(NoahmpIO%mp_graup)
    identity(2:3,91) = lbound(NoahmpIO%mp_graup)
    identity(4:5,91) = ubound(NoahmpIO%mp_graup)
    identity(1,92) = loc(NoahmpIO%mp_hail)
    identity(2:3,92) = lbound(NoahmpIO%mp_hail)
    identity(4:5,92) = ubound(NoahmpIO%mp_hail)
    identity(1,93) = loc(NoahmpIO%mp_rainc)
    identity(2:3,93) = lbound(NoahmpIO%mp_rainc)
    identity(4:5,93) = ubound(NoahmpIO%mp_rainc)
    identity(1,94) = loc(NoahmpIO%mp_rainnc)
    identity(2:3,94) = lbound(NoahmpIO%mp_rainnc)
    identity(4:5,94) = ubound(NoahmpIO%mp_rainnc)
    identity(1,95) = loc(NoahmpIO%mp_shcv)
    identity(2:3,95) = lbound(NoahmpIO%mp_shcv)
    identity(4:5,95) = ubound(NoahmpIO%mp_shcv)
    identity(1,96) = loc(NoahmpIO%mp_snow)
    identity(2:3,96) = lbound(NoahmpIO%mp_snow)
    identity(4:5,96) = ubound(NoahmpIO%mp_snow)
    identity(1,97) = loc(NoahmpIO%neexy)
    identity(2:3,97) = lbound(NoahmpIO%neexy)
    identity(4:5,97) = ubound(NoahmpIO%neexy)
    identity(1,98) = loc(NoahmpIO%nppxy)
    identity(2:3,98) = lbound(NoahmpIO%nppxy)
    identity(4:5,98) = ubound(NoahmpIO%nppxy)
    identity(1,99) = loc(NoahmpIO%p8w)
    identity(2:4,99) = lbound(NoahmpIO%p8w)
    identity(5:7,99) = ubound(NoahmpIO%p8w)
    identity(1,100) = loc(NoahmpIO%pahbxy)
    identity(2:3,100) = lbound(NoahmpIO%pahbxy)
    identity(4:5,100) = ubound(NoahmpIO%pahbxy)
    identity(1,101) = loc(NoahmpIO%pahgxy)
    identity(2:3,101) = lbound(NoahmpIO%pahgxy)
    identity(4:5,101) = ubound(NoahmpIO%pahgxy)
    identity(1,102) = loc(NoahmpIO%pahvxy)
    identity(2:3,102) = lbound(NoahmpIO%pahvxy)
    identity(4:5,102) = ubound(NoahmpIO%pahvxy)
    identity(1,103) = loc(NoahmpIO%pahxy)
    identity(2:3,103) = lbound(NoahmpIO%pahxy)
    identity(4:5,103) = ubound(NoahmpIO%pahxy)
    identity(1,104) = loc(NoahmpIO%pgsxy)
    identity(2:3,104) = lbound(NoahmpIO%pgsxy)
    identity(4:5,104) = ubound(NoahmpIO%pgsxy)
    identity(1,105) = loc(NoahmpIO%pondingxy)
    identity(2:3,105) = lbound(NoahmpIO%pondingxy)
    identity(4:5,105) = ubound(NoahmpIO%pondingxy)
    identity(1,106) = loc(NoahmpIO%psnxy)
    identity(2:3,106) = lbound(NoahmpIO%psnxy)
    identity(4:5,106) = ubound(NoahmpIO%psnxy)
    identity(1,107) = loc(NoahmpIO%q2mbxy)
    identity(2:3,107) = lbound(NoahmpIO%q2mbxy)
    identity(4:5,107) = ubound(NoahmpIO%q2mbxy)
    identity(1,108) = loc(NoahmpIO%q2mvxy)
    identity(2:3,108) = lbound(NoahmpIO%q2mvxy)
    identity(4:5,108) = ubound(NoahmpIO%q2mvxy)
    identity(1,109) = loc(NoahmpIO%qdewcxy)
    identity(2:3,109) = lbound(NoahmpIO%qdewcxy)
    identity(4:5,109) = ubound(NoahmpIO%qdewcxy)
    identity(1,110) = loc(NoahmpIO%qdriprxy)
    identity(2:3,110) = lbound(NoahmpIO%qdriprxy)
    identity(4:5,110) = ubound(NoahmpIO%qdriprxy)
    identity(1,111) = loc(NoahmpIO%qdripsxy)
    identity(2:3,111) = lbound(NoahmpIO%qdripsxy)
    identity(4:5,111) = ubound(NoahmpIO%qdripsxy)
    identity(1,112) = loc(NoahmpIO%qevacxy)
    identity(2:3,112) = lbound(NoahmpIO%qevacxy)
    identity(4:5,112) = ubound(NoahmpIO%qevacxy)
    identity(1,113) = loc(NoahmpIO%qfrocxy)
    identity(2:3,113) = lbound(NoahmpIO%qfrocxy)
    identity(4:5,113) = ubound(NoahmpIO%qfrocxy)
    identity(1,114) = loc(NoahmpIO%qfrzcxy)
    identity(2:3,114) = lbound(NoahmpIO%qfrzcxy)
    identity(4:5,114) = ubound(NoahmpIO%qfrzcxy)
    identity(1,115) = loc(NoahmpIO%qfx)
    identity(2:3,115) = lbound(NoahmpIO%qfx)
    identity(4:5,115) = ubound(NoahmpIO%qfx)
    identity(1,116) = loc(NoahmpIO%qintrxy)
    identity(2:3,116) = lbound(NoahmpIO%qintrxy)
    identity(4:5,116) = ubound(NoahmpIO%qintrxy)
    identity(1,117) = loc(NoahmpIO%qintsxy)
    identity(2:3,117) = lbound(NoahmpIO%qintsxy)
    identity(4:5,117) = ubound(NoahmpIO%qintsxy)
    identity(1,118) = loc(NoahmpIO%qmeltcxy)
    identity(2:3,118) = lbound(NoahmpIO%qmeltcxy)
    identity(4:5,118) = ubound(NoahmpIO%qmeltcxy)
    identity(1,119) = loc(NoahmpIO%qmeltxy)
    identity(2:3,119) = lbound(NoahmpIO%qmeltxy)
    identity(4:5,119) = ubound(NoahmpIO%qmeltxy)
    identity(1,120) = loc(NoahmpIO%qrainxy)
    identity(2:3,120) = lbound(NoahmpIO%qrainxy)
    identity(4:5,120) = ubound(NoahmpIO%qrainxy)
    identity(1,121) = loc(NoahmpIO%qsfc)
    identity(2:3,121) = lbound(NoahmpIO%qsfc)
    identity(4:5,121) = ubound(NoahmpIO%qsfc)
    identity(1,122) = loc(NoahmpIO%qsnbotxy)
    identity(2:3,122) = lbound(NoahmpIO%qsnbotxy)
    identity(4:5,122) = ubound(NoahmpIO%qsnbotxy)
    identity(1,123) = loc(NoahmpIO%qsnfroxy)
    identity(2:3,123) = lbound(NoahmpIO%qsnfroxy)
    identity(4:5,123) = ubound(NoahmpIO%qsnfroxy)
    identity(1,124) = loc(NoahmpIO%qsnowxy)
    identity(2:3,124) = lbound(NoahmpIO%qsnowxy)
    identity(4:5,124) = ubound(NoahmpIO%qsnowxy)
    identity(1,125) = loc(NoahmpIO%qsnsubxy)
    identity(2:3,125) = lbound(NoahmpIO%qsnsubxy)
    identity(4:5,125) = ubound(NoahmpIO%qsnsubxy)
    identity(1,126) = loc(NoahmpIO%qsubcxy)
    identity(2:3,126) = lbound(NoahmpIO%qsubcxy)
    identity(4:5,126) = ubound(NoahmpIO%qsubcxy)
    identity(1,127) = loc(NoahmpIO%qtdrain)
    identity(2:3,127) = lbound(NoahmpIO%qtdrain)
    identity(4:5,127) = ubound(NoahmpIO%qtdrain)
    identity(1,128) = loc(NoahmpIO%qthrorxy)
    identity(2:3,128) = lbound(NoahmpIO%qthrorxy)
    identity(4:5,128) = ubound(NoahmpIO%qthrorxy)
    identity(1,129) = loc(NoahmpIO%qthrosxy)
    identity(2:3,129) = lbound(NoahmpIO%qthrosxy)
    identity(4:5,129) = ubound(NoahmpIO%qthrosxy)
    identity(1,130) = loc(NoahmpIO%qv_curr)
    identity(2:4,130) = lbound(NoahmpIO%qv_curr)
    identity(5:7,130) = ubound(NoahmpIO%qv_curr)
    identity(1,131) = loc(NoahmpIO%radswdirfrac)
    identity(2:3,131) = lbound(NoahmpIO%radswdirfrac)
    identity(4:5,131) = ubound(NoahmpIO%radswdirfrac)
    identity(1,132) = loc(NoahmpIO%radswvisfrac)
    identity(2:3,132) = lbound(NoahmpIO%radswvisfrac)
    identity(4:5,132) = ubound(NoahmpIO%radswvisfrac)
    identity(1,133) = loc(NoahmpIO%rainbl)
    identity(2:3,133) = lbound(NoahmpIO%rainbl)
    identity(4:5,133) = ubound(NoahmpIO%rainbl)
    identity(1,134) = loc(NoahmpIO%rainlsm)
    identity(2:3,134) = lbound(NoahmpIO%rainlsm)
    identity(4:5,134) = ubound(NoahmpIO%rainlsm)
    identity(1,135) = loc(NoahmpIO%rechxy)
    identity(2:3,135) = lbound(NoahmpIO%rechxy)
    identity(4:5,135) = ubound(NoahmpIO%rechxy)
    identity(1,136) = loc(NoahmpIO%rs)
    identity(2:3,136) = lbound(NoahmpIO%rs)
    identity(4:5,136) = ubound(NoahmpIO%rs)
    identity(1,137) = loc(NoahmpIO%rsshaxy)
    identity(2:3,137) = lbound(NoahmpIO%rsshaxy)
    identity(4:5,137) = ubound(NoahmpIO%rsshaxy)
    identity(1,138) = loc(NoahmpIO%rssunxy)
    identity(2:3,138) = lbound(NoahmpIO%rssunxy)
    identity(4:5,138) = ubound(NoahmpIO%rssunxy)
    identity(1,139) = loc(NoahmpIO%rtmassxy)
    identity(2:3,139) = lbound(NoahmpIO%rtmassxy)
    identity(4:5,139) = ubound(NoahmpIO%rtmassxy)
    identity(1,140) = loc(NoahmpIO%runsbxy)
    identity(2:3,140) = lbound(NoahmpIO%runsbxy)
    identity(4:5,140) = ubound(NoahmpIO%runsbxy)
    identity(1,141) = loc(NoahmpIO%runsfxy)
    identity(2:3,141) = lbound(NoahmpIO%runsfxy)
    identity(4:5,141) = ubound(NoahmpIO%runsfxy)
    identity(1,142) = loc(NoahmpIO%sagxy)
    identity(2:3,142) = lbound(NoahmpIO%sagxy)
    identity(4:5,142) = ubound(NoahmpIO%sagxy)
    identity(1,143) = loc(NoahmpIO%savxy)
    identity(2:3,143) = lbound(NoahmpIO%savxy)
    identity(4:5,143) = ubound(NoahmpIO%savxy)
    identity(1,144) = loc(NoahmpIO%sfcrunoff)
    identity(2:3,144) = lbound(NoahmpIO%sfcrunoff)
    identity(4:5,144) = ubound(NoahmpIO%sfcrunoff)
    identity(1,145) = loc(NoahmpIO%sh2o)
    identity(2:4,145) = lbound(NoahmpIO%sh2o)
    identity(5:7,145) = ubound(NoahmpIO%sh2o)
    identity(1,146) = loc(NoahmpIO%shbxy)
    identity(2:3,146) = lbound(NoahmpIO%shbxy)
    identity(4:5,146) = ubound(NoahmpIO%shbxy)
    identity(1,147) = loc(NoahmpIO%shcxy)
    identity(2:3,147) = lbound(NoahmpIO%shcxy)
    identity(4:5,147) = ubound(NoahmpIO%shcxy)
    identity(1,148) = loc(NoahmpIO%shgxy)
    identity(2:3,148) = lbound(NoahmpIO%shgxy)
    identity(4:5,148) = ubound(NoahmpIO%shgxy)
    identity(1,149) = loc(NoahmpIO%sifract)
    identity(2:3,149) = lbound(NoahmpIO%sifract)
    identity(4:5,149) = ubound(NoahmpIO%sifract)
    identity(1,150) = loc(NoahmpIO%smcwtdxy)
    identity(2:3,150) = lbound(NoahmpIO%smcwtdxy)
    identity(4:5,150) = ubound(NoahmpIO%smcwtdxy)
    identity(1,151) = loc(NoahmpIO%smois)
    identity(2:4,151) = lbound(NoahmpIO%smois)
    identity(5:7,151) = ubound(NoahmpIO%smois)
    identity(1,152) = loc(NoahmpIO%smoiseq)
    identity(2:4,152) = lbound(NoahmpIO%smoiseq)
    identity(5:7,152) = ubound(NoahmpIO%smoiseq)
    identity(1,153) = loc(NoahmpIO%smstav)
    identity(2:3,153) = lbound(NoahmpIO%smstav)
    identity(4:5,153) = ubound(NoahmpIO%smstav)
    identity(1,154) = loc(NoahmpIO%smstot)
    identity(2:3,154) = lbound(NoahmpIO%smstot)
    identity(4:5,154) = ubound(NoahmpIO%smstot)
    identity(1,155) = loc(NoahmpIO%sneqvoxy)
    identity(2:3,155) = lbound(NoahmpIO%sneqvoxy)
    identity(4:5,155) = ubound(NoahmpIO%sneqvoxy)
    identity(1,156) = loc(NoahmpIO%snicexy)
    identity(2:4,156) = lbound(NoahmpIO%snicexy)
    identity(5:7,156) = ubound(NoahmpIO%snicexy)
    identity(1,157) = loc(NoahmpIO%snliqxy)
    identity(2:4,157) = lbound(NoahmpIO%snliqxy)
    identity(5:7,157) = ubound(NoahmpIO%snliqxy)
    identity(1,158) = loc(NoahmpIO%snow)
    identity(2:3,158) = lbound(NoahmpIO%snow)
    identity(4:5,158) = ubound(NoahmpIO%snow)
    identity(1,159) = loc(NoahmpIO%snowc)
    identity(2:3,159) = lbound(NoahmpIO%snowc)
    identity(4:5,159) = ubound(NoahmpIO%snowc)
    identity(1,160) = loc(NoahmpIO%snowenergy)
    identity(2:3,160) = lbound(NoahmpIO%snowenergy)
    identity(4:5,160) = ubound(NoahmpIO%snowenergy)
    identity(1,161) = loc(NoahmpIO%snowh)
    identity(2:3,161) = lbound(NoahmpIO%snowh)
    identity(4:5,161) = ubound(NoahmpIO%snowh)
    identity(1,162) = loc(NoahmpIO%snowlsm)
    identity(2:3,162) = lbound(NoahmpIO%snowlsm)
    identity(4:5,162) = ubound(NoahmpIO%snowlsm)
    identity(1,163) = loc(NoahmpIO%soilenergy)
    identity(2:3,163) = lbound(NoahmpIO%soilenergy)
    identity(4:5,163) = ubound(NoahmpIO%soilenergy)
    identity(1,164) = loc(NoahmpIO%sr)
    identity(2:3,164) = lbound(NoahmpIO%sr)
    identity(4:5,164) = ubound(NoahmpIO%sr)
    identity(1,165) = loc(NoahmpIO%stblcpxy)
    identity(2:3,165) = lbound(NoahmpIO%stblcpxy)
    identity(4:5,165) = ubound(NoahmpIO%stblcpxy)
    identity(1,166) = loc(NoahmpIO%stmassxy)
    identity(2:3,166) = lbound(NoahmpIO%stmassxy)
    identity(4:5,166) = ubound(NoahmpIO%stmassxy)
    identity(1,167) = loc(NoahmpIO%swdown)
    identity(2:3,167) = lbound(NoahmpIO%swdown)
    identity(4:5,167) = ubound(NoahmpIO%swdown)
    identity(1,168) = loc(NoahmpIO%t2mbxy)
    identity(2:3,168) = lbound(NoahmpIO%t2mbxy)
    identity(4:5,168) = ubound(NoahmpIO%t2mbxy)
    identity(1,169) = loc(NoahmpIO%t2mvxy)
    identity(2:3,169) = lbound(NoahmpIO%t2mvxy)
    identity(4:5,169) = ubound(NoahmpIO%t2mvxy)
    identity(1,170) = loc(NoahmpIO%t_phy)
    identity(2:4,170) = lbound(NoahmpIO%t_phy)
    identity(5:7,170) = ubound(NoahmpIO%t_phy)
    identity(1,171) = loc(NoahmpIO%tahxy)
    identity(2:3,171) = lbound(NoahmpIO%tahxy)
    identity(4:5,171) = ubound(NoahmpIO%tahxy)
    identity(1,172) = loc(NoahmpIO%taussxy)
    identity(2:3,172) = lbound(NoahmpIO%taussxy)
    identity(4:5,172) = ubound(NoahmpIO%taussxy)
    identity(1,173) = loc(NoahmpIO%td_fraction)
    identity(2:3,173) = lbound(NoahmpIO%td_fraction)
    identity(4:5,173) = ubound(NoahmpIO%td_fraction)
    identity(1,174) = loc(NoahmpIO%tgbxy)
    identity(2:3,174) = lbound(NoahmpIO%tgbxy)
    identity(4:5,174) = ubound(NoahmpIO%tgbxy)
    identity(1,175) = loc(NoahmpIO%tgvxy)
    identity(2:3,175) = lbound(NoahmpIO%tgvxy)
    identity(4:5,175) = ubound(NoahmpIO%tgvxy)
    identity(1,176) = loc(NoahmpIO%tgxy)
    identity(2:3,176) = lbound(NoahmpIO%tgxy)
    identity(4:5,176) = ubound(NoahmpIO%tgxy)
    identity(1,177) = loc(NoahmpIO%tmn)
    identity(2:3,177) = lbound(NoahmpIO%tmn)
    identity(4:5,177) = ubound(NoahmpIO%tmn)
    identity(1,178) = loc(NoahmpIO%tradxy)
    identity(2:3,178) = lbound(NoahmpIO%tradxy)
    identity(4:5,178) = ubound(NoahmpIO%tradxy)
    identity(1,179) = loc(NoahmpIO%trxy)
    identity(2:3,179) = lbound(NoahmpIO%trxy)
    identity(4:5,179) = ubound(NoahmpIO%trxy)
    identity(1,180) = loc(NoahmpIO%tsk)
    identity(2:3,180) = lbound(NoahmpIO%tsk)
    identity(4:5,180) = ubound(NoahmpIO%tsk)
    identity(1,181) = loc(NoahmpIO%tslb)
    identity(2:4,181) = lbound(NoahmpIO%tslb)
    identity(5:7,181) = ubound(NoahmpIO%tslb)
    identity(1,182) = loc(NoahmpIO%tsnoxy)
    identity(2:4,182) = lbound(NoahmpIO%tsnoxy)
    identity(5:7,182) = ubound(NoahmpIO%tsnoxy)
    identity(1,183) = loc(NoahmpIO%tvxy)
    identity(2:3,183) = lbound(NoahmpIO%tvxy)
    identity(4:5,183) = ubound(NoahmpIO%tvxy)
    identity(1,184) = loc(NoahmpIO%u_phy)
    identity(2:4,184) = lbound(NoahmpIO%u_phy)
    identity(5:7,184) = ubound(NoahmpIO%u_phy)
    identity(1,185) = loc(NoahmpIO%udrunoff)
    identity(2:3,185) = lbound(NoahmpIO%udrunoff)
    identity(4:5,185) = ubound(NoahmpIO%udrunoff)
    identity(1,186) = loc(NoahmpIO%v_phy)
    identity(2:4,186) = lbound(NoahmpIO%v_phy)
    identity(5:7,186) = ubound(NoahmpIO%v_phy)
    identity(1,187) = loc(NoahmpIO%vegfra)
    identity(2:3,187) = lbound(NoahmpIO%vegfra)
    identity(4:5,187) = ubound(NoahmpIO%vegfra)
    identity(1,188) = loc(NoahmpIO%waxy)
    identity(2:3,188) = lbound(NoahmpIO%waxy)
    identity(4:5,188) = ubound(NoahmpIO%waxy)
    identity(1,189) = loc(NoahmpIO%wgapxy)
    identity(2:3,189) = lbound(NoahmpIO%wgapxy)
    identity(4:5,189) = ubound(NoahmpIO%wgapxy)
    identity(1,190) = loc(NoahmpIO%woodxy)
    identity(2:3,190) = lbound(NoahmpIO%woodxy)
    identity(4:5,190) = ubound(NoahmpIO%woodxy)
    identity(1,191) = loc(NoahmpIO%wslakexy)
    identity(2:3,191) = lbound(NoahmpIO%wslakexy)
    identity(4:5,191) = ubound(NoahmpIO%wslakexy)
    identity(1,192) = loc(NoahmpIO%wtxy)
    identity(2:3,192) = lbound(NoahmpIO%wtxy)
    identity(4:5,192) = ubound(NoahmpIO%wtxy)
    identity(1,193) = loc(NoahmpIO%xice)
    identity(2:3,193) = lbound(NoahmpIO%xice)
    identity(4:5,193) = ubound(NoahmpIO%xice)
    identity(1,194) = loc(NoahmpIO%xland)
    identity(2:3,194) = lbound(NoahmpIO%xland)
    identity(4:5,194) = ubound(NoahmpIO%xland)
    identity(1,195) = loc(NoahmpIO%xlat)
    identity(2:3,195) = lbound(NoahmpIO%xlat)
    identity(4:5,195) = ubound(NoahmpIO%xlat)
    identity(1,196) = loc(NoahmpIO%xsaixy)
    identity(2:3,196) = lbound(NoahmpIO%xsaixy)
    identity(4:5,196) = ubound(NoahmpIO%xsaixy)
    identity(1,197) = loc(NoahmpIO%z0)
    identity(2:3,197) = lbound(NoahmpIO%z0)
    identity(4:5,197) = ubound(NoahmpIO%z0)
    identity(1,198) = loc(NoahmpIO%znt)
    identity(2:3,198) = lbound(NoahmpIO%znt)
    identity(4:5,198) = ubound(NoahmpIO%znt)
    identity(1,199) = loc(NoahmpIO%zsnsoxy)
    identity(2:4,199) = lbound(NoahmpIO%zsnsoxy)
    identity(5:7,199) = ubound(NoahmpIO%zsnsoxy)
    identity(1,200) = loc(NoahmpIO%zsoil)
    identity(2:2,200) = lbound(NoahmpIO%zsoil)
    identity(3:3,200) = ubound(NoahmpIO%zsoil)
    identity(1,201) = loc(NoahmpIO%zwtxy)
    identity(2:3,201) = lbound(NoahmpIO%zwtxy)
    identity(4:5,201) = ubound(NoahmpIO%zwtxy)
  end subroutine NoahmpGpuResidencyIdentity

  subroutine NoahmpBuildColumnList(NoahmpIO)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    integer :: I, J, c, count_land, nchanged
    logical :: changed

    changed = .true.
    if (allocated(mask_land)) then
      if (owner == loc(NoahmpIO%XLAND) .and. &
          all(bounds == [NoahmpIO%ITS, NoahmpIO%ITE, NoahmpIO%JTS, NoahmpIO%JTE])) then
        changed = mask_threshold /= NoahmpIO%XICE_THRESHOLD
        if (iand(NoahmpGpuP22Opt(), 8) /= 0 .and. NoahmpGpuResident(NoahmpIO)) then
          ! XLAND/XICE were last written by the device input map; compare there.
          nchanged = 0
          !$acc parallel loop collapse(2) gang vector reduction(+:nchanged) present(NoahmpIO, mask_land, mask_ice)
          do J = NoahmpIO%JTS, NoahmpIO%JTE
            do I = NoahmpIO%ITS, NoahmpIO%ITE
              if (mask_land(I,J) /= NoahmpIO%XLAND(I,J) .or. mask_ice(I,J) /= NoahmpIO%XICE(I,J)) nchanged = nchanged + 1
            end do
          end do
          if (nchanged > 0) changed = .true.
        else
        do J = NoahmpIO%JTS, NoahmpIO%JTE
          do I = NoahmpIO%ITS, NoahmpIO%ITE
            if (mask_land(I,J) /= NoahmpIO%XLAND(I,J)) changed = .true.
            if (mask_ice(I,J) /= NoahmpIO%XICE(I,J)) changed = .true.
          end do
        end do
        end if
      end if
    end if
    if (.not. changed) return
    call NoahmpGpuRelease()
    bounds = [NoahmpIO%ITS, NoahmpIO%ITE, NoahmpIO%JTS, NoahmpIO%JTE]
    owner = loc(NoahmpIO%XLAND)
    mask_threshold = NoahmpIO%XICE_THRESHOLD
    allocate(mask_land(bounds(1):bounds(2),bounds(3):bounds(4)))
    allocate(mask_ice(bounds(1):bounds(2),bounds(3):bounds(4)))
    count_land = 0
    do J = NoahmpIO%JTS, NoahmpIO%JTE
      do I = NoahmpIO%ITS, NoahmpIO%ITE
        mask_land(I,J) = NoahmpIO%XLAND(I,J)
        mask_ice(I,J) = NoahmpIO%XICE(I,J)
        if ( NoahmpIO%XICE(I,J) >= NoahmpIO%XICE_THRESHOLD ) cycle
        if ( (NoahmpIO%XLAND(I,J)-1.5) >= 0.0 ) cycle
        count_land = count_land + 1
      end do
    end do
    ncol = count_land
    allocate(ColumnList(2,ncol))
    c = 0
    do J = NoahmpIO%JTS, NoahmpIO%JTE
      do I = NoahmpIO%ITS, NoahmpIO%ITE
        if ( NoahmpIO%XICE(I,J) >= NoahmpIO%XICE_THRESHOLD ) cycle
        if ( (NoahmpIO%XLAND(I,J)-1.5) >= 0.0 ) cycle
        c = c + 1
        ColumnList(1,c) = I
        ColumnList(2,c) = J
      end do
    end do
    !$acc enter data copyin(mask_land, mask_ice)
  end subroutine NoahmpBuildColumnList

  integer function NoahmpGpuP22Opt()
    character(len=32) :: v
    integer :: n, ios
    if (p22_opt < 0) then
      p22_opt = 31
      call get_environment_variable('WRF_P22_OPT', v, length=n)
      if (n > 0) then
        read(v, *, iostat=ios) p22_opt
        if (ios /= 0) p22_opt = 31
      end if
      write(*,'(a,i0)') 'NOAHMP_P22_OPT=', p22_opt
    end if
    NoahmpGpuP22Opt = p22_opt
  end function NoahmpGpuP22Opt

  subroutine NoahmpGpuRelease()
    if (state_present) then
      !$acc exit data delete(column_state, status, ColumnList, parameters, cached_lat, cached_veg, cached_soil)
      call SoaDeallocateAll()
      deallocate(column_state, status, cached_lat, cached_veg, cached_soil)
    end if
    if (allocated(ColumnList)) deallocate(ColumnList)
    if (allocated(mask_land)) then
      !$acc exit data delete(mask_land, mask_ice)
      deallocate(mask_land, mask_ice)
    end if
    state_present = .false.
    config_valid = .false.
    ncol = 0
  end subroutine NoahmpGpuRelease

  subroutine NoahmpGpuRun(NoahmpIO, HostMask, HostColumn, handled, inputs_on_device)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    procedure(HostMaskInterface) :: HostMask
    procedure(HostColumnInterface) :: HostColumn
    logical, intent(out) :: handled
    logical, optional, intent(in) :: inputs_on_device
    type(noahmp_c4_parameter_payload_type) :: candidate
    real(kind=kind_noahmp) :: geometry(7)
    integer :: pack_status, c, I, J, its, ite, jts, jte, nsoil
    integer :: physics_options(7)
    logical :: replayed, device_inputs, need_host
    logical :: cache_dev, status_dev
    integer :: nchanged, nbad, nmelt

    device_inputs = .false.
    if (present(inputs_on_device)) device_inputs = inputs_on_device
    handled = .false.
    call NoahmpGpuPackParameters(NoahmpIO, candidate, pack_status)
    if (pack_status /= NOAHMP_C4_PACK_OK) then
      write(*,'(a,i0)') 'NOAHMP_GPU_HOST_TILE parameter_status=', pack_status
      return
    end if
    if (.not. NoahmpGpuIOAllocated(NoahmpIO)) return
    call NoahmpBuildColumnList(NoahmpIO)
    ! Preserve device-mapped land values before HostMask writes ocean cells.
    ! This precedes both normal and zero-land publication paths.
    if (device_inputs .and. NoahmpIO%ITIMESTEP == 1) then
      its = NoahmpIO%ITS
      ite = NoahmpIO%ITE
      jts = NoahmpIO%JTS
      jte = NoahmpIO%JTE
      nsoil = NoahmpIO%NSOIL
      !$acc update self(NoahmpIO%smstav(its:ite,jts:jte), NoahmpIO%smstot(its:ite,jts:jte), &
      !$acc& NoahmpIO%smois(its:ite,1:nsoil,jts:jte), NoahmpIO%tslb(its:ite,1:nsoil,jts:jte))
    end if
    call HostMask(NoahmpIO)
    ! A zero-land tile may share residency with other tiles in this domain.
    ! Keep its host preparation coherent without destroying the domain maps.
    handled = .true.
    if (ncol == 0) then
      call NoahmpGpuResidencyHostTile(NoahmpIO, device_inputs)
      ! mem:managed: update-host is a whole-domain prefetch; device output map faults pages straight back; host readers stay coherent.
      if (.not. device_inputs) call NoahmpGpuInputsToHost(NoahmpIO, device_inputs)
      return
    end if

    cache_dev = iand(NoahmpGpuP22Opt(), 4) /= 0
    status_dev = iand(NoahmpGpuP22Opt(), 2) /= 0
    if (.not. state_present) then
      allocate(column_state(ncol), status(ncol), cached_lat(ncol), cached_veg(ncol), cached_soil(ncol))
      call SoaAllocateAll(ncol)
      parameters = candidate
      !$acc enter data create(column_state, status, cached_lat, cached_veg, cached_soil) copyin(ColumnList, parameters)
      state_present = .true.
      config_valid = .false.
    else if (.not. NoahmpC4PayloadEqual(candidate, parameters)) then
      parameters = candidate
      !$acc update device(parameters)
      config_valid = .false.
    end if
    geometry = [NoahmpIO%DTBL, NoahmpIO%DX, NoahmpIO%DY, NoahmpIO%ZSOIL(1:4)]
    ! These options now vary within the GPU envelope. Refresh their device
    ! scalars and column SoA values whenever the host namelist values change.
    physics_options = [NoahmpIO%IOPT_TKSNO, NoahmpIO%IOPT_BTR, NoahmpIO%IOPT_INF, &
                       NoahmpIO%IOPT_STC, NoahmpIO%IOPT_GLA, NoahmpIO%IOPT_RSF, NoahmpIO%IOPT_SNF]
    if (config_valid) then
      if (any(physics_options /= cached_physics_options)) config_valid = .false.
      if (any(geometry /= cached_geometry)) config_valid = .false.
      if (NoahmpIO%SLOPETYP /= cached_slope) config_valid = .false.
      if (NoahmpIO%SOIL_UPDATE_STEPS /= cached_steps) config_valid = .false.
      if (cache_dev) then
        ! XLAT/IVGTYP/ISLTYP were last written by the device input map; compare there.
        nchanged = 0
        !$acc parallel loop gang vector reduction(+:nchanged) private(I, J) &
        !$acc& present(ColumnList, cached_lat, cached_veg, cached_soil, NoahmpIO)
        do c = 1, ncol
          I = ColumnList(1,c)
          J = ColumnList(2,c)
          if (cached_lat(c) /= NoahmpIO%XLAT(I,J) .or. cached_veg(c) /= NoahmpIO%IVGTYP(I,J) .or. &
              cached_soil(c) /= NoahmpIO%ISLTYP(I,J)) nchanged = nchanged + 1
        end do
        if (nchanged > 0) config_valid = .false.
      else
      do c = 1, ncol
        I = ColumnList(1,c)
        J = ColumnList(2,c)
        if (cached_lat(c) /= NoahmpIO%XLAT(I,J)) config_valid = .false.
        if (cached_veg(c) /= NoahmpIO%IVGTYP(I,J)) config_valid = .false.
        if (cached_soil(c) /= NoahmpIO%ISLTYP(I,J)) config_valid = .false.
      end do
      end if
    end if
    cached_geometry = geometry
    cached_physics_options = physics_options
    cached_slope = NoahmpIO%SLOPETYP
    cached_steps = NoahmpIO%SOIL_UPDATE_STEPS
    if (cache_dev) then
      ! An unchanged cache needs no refill (the host loop rewrote identical values).
      if (.not. config_valid) then
        !$acc parallel loop gang vector private(I, J) &
        !$acc& present(ColumnList, cached_lat, cached_veg, cached_soil, NoahmpIO)
        do c = 1, ncol
          I = ColumnList(1,c)
          J = ColumnList(2,c)
          cached_lat(c) = NoahmpIO%XLAT(I,J)
          cached_veg(c) = NoahmpIO%IVGTYP(I,J)
          cached_soil(c) = NoahmpIO%ISLTYP(I,J)
        end do
      end if
    else
    do c = 1, ncol
      I = ColumnList(1,c)
      J = ColumnList(2,c)
      cached_lat(c) = NoahmpIO%XLAT(I,J)
      cached_veg(c) = NoahmpIO%IVGTYP(I,J)
      cached_soil(c) = NoahmpIO%ISLTYP(I,J)
    end do
    end if
    if (status_dev) then
      ! Same component values as the default constructor noahmp_status_type().
      !$acc parallel loop gang vector present(status)
      do c = 1, ncol
        status(c)%code = NOAHMP_STATUS_OK
        status(c)%severity = NOAHMP_STATUS_OK
        status(c)%stage = NOAHMP_STAGE_NONE
        status(c)%grid_i = 0
        status(c)%grid_j = 0
        status(c)%value1 = 0.0_kind_noahmp
        status(c)%value2 = 0.0_kind_noahmp
      end do
    else
    ! Clear on the host, once. Neither accelerator routine initializes a
    ! status derived type (the two-C6-routine compiler defect remains a W5 check).
    status = noahmp_status_type()
    !$acc update device(status)
    end if

    call NoahmpGpuResidencyInit(NoahmpIO)
    call NoahmpGpuUpdateParentScalars(NoahmpIO)
    call NoahmpGpuUpdateChangedInputs(NoahmpIO, device_inputs)
    call NoahmpGpuUpdateWRFInputs(NoahmpIO, device_inputs)
    call NoahmpGpuResetTileAccumulators(NoahmpIO)
    if (.not. config_valid) call NoahmpGpuUpdateColumnConfiguration(NoahmpIO)
    if (.not. config_valid) call NoahmpGpuInitializeColumnConfig(NoahmpIO)

    !$acc parallel loop gang vector vector_length(32) &
    !$acc& present(column_state, status, ColumnList, parameters, NoahmpIO)
    do c = 1, ncol
      if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
      call NoahmpGpuDriverColumn(column_state(c), NoahmpIO, ColumnList(1,c), ColumnList(2,c), status(c), parameters)
    end do
    !$acc end parallel loop
    nbad = 1
    nmelt = 1
    if (status_dev) then
      nbad = 0
      nmelt = 0
      !$acc parallel loop gang vector reduction(+:nbad, nmelt) present(status)
      do c = 1, ncol
        if (NoahmpGpuStatusReplay(status(c))) then
          nbad = nbad + 1
        else if (status(c)%code /= NOAHMP_STATUS_OK) then
          nmelt = nmelt + 1
        end if
      end do
    end if
    if (nbad > 0 .or. nmelt > 0) then
      !$acc update self(status)
    end if
    if (.not. (device_inputs .and. iand(NoahmpGpuP22Opt(), 1) /= 0)) call NoahmpGpuUpdateRequiredOutputs(NoahmpIO)

    config_valid = .true.
    if (nmelt > 0) call NoahmpGpuReportGlacierMelted(NoahmpIO)
    ! A clean device scan (nbad == 0) is the host test below with no failed column: nothing to replay.
    if (nbad == 0) return
    ! Exceptional boundary: CPU ForcingVarInTransferMod:66-67 reads this state.
    need_host = .false.
    do c = 1, ncol
      if (NoahmpGpuStatusReplay(status(c))) need_host = .true.
    end do
    if (need_host) then
      call NoahmpGpuInputsToHost(NoahmpIO, device_inputs)
      !$acc update self(NoahmpIO%radswdirfrac, NoahmpIO%radswvisfrac)
    end if
    replayed = .false.
    do c = 1, ncol
      if (.not. NoahmpGpuStatusReplay(status(c))) cycle
      call NoahmpGpuReportStatus(status(c), ColumnList(1,c), ColumnList(2,c))
      call HostColumn(NoahmpIO, ColumnList(1,c), ColumnList(2,c))
      replayed = .true.
      config_valid = .false.
    end do
    ! Host replay changes also output-only IO fields. Discard the mappings only
    ! on this exceptional path; the next entry copies the replayed host state.
    if (replayed) call NoahmpGpuResidencyFinalize(NoahmpIO, host_current=.true., feedback_current=.true.)
  end subroutine NoahmpGpuRun

  subroutine NoahmpGpuInitializeColumnConfig(NoahmpIO)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer :: c

    !$acc parallel loop gang vector vector_length(32) &
    !$acc& present(column_state, status, ColumnList, parameters, NoahmpIO)
    do c = 1, ncol
      ! This assignment dominates EVERY converted call. ConfigVarInitDefault
      ! captures ColumnIndex locally and does not reset it; GridIndexI/J are
      ! reset by that routine, then restored by the explicit transfer dummies.
      column_state(c)%config%domain%ColumnIndex = c
      column_state(c)%config%domain%GridIndexI = ColumnList(1,c)
      column_state(c)%config%domain%GridIndexJ = ColumnList(2,c)
      call ConfigVarInitDefault(column_state(c))
      call ConfigVarInTransfer(column_state(c), NoahmpIO, c, ColumnList(1,c), ColumnList(2,c), 0, status(c), parameters)
    end do
    !$acc end parallel loop
    !$acc update self(status)
  end subroutine NoahmpGpuInitializeColumnConfig

  subroutine NoahmpGpuRefreshDynamicConfig(noahmp, io, grid_i, grid_j)
    !$acc routine seq
    type(noahmp_type), intent(inout) :: noahmp
    type(NoahmpIO_type), intent(inout) :: io
    integer, intent(in) :: grid_i, grid_j
    integer :: column_index

    column_index = noahmp%config%domain%ColumnIndex

    ! Values changed by host forcing/preparation or by the previous Noah-MP
    ! column step. The fixed capability guarantees NSNOW=3 and NSOIL=4.
    noahmp%config%domain%FlagSoilProcess = io%calculate_soil
    config_soa%domain%FlagSoilProcess(column_index) = io%calculate_soil
    noahmp%config%domain%NumSnowLayerNeg = io%ISNOWXY(grid_i,grid_j)
    config_soa%domain%NumSnowLayerNeg(column_index) = io%ISNOWXY(grid_i,grid_j)
    noahmp%config%domain%DayJulianInYear = io%JULIAN
    config_soa%domain%DayJulianInYear(column_index) = io%JULIAN
    noahmp%config%domain%NumDayInYear = io%YEARLEN
    config_soa%domain%NumDayInYear(column_index) = io%YEARLEN
    noahmp%config%domain%RefHeightAboveSfc = io%DZ8W(grid_i,1,grid_j) * &
      0.5_kind_noahmp
    config_soa%domain%RefHeightAboveSfc(column_index) = io%DZ8W(grid_i,1,grid_j) * &
      0.5_kind_noahmp
    noahmp%config%domain%ThicknessAtmosBotLayer = io%DZ8W(grid_i,1,grid_j)
    config_soa%domain%ThicknessAtmosBotLayer(column_index) = io%DZ8W(grid_i,1,grid_j)
    noahmp%config%domain%CosSolarZenithAngle = io%COSZEN(grid_i,grid_j)
    config_soa%domain%CosSolarZenithAngle(column_index) = io%COSZEN(grid_i,grid_j)

    ! Snow routines mutate both geometry arrays. The upstream driver resets
    ! all thickness entries to undefined before GeneralInit reconstructs the
    ! active range, so C6 must do the same to prevent stale inactive layers.
    noahmp%config%domain%ThicknessSnowSoilLayer(:) = undefined_real
    config_soa%domain%ThicknessSnowSoilLayer(column_index,:) = undefined_real
    noahmp%config%domain%DepthSnowSoilLayer(-2:4) = &
      io%ZSNSOXY(grid_i,-2:4,grid_j)
    config_soa%domain%DepthSnowSoilLayer(column_index,-2:4) = &
      io%ZSNSOXY(grid_i,-2:4,grid_j)
  end subroutine NoahmpGpuRefreshDynamicConfig

  subroutine NoahmpGpuResidencyHostTile(NoahmpIO, inputs_on_device)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    logical, intent(in) :: inputs_on_device
    integer :: d
    d = NoahmpGpuDomain(NoahmpIO)
    if (d == 0) return
    if (.not. residency(d)%present) return
    call NoahmpGpuResidencyInit(NoahmpIO) ! check existing allocation identity
    call NoahmpGpuUpdateWRFInputs(NoahmpIO, inputs_on_device)
    call NoahmpGpuResetTileAccumulators(NoahmpIO)
    ! The shared first-step pre-HostMask transfer also covers zero-land tiles.
  end subroutine NoahmpGpuResidencyHostTile

  subroutine NoahmpGpuResetTileAccumulators(NoahmpIO)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer :: I, J, its, ite, jts, jte
    its = NoahmpIO%ITS
    ite = NoahmpIO%ITE
    jts = NoahmpIO%JTS
    jte = NoahmpIO%JTE
    ! NoahmpDriverPrepare (the only caller's predecessor) zeroed the same ten fields over the
    ! same tile when SOIL_UPDATE_STEPS == 1, and nothing writes them in between.
    if (iand(NoahmpGpuP22Opt(), 16) /= 0 .and. NoahmpIO%SOIL_UPDATE_STEPS == 1) return
    ! Reset EVERY tile cell, including ocean and newly masked-out land. This
    ! preserves host preparation before returns, fallback and final copyout.
    !$acc parallel loop collapse(2) gang vector vector_length(32) present(NoahmpIO)
    do J = jts, jte
      do I = its, ite
        call NoahmpGpuResetAccumulators(NoahmpIO, I, J)
      end do
    end do
    !$acc end parallel loop
  end subroutine NoahmpGpuResetTileAccumulators

  subroutine NoahmpGpuResetAccumulators(NoahmpIO, grid_i, grid_j)
    !$acc routine seq
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer, intent(in) :: grid_i, grid_j
    ! Same zero assignments as NoahmpDriverPrepare, under the unchanged
    ! SOILTSTEP=0 / SOIL_UPDATE_STEPS=1 capability. No accumulator H2D refresh.
    NoahmpIO%acc_dwaterxy(grid_i,grid_j) = 0.0
    NoahmpIO%acc_ecanxy(grid_i,grid_j) = 0.0
    NoahmpIO%acc_edirxy(grid_i,grid_j) = 0.0
    NoahmpIO%acc_etranixy(grid_i,:,grid_j) = 0.0
    NoahmpIO%acc_etranxy(grid_i,grid_j) = 0.0
    NoahmpIO%acc_glaflwxy(grid_i,grid_j) = 0.0
    NoahmpIO%acc_prcpxy(grid_i,grid_j) = 0.0
    NoahmpIO%acc_qinsurxy(grid_i,grid_j) = 0.0
    NoahmpIO%acc_qsevaxy(grid_i,grid_j) = 0.0
    NoahmpIO%acc_ssoilxy(grid_i,grid_j) = 0.0
  end subroutine NoahmpGpuResetAccumulators

  subroutine NoahmpGpuDriverColumn(noahmp, NoahmpIO, grid_i, grid_j, column_status, payload)
    !$acc routine seq
    type(noahmp_type), intent(inout) :: noahmp
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer, intent(in) :: grid_i, grid_j
    type(noahmp_status_type), intent(inout) :: column_status
    type(noahmp_c4_parameter_payload_type), intent(in) :: payload

    call NoahmpGpuRefreshDynamicConfig(noahmp, NoahmpIO, grid_i, grid_j)
    call ForcingVarInitDefault(noahmp)
    call ForcingVarInTransfer(noahmp, NoahmpIO)
    call EnergyVarInitDefault(noahmp)
    call EnergyVarInTransfer(noahmp, NoahmpIO, payload)
    call WaterVarInitDefault(noahmp)
    call WaterVarInTransfer(noahmp, NoahmpIO, payload)
    call BiochemVarInitDefault(noahmp)
    call BiochemVarInTransfer(noahmp, NoahmpIO, payload)
    ! Match the upstream land-ice split after all column input transfers.
    if (config_soa%domain%VegType(noahmp%config%domain%ColumnIndex) == &
        config_soa%domain%IndexIcePoint(noahmp%config%domain%ColumnIndex)) then
      config_soa%domain%IndicatorIceSfc(noahmp%config%domain%ColumnIndex) = -1
      forcing_soa%TemperatureSoilBottom(noahmp%config%domain%ColumnIndex) = &
        min(forcing_soa%TemperatureSoilBottom(noahmp%config%domain%ColumnIndex), 263.15)
      call NoahmpMainGlacier(noahmp, column_status)
    else
      config_soa%domain%IndicatorIceSfc(noahmp%config%domain%ColumnIndex) = 0
      call NoahmpMain(noahmp, column_status)
    endif
    ! Every non-clean status replays upstream on the host, except the glacier-melted warning, which
    ! upstream only prints (phase 54); that column keeps its GPU result.
    ! Input transfers and physics only mutate private GPU state. No IO write
    ! occurs before this check, so failed columns need no numerical rollback.
    if (NoahmpGpuStatusReplay(column_status)) return
    call ConfigVarOutTransfer(noahmp, NoahmpIO)
    call ForcingVarOutTransfer(noahmp, NoahmpIO)
    call EnergyVarOutTransfer(noahmp, NoahmpIO)
    call WaterVarOutTransfer(noahmp, NoahmpIO)
    call BiochemVarOutTransfer(noahmp, NoahmpIO)
  end subroutine NoahmpGpuDriverColumn

  subroutine NoahmpGpuReportStatus(column_status, grid_i, grid_j)
    type(noahmp_status_type), intent(in) :: column_status
    integer, intent(in) :: grid_i, grid_j
    ! The generated NoahmpStatusHostReport terminates on fatal status. Report
    ! the original event here and return normally so the host callback runs.
    write(*,'(a,i0,a,i0,a,i0,a,i0,a,i0,a,2(es24.16e3,1x))') &
      'NOAHMP_GPU_HOST_COLUMN code=', column_status%code, ' severity=', column_status%severity, &
      ' stage=', column_status%stage, ' i=', grid_i, ' j=', grid_j, ' values=', &
      column_status%value1, column_status%value2
  end subroutine NoahmpGpuReportStatus

  logical function NoahmpGpuStatusReplay(column_status)
    !$acc routine seq
    type(noahmp_status_type), intent(in) :: column_status
    ! Phase 54: upstream WaterMainGlacierMod only prints "GLACIER HAS MELTED" and changes no state, so that
    ! warning keeps the GPU result. A replay detaches NoahmpIO from the device, and a melted glacier point
    ! warns every step (2013-09 WUS 9 km: 23 points, ordinary step 0.22 -> 0.55 s on 4 A100).
    ! Every other non-clean status still replays upstream on the host.
    NoahmpGpuStatusReplay = (column_status%code /= NOAHMP_STATUS_OK .or. &
                             column_status%severity /= NOAHMP_STATUS_OK) .and. &
                            .not. (column_status%code == NOAHMP_WARN_GLACIER_MELTED .and. &
                                   column_status%severity == NOAHMP_STATUS_WARNING)
  end function NoahmpGpuStatusReplay

  subroutine NoahmpGpuReportGlacierMelted(NoahmpIO)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    integer :: c, I, J
    ! Upstream's message, once per point and run (upstream repeats it every step).
    if (allocated(melt_reported)) then
      if (lbound(melt_reported,1) /= NoahmpIO%ITS .or. ubound(melt_reported,1) /= NoahmpIO%ITE .or. &
          lbound(melt_reported,2) /= NoahmpIO%JTS .or. ubound(melt_reported,2) /= NoahmpIO%JTE) &
        deallocate(melt_reported)
    end if
    if (.not. allocated(melt_reported)) then
      allocate(melt_reported(NoahmpIO%ITS:NoahmpIO%ITE, NoahmpIO%JTS:NoahmpIO%JTE))
      melt_reported = .false.
    end if
    do c = 1, ncol
      if (status(c)%code /= NOAHMP_WARN_GLACIER_MELTED .or. NoahmpGpuStatusReplay(status(c))) cycle
      I = ColumnList(1,c)
      J = ColumnList(2,c)
      if (melt_reported(I,J)) cycle
      melt_reported(I,J) = .true.
      write(*,*) "GLACIER HAS MELTED AT: ", I, J, " ARE YOU SURE THIS SHOULD BE A GLACIER POINT?", &
                 " (GPU result kept; reported once per point)"
    end do
  end subroutine NoahmpGpuReportGlacierMelted

  subroutine NoahmpGpuUpdateParentScalars(NoahmpIO)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    ! YEARLEN is recomputed by WRF preparation and may change at year rollover.
    ! W4c records the C7 deviation with the host preparation reader/writer.
    !$acc update device(NoahmpIO%julian, NoahmpIO%calculate_soil, NoahmpIO%yearlen)
  end subroutine NoahmpGpuUpdateParentScalars

  subroutine NoahmpGpuUpdateColumnConfiguration(NoahmpIO)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    ! Only a configuration/mask/tile/SoA-owner change reaches this helper.
    ! In particular ZSOIL is refreshed if the cached soil geometry changes.
    !$acc update device(NoahmpIO%dtbl, NoahmpIO%dx, NoahmpIO%dy, NoahmpIO%iopt_alb)
    !$acc update device(NoahmpIO%iopt_btr, NoahmpIO%iopt_compact, NoahmpIO%iopt_crop, NoahmpIO%iopt_crs)
    !$acc update device(NoahmpIO%iopt_dveg, NoahmpIO%iopt_frz, NoahmpIO%iopt_gla, NoahmpIO%iopt_inf)
    !$acc update device(NoahmpIO%iopt_infdv, NoahmpIO%iopt_irr, NoahmpIO%iopt_irrm, NoahmpIO%iopt_pedo)
    !$acc update device(NoahmpIO%iopt_rad, NoahmpIO%iopt_rsf, NoahmpIO%iopt_runsrf, NoahmpIO%iopt_runsub)
    !$acc update device(NoahmpIO%iopt_scf, NoahmpIO%iopt_sfc, NoahmpIO%iopt_snf, NoahmpIO%iopt_soil)
    !$acc update device(NoahmpIO%iopt_stc, NoahmpIO%iopt_tbot, NoahmpIO%iopt_tdrn, NoahmpIO%iopt_tksno)
    !$acc update device(NoahmpIO%iopt_wetland, NoahmpIO%kts, NoahmpIO%nsnow, NoahmpIO%nsoil)
    !$acc update device(NoahmpIO%numrad, NoahmpIO%slopetyp, NoahmpIO%soil_update_steps, NoahmpIO%zsoil)
  end subroutine NoahmpGpuUpdateColumnConfiguration

  subroutine NoahmpGpuInputsToHost(NoahmpIO, inputs_on_device)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    logical, intent(in) :: inputs_on_device
    integer :: d, ims, ime, jms, jme, its, ite, jts, jte

    d = NoahmpGpuDomain(NoahmpIO)
    if (d == 0) return
    if (.not. residency(d)%present) return
    call NoahmpGpuResidencyInit(NoahmpIO) ! check existing allocation identity
    ims = lbound(NoahmpIO%XLAND,1)
    ime = ubound(NoahmpIO%XLAND,1)
    jms = lbound(NoahmpIO%XLAND,2)
    jme = ubound(NoahmpIO%XLAND,2)
    its = NoahmpIO%ITS
    ite = NoahmpIO%ITE
    jts = NoahmpIO%JTS
    jte = NoahmpIO%JTE
    ! Teardown owns the whole domain; preserve freshly host-mapped tile inputs.
    ! RequiredOutputs already keeps output-only host storage current. Restore
    ! moved forcing/state only; never replace host preparation's ACC_* zeros.
    ! Post-HostMask callers publish its ocean writes before entering here.
    if (inputs_on_device) then
      call NoahmpGpuInputSectionToHost(NoahmpIO, ims, ime, jms, jme)
    else
      call NoahmpGpuInputSectionToHost(NoahmpIO, ims, ime, jms, jts-1)
      call NoahmpGpuInputSectionToHost(NoahmpIO, ims, ime, jte+1, jme)
      call NoahmpGpuInputSectionToHost(NoahmpIO, ims, its-1, jts, jte)
      call NoahmpGpuInputSectionToHost(NoahmpIO, ite+1, ime, jts, jte)
    end if
  end subroutine NoahmpGpuInputsToHost

  subroutine NoahmpGpuInputSectionToHost(NoahmpIO, its, ite, jts, jte)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer, intent(in) :: its, ite, jts, jte
    integer :: kts, nsoil

    if (its > ite .or. jts > jte) return
    kts = NoahmpIO%KTS
    nsoil = ubound(NoahmpIO%SMOIS,2)
    !$acc update host(NoahmpIO%t_phy(its:ite,1,jts:jte), NoahmpIO%qv_curr(its:ite,1,jts:jte), &
    !$acc& NoahmpIO%u_phy(its:ite,1,jts:jte), NoahmpIO%v_phy(its:ite,1,jts:jte), NoahmpIO%dz8w(its:ite,1,jts:jte))
    !$acc update host(NoahmpIO%p8w(its:ite,1,jts:jte))
    !$acc update host(NoahmpIO%p8w(its:ite,kts,jts:jte))
    !$acc update host(NoahmpIO%p8w(its:ite,kts+1,jts:jte))
    !$acc update host(NoahmpIO%glw(its:ite,jts:jte), NoahmpIO%swdown(its:ite,jts:jte), &
    !$acc& NoahmpIO%coszen(its:ite,jts:jte), NoahmpIO%rainbl(its:ite,jts:jte), NoahmpIO%sr(its:ite,jts:jte))
    !$acc update host(NoahmpIO%acsnom(its:ite,jts:jte), NoahmpIO%acsnow(its:ite,jts:jte), NoahmpIO%albedo(its:ite,jts:jte), &
    !$acc& NoahmpIO%alboldxy(its:ite,jts:jte))
    !$acc update host(NoahmpIO%albsoildifxy(its:ite,1:2,jts:jte), NoahmpIO%albsoildirxy(its:ite,1:2,jts:jte), &
    !$acc& NoahmpIO%canicexy(its:ite,jts:jte), NoahmpIO%canliqxy(its:ite,jts:jte))
    !$acc update host(NoahmpIO%canwat(its:ite,jts:jte), NoahmpIO%chxy(its:ite,jts:jte), NoahmpIO%cmxy(its:ite,jts:jte), &
    !$acc& NoahmpIO%cropcat(its:ite,jts:jte))
    !$acc update host(NoahmpIO%deeprechxy(its:ite,jts:jte), NoahmpIO%eahxy(its:ite,jts:jte), &
    !$acc& NoahmpIO%emiss(its:ite,jts:jte), NoahmpIO%fastcpxy(its:ite,jts:jte))
    !$acc update host(NoahmpIO%fifract(its:ite,jts:jte), NoahmpIO%fwetxy(its:ite,jts:jte), NoahmpIO%gddxy(its:ite,jts:jte), &
    !$acc& NoahmpIO%grainxy(its:ite,jts:jte))
    !$acc update host(NoahmpIO%grdflx(its:ite,jts:jte), NoahmpIO%gvfmax(its:ite,jts:jte), NoahmpIO%hfx(its:ite,jts:jte), &
    !$acc& NoahmpIO%ireloss(its:ite,jts:jte))
    !$acc update host(NoahmpIO%irfivol(its:ite,jts:jte), NoahmpIO%irfract(its:ite,jts:jte), &
    !$acc& NoahmpIO%irmivol(its:ite,jts:jte), NoahmpIO%irnumfi(its:ite,jts:jte))
    !$acc update host(NoahmpIO%irnummi(its:ite,jts:jte), NoahmpIO%irnumsi(its:ite,jts:jte), &
    !$acc& NoahmpIO%irrsplh(its:ite,jts:jte), NoahmpIO%irsivol(its:ite,jts:jte))
    !$acc update host(NoahmpIO%irwatfi(its:ite,jts:jte), NoahmpIO%irwatmi(its:ite,jts:jte), &
    !$acc& NoahmpIO%irwatsi(its:ite,jts:jte))
    !$acc update host(NoahmpIO%isnowxy(its:ite,jts:jte), NoahmpIO%lai(its:ite,jts:jte), NoahmpIO%lfmassxy(its:ite,jts:jte))
    !$acc update host(NoahmpIO%lh(its:ite,jts:jte), NoahmpIO%mifract(its:ite,jts:jte), NoahmpIO%pgsxy(its:ite,jts:jte), &
    !$acc& NoahmpIO%qfx(its:ite,jts:jte))
    !$acc update host(NoahmpIO%qrainxy(its:ite,jts:jte), NoahmpIO%qsfc(its:ite,jts:jte), NoahmpIO%qsnowxy(its:ite,jts:jte), &
    !$acc& NoahmpIO%qtdrain(its:ite,jts:jte))
    !$acc update host(NoahmpIO%rechxy(its:ite,jts:jte), NoahmpIO%rs(its:ite,jts:jte), NoahmpIO%rtmassxy(its:ite,jts:jte), &
    !$acc& NoahmpIO%sfcrunoff(its:ite,jts:jte))
    !$acc update host(NoahmpIO%sh2o(its:ite,1:nsoil,jts:jte), NoahmpIO%sifract(its:ite,jts:jte), &
    !$acc& NoahmpIO%smcwtdxy(its:ite,jts:jte), NoahmpIO%smois(its:ite,1:nsoil,jts:jte))
    !$acc update host(NoahmpIO%smoiseq(its:ite,1:nsoil,jts:jte), NoahmpIO%smstav(its:ite,jts:jte), &
    !$acc& NoahmpIO%smstot(its:ite,jts:jte), NoahmpIO%sneqvoxy(its:ite,jts:jte))
    !$acc update host(NoahmpIO%snicexy(its:ite,-2:0,jts:jte), NoahmpIO%snliqxy(its:ite,-2:0,jts:jte), &
    !$acc& NoahmpIO%snow(its:ite,jts:jte), NoahmpIO%snowc(its:ite,jts:jte))
    !$acc update host(NoahmpIO%snowh(its:ite,jts:jte), NoahmpIO%stblcpxy(its:ite,jts:jte), &
    !$acc& NoahmpIO%stmassxy(its:ite,jts:jte), NoahmpIO%tahxy(its:ite,jts:jte))
    !$acc update host(NoahmpIO%taussxy(its:ite,jts:jte), NoahmpIO%td_fraction(its:ite,jts:jte), &
    !$acc& NoahmpIO%tgxy(its:ite,jts:jte), NoahmpIO%tmn(its:ite,jts:jte))
    !$acc update host(NoahmpIO%tsk(its:ite,jts:jte), NoahmpIO%tslb(its:ite,1:nsoil,jts:jte), &
    !$acc& NoahmpIO%tsnoxy(its:ite,-2:0,jts:jte), NoahmpIO%tvxy(its:ite,jts:jte))
    !$acc update host(NoahmpIO%udrunoff(its:ite,jts:jte), NoahmpIO%vegfra(its:ite,jts:jte), NoahmpIO%waxy(its:ite,jts:jte), &
    !$acc& NoahmpIO%woodxy(its:ite,jts:jte))
    !$acc update host(NoahmpIO%wslakexy(its:ite,jts:jte), NoahmpIO%wtxy(its:ite,jts:jte))
    !$acc update host(NoahmpIO%xsaixy(its:ite,jts:jte), NoahmpIO%z0(its:ite,jts:jte), NoahmpIO%znt(its:ite,jts:jte))
    !$acc update host(NoahmpIO%zsnsoxy(its:ite,-2:nsoil,jts:jte), NoahmpIO%zwtxy(its:ite,jts:jte))
#ifdef WRF_HYDRO
    ! Phase 49 H1 (carrier stage 15): the five WRF-Hydro exchange arrays join the residency set.
    !$acc update host(NoahmpIO%infxsrt(its:ite,jts:jte), NoahmpIO%qtiledrain(its:ite,jts:jte), &
    !$acc& NoahmpIO%sfcheadrt(its:ite,jts:jte), NoahmpIO%soldrain(its:ite,jts:jte), NoahmpIO%zwatble2d(its:ite,jts:jte))
#endif
  end subroutine NoahmpGpuInputSectionToHost

  subroutine NoahmpGpuUpdateChangedInputs(NoahmpIO, inputs_on_device)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    logical, intent(in) :: inputs_on_device
    ! W4c: refresh only host-mapped members of the 17 WRF forcing arrays.
    ! The two internally repaired radiation fractions retain device ownership.
    if (.not. inputs_on_device) then
      !$acc update device(NoahmpIO%t_phy, NoahmpIO%qv_curr, NoahmpIO%u_phy, NoahmpIO%v_phy)
      !$acc update device(NoahmpIO%p8w, NoahmpIO%dz8w, NoahmpIO%glw, NoahmpIO%swdown)
      !$acc update device(NoahmpIO%coszen, NoahmpIO%rainbl)
    end if
    !$acc update device(NoahmpIO%mp_rainc, NoahmpIO%mp_rainnc, NoahmpIO%mp_shcv, NoahmpIO%mp_snow)
    !$acc update device(NoahmpIO%mp_graup, NoahmpIO%mp_hail)
    if (.not. inputs_on_device) then
      !$acc update device(NoahmpIO%sr)
    end if
  end subroutine NoahmpGpuUpdateChangedInputs

  subroutine NoahmpGpuUpdateWRFInputs(NoahmpIO, inputs_on_device)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    logical, intent(in) :: inputs_on_device
    integer :: its, ite, jts, jte, nsoil

    if (inputs_on_device) then
      ! H: capability/configuration fields retain their host copies and refreshes.
      !$acc update device(NoahmpIO%isltyp, NoahmpIO%ivgtyp, NoahmpIO%xice, NoahmpIO%xland, NoahmpIO%xlat)
      ! O: The pre-HostMask transfer preserved land values in host storage.
      ! Publish the tile once, including HostMask's unchanged ocean writes.
      if (NoahmpIO%ITIMESTEP == 1) then
        its = NoahmpIO%ITS
        ite = NoahmpIO%ITE
        jts = NoahmpIO%JTS
        jte = NoahmpIO%JTE
        nsoil = NoahmpIO%NSOIL
        !$acc update device(NoahmpIO%smstav(its:ite,jts:jte), NoahmpIO%smstot(its:ite,jts:jte), &
        !$acc& NoahmpIO%smois(its:ite,1:nsoil,jts:jte), NoahmpIO%tslb(its:ite,1:nsoil,jts:jte))
      end if
      return ! D: all other resident input copies are already current on device.
    end if
    ! The host-input route retains every original refresh.
    ! Output-only IO and all ten device-reset accumulators stay resident.
    !$acc update device(NoahmpIO%acsnom, NoahmpIO%acsnow, NoahmpIO%albedo, NoahmpIO%alboldxy)
    !$acc update device(NoahmpIO%albsoildifxy, NoahmpIO%albsoildirxy, NoahmpIO%canicexy, NoahmpIO%canliqxy)
    !$acc update device(NoahmpIO%canwat, NoahmpIO%chxy, NoahmpIO%cmxy, NoahmpIO%cropcat)
    !$acc update device(NoahmpIO%deeprechxy, NoahmpIO%eahxy, NoahmpIO%emiss, NoahmpIO%fastcpxy)
    !$acc update device(NoahmpIO%fifract, NoahmpIO%fwetxy, NoahmpIO%gddxy, NoahmpIO%grainxy)
    !$acc update device(NoahmpIO%grdflx, NoahmpIO%gvfmax, NoahmpIO%hfx, NoahmpIO%ireloss)
    !$acc update device(NoahmpIO%irfivol, NoahmpIO%irfract, NoahmpIO%irmivol, NoahmpIO%irnumfi)
    !$acc update device(NoahmpIO%irnummi, NoahmpIO%irnumsi, NoahmpIO%irrsplh, NoahmpIO%irsivol)
    !$acc update device(NoahmpIO%irwatfi, NoahmpIO%irwatmi, NoahmpIO%irwatsi, NoahmpIO%isltyp)
    !$acc update device(NoahmpIO%isnowxy, NoahmpIO%ivgtyp, NoahmpIO%lai, NoahmpIO%lfmassxy)
    !$acc update device(NoahmpIO%lh, NoahmpIO%mifract, NoahmpIO%pgsxy, NoahmpIO%qfx)
    !$acc update device(NoahmpIO%qrainxy, NoahmpIO%qsfc, NoahmpIO%qsnowxy, NoahmpIO%qtdrain)
    !$acc update device(NoahmpIO%rechxy, NoahmpIO%rs, NoahmpIO%rtmassxy, NoahmpIO%sfcrunoff)
    !$acc update device(NoahmpIO%sh2o, NoahmpIO%sifract, NoahmpIO%smcwtdxy, NoahmpIO%smois)
    !$acc update device(NoahmpIO%smoiseq, NoahmpIO%smstav, NoahmpIO%smstot, NoahmpIO%sneqvoxy)
    !$acc update device(NoahmpIO%snicexy, NoahmpIO%snliqxy, NoahmpIO%snow, NoahmpIO%snowc)
    !$acc update device(NoahmpIO%snowh, NoahmpIO%stblcpxy, NoahmpIO%stmassxy, NoahmpIO%tahxy)
    !$acc update device(NoahmpIO%taussxy, NoahmpIO%td_fraction, NoahmpIO%tgxy, NoahmpIO%tmn)
    !$acc update device(NoahmpIO%tsk, NoahmpIO%tslb, NoahmpIO%tsnoxy, NoahmpIO%tvxy)
    !$acc update device(NoahmpIO%udrunoff, NoahmpIO%vegfra, NoahmpIO%waxy, NoahmpIO%woodxy)
    !$acc update device(NoahmpIO%wslakexy, NoahmpIO%wtxy, NoahmpIO%xice, NoahmpIO%xland)
    !$acc update device(NoahmpIO%xlat, NoahmpIO%xsaixy, NoahmpIO%z0, NoahmpIO%znt)
    !$acc update device(NoahmpIO%zsnsoxy, NoahmpIO%zwtxy)
#ifdef WRF_HYDRO
    ! Phase 49 H1 (carrier stage 15): the five WRF-Hydro exchange arrays join the residency set.
    !$acc update device(NoahmpIO%infxsrt, NoahmpIO%qtiledrain, NoahmpIO%sfcheadrt, NoahmpIO%soldrain)
    !$acc update device(NoahmpIO%zwatble2d)
#endif
  end subroutine NoahmpGpuUpdateWRFInputs

  subroutine NoahmpGpuUpdateRequiredOutputs(NoahmpIO)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    ! W4c: exactly the supported wrapper output mapping (NoahmpWRFmainMod:759-955).
    ! Nine ACC_* exports at :833-841 require per-step returns despite C7.
    ! Include the unmodified SMOISEQ echo at :824 to enforce that exact set.
    ! Six internal fields and ACC_GLAFLWXY retain normal final copyout.
    !$acc update self(NoahmpIO%acc_dwaterxy, NoahmpIO%acc_ecanxy, NoahmpIO%acc_edirxy, NoahmpIO%acc_etranixy)
    !$acc update self(NoahmpIO%acc_etranxy, NoahmpIO%acc_prcpxy, NoahmpIO%acc_qinsurxy, NoahmpIO%acc_qsevaxy)
    !$acc update self(NoahmpIO%acc_ssoilxy, NoahmpIO%acsnom, NoahmpIO%acsnow, NoahmpIO%albedo)
    !$acc update self(NoahmpIO%alboldxy)
    !$acc update self(NoahmpIO%albsoildifxy, NoahmpIO%albsoildirxy, NoahmpIO%aparxy)
    !$acc update self(NoahmpIO%bgapxy, NoahmpIO%canhsxy, NoahmpIO%canicexy, NoahmpIO%canliqxy)
    !$acc update self(NoahmpIO%canwat, NoahmpIO%chb2xy, NoahmpIO%chbxy, NoahmpIO%chleafxy)
    !$acc update self(NoahmpIO%chucxy, NoahmpIO%chv2xy, NoahmpIO%chvxy, NoahmpIO%chxy)
    !$acc update self(NoahmpIO%cmxy, NoahmpIO%deeprechxy, NoahmpIO%eahxy, NoahmpIO%ecanxy)
    !$acc update self(NoahmpIO%edirxy, NoahmpIO%eflxbxy, NoahmpIO%emiss, NoahmpIO%etranxy)
    !$acc update self(NoahmpIO%evbxy, NoahmpIO%evcxy, NoahmpIO%evgxy, NoahmpIO%fastcpxy)
    !$acc update self(NoahmpIO%firaxy, NoahmpIO%forcplsm, NoahmpIO%forcqlsm, NoahmpIO%forctlsm)
    !$acc update self(NoahmpIO%forcwlsm, NoahmpIO%forczlsm, NoahmpIO%fpicexy, NoahmpIO%fsaxy)
    !$acc update self(NoahmpIO%fvegxy, NoahmpIO%fwetxy, NoahmpIO%gddxy, NoahmpIO%ghbxy)
    !$acc update self(NoahmpIO%ghvxy, NoahmpIO%gppxy, NoahmpIO%grainxy, NoahmpIO%grdflx)
    !$acc update self(NoahmpIO%hfx, NoahmpIO%irbxy, NoahmpIO%ircxy, NoahmpIO%ireloss)
    !$acc update self(NoahmpIO%irfivol, NoahmpIO%irgxy, NoahmpIO%irmivol, NoahmpIO%irnumfi)
    !$acc update self(NoahmpIO%irnummi, NoahmpIO%irnumsi, NoahmpIO%irrsplh, NoahmpIO%irsivol)
    !$acc update self(NoahmpIO%irwatfi, NoahmpIO%irwatmi, NoahmpIO%irwatsi, NoahmpIO%isnowxy)
    !$acc update self(NoahmpIO%lai, NoahmpIO%lfmassxy, NoahmpIO%lh, NoahmpIO%neexy)
    !$acc update self(NoahmpIO%nppxy, NoahmpIO%pahbxy, NoahmpIO%pahgxy, NoahmpIO%pahvxy)
    !$acc update self(NoahmpIO%pahxy, NoahmpIO%pgsxy, NoahmpIO%pondingxy, NoahmpIO%psnxy)
    !$acc update self(NoahmpIO%q2mbxy, NoahmpIO%q2mvxy, NoahmpIO%qdewcxy, NoahmpIO%qdriprxy)
    !$acc update self(NoahmpIO%qdripsxy, NoahmpIO%qevacxy, NoahmpIO%qfrocxy, NoahmpIO%qfrzcxy)
    !$acc update self(NoahmpIO%qfx, NoahmpIO%qintrxy, NoahmpIO%qintsxy, NoahmpIO%qmeltcxy)
    !$acc update self(NoahmpIO%qmeltxy, NoahmpIO%qrainxy, NoahmpIO%qsfc, NoahmpIO%qsnbotxy)
    !$acc update self(NoahmpIO%qsnfroxy, NoahmpIO%qsnowxy, NoahmpIO%qsnsubxy, NoahmpIO%qsubcxy)
    !$acc update self(NoahmpIO%qtdrain, NoahmpIO%qthrorxy, NoahmpIO%qthrosxy)
    !$acc update self(NoahmpIO%rainlsm, NoahmpIO%rechxy, NoahmpIO%rs)
    !$acc update self(NoahmpIO%rsshaxy, NoahmpIO%rssunxy, NoahmpIO%rtmassxy, NoahmpIO%runsbxy)
    !$acc update self(NoahmpIO%runsfxy, NoahmpIO%sagxy, NoahmpIO%savxy, NoahmpIO%sfcrunoff)
    !$acc update self(NoahmpIO%sh2o, NoahmpIO%shbxy, NoahmpIO%shcxy, NoahmpIO%shgxy)
    !$acc update self(NoahmpIO%smcwtdxy, NoahmpIO%smois, NoahmpIO%smoiseq, NoahmpIO%smstav, NoahmpIO%smstot)
    !$acc update self(NoahmpIO%sneqvoxy, NoahmpIO%snicexy, NoahmpIO%snliqxy, NoahmpIO%snow)
    !$acc update self(NoahmpIO%snowc, NoahmpIO%snowenergy, NoahmpIO%snowh, NoahmpIO%snowlsm)
    !$acc update self(NoahmpIO%soilenergy, NoahmpIO%stblcpxy, NoahmpIO%stmassxy, NoahmpIO%t2mbxy)
    !$acc update self(NoahmpIO%t2mvxy, NoahmpIO%tahxy, NoahmpIO%taussxy, NoahmpIO%tgbxy)
    !$acc update self(NoahmpIO%tgvxy, NoahmpIO%tgxy, NoahmpIO%tradxy, NoahmpIO%trxy)
    !$acc update self(NoahmpIO%tsk, NoahmpIO%tslb, NoahmpIO%tsnoxy, NoahmpIO%tvxy)
    !$acc update self(NoahmpIO%udrunoff, NoahmpIO%waxy, NoahmpIO%wgapxy, NoahmpIO%woodxy)
    !$acc update self(NoahmpIO%wslakexy, NoahmpIO%wtxy, NoahmpIO%xsaixy, NoahmpIO%z0)
    !$acc update self(NoahmpIO%znt, NoahmpIO%zsnsoxy, NoahmpIO%zwtxy)
#ifdef WRF_HYDRO
    ! Phase 49 H1 (carrier stage 15): the five WRF-Hydro exchange arrays join the residency set.
    !$acc update self(NoahmpIO%infxsrt, NoahmpIO%qtiledrain, NoahmpIO%sfcheadrt, NoahmpIO%soldrain)
    !$acc update self(NoahmpIO%zwatble2d)
#endif
  end subroutine NoahmpGpuUpdateRequiredOutputs

  logical function NoahmpGpuIOAllocated(NoahmpIO)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    ! Separate tests avoid relying on Fortran short circuit evaluation.
    NoahmpGpuIOAllocated = .false.
    if (.not. allocated(NoahmpIO%acc_dwaterxy)) return
    if (.not. allocated(NoahmpIO%acc_ecanxy)) return
    if (.not. allocated(NoahmpIO%acc_edirxy)) return
    if (.not. allocated(NoahmpIO%acc_etranixy)) return
    if (.not. allocated(NoahmpIO%acc_etranxy)) return
    if (.not. allocated(NoahmpIO%acc_glaflwxy)) return
    if (.not. allocated(NoahmpIO%acc_prcpxy)) return
    if (.not. allocated(NoahmpIO%acc_qinsurxy)) return
    if (.not. allocated(NoahmpIO%acc_qsevaxy)) return
    if (.not. allocated(NoahmpIO%acc_ssoilxy)) return
    if (.not. allocated(NoahmpIO%acsnom)) return
    if (.not. allocated(NoahmpIO%acsnow)) return
    if (.not. allocated(NoahmpIO%albedo)) return
    if (.not. allocated(NoahmpIO%alboldxy)) return
    if (.not. allocated(NoahmpIO%albsfcdifxy)) return
    if (.not. allocated(NoahmpIO%albsfcdirxy)) return
    if (.not. allocated(NoahmpIO%albsnowdifxy)) return
    if (.not. allocated(NoahmpIO%albsnowdirxy)) return
    if (.not. allocated(NoahmpIO%albsoildifxy)) return
    if (.not. allocated(NoahmpIO%albsoildirxy)) return
    if (.not. allocated(NoahmpIO%aparxy)) return
    if (.not. allocated(NoahmpIO%bgapxy)) return
    if (.not. allocated(NoahmpIO%canhsxy)) return
    if (.not. allocated(NoahmpIO%canicexy)) return
    if (.not. allocated(NoahmpIO%canliqxy)) return
    if (.not. allocated(NoahmpIO%canwat)) return
    if (.not. allocated(NoahmpIO%chb2xy)) return
    if (.not. allocated(NoahmpIO%chbxy)) return
    if (.not. allocated(NoahmpIO%chleafxy)) return
    if (.not. allocated(NoahmpIO%chucxy)) return
    if (.not. allocated(NoahmpIO%chv2xy)) return
    if (.not. allocated(NoahmpIO%chvxy)) return
    if (.not. allocated(NoahmpIO%chxy)) return
    if (.not. allocated(NoahmpIO%cmxy)) return
    if (.not. allocated(NoahmpIO%coszen)) return
    if (.not. allocated(NoahmpIO%cropcat)) return
    if (.not. allocated(NoahmpIO%deeprechxy)) return
    if (.not. allocated(NoahmpIO%dz8w)) return
    if (.not. allocated(NoahmpIO%eahxy)) return
    if (.not. allocated(NoahmpIO%ecanxy)) return
    if (.not. allocated(NoahmpIO%edirxy)) return
    if (.not. allocated(NoahmpIO%eflxbxy)) return
    if (.not. allocated(NoahmpIO%emiss)) return
    if (.not. allocated(NoahmpIO%etranxy)) return
    if (.not. allocated(NoahmpIO%evbxy)) return
    if (.not. allocated(NoahmpIO%evcxy)) return
    if (.not. allocated(NoahmpIO%evgxy)) return
    if (.not. allocated(NoahmpIO%fastcpxy)) return
    if (.not. allocated(NoahmpIO%fifract)) return
    if (.not. allocated(NoahmpIO%firaxy)) return
    if (.not. allocated(NoahmpIO%forcplsm)) return
    if (.not. allocated(NoahmpIO%forcqlsm)) return
    if (.not. allocated(NoahmpIO%forctlsm)) return
    if (.not. allocated(NoahmpIO%forcwlsm)) return
    if (.not. allocated(NoahmpIO%forczlsm)) return
    if (.not. allocated(NoahmpIO%fpicexy)) return
    if (.not. allocated(NoahmpIO%fsaxy)) return
    if (.not. allocated(NoahmpIO%fvegxy)) return
    if (.not. allocated(NoahmpIO%fwetxy)) return
    if (.not. allocated(NoahmpIO%gddxy)) return
    if (.not. allocated(NoahmpIO%ghbxy)) return
    if (.not. allocated(NoahmpIO%ghvxy)) return
    if (.not. allocated(NoahmpIO%glw)) return
    if (.not. allocated(NoahmpIO%gppxy)) return
    if (.not. allocated(NoahmpIO%grainxy)) return
    if (.not. allocated(NoahmpIO%grdflx)) return
    if (.not. allocated(NoahmpIO%gvfmax)) return
    if (.not. allocated(NoahmpIO%hfx)) return
    if (.not. allocated(NoahmpIO%irbxy)) return
    if (.not. allocated(NoahmpIO%ircxy)) return
    if (.not. allocated(NoahmpIO%ireloss)) return
    if (.not. allocated(NoahmpIO%irfivol)) return
    if (.not. allocated(NoahmpIO%irfract)) return
    if (.not. allocated(NoahmpIO%irgxy)) return
    if (.not. allocated(NoahmpIO%irmivol)) return
    if (.not. allocated(NoahmpIO%irnumfi)) return
    if (.not. allocated(NoahmpIO%irnummi)) return
    if (.not. allocated(NoahmpIO%irnumsi)) return
    if (.not. allocated(NoahmpIO%irrsplh)) return
    if (.not. allocated(NoahmpIO%irsivol)) return
    if (.not. allocated(NoahmpIO%irwatfi)) return
    if (.not. allocated(NoahmpIO%irwatmi)) return
    if (.not. allocated(NoahmpIO%irwatsi)) return
    if (.not. allocated(NoahmpIO%isltyp)) return
    if (.not. allocated(NoahmpIO%isnowxy)) return
    if (.not. allocated(NoahmpIO%ivgtyp)) return
    if (.not. allocated(NoahmpIO%lai)) return
    if (.not. allocated(NoahmpIO%lfmassxy)) return
    if (.not. allocated(NoahmpIO%lh)) return
    if (.not. allocated(NoahmpIO%mifract)) return
    if (.not. allocated(NoahmpIO%mp_graup)) return
    if (.not. allocated(NoahmpIO%mp_hail)) return
    if (.not. allocated(NoahmpIO%mp_rainc)) return
    if (.not. allocated(NoahmpIO%mp_rainnc)) return
    if (.not. allocated(NoahmpIO%mp_shcv)) return
    if (.not. allocated(NoahmpIO%mp_snow)) return
    if (.not. allocated(NoahmpIO%neexy)) return
    if (.not. allocated(NoahmpIO%nppxy)) return
    if (.not. allocated(NoahmpIO%p8w)) return
    if (.not. allocated(NoahmpIO%pahbxy)) return
    if (.not. allocated(NoahmpIO%pahgxy)) return
    if (.not. allocated(NoahmpIO%pahvxy)) return
    if (.not. allocated(NoahmpIO%pahxy)) return
    if (.not. allocated(NoahmpIO%pgsxy)) return
    if (.not. allocated(NoahmpIO%pondingxy)) return
    if (.not. allocated(NoahmpIO%psnxy)) return
    if (.not. allocated(NoahmpIO%q2mbxy)) return
    if (.not. allocated(NoahmpIO%q2mvxy)) return
    if (.not. allocated(NoahmpIO%qdewcxy)) return
    if (.not. allocated(NoahmpIO%qdriprxy)) return
    if (.not. allocated(NoahmpIO%qdripsxy)) return
    if (.not. allocated(NoahmpIO%qevacxy)) return
    if (.not. allocated(NoahmpIO%qfrocxy)) return
    if (.not. allocated(NoahmpIO%qfrzcxy)) return
    if (.not. allocated(NoahmpIO%qfx)) return
    if (.not. allocated(NoahmpIO%qintrxy)) return
    if (.not. allocated(NoahmpIO%qintsxy)) return
    if (.not. allocated(NoahmpIO%qmeltcxy)) return
    if (.not. allocated(NoahmpIO%qmeltxy)) return
    if (.not. allocated(NoahmpIO%qrainxy)) return
    if (.not. allocated(NoahmpIO%qsfc)) return
    if (.not. allocated(NoahmpIO%qsnbotxy)) return
    if (.not. allocated(NoahmpIO%qsnfroxy)) return
    if (.not. allocated(NoahmpIO%qsnowxy)) return
    if (.not. allocated(NoahmpIO%qsnsubxy)) return
    if (.not. allocated(NoahmpIO%qsubcxy)) return
    if (.not. allocated(NoahmpIO%qtdrain)) return
    if (.not. allocated(NoahmpIO%qthrorxy)) return
    if (.not. allocated(NoahmpIO%qthrosxy)) return
    if (.not. allocated(NoahmpIO%qv_curr)) return
    if (.not. allocated(NoahmpIO%radswdirfrac)) return
    if (.not. allocated(NoahmpIO%radswvisfrac)) return
    if (.not. allocated(NoahmpIO%rainbl)) return
    if (.not. allocated(NoahmpIO%rainlsm)) return
    if (.not. allocated(NoahmpIO%rechxy)) return
    if (.not. allocated(NoahmpIO%rs)) return
    if (.not. allocated(NoahmpIO%rsshaxy)) return
    if (.not. allocated(NoahmpIO%rssunxy)) return
    if (.not. allocated(NoahmpIO%rtmassxy)) return
    if (.not. allocated(NoahmpIO%runsbxy)) return
    if (.not. allocated(NoahmpIO%runsfxy)) return
    if (.not. allocated(NoahmpIO%sagxy)) return
    if (.not. allocated(NoahmpIO%savxy)) return
    if (.not. allocated(NoahmpIO%sfcrunoff)) return
    if (.not. allocated(NoahmpIO%sh2o)) return
    if (.not. allocated(NoahmpIO%shbxy)) return
    if (.not. allocated(NoahmpIO%shcxy)) return
    if (.not. allocated(NoahmpIO%shgxy)) return
    if (.not. allocated(NoahmpIO%sifract)) return
    if (.not. allocated(NoahmpIO%smcwtdxy)) return
    if (.not. allocated(NoahmpIO%smois)) return
    if (.not. allocated(NoahmpIO%smoiseq)) return
    if (.not. allocated(NoahmpIO%smstav)) return
    if (.not. allocated(NoahmpIO%smstot)) return
    if (.not. allocated(NoahmpIO%sneqvoxy)) return
    if (.not. allocated(NoahmpIO%snicexy)) return
    if (.not. allocated(NoahmpIO%snliqxy)) return
    if (.not. allocated(NoahmpIO%snow)) return
    if (.not. allocated(NoahmpIO%snowc)) return
    if (.not. allocated(NoahmpIO%snowenergy)) return
    if (.not. allocated(NoahmpIO%snowh)) return
    if (.not. allocated(NoahmpIO%snowlsm)) return
    if (.not. allocated(NoahmpIO%soilenergy)) return
    if (.not. allocated(NoahmpIO%sr)) return
    if (.not. allocated(NoahmpIO%stblcpxy)) return
    if (.not. allocated(NoahmpIO%stmassxy)) return
    if (.not. allocated(NoahmpIO%swdown)) return
    if (.not. allocated(NoahmpIO%t2mbxy)) return
    if (.not. allocated(NoahmpIO%t2mvxy)) return
    if (.not. allocated(NoahmpIO%t_phy)) return
    if (.not. allocated(NoahmpIO%tahxy)) return
    if (.not. allocated(NoahmpIO%taussxy)) return
    if (.not. allocated(NoahmpIO%td_fraction)) return
    if (.not. allocated(NoahmpIO%tgbxy)) return
    if (.not. allocated(NoahmpIO%tgvxy)) return
    if (.not. allocated(NoahmpIO%tgxy)) return
    if (.not. allocated(NoahmpIO%tmn)) return
    if (.not. allocated(NoahmpIO%tradxy)) return
    if (.not. allocated(NoahmpIO%trxy)) return
    if (.not. allocated(NoahmpIO%tsk)) return
    if (.not. allocated(NoahmpIO%tslb)) return
    if (.not. allocated(NoahmpIO%tsnoxy)) return
    if (.not. allocated(NoahmpIO%tvxy)) return
    if (.not. allocated(NoahmpIO%u_phy)) return
    if (.not. allocated(NoahmpIO%udrunoff)) return
    if (.not. allocated(NoahmpIO%v_phy)) return
    if (.not. allocated(NoahmpIO%vegfra)) return
    if (.not. allocated(NoahmpIO%waxy)) return
    if (.not. allocated(NoahmpIO%wgapxy)) return
    if (.not. allocated(NoahmpIO%woodxy)) return
    if (.not. allocated(NoahmpIO%wslakexy)) return
    if (.not. allocated(NoahmpIO%wtxy)) return
    if (.not. allocated(NoahmpIO%xice)) return
    if (.not. allocated(NoahmpIO%xland)) return
    if (.not. allocated(NoahmpIO%xlat)) return
    if (.not. allocated(NoahmpIO%xsaixy)) return
    if (.not. allocated(NoahmpIO%z0)) return
    if (.not. allocated(NoahmpIO%znt)) return
    if (.not. allocated(NoahmpIO%zsnsoxy)) return
    if (.not. allocated(NoahmpIO%zsoil)) return
    if (.not. allocated(NoahmpIO%zwtxy)) return
#ifdef WRF_HYDRO
    ! Phase 49 H1 (carrier stage 15): the five WRF-Hydro exchange arrays join the residency set.
    if (.not. allocated(NoahmpIO%infxsrt)) return
    if (.not. allocated(NoahmpIO%qtiledrain)) return
    if (.not. allocated(NoahmpIO%sfcheadrt)) return
    if (.not. allocated(NoahmpIO%soldrain)) return
    if (.not. allocated(NoahmpIO%zwatble2d)) return
#endif
    NoahmpGpuIOAllocated = .true.
  end function NoahmpGpuIOAllocated
end module NoahmpGpuDriverMod
