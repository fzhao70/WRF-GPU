!+---+-----------------------------------------------------------------+
!.. This subroutine computes the moisture tendencies of water vapor,
!.. cloud droplets, rain, cloud ice (pristine), snow, and graupel.
!.. Prior to WRFv2.2 this code was based on Reisner et al (1998), but
!.. few of those pieces remain.  A complete description is now found in
!.. Thompson, G., P. R. Field, R. M. Rasmussen, and W. D. Hall, 2008:
!.. Explicit Forecasts of winter precipitation using an improved bulk
!.. microphysics scheme. Part II: Implementation of a new snow
!.. parameterization.  Mon. Wea. Rev., 136, 5095-5115.
!.. Prior to WRFv3.1, this code was single-moment rain prediction as
!.. described in the reference above, but in v3.1 and higher, the
!.. scheme is two-moment rain (predicted rain number concentration).
!..
!.. Beginning with WRFv3.6, this is also the "aerosol-aware" scheme as
!.. described in Thompson, G. and T. Eidhammer, 2014:  A study of
!.. aerosol impacts on clouds and precipitation development in a large
!.. winter cyclone.  J. Atmos. Sci., 71, 3636-3658.  Setting WRF
!.. namelist option mp_physics=8 utilizes the older one-moment cloud
!.. water with constant droplet concentration set as Nt_c (found below)
!.. while mp_physics=28 uses double-moment cloud droplet number
!.. concentration, which is not permitted to exceed Nt_c_max below.
!..
!.. Most importantly, users may wish to modify the prescribed number of
!.. cloud droplets (Nt_c; see guidelines mentioned below).  Otherwise,
!.. users may alter the rain and graupel size distribution parameters
!.. to use exponential (Marshal-Palmer) or generalized gamma shape.
!.. The snow field assumes a combination of two gamma functions (from
!.. Field et al. 2005) and would require significant modifications
!.. throughout the entire code to alter its shape as well as accretion
!.. rates.  Users may also alter the constants used for density of rain,
!.. graupel, ice, and snow, but the latter is not constant when using
!.. Paul Field's snow distribution and moments methods.  Other values
!.. users can modify include the constants for mass and/or velocity
!.. power law relations and assumed capacitances used in deposition/
!.. sublimation/evaporation/melting.
!.. Remaining values should probably be left alone.
!..
!..Author: Greg Thompson, NCAR-RAL, gthompsn@ucar.edu, 303-497-2805
!..Last modified: 24 Jan 2018   Aerosol additions to v3.5.1 code 9/2013
!..                 Cloud fraction additions 11/2014 part of pre-v3.7
!..                 3-moment graupel/hail additions Aug. 2018 (released in v4.4)
!+---+-----------------------------------------------------------------+
!wrft:model_layer:physics
!+---+-----------------------------------------------------------------+
!


      MODULE module_mp_thompson

      USE module_wrf_error
      USE module_mp_radar
#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
      USE module_dm, ONLY : wrf_dm_max_real
#endif
      USE module_model_constants, only : RE_QC_BG, RE_QI_BG, RE_QS_BG

      IMPLICIT NONE

      LOGICAL, PARAMETER, PRIVATE:: iiwarm = .false.
      LOGICAL, PRIVATE:: is_aerosol_aware = .false.
      LOGICAL, PARAMETER, PRIVATE:: dustyIce = .true.
      LOGICAL, PARAMETER, PRIVATE:: homogIce = .true.
      LOGICAL, PRIVATE:: is_hail_aware = .false.

      INTEGER, PARAMETER, PRIVATE:: IFDRY = 0
      REAL, PARAMETER, PRIVATE:: T_0 = 273.15
      REAL, PARAMETER, PRIVATE:: PI = 3.1415926536

!..Densities of rain, snow, graupel, and cloud ice.
      REAL, PARAMETER, PRIVATE:: rho_w = 1000.0
      REAL, PRIVATE:: rho_s = 100.0
      REAL, PARAMETER, PRIVATE:: rho_i = 890.0
      INTEGER, PARAMETER, PRIVATE:: NRHG = 9
      INTEGER, PARAMETER, PRIVATE:: NRHG1 = 1
      INTEGER :: dimNRHG

      REAL, DIMENSION(NRHG), PARAMETER, PRIVATE:: &
           rho_g = (/50., 100., 200., 300., 400., 500., 600., 700., 800./)
      INTEGER, PARAMETER :: idx_bg1 = 5 ! index for rhog when mp=8 or 28

!..Prescribed number of cloud droplets.  Set according to known data or
!.. roughly 100 per cc (100.E6 m^-3) for Maritime cases and
!.. 300 per cc (300.E6 m^-3) for Continental.  Gamma shape parameter,
!.. mu_c, calculated based on Nt_c is important in autoconversion
!.. scheme.  In 2-moment cloud water, Nt_c represents a maximum of
!.. droplet concentration and nu_c is also variable depending on local
!.. droplet number concentration.
      REAL, PARAMETER, PRIVATE:: Nt_c = 100.E6
      REAL, PARAMETER, PRIVATE:: Nt_c_max = 1999.E6

!..Declaration of constants for assumed CCN/IN aerosols when none in
!.. the input data.  Look inside the init routine for modifications
!.. due to surface land-sea points or vegetation characteristics.
      REAL, PARAMETER, PRIVATE:: naIN0 = 1.5E6
      REAL, PARAMETER, PRIVATE:: naIN1 = 0.5E6
      REAL, PARAMETER, PRIVATE:: naCCN0 = 300.0E6
      REAL, PARAMETER, PRIVATE:: naCCN1 = 50.0E6
      REAL, PARAMETER, PRIVATE:: naBC0 = 150.0E6
      REAL, PARAMETER, PRIVATE:: naBC1 = 25.0E6

!..Generalized gamma distributions for rain, graupel and cloud ice.
!.. N(D) = N_0 * D**mu * exp(-lamda*D);  mu=0 is exponential.
      REAL, PARAMETER, PRIVATE:: mu_r = 0.0
      REAL, PARAMETER, PRIVATE:: mu_g = 0.0
      REAL, PARAMETER, PRIVATE:: mu_i = 0.0
      REAL, PRIVATE:: mu_c

!..Sum of two gamma distrib for snow (Field et al. 2005).
!.. N(D) = M2**4/M3**3 * [Kap0*exp(-M2*Lam0*D/M3)
!..    + Kap1*(M2/M3)**mu_s * D**mu_s * exp(-M2*Lam1*D/M3)]
!.. M2 and M3 are the (bm_s)th and (bm_s+1)th moments respectively
!.. calculated as function of ice water content and temperature.
      REAL, PARAMETER, PRIVATE:: mu_s = 0.6357
      REAL, PARAMETER, PRIVATE:: Kap0 = 490.6
      REAL, PARAMETER, PRIVATE:: Kap1 = 17.46
      REAL, PARAMETER, PRIVATE:: Lam0 = 20.78
      REAL, PARAMETER, PRIVATE:: Lam1 = 3.29

!..Y-intercept parameter for graupel is not constant and depends on
!.. mixing ratio.  Also, when mu_g is non-zero, these become equiv
!.. y-intercept for an exponential distrib and proper values are
!.. computed based on same mixing ratio and total number concentration.
      REAL, PARAMETER, PRIVATE:: gonv_min = 1.E2
      REAL, PARAMETER, PRIVATE:: gonv_max = 1.E6

!..Mass power law relations:  mass = am*D**bm
!.. Snow from Field et al. (2005), others assume spherical form.
      REAL, PARAMETER, PRIVATE:: am_r = PI*rho_w/6.0
      REAL, PARAMETER, PRIVATE:: bm_r = 3.0
      REAL, PARAMETER, PRIVATE:: am_s = 0.069
      REAL, PARAMETER, PRIVATE:: bm_s = 2.0
      REAL, DIMENSION(NRHG), PARAMETER,PRIVATE:: am_g = (/              &
     &            PI*rho_g(1)/6.0, PI*rho_g(2)/6.0, PI*rho_g(3)/6.0,    &
     &            PI*rho_g(4)/6.0, PI*rho_g(5)/6.0, PI*rho_g(6)/6.0,    &
     &            PI*rho_g(7)/6.0, PI*rho_g(8)/6.0, PI*rho_g(9)/6.0 /)
      REAL, PARAMETER, PRIVATE:: bm_g = 3.0
      REAL, PARAMETER, PRIVATE:: am_i = PI*rho_i/6.0
      REAL, PARAMETER, PRIVATE:: bm_i = 3.0

!..Fallspeed power laws relations:  v = (av*D**bv)*exp(-fv*D)
!.. Rain from Ferrier (1994), ice, snow, and graupel from
!.. Thompson et al (2008). Coefficient fv is zero for graupel/ice.
      REAL, PARAMETER, PRIVATE:: av_r = 4854.0
      REAL, PARAMETER, PRIVATE:: bv_r = 1.0
      REAL, PARAMETER, PRIVATE:: fv_r = 195.0
      REAL, PARAMETER, PRIVATE:: av_s = 40.0
      REAL, PARAMETER, PRIVATE:: bv_s = 0.55
      REAL, PARAMETER, PRIVATE:: fv_s = 100.0
      REAL, PARAMETER, PRIVATE:: av_g_old = 442.0
      REAL, PARAMETER, PRIVATE:: bv_g_old = 0.89
      REAL, DIMENSION(NRHG), PRIVATE:: & ! Computed from A. Heymsfield: Best - Reynolds relation
     &    av_g = (/ 45.9173813, 67.0867386, 98.0158463, 122.353378,     &
     &              143.204224, 161.794724, 178.762115, 194.488785,     &
     &              209.225876/)
      REAL, DIMENSION(NRHG), PRIVATE:: & ! Computed from A. Heymsfield: Best - Reynolds relation
     &    bv_g = (/0.640961647, 0.640961647, 0.640961647, 0.640961647,  &
     &             0.640961647, 0.640961647, 0.640961647, 0.640961647,  &
     &             0.640961647/)
      REAL, PARAMETER, PRIVATE:: a_coeff = 0.47244157
      REAL, PARAMETER, PRIVATE:: b_coeff = 0.54698726
      REAL, PARAMETER, PRIVATE:: av_i = 1493.9
      REAL, PARAMETER, PRIVATE:: bv_i = 1.0
      REAL, PARAMETER, PRIVATE:: av_c = 0.316946E8
      REAL, PARAMETER, PRIVATE:: bv_c = 2.0

!..Capacitance of sphere and plates/aggregates: D**3, D**2
      REAL, PARAMETER, PRIVATE:: C_cube = 0.5
      REAL, PARAMETER, PRIVATE:: C_sqrd = 0.15

!..Collection efficiencies.  Rain/snow/graupel collection of cloud
!.. droplets use variables (Ef_rw, Ef_sw, Ef_gw respectively) and
!.. get computed elsewhere because they are dependent on stokes
!.. number.
      REAL, PARAMETER, PRIVATE:: Ef_si = 0.05
      REAL, PARAMETER, PRIVATE:: Ef_rs = 0.95
      REAL, PARAMETER, PRIVATE:: Ef_rg = 0.75
      REAL, PARAMETER, PRIVATE:: Ef_ri = 0.95

!..Minimum microphys values
!.. R1 value, 1.E-12, cannot be set lower because of numerical
!.. problems with Paul Field's moments and should not be set larger
!.. because of truncation problems in snow/ice growth.
      REAL, PARAMETER, PRIVATE:: R1 = 1.E-12
      REAL, PARAMETER, PRIVATE:: R2 = 1.E-6
      REAL, PARAMETER, PRIVATE:: eps = 1.E-15

!..Constants in Cooper curve relation for cloud ice number.
      REAL, PARAMETER, PRIVATE:: TNO = 5.0
      REAL, PARAMETER, PRIVATE:: ATO = 0.304

!..Rho_not used in fallspeed relations (rho_not/rho)**.5 adjustment.
      REAL, PARAMETER, PRIVATE:: rho_not = 101325.0/(287.05*298.0)

!..Schmidt number
      REAL, PARAMETER, PRIVATE:: Sc = 0.632
      REAL, PRIVATE:: Sc3

!..Homogeneous freezing temperature
      REAL, PARAMETER, PRIVATE:: HGFR = 235.16

!..Water vapor and air gas constants at constant pressure
      REAL, PARAMETER, PRIVATE:: Rv = 461.5
      REAL, PARAMETER, PRIVATE:: oRv = 1./Rv
      REAL, PARAMETER, PRIVATE:: R = 287.04
      REAL, PARAMETER, PRIVATE:: Cp = 1004.0
      REAL, PARAMETER, PRIVATE:: R_uni = 8.314                           ! J (mol K)-1

      DOUBLE PRECISION, PARAMETER, PRIVATE:: k_b = 1.38065E-23           ! Boltzmann constant [J/K]
      DOUBLE PRECISION, PARAMETER, PRIVATE:: M_w = 18.01528E-3           ! molecular mass of water [kg/mol]
      DOUBLE PRECISION, PARAMETER, PRIVATE:: M_a = 28.96E-3              ! molecular mass of air [kg/mol]
      DOUBLE PRECISION, PARAMETER, PRIVATE:: N_avo = 6.022E23            ! Avogadro number [1/mol]
      DOUBLE PRECISION, PARAMETER, PRIVATE:: ma_w = M_w / N_avo          ! mass of water molecule [kg]
      REAL, PARAMETER, PRIVATE:: ar_volume = 4./3.*PI*(2.5e-6)**3        ! assume radius of 0.025 micrometer, 2.5e-6 cm

!..Enthalpy of sublimation, vaporization, and fusion at 0C.
      REAL, PARAMETER, PRIVATE:: lsub = 2.834E6
      REAL, PARAMETER, PRIVATE:: lvap0 = 2.5E6
      REAL, PARAMETER, PRIVATE:: lfus = lsub - lvap0
      REAL, PARAMETER, PRIVATE:: olfus = 1./lfus

!..Ice initiates with this mass (kg), corresponding diameter calc.
!..Min diameters and mass of cloud, rain, snow, and graupel (m, kg).
      REAL, PARAMETER, PRIVATE:: xm0i = 1.E-12
      REAL, PARAMETER, PRIVATE:: D0c = 1.E-6
      REAL, PARAMETER, PRIVATE:: D0r = 50.E-6
      REAL, PARAMETER, PRIVATE:: D0s = 300.E-6
      REAL, PARAMETER, PRIVATE:: D0g = 350.E-6
      REAL, PRIVATE:: D0i, xm0s, xm0g

!..Lookup table dimensions
      INTEGER, PARAMETER, PRIVATE:: nbins = 100
      INTEGER, PARAMETER, PRIVATE:: nbc = nbins
      INTEGER, PARAMETER, PRIVATE:: nbi = nbins
      INTEGER, PARAMETER, PRIVATE:: nbr = nbins
      INTEGER, PARAMETER, PRIVATE:: nbs = nbins
      INTEGER, PARAMETER, PRIVATE:: nbg = nbins
      INTEGER, PARAMETER, PRIVATE:: ntb_c = 37
      INTEGER, PARAMETER, PRIVATE:: ntb_i = 64
      INTEGER, PARAMETER, PRIVATE:: ntb_r = 37
      INTEGER, PARAMETER, PRIVATE:: ntb_s = 37
      INTEGER, PARAMETER, PRIVATE:: ntb_g = 37
      INTEGER, PARAMETER, PRIVATE:: ntb_g1 = 37
      INTEGER, PARAMETER, PRIVATE:: ntb_r1 = 37
      INTEGER, PARAMETER, PRIVATE:: ntb_i1 = 55
      INTEGER, PARAMETER, PRIVATE:: ntb_t = 9
      INTEGER, PRIVATE:: nic1, nic2, nii2, nii3, nir2, nir3, nis2, nig2, nig3
      INTEGER, PARAMETER, PRIVATE:: ntb_arc = 7
      INTEGER, PARAMETER, PRIVATE:: ntb_arw = 9
      INTEGER, PARAMETER, PRIVATE:: ntb_art = 7
      INTEGER, PARAMETER, PRIVATE:: ntb_arr = 5
      INTEGER, PARAMETER, PRIVATE:: ntb_ark = 4
      INTEGER, PARAMETER, PRIVATE:: ntb_IN = 55
      INTEGER, PRIVATE:: niIN2

      DOUBLE PRECISION, DIMENSION(nbins+1):: xDx
      DOUBLE PRECISION, DIMENSION(nbc):: Dc, dtc
      DOUBLE PRECISION, DIMENSION(nbi):: Di, dti
      DOUBLE PRECISION, DIMENSION(nbr):: Dr, dtr
      DOUBLE PRECISION, DIMENSION(nbs):: Ds, dts
      DOUBLE PRECISION, DIMENSION(nbg):: Dg, dtg
      DOUBLE PRECISION, DIMENSION(nbc):: t_Nc

!..Lookup tables for cloud water content (kg/m**3).
      REAL, DIMENSION(ntb_c), PARAMETER, PRIVATE:: &
      r_c = (/1.e-6,2.e-6,3.e-6,4.e-6,5.e-6,6.e-6,7.e-6,8.e-6,9.e-6, &
              1.e-5,2.e-5,3.e-5,4.e-5,5.e-5,6.e-5,7.e-5,8.e-5,9.e-5, &
              1.e-4,2.e-4,3.e-4,4.e-4,5.e-4,6.e-4,7.e-4,8.e-4,9.e-4, &
              1.e-3,2.e-3,3.e-3,4.e-3,5.e-3,6.e-3,7.e-3,8.e-3,9.e-3, &
              1.e-2/)

!..Lookup tables for cloud ice content (kg/m**3).
      REAL, DIMENSION(ntb_i), PARAMETER, PRIVATE:: &
      r_i = (/1.e-10,2.e-10,3.e-10,4.e-10, &
              5.e-10,6.e-10,7.e-10,8.e-10,9.e-10, &
              1.e-9,2.e-9,3.e-9,4.e-9,5.e-9,6.e-9,7.e-9,8.e-9,9.e-9, &
              1.e-8,2.e-8,3.e-8,4.e-8,5.e-8,6.e-8,7.e-8,8.e-8,9.e-8, &
              1.e-7,2.e-7,3.e-7,4.e-7,5.e-7,6.e-7,7.e-7,8.e-7,9.e-7, &
              1.e-6,2.e-6,3.e-6,4.e-6,5.e-6,6.e-6,7.e-6,8.e-6,9.e-6, &
              1.e-5,2.e-5,3.e-5,4.e-5,5.e-5,6.e-5,7.e-5,8.e-5,9.e-5, &
              1.e-4,2.e-4,3.e-4,4.e-4,5.e-4,6.e-4,7.e-4,8.e-4,9.e-4, &
              1.e-3/)

!..Lookup tables for rain content (kg/m**3).
      REAL, DIMENSION(ntb_r), PARAMETER, PRIVATE:: &
      r_r = (/1.e-6,2.e-6,3.e-6,4.e-6,5.e-6,6.e-6,7.e-6,8.e-6,9.e-6, &
              1.e-5,2.e-5,3.e-5,4.e-5,5.e-5,6.e-5,7.e-5,8.e-5,9.e-5, &
              1.e-4,2.e-4,3.e-4,4.e-4,5.e-4,6.e-4,7.e-4,8.e-4,9.e-4, &
              1.e-3,2.e-3,3.e-3,4.e-3,5.e-3,6.e-3,7.e-3,8.e-3,9.e-3, &
              1.e-2/)

!..Lookup tables for graupel content (kg/m**3).
      REAL, DIMENSION(ntb_g), PARAMETER, PRIVATE:: &
      r_g = (/1.e-6,2.e-6,3.e-6,4.e-6,5.e-6,6.e-6,7.e-6,8.e-6,9.e-6, &
              1.e-5,2.e-5,3.e-5,4.e-5,5.e-5,6.e-5,7.e-5,8.e-5,9.e-5, &
              1.e-4,2.e-4,3.e-4,4.e-4,5.e-4,6.e-4,7.e-4,8.e-4,9.e-4, &
              1.e-3,2.e-3,3.e-3,4.e-3,5.e-3,6.e-3,7.e-3,8.e-3,9.e-3, &
              1.e-2/)

!..Lookup tables for snow content (kg/m**3).
      REAL, DIMENSION(ntb_s), PARAMETER, PRIVATE:: &
      r_s = (/1.e-6,2.e-6,3.e-6,4.e-6,5.e-6,6.e-6,7.e-6,8.e-6,9.e-6, &
              1.e-5,2.e-5,3.e-5,4.e-5,5.e-5,6.e-5,7.e-5,8.e-5,9.e-5, &
              1.e-4,2.e-4,3.e-4,4.e-4,5.e-4,6.e-4,7.e-4,8.e-4,9.e-4, &
              1.e-3,2.e-3,3.e-3,4.e-3,5.e-3,6.e-3,7.e-3,8.e-3,9.e-3, &
              1.e-2/)

!..Lookup tables for rain y-intercept parameter (/m**4).
      REAL, DIMENSION(ntb_r1), PARAMETER, PRIVATE:: &
      N0r_exp = (/1.e6,2.e6,3.e6,4.e6,5.e6,6.e6,7.e6,8.e6,9.e6, &
                  1.e7,2.e7,3.e7,4.e7,5.e7,6.e7,7.e7,8.e7,9.e7, &
                  1.e8,2.e8,3.e8,4.e8,5.e8,6.e8,7.e8,8.e8,9.e8, &
                  1.e9,2.e9,3.e9,4.e9,5.e9,6.e9,7.e9,8.e9,9.e9, &
                  1.e10/)

!..Lookup tables for graupel y-intercept parameter (/m**4).
      REAL, DIMENSION(ntb_g1), PARAMETER, PRIVATE:: &
      N0g_exp = (/1.e2,2.e2,3.e2,4.e2,5.e2,6.e2,7.e2,8.e2,9.e2, &
                  1.e3,2.e3,3.e3,4.e3,5.e3,6.e3,7.e3,8.e3,9.e3, &
                  1.e4,2.e4,3.e4,4.e4,5.e4,6.e4,7.e4,8.e4,9.e4, &
                  1.e5,2.e5,3.e5,4.e5,5.e5,6.e5,7.e5,8.e5,9.e5, &
                  1.e6/)

!..Lookup tables for ice number concentration (/m**3).
      REAL, DIMENSION(ntb_i1), PARAMETER, PRIVATE:: &
      Nt_i = (/1.0,2.0,3.0,4.0,5.0,6.0,7.0,8.0,9.0, &
               1.e1,2.e1,3.e1,4.e1,5.e1,6.e1,7.e1,8.e1,9.e1, &
               1.e2,2.e2,3.e2,4.e2,5.e2,6.e2,7.e2,8.e2,9.e2, &
               1.e3,2.e3,3.e3,4.e3,5.e3,6.e3,7.e3,8.e3,9.e3, &
               1.e4,2.e4,3.e4,4.e4,5.e4,6.e4,7.e4,8.e4,9.e4, &
               1.e5,2.e5,3.e5,4.e5,5.e5,6.e5,7.e5,8.e5,9.e5, &
               1.e6/)

!..Aerosol table parameter: Number of available aerosols, vertical
!.. velocity, temperature, aerosol mean radius, and hygroscopicity.
      REAL, DIMENSION(ntb_arc), PARAMETER, PRIVATE:: &
      ta_Na = (/10.0, 31.6, 100.0, 316.0, 1000.0, 3160.0, 10000.0/)
      REAL, DIMENSION(ntb_arw), PARAMETER, PRIVATE:: &
      ta_Ww = (/0.01, 0.0316, 0.1, 0.316, 1.0, 3.16, 10.0, 31.6, 100.0/)
      REAL, DIMENSION(ntb_art), PARAMETER, PRIVATE:: &
      ta_Tk = (/243.15, 253.15, 263.15, 273.15, 283.15, 293.15, 303.15/)
      REAL, DIMENSION(ntb_arr), PARAMETER, PRIVATE:: &
      ta_Ra = (/0.01, 0.02, 0.04, 0.08, 0.16/)
      REAL, DIMENSION(ntb_ark), PARAMETER, PRIVATE:: &
      ta_Ka = (/0.2, 0.4, 0.6, 0.8/)

!..Lookup tables for IN concentration (/m**3) from 0.001 to 1000/Liter.
      REAL, DIMENSION(ntb_IN), PARAMETER, PRIVATE:: &
      Nt_IN = (/1.0,2.0,3.0,4.0,5.0,6.0,7.0,8.0,9.0, &
               1.e1,2.e1,3.e1,4.e1,5.e1,6.e1,7.e1,8.e1,9.e1, &
               1.e2,2.e2,3.e2,4.e2,5.e2,6.e2,7.e2,8.e2,9.e2, &
               1.e3,2.e3,3.e3,4.e3,5.e3,6.e3,7.e3,8.e3,9.e3, &
               1.e4,2.e4,3.e4,4.e4,5.e4,6.e4,7.e4,8.e4,9.e4, &
               1.e5,2.e5,3.e5,4.e5,5.e5,6.e5,7.e5,8.e5,9.e5, &
               1.e6/)

!..For snow moments conversions (from Field et al. 2005)
      REAL, DIMENSION(10), PARAMETER, PRIVATE:: &
      sa = (/ 5.065339, -0.062659, -3.032362, 0.029469, -0.000285, &
              0.31255,   0.000204,  0.003199, 0.0,      -0.015952/)
      REAL, DIMENSION(10), PARAMETER, PRIVATE:: &
      sb = (/ 0.476221, -0.015896,  0.165977, 0.007468, -0.000141, &
              0.060366,  0.000079,  0.000594, 0.0,      -0.003577/)

!..Temperatures (5 C interval 0 to -40) used in lookup tables.
      REAL, DIMENSION(ntb_t), PARAMETER, PRIVATE:: &
      Tc = (/-0.01, -5., -10., -15., -20., -25., -30., -35., -40./)

!..Lookup tables for various accretion/collection terms.
!.. ntb_x refers to the number of elements for rain, snow, graupel,
!.. and temperature array indices.  Variables beginning with t-p/c/m/n
!.. represent lookup tables.  Save compile-time memory by making
!.. allocatable (2009Jun12, J. Michalakes).
      INTEGER, PARAMETER, PRIVATE:: R8SIZE = 8
      INTEGER, PARAMETER, PRIVATE:: R4SIZE = 4
      REAL (KIND=R8SIZE), ALLOCATABLE, DIMENSION(:,:,:,:,:)::           &
                tcg_racg, tmr_racg, tcr_gacr,                           & ! tmg_gacr
                tnr_racg, tnr_gacr
      REAL (KIND=R8SIZE), ALLOCATABLE, DIMENSION(:,:,:,:)::             &
                tcs_racs1, tmr_racs1, tcs_racs2, tmr_racs2,             &
                tcr_sacr1, tms_sacr1, tcr_sacr2, tms_sacr2,             &
                tnr_racs1, tnr_racs2, tnr_sacr1, tnr_sacr2
      REAL (KIND=R8SIZE), ALLOCATABLE, DIMENSION(:,:,:,:)::             &
                tpi_qcfz, tni_qcfz
      REAL (KIND=R8SIZE), ALLOCATABLE, DIMENSION(:,:,:,:)::             &
                tpi_qrfz, tpg_qrfz, tni_qrfz, tnr_qrfz
      REAL (KIND=R8SIZE), ALLOCATABLE, DIMENSION(:,:)::                 &
                tps_iaus, tni_iaus, tpi_ide
      REAL (KIND=R8SIZE), ALLOCATABLE, DIMENSION(:,:):: t_Efrw
      REAL (KIND=R8SIZE), ALLOCATABLE, DIMENSION(:,:):: t_Efsw
      REAL (KIND=R8SIZE), ALLOCATABLE, DIMENSION(:,:,:):: tnr_rev
      REAL (KIND=R8SIZE), ALLOCATABLE, DIMENSION(:,:,:)::               &
                tpc_wev, tnc_wev
      REAL (KIND=R4SIZE), ALLOCATABLE, DIMENSION(:,:,:,:,:):: tnccn_act

!..Variables holding a bunch of exponents and gamma values (cloud water,
!.. cloud ice, rain, snow, then graupel).
      REAL, DIMENSION(5,15), PRIVATE:: cce, ccg
      REAL, DIMENSION(15), PRIVATE::  ocg1, ocg2
      REAL, DIMENSION(7), PRIVATE:: cie, cig
      REAL, PRIVATE:: oig1, oig2, obmi
      REAL, DIMENSION(13), PRIVATE:: cre, crg
      REAL, PRIVATE:: ore1, org1, org2, org3, obmr
      REAL, DIMENSION(17), PRIVATE:: cse, csg
      REAL, PRIVATE:: oams, obms, ocms
      REAL, DIMENSION(12,NRHG), PRIVATE:: cge, cgg
      REAL, PRIVATE:: oge1, ogg1, ogg2, ogg3, obmg
      REAL, DIMENSION(NRHG), PRIVATE:: oamg, ocmg

!..Declaration of precomputed constants in various rate eqns.
      REAL:: t1_qr_qc, t1_qr_qi, t2_qr_qi, t1_qg_qc, t1_qs_qc, t1_qs_qi
      REAL:: t1_qr_ev, t2_qr_ev
      REAL:: t1_qs_sd, t2_qs_sd, t1_qg_sd, t2_qg_sd
      REAL:: t1_qs_me, t2_qs_me, t1_qg_me, t2_qg_me

! Persistent slot-first column scratch; allocated on the host.
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qv1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qc1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qi1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qr1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qs1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qg1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qb1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_ni1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nr1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nc1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_ng1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nwfa1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nifa1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nbca1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_t1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_p1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_w1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_dz1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_tten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qvten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qcten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qiten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qrten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qsten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qgten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qbten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_niten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nrten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_ncten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_ngten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nwfaten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nifaten(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nbcaten(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prw_vcd(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnc_wcd(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnc_wau(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnc_rcw(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnc_scw(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnc_gcw(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pna_rca(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pna_sca(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pna_gca(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnd_rcd(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnd_scd(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnd_gcd(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnb_rcb(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnb_scb(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnb_gcb(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prr_wau(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prr_rcw(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prr_rcs(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prr_rcg(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prr_sml(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prr_gml(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prr_rci(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prv_rev(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnr_wau(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnr_rcs(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnr_rcg(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnr_rci(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnr_sml(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnr_gml(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnr_rev(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnr_rcr(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pnr_rfz(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pri_inu(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pni_inu(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pri_ihm(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pni_ihm(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pri_wfz(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pni_wfz(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pri_rfz(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pni_rfz(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pri_ide(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pni_ide(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pri_rci(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pni_rci(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pni_sci(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pni_iau(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pri_iha(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pni_iha(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prs_iau(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prs_sci(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prs_rcs(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prs_scw(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prs_sde(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prs_ihm(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prs_ide(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prg_scw(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prg_rfz(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prg_gde(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prg_gcw(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prg_rci(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prg_rcs(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prg_rcg(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_prg_ihm(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_png_rcs(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_png_rcg(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_png_scw(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_png_gde(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pbg_scw(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pbg_rfz(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pbg_gcw(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pbg_rci(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pbg_rcs(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pbg_rcg(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pbg_sml(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_pbg_gml(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_temp(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_twet(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_pres(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qv(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_rc(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_ri(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_rr(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_rs(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_rg(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_rb(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_ni(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nr(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nc(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_ns(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_ng(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nwfa(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nifa(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_nbca(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_rho(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_rhof(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_rhof2(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qvs(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_qvsi(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_delqvs(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_satw(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_sati(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_ssatw(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_ssati(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_diffu(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_visco(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_vsc2(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_tcond(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_lvap(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_ocp(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_lvt2(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_ilamr(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_ilamg(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_n0_r(:,:)
      DOUBLE PRECISION, ALLOCATABLE, PRIVATE, SAVE :: tw_n0_g(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_mvd_r(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_mvd_c(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_mvd_g(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_smob(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_smo2(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_smo1(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_smo0(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_smoc(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_smod(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_smoe(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_smof(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_smog(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_sed_r(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_sed_s(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_sed_g(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_sed_i(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_sed_n(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_sed_c(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_sed_b(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_vtik(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_vtnik(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_vtrk(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_vtnrk(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_vtsk(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_vtgk(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_vtngk(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_vtck(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_vtnck(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_vts_boost(:,:)
      INTEGER, ALLOCATABLE, PRIVATE, SAVE :: tw_idx_bg(:,:)
      LOGICAL, ALLOCATABLE, PRIVATE, SAVE :: tw_l_qc(:,:)
      LOGICAL, ALLOCATABLE, PRIVATE, SAVE :: tw_l_qi(:,:)
      LOGICAL, ALLOCATABLE, PRIVATE, SAVE :: tw_l_qr(:,:)
      LOGICAL, ALLOCATABLE, PRIVATE, SAVE :: tw_l_qs(:,:)
      LOGICAL, ALLOCATABLE, PRIVATE, SAVE :: tw_l_qg(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_drho(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_dbz(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_re_qc1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_re_qi1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_re_qs1d(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: te_rho(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: te_rc(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: te_nc(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: te_ri(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: te_ni(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: te_rs(:,:)
!$acc declare create( &
!$acc& tw_qv1d, tw_qc1d, tw_qi1d, tw_qr1d, tw_qs1d, tw_qg1d, &
!$acc& tw_qb1d, tw_ni1d, tw_nr1d, tw_nc1d, tw_ng1d, tw_nwfa1d, &
!$acc& tw_nifa1d, tw_nbca1d, tw_t1d, tw_p1d, tw_w1d, tw_dz1d, &
!$acc& tw_tten, tw_qvten, tw_qcten, tw_qiten, tw_qrten, tw_qsten, &
!$acc& tw_qgten, tw_qbten, tw_niten, tw_nrten, tw_ncten, tw_ngten, &
!$acc& tw_nwfaten, tw_nifaten, tw_nbcaten, tw_prw_vcd, tw_pnc_wcd, tw_pnc_wau, &
!$acc& tw_pnc_rcw, tw_pnc_scw, tw_pnc_gcw, tw_pna_rca, tw_pna_sca, tw_pna_gca, &
!$acc& tw_pnd_rcd, tw_pnd_scd, tw_pnd_gcd, tw_pnb_rcb, tw_pnb_scb, tw_pnb_gcb, &
!$acc& tw_prr_wau, tw_prr_rcw, tw_prr_rcs, tw_prr_rcg, tw_prr_sml, tw_prr_gml, &
!$acc& tw_prr_rci, tw_prv_rev, tw_pnr_wau, tw_pnr_rcs, tw_pnr_rcg, tw_pnr_rci, &
!$acc& tw_pnr_sml, tw_pnr_gml, tw_pnr_rev, tw_pnr_rcr, tw_pnr_rfz, tw_pri_inu, &
!$acc& tw_pni_inu, tw_pri_ihm, tw_pni_ihm, tw_pri_wfz, tw_pni_wfz, tw_pri_rfz, &
!$acc& tw_pni_rfz, tw_pri_ide, tw_pni_ide, tw_pri_rci, tw_pni_rci, tw_pni_sci, &
!$acc& tw_pni_iau, tw_pri_iha, tw_pni_iha, tw_prs_iau, tw_prs_sci, tw_prs_rcs, &
!$acc& tw_prs_scw, tw_prs_sde, tw_prs_ihm, tw_prs_ide, tw_prg_scw, tw_prg_rfz, &
!$acc& tw_prg_gde, tw_prg_gcw, tw_prg_rci, tw_prg_rcs, tw_prg_rcg, tw_prg_ihm, &
!$acc& tw_png_rcs, tw_png_rcg, tw_png_scw, tw_png_gde, tw_pbg_scw, tw_pbg_rfz, &
!$acc& tw_pbg_gcw, tw_pbg_rci, tw_pbg_rcs, tw_pbg_rcg, tw_pbg_sml, tw_pbg_gml, &
!$acc& tw_temp, tw_twet, tw_pres, tw_qv, tw_rc, tw_ri, &
!$acc& tw_rr, tw_rs, tw_rg, tw_rb, tw_ni, tw_nr, &
!$acc& tw_nc, tw_ns, tw_ng, tw_nwfa, tw_nifa, tw_nbca, &
!$acc& tw_rho, tw_rhof, tw_rhof2, tw_qvs, tw_qvsi, tw_delqvs, &
!$acc& tw_satw, tw_sati, tw_ssatw, tw_ssati, tw_diffu, tw_visco, &
!$acc& tw_vsc2, tw_tcond, tw_lvap, tw_ocp, tw_lvt2, tw_ilamr, &
!$acc& tw_ilamg, tw_n0_r, tw_n0_g, tw_mvd_r, tw_mvd_c, tw_mvd_g, &
!$acc& tw_smob, tw_smo2, tw_smo1, tw_smo0, tw_smoc, tw_smod, &
!$acc& tw_smoe, tw_smof, tw_smog, tw_sed_r, tw_sed_s, tw_sed_g, &
!$acc& tw_sed_i, tw_sed_n, tw_sed_c, tw_sed_b, tw_vtik, tw_vtnik, &
!$acc& tw_vtrk, tw_vtnrk, tw_vtsk, tw_vtgk, tw_vtngk, tw_vtck, &
!$acc& tw_vtnck, tw_vts_boost, tw_idx_bg, tw_l_qc, tw_l_qi, tw_l_qr, &
!$acc& tw_l_qs, tw_l_qg, tw_drho, tw_dbz, tw_re_qc1d, tw_re_qi1d, &
!$acc& tw_re_qs1d, te_rho, te_rc, te_nc, te_ri, te_ni, &
!$acc& te_rs)
#if ( WRF_CHEM == 1 )
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_rainprod(:,:)
      REAL, ALLOCATABLE, PRIVATE, SAVE :: tw_evapprod(:,:)
!$acc declare create( &
!$acc& tw_rainprod, tw_evapprod)
#endif
      INTEGER, PRIVATE, SAVE :: thom_ws_nslot = 0, thom_ws_kts = 0, thom_ws_kte = -1
      LOGICAL, PRIVATE, SAVE :: thom_dev_ready = .false.
!..phase38 T3: GPU column order (key = cloudy-level count, perm = heavy-first order); see mp_gt_driver.
      INTEGER, ALLOCATABLE, PRIVATE, SAVE :: thom_key(:), thom_perm(:)
!$acc declare create(thom_key, thom_perm)
      PRIVATE :: thom_ws_alloc

! Module constants and lookup tables used by the column routines.
!$acc declare create( &
!$acc& is_aerosol_aware, is_hail_aware, dimNRHG, mu_c, av_g, bv_g, &
!$acc& Sc3, D0i, xm0s, xm0g, nic1, nic2, &
!$acc& nii2, nii3, nir2, nir3, nis2, nig2, &
!$acc& nig3, niIN2, xDx, Dc, dtc, Di, &
!$acc& dti, Dr, dtr, Ds, dts, Dg, &
!$acc& dtg, t_Nc, tcg_racg, tmr_racg, tcr_gacr, tnr_racg, &
!$acc& tnr_gacr, tcs_racs1, tmr_racs1, tcs_racs2, tmr_racs2, tcr_sacr1, &
!$acc& tms_sacr1, tcr_sacr2, tms_sacr2, tnr_racs1, tnr_racs2, tnr_sacr1, &
!$acc& tnr_sacr2, tpi_qcfz, tni_qcfz, tpi_qrfz, tpg_qrfz, tni_qrfz, &
!$acc& tnr_qrfz, tps_iaus, tni_iaus, tpi_ide, t_Efrw, t_Efsw, &
!$acc& tnr_rev, tpc_wev, tnc_wev, tnccn_act, cce, ccg, &
!$acc& ocg1, ocg2, cie, cig, oig1, oig2, &
!$acc& obmi, cre, crg, ore1, org1, org2, &
!$acc& org3, obmr, cse, csg, oams, obms, &
!$acc& ocms, cge, cgg, oge1, ogg1, ogg2, &
!$acc& ogg3, obmg, oamg, ocmg, t1_qr_qc, t1_qr_qi, &
!$acc& t2_qr_qi, t1_qs_qc, t1_qs_qi, t1_qr_ev, t2_qr_ev, t1_qs_sd, &
!$acc& t2_qs_sd, t1_qg_sd, t1_qs_me, t2_qs_me, t1_qg_me)

!+---+
!+---+-----------------------------------------------------------------+
!..END DECLARATIONS
!+---+-----------------------------------------------------------------+
!+---+
!ctrlL

      CONTAINS

      SUBROUTINE thom_ws_alloc(kts, kte, nslot)
      IMPLICIT NONE
      INTEGER, INTENT(IN) :: kts, kte, nslot

      IF (ALLOCATED(tw_qv1d)) THEN
         IF (thom_ws_kts == kts .AND. thom_ws_kte == kte .AND. thom_ws_nslot >= nslot) RETURN
      ENDIF
      IF (ALLOCATED(tw_qv1d)) DEALLOCATE(tw_qv1d)
      IF (ALLOCATED(tw_qc1d)) DEALLOCATE(tw_qc1d)
      IF (ALLOCATED(tw_qi1d)) DEALLOCATE(tw_qi1d)
      IF (ALLOCATED(tw_qr1d)) DEALLOCATE(tw_qr1d)
      IF (ALLOCATED(tw_qs1d)) DEALLOCATE(tw_qs1d)
      IF (ALLOCATED(tw_qg1d)) DEALLOCATE(tw_qg1d)
      IF (ALLOCATED(tw_qb1d)) DEALLOCATE(tw_qb1d)
      IF (ALLOCATED(tw_ni1d)) DEALLOCATE(tw_ni1d)
      IF (ALLOCATED(tw_nr1d)) DEALLOCATE(tw_nr1d)
      IF (ALLOCATED(tw_nc1d)) DEALLOCATE(tw_nc1d)
      IF (ALLOCATED(tw_ng1d)) DEALLOCATE(tw_ng1d)
      IF (ALLOCATED(tw_nwfa1d)) DEALLOCATE(tw_nwfa1d)
      IF (ALLOCATED(tw_nifa1d)) DEALLOCATE(tw_nifa1d)
      IF (ALLOCATED(tw_nbca1d)) DEALLOCATE(tw_nbca1d)
      IF (ALLOCATED(tw_t1d)) DEALLOCATE(tw_t1d)
      IF (ALLOCATED(tw_p1d)) DEALLOCATE(tw_p1d)
      IF (ALLOCATED(tw_w1d)) DEALLOCATE(tw_w1d)
      IF (ALLOCATED(tw_dz1d)) DEALLOCATE(tw_dz1d)
      IF (ALLOCATED(tw_tten)) DEALLOCATE(tw_tten)
      IF (ALLOCATED(tw_qvten)) DEALLOCATE(tw_qvten)
      IF (ALLOCATED(tw_qcten)) DEALLOCATE(tw_qcten)
      IF (ALLOCATED(tw_qiten)) DEALLOCATE(tw_qiten)
      IF (ALLOCATED(tw_qrten)) DEALLOCATE(tw_qrten)
      IF (ALLOCATED(tw_qsten)) DEALLOCATE(tw_qsten)
      IF (ALLOCATED(tw_qgten)) DEALLOCATE(tw_qgten)
      IF (ALLOCATED(tw_qbten)) DEALLOCATE(tw_qbten)
      IF (ALLOCATED(tw_niten)) DEALLOCATE(tw_niten)
      IF (ALLOCATED(tw_nrten)) DEALLOCATE(tw_nrten)
      IF (ALLOCATED(tw_ncten)) DEALLOCATE(tw_ncten)
      IF (ALLOCATED(tw_ngten)) DEALLOCATE(tw_ngten)
      IF (ALLOCATED(tw_nwfaten)) DEALLOCATE(tw_nwfaten)
      IF (ALLOCATED(tw_nifaten)) DEALLOCATE(tw_nifaten)
      IF (ALLOCATED(tw_nbcaten)) DEALLOCATE(tw_nbcaten)
      IF (ALLOCATED(tw_prw_vcd)) DEALLOCATE(tw_prw_vcd)
      IF (ALLOCATED(tw_pnc_wcd)) DEALLOCATE(tw_pnc_wcd)
      IF (ALLOCATED(tw_pnc_wau)) DEALLOCATE(tw_pnc_wau)
      IF (ALLOCATED(tw_pnc_rcw)) DEALLOCATE(tw_pnc_rcw)
      IF (ALLOCATED(tw_pnc_scw)) DEALLOCATE(tw_pnc_scw)
      IF (ALLOCATED(tw_pnc_gcw)) DEALLOCATE(tw_pnc_gcw)
      IF (ALLOCATED(tw_pna_rca)) DEALLOCATE(tw_pna_rca)
      IF (ALLOCATED(tw_pna_sca)) DEALLOCATE(tw_pna_sca)
      IF (ALLOCATED(tw_pna_gca)) DEALLOCATE(tw_pna_gca)
      IF (ALLOCATED(tw_pnd_rcd)) DEALLOCATE(tw_pnd_rcd)
      IF (ALLOCATED(tw_pnd_scd)) DEALLOCATE(tw_pnd_scd)
      IF (ALLOCATED(tw_pnd_gcd)) DEALLOCATE(tw_pnd_gcd)
      IF (ALLOCATED(tw_pnb_rcb)) DEALLOCATE(tw_pnb_rcb)
      IF (ALLOCATED(tw_pnb_scb)) DEALLOCATE(tw_pnb_scb)
      IF (ALLOCATED(tw_pnb_gcb)) DEALLOCATE(tw_pnb_gcb)
      IF (ALLOCATED(tw_prr_wau)) DEALLOCATE(tw_prr_wau)
      IF (ALLOCATED(tw_prr_rcw)) DEALLOCATE(tw_prr_rcw)
      IF (ALLOCATED(tw_prr_rcs)) DEALLOCATE(tw_prr_rcs)
      IF (ALLOCATED(tw_prr_rcg)) DEALLOCATE(tw_prr_rcg)
      IF (ALLOCATED(tw_prr_sml)) DEALLOCATE(tw_prr_sml)
      IF (ALLOCATED(tw_prr_gml)) DEALLOCATE(tw_prr_gml)
      IF (ALLOCATED(tw_prr_rci)) DEALLOCATE(tw_prr_rci)
      IF (ALLOCATED(tw_prv_rev)) DEALLOCATE(tw_prv_rev)
      IF (ALLOCATED(tw_pnr_wau)) DEALLOCATE(tw_pnr_wau)
      IF (ALLOCATED(tw_pnr_rcs)) DEALLOCATE(tw_pnr_rcs)
      IF (ALLOCATED(tw_pnr_rcg)) DEALLOCATE(tw_pnr_rcg)
      IF (ALLOCATED(tw_pnr_rci)) DEALLOCATE(tw_pnr_rci)
      IF (ALLOCATED(tw_pnr_sml)) DEALLOCATE(tw_pnr_sml)
      IF (ALLOCATED(tw_pnr_gml)) DEALLOCATE(tw_pnr_gml)
      IF (ALLOCATED(tw_pnr_rev)) DEALLOCATE(tw_pnr_rev)
      IF (ALLOCATED(tw_pnr_rcr)) DEALLOCATE(tw_pnr_rcr)
      IF (ALLOCATED(tw_pnr_rfz)) DEALLOCATE(tw_pnr_rfz)
      IF (ALLOCATED(tw_pri_inu)) DEALLOCATE(tw_pri_inu)
      IF (ALLOCATED(tw_pni_inu)) DEALLOCATE(tw_pni_inu)
      IF (ALLOCATED(tw_pri_ihm)) DEALLOCATE(tw_pri_ihm)
      IF (ALLOCATED(tw_pni_ihm)) DEALLOCATE(tw_pni_ihm)
      IF (ALLOCATED(tw_pri_wfz)) DEALLOCATE(tw_pri_wfz)
      IF (ALLOCATED(tw_pni_wfz)) DEALLOCATE(tw_pni_wfz)
      IF (ALLOCATED(tw_pri_rfz)) DEALLOCATE(tw_pri_rfz)
      IF (ALLOCATED(tw_pni_rfz)) DEALLOCATE(tw_pni_rfz)
      IF (ALLOCATED(tw_pri_ide)) DEALLOCATE(tw_pri_ide)
      IF (ALLOCATED(tw_pni_ide)) DEALLOCATE(tw_pni_ide)
      IF (ALLOCATED(tw_pri_rci)) DEALLOCATE(tw_pri_rci)
      IF (ALLOCATED(tw_pni_rci)) DEALLOCATE(tw_pni_rci)
      IF (ALLOCATED(tw_pni_sci)) DEALLOCATE(tw_pni_sci)
      IF (ALLOCATED(tw_pni_iau)) DEALLOCATE(tw_pni_iau)
      IF (ALLOCATED(tw_pri_iha)) DEALLOCATE(tw_pri_iha)
      IF (ALLOCATED(tw_pni_iha)) DEALLOCATE(tw_pni_iha)
      IF (ALLOCATED(tw_prs_iau)) DEALLOCATE(tw_prs_iau)
      IF (ALLOCATED(tw_prs_sci)) DEALLOCATE(tw_prs_sci)
      IF (ALLOCATED(tw_prs_rcs)) DEALLOCATE(tw_prs_rcs)
      IF (ALLOCATED(tw_prs_scw)) DEALLOCATE(tw_prs_scw)
      IF (ALLOCATED(tw_prs_sde)) DEALLOCATE(tw_prs_sde)
      IF (ALLOCATED(tw_prs_ihm)) DEALLOCATE(tw_prs_ihm)
      IF (ALLOCATED(tw_prs_ide)) DEALLOCATE(tw_prs_ide)
      IF (ALLOCATED(tw_prg_scw)) DEALLOCATE(tw_prg_scw)
      IF (ALLOCATED(tw_prg_rfz)) DEALLOCATE(tw_prg_rfz)
      IF (ALLOCATED(tw_prg_gde)) DEALLOCATE(tw_prg_gde)
      IF (ALLOCATED(tw_prg_gcw)) DEALLOCATE(tw_prg_gcw)
      IF (ALLOCATED(tw_prg_rci)) DEALLOCATE(tw_prg_rci)
      IF (ALLOCATED(tw_prg_rcs)) DEALLOCATE(tw_prg_rcs)
      IF (ALLOCATED(tw_prg_rcg)) DEALLOCATE(tw_prg_rcg)
      IF (ALLOCATED(tw_prg_ihm)) DEALLOCATE(tw_prg_ihm)
      IF (ALLOCATED(tw_png_rcs)) DEALLOCATE(tw_png_rcs)
      IF (ALLOCATED(tw_png_rcg)) DEALLOCATE(tw_png_rcg)
      IF (ALLOCATED(tw_png_scw)) DEALLOCATE(tw_png_scw)
      IF (ALLOCATED(tw_png_gde)) DEALLOCATE(tw_png_gde)
      IF (ALLOCATED(tw_pbg_scw)) DEALLOCATE(tw_pbg_scw)
      IF (ALLOCATED(tw_pbg_rfz)) DEALLOCATE(tw_pbg_rfz)
      IF (ALLOCATED(tw_pbg_gcw)) DEALLOCATE(tw_pbg_gcw)
      IF (ALLOCATED(tw_pbg_rci)) DEALLOCATE(tw_pbg_rci)
      IF (ALLOCATED(tw_pbg_rcs)) DEALLOCATE(tw_pbg_rcs)
      IF (ALLOCATED(tw_pbg_rcg)) DEALLOCATE(tw_pbg_rcg)
      IF (ALLOCATED(tw_pbg_sml)) DEALLOCATE(tw_pbg_sml)
      IF (ALLOCATED(tw_pbg_gml)) DEALLOCATE(tw_pbg_gml)
      IF (ALLOCATED(tw_temp)) DEALLOCATE(tw_temp)
      IF (ALLOCATED(tw_twet)) DEALLOCATE(tw_twet)
      IF (ALLOCATED(tw_pres)) DEALLOCATE(tw_pres)
      IF (ALLOCATED(tw_qv)) DEALLOCATE(tw_qv)
      IF (ALLOCATED(tw_rc)) DEALLOCATE(tw_rc)
      IF (ALLOCATED(tw_ri)) DEALLOCATE(tw_ri)
      IF (ALLOCATED(tw_rr)) DEALLOCATE(tw_rr)
      IF (ALLOCATED(tw_rs)) DEALLOCATE(tw_rs)
      IF (ALLOCATED(tw_rg)) DEALLOCATE(tw_rg)
      IF (ALLOCATED(tw_rb)) DEALLOCATE(tw_rb)
      IF (ALLOCATED(tw_ni)) DEALLOCATE(tw_ni)
      IF (ALLOCATED(tw_nr)) DEALLOCATE(tw_nr)
      IF (ALLOCATED(tw_nc)) DEALLOCATE(tw_nc)
      IF (ALLOCATED(tw_ns)) DEALLOCATE(tw_ns)
      IF (ALLOCATED(tw_ng)) DEALLOCATE(tw_ng)
      IF (ALLOCATED(tw_nwfa)) DEALLOCATE(tw_nwfa)
      IF (ALLOCATED(tw_nifa)) DEALLOCATE(tw_nifa)
      IF (ALLOCATED(tw_nbca)) DEALLOCATE(tw_nbca)
      IF (ALLOCATED(tw_rho)) DEALLOCATE(tw_rho)
      IF (ALLOCATED(tw_rhof)) DEALLOCATE(tw_rhof)
      IF (ALLOCATED(tw_rhof2)) DEALLOCATE(tw_rhof2)
      IF (ALLOCATED(tw_qvs)) DEALLOCATE(tw_qvs)
      IF (ALLOCATED(tw_qvsi)) DEALLOCATE(tw_qvsi)
      IF (ALLOCATED(tw_delqvs)) DEALLOCATE(tw_delqvs)
      IF (ALLOCATED(tw_satw)) DEALLOCATE(tw_satw)
      IF (ALLOCATED(tw_sati)) DEALLOCATE(tw_sati)
      IF (ALLOCATED(tw_ssatw)) DEALLOCATE(tw_ssatw)
      IF (ALLOCATED(tw_ssati)) DEALLOCATE(tw_ssati)
      IF (ALLOCATED(tw_diffu)) DEALLOCATE(tw_diffu)
      IF (ALLOCATED(tw_visco)) DEALLOCATE(tw_visco)
      IF (ALLOCATED(tw_vsc2)) DEALLOCATE(tw_vsc2)
      IF (ALLOCATED(tw_tcond)) DEALLOCATE(tw_tcond)
      IF (ALLOCATED(tw_lvap)) DEALLOCATE(tw_lvap)
      IF (ALLOCATED(tw_ocp)) DEALLOCATE(tw_ocp)
      IF (ALLOCATED(tw_lvt2)) DEALLOCATE(tw_lvt2)
      IF (ALLOCATED(tw_ilamr)) DEALLOCATE(tw_ilamr)
      IF (ALLOCATED(tw_ilamg)) DEALLOCATE(tw_ilamg)
      IF (ALLOCATED(tw_n0_r)) DEALLOCATE(tw_n0_r)
      IF (ALLOCATED(tw_n0_g)) DEALLOCATE(tw_n0_g)
      IF (ALLOCATED(tw_mvd_r)) DEALLOCATE(tw_mvd_r)
      IF (ALLOCATED(tw_mvd_c)) DEALLOCATE(tw_mvd_c)
      IF (ALLOCATED(tw_mvd_g)) DEALLOCATE(tw_mvd_g)
      IF (ALLOCATED(tw_smob)) DEALLOCATE(tw_smob)
      IF (ALLOCATED(tw_smo2)) DEALLOCATE(tw_smo2)
      IF (ALLOCATED(tw_smo1)) DEALLOCATE(tw_smo1)
      IF (ALLOCATED(tw_smo0)) DEALLOCATE(tw_smo0)
      IF (ALLOCATED(tw_smoc)) DEALLOCATE(tw_smoc)
      IF (ALLOCATED(tw_smod)) DEALLOCATE(tw_smod)
      IF (ALLOCATED(tw_smoe)) DEALLOCATE(tw_smoe)
      IF (ALLOCATED(tw_smof)) DEALLOCATE(tw_smof)
      IF (ALLOCATED(tw_smog)) DEALLOCATE(tw_smog)
      IF (ALLOCATED(tw_sed_r)) DEALLOCATE(tw_sed_r)
      IF (ALLOCATED(tw_sed_s)) DEALLOCATE(tw_sed_s)
      IF (ALLOCATED(tw_sed_g)) DEALLOCATE(tw_sed_g)
      IF (ALLOCATED(tw_sed_i)) DEALLOCATE(tw_sed_i)
      IF (ALLOCATED(tw_sed_n)) DEALLOCATE(tw_sed_n)
      IF (ALLOCATED(tw_sed_c)) DEALLOCATE(tw_sed_c)
      IF (ALLOCATED(tw_sed_b)) DEALLOCATE(tw_sed_b)
      IF (ALLOCATED(tw_vtik)) DEALLOCATE(tw_vtik)
      IF (ALLOCATED(tw_vtnik)) DEALLOCATE(tw_vtnik)
      IF (ALLOCATED(tw_vtrk)) DEALLOCATE(tw_vtrk)
      IF (ALLOCATED(tw_vtnrk)) DEALLOCATE(tw_vtnrk)
      IF (ALLOCATED(tw_vtsk)) DEALLOCATE(tw_vtsk)
      IF (ALLOCATED(tw_vtgk)) DEALLOCATE(tw_vtgk)
      IF (ALLOCATED(tw_vtngk)) DEALLOCATE(tw_vtngk)
      IF (ALLOCATED(tw_vtck)) DEALLOCATE(tw_vtck)
      IF (ALLOCATED(tw_vtnck)) DEALLOCATE(tw_vtnck)
      IF (ALLOCATED(tw_vts_boost)) DEALLOCATE(tw_vts_boost)
      IF (ALLOCATED(tw_idx_bg)) DEALLOCATE(tw_idx_bg)
      IF (ALLOCATED(tw_l_qc)) DEALLOCATE(tw_l_qc)
      IF (ALLOCATED(tw_l_qi)) DEALLOCATE(tw_l_qi)
      IF (ALLOCATED(tw_l_qr)) DEALLOCATE(tw_l_qr)
      IF (ALLOCATED(tw_l_qs)) DEALLOCATE(tw_l_qs)
      IF (ALLOCATED(tw_l_qg)) DEALLOCATE(tw_l_qg)
      IF (ALLOCATED(tw_drho)) DEALLOCATE(tw_drho)
      IF (ALLOCATED(tw_dbz)) DEALLOCATE(tw_dbz)
      IF (ALLOCATED(tw_re_qc1d)) DEALLOCATE(tw_re_qc1d)
      IF (ALLOCATED(tw_re_qi1d)) DEALLOCATE(tw_re_qi1d)
      IF (ALLOCATED(tw_re_qs1d)) DEALLOCATE(tw_re_qs1d)
      IF (ALLOCATED(te_rho)) DEALLOCATE(te_rho)
      IF (ALLOCATED(te_rc)) DEALLOCATE(te_rc)
      IF (ALLOCATED(te_nc)) DEALLOCATE(te_nc)
      IF (ALLOCATED(te_ri)) DEALLOCATE(te_ri)
      IF (ALLOCATED(te_ni)) DEALLOCATE(te_ni)
      IF (ALLOCATED(te_rs)) DEALLOCATE(te_rs)
#if ( WRF_CHEM == 1 )
      IF (ALLOCATED(tw_rainprod)) DEALLOCATE(tw_rainprod)
      IF (ALLOCATED(tw_evapprod)) DEALLOCATE(tw_evapprod)
#endif
      ALLOCATE(tw_qv1d(nslot,kts:kte))
      ALLOCATE(tw_qc1d(nslot,kts:kte))
      ALLOCATE(tw_qi1d(nslot,kts:kte))
      ALLOCATE(tw_qr1d(nslot,kts:kte))
      ALLOCATE(tw_qs1d(nslot,kts:kte))
      ALLOCATE(tw_qg1d(nslot,kts:kte))
      ALLOCATE(tw_qb1d(nslot,kts:kte))
      ALLOCATE(tw_ni1d(nslot,kts:kte))
      ALLOCATE(tw_nr1d(nslot,kts:kte))
      ALLOCATE(tw_nc1d(nslot,kts:kte))
      ALLOCATE(tw_ng1d(nslot,kts:kte))
      ALLOCATE(tw_nwfa1d(nslot,kts:kte))
      ALLOCATE(tw_nifa1d(nslot,kts:kte))
      ALLOCATE(tw_nbca1d(nslot,kts:kte))
      ALLOCATE(tw_t1d(nslot,kts:kte))
      ALLOCATE(tw_p1d(nslot,kts:kte))
      ALLOCATE(tw_w1d(nslot,kts:kte))
      ALLOCATE(tw_dz1d(nslot,kts:kte))
      ALLOCATE(tw_tten(nslot,kts:kte))
      ALLOCATE(tw_qvten(nslot,kts:kte))
      ALLOCATE(tw_qcten(nslot,kts:kte))
      ALLOCATE(tw_qiten(nslot,kts:kte))
      ALLOCATE(tw_qrten(nslot,kts:kte))
      ALLOCATE(tw_qsten(nslot,kts:kte))
      ALLOCATE(tw_qgten(nslot,kts:kte))
      ALLOCATE(tw_qbten(nslot,kts:kte))
      ALLOCATE(tw_niten(nslot,kts:kte))
      ALLOCATE(tw_nrten(nslot,kts:kte))
      ALLOCATE(tw_ncten(nslot,kts:kte))
      ALLOCATE(tw_ngten(nslot,kts:kte))
      ALLOCATE(tw_nwfaten(nslot,kts:kte))
      ALLOCATE(tw_nifaten(nslot,kts:kte))
      ALLOCATE(tw_nbcaten(nslot,kts:kte))
      ALLOCATE(tw_prw_vcd(nslot,kts:kte))
      ALLOCATE(tw_pnc_wcd(nslot,kts:kte))
      ALLOCATE(tw_pnc_wau(nslot,kts:kte))
      ALLOCATE(tw_pnc_rcw(nslot,kts:kte))
      ALLOCATE(tw_pnc_scw(nslot,kts:kte))
      ALLOCATE(tw_pnc_gcw(nslot,kts:kte))
      ALLOCATE(tw_pna_rca(nslot,kts:kte))
      ALLOCATE(tw_pna_sca(nslot,kts:kte))
      ALLOCATE(tw_pna_gca(nslot,kts:kte))
      ALLOCATE(tw_pnd_rcd(nslot,kts:kte))
      ALLOCATE(tw_pnd_scd(nslot,kts:kte))
      ALLOCATE(tw_pnd_gcd(nslot,kts:kte))
      ALLOCATE(tw_pnb_rcb(nslot,kts:kte))
      ALLOCATE(tw_pnb_scb(nslot,kts:kte))
      ALLOCATE(tw_pnb_gcb(nslot,kts:kte))
      ALLOCATE(tw_prr_wau(nslot,kts:kte))
      ALLOCATE(tw_prr_rcw(nslot,kts:kte))
      ALLOCATE(tw_prr_rcs(nslot,kts:kte))
      ALLOCATE(tw_prr_rcg(nslot,kts:kte))
      ALLOCATE(tw_prr_sml(nslot,kts:kte))
      ALLOCATE(tw_prr_gml(nslot,kts:kte))
      ALLOCATE(tw_prr_rci(nslot,kts:kte))
      ALLOCATE(tw_prv_rev(nslot,kts:kte))
      ALLOCATE(tw_pnr_wau(nslot,kts:kte))
      ALLOCATE(tw_pnr_rcs(nslot,kts:kte))
      ALLOCATE(tw_pnr_rcg(nslot,kts:kte))
      ALLOCATE(tw_pnr_rci(nslot,kts:kte))
      ALLOCATE(tw_pnr_sml(nslot,kts:kte))
      ALLOCATE(tw_pnr_gml(nslot,kts:kte))
      ALLOCATE(tw_pnr_rev(nslot,kts:kte))
      ALLOCATE(tw_pnr_rcr(nslot,kts:kte))
      ALLOCATE(tw_pnr_rfz(nslot,kts:kte))
      ALLOCATE(tw_pri_inu(nslot,kts:kte))
      ALLOCATE(tw_pni_inu(nslot,kts:kte))
      ALLOCATE(tw_pri_ihm(nslot,kts:kte))
      ALLOCATE(tw_pni_ihm(nslot,kts:kte))
      ALLOCATE(tw_pri_wfz(nslot,kts:kte))
      ALLOCATE(tw_pni_wfz(nslot,kts:kte))
      ALLOCATE(tw_pri_rfz(nslot,kts:kte))
      ALLOCATE(tw_pni_rfz(nslot,kts:kte))
      ALLOCATE(tw_pri_ide(nslot,kts:kte))
      ALLOCATE(tw_pni_ide(nslot,kts:kte))
      ALLOCATE(tw_pri_rci(nslot,kts:kte))
      ALLOCATE(tw_pni_rci(nslot,kts:kte))
      ALLOCATE(tw_pni_sci(nslot,kts:kte))
      ALLOCATE(tw_pni_iau(nslot,kts:kte))
      ALLOCATE(tw_pri_iha(nslot,kts:kte))
      ALLOCATE(tw_pni_iha(nslot,kts:kte))
      ALLOCATE(tw_prs_iau(nslot,kts:kte))
      ALLOCATE(tw_prs_sci(nslot,kts:kte))
      ALLOCATE(tw_prs_rcs(nslot,kts:kte))
      ALLOCATE(tw_prs_scw(nslot,kts:kte))
      ALLOCATE(tw_prs_sde(nslot,kts:kte))
      ALLOCATE(tw_prs_ihm(nslot,kts:kte))
      ALLOCATE(tw_prs_ide(nslot,kts:kte))
      ALLOCATE(tw_prg_scw(nslot,kts:kte))
      ALLOCATE(tw_prg_rfz(nslot,kts:kte))
      ALLOCATE(tw_prg_gde(nslot,kts:kte))
      ALLOCATE(tw_prg_gcw(nslot,kts:kte))
      ALLOCATE(tw_prg_rci(nslot,kts:kte))
      ALLOCATE(tw_prg_rcs(nslot,kts:kte))
      ALLOCATE(tw_prg_rcg(nslot,kts:kte))
      ALLOCATE(tw_prg_ihm(nslot,kts:kte))
      ALLOCATE(tw_png_rcs(nslot,kts:kte))
      ALLOCATE(tw_png_rcg(nslot,kts:kte))
      ALLOCATE(tw_png_scw(nslot,kts:kte))
      ALLOCATE(tw_png_gde(nslot,kts:kte))
      ALLOCATE(tw_pbg_scw(nslot,kts:kte))
      ALLOCATE(tw_pbg_rfz(nslot,kts:kte))
      ALLOCATE(tw_pbg_gcw(nslot,kts:kte))
      ALLOCATE(tw_pbg_rci(nslot,kts:kte))
      ALLOCATE(tw_pbg_rcs(nslot,kts:kte))
      ALLOCATE(tw_pbg_rcg(nslot,kts:kte))
      ALLOCATE(tw_pbg_sml(nslot,kts:kte))
      ALLOCATE(tw_pbg_gml(nslot,kts:kte))
      ALLOCATE(tw_temp(nslot,kts:kte))
      ALLOCATE(tw_twet(nslot,kts:kte))
      ALLOCATE(tw_pres(nslot,kts:kte))
      ALLOCATE(tw_qv(nslot,kts:kte))
      ALLOCATE(tw_rc(nslot,kts:kte))
      ALLOCATE(tw_ri(nslot,kts:kte))
      ALLOCATE(tw_rr(nslot,kts:kte))
      ALLOCATE(tw_rs(nslot,kts:kte))
      ALLOCATE(tw_rg(nslot,kts:kte))
      ALLOCATE(tw_rb(nslot,kts:kte))
      ALLOCATE(tw_ni(nslot,kts:kte))
      ALLOCATE(tw_nr(nslot,kts:kte))
      ALLOCATE(tw_nc(nslot,kts:kte))
      ALLOCATE(tw_ns(nslot,kts:kte))
      ALLOCATE(tw_ng(nslot,kts:kte))
      ALLOCATE(tw_nwfa(nslot,kts:kte))
      ALLOCATE(tw_nifa(nslot,kts:kte))
      ALLOCATE(tw_nbca(nslot,kts:kte))
      ALLOCATE(tw_rho(nslot,kts:kte))
      ALLOCATE(tw_rhof(nslot,kts:kte))
      ALLOCATE(tw_rhof2(nslot,kts:kte))
      ALLOCATE(tw_qvs(nslot,kts:kte))
      ALLOCATE(tw_qvsi(nslot,kts:kte))
      ALLOCATE(tw_delqvs(nslot,kts:kte))
      ALLOCATE(tw_satw(nslot,kts:kte))
      ALLOCATE(tw_sati(nslot,kts:kte))
      ALLOCATE(tw_ssatw(nslot,kts:kte))
      ALLOCATE(tw_ssati(nslot,kts:kte))
      ALLOCATE(tw_diffu(nslot,kts:kte))
      ALLOCATE(tw_visco(nslot,kts:kte))
      ALLOCATE(tw_vsc2(nslot,kts:kte))
      ALLOCATE(tw_tcond(nslot,kts:kte))
      ALLOCATE(tw_lvap(nslot,kts:kte))
      ALLOCATE(tw_ocp(nslot,kts:kte))
      ALLOCATE(tw_lvt2(nslot,kts:kte))
      ALLOCATE(tw_ilamr(nslot,kts:kte))
      ALLOCATE(tw_ilamg(nslot,kts:kte))
      ALLOCATE(tw_n0_r(nslot,kts:kte))
      ALLOCATE(tw_n0_g(nslot,kts:kte))
      ALLOCATE(tw_mvd_r(nslot,kts:kte))
      ALLOCATE(tw_mvd_c(nslot,kts:kte))
      ALLOCATE(tw_mvd_g(nslot,kts:kte))
      ALLOCATE(tw_smob(nslot,kts:kte))
      ALLOCATE(tw_smo2(nslot,kts:kte))
      ALLOCATE(tw_smo1(nslot,kts:kte))
      ALLOCATE(tw_smo0(nslot,kts:kte))
      ALLOCATE(tw_smoc(nslot,kts:kte))
      ALLOCATE(tw_smod(nslot,kts:kte))
      ALLOCATE(tw_smoe(nslot,kts:kte))
      ALLOCATE(tw_smof(nslot,kts:kte))
      ALLOCATE(tw_smog(nslot,kts:kte))
      ALLOCATE(tw_sed_r(nslot,kts:kte))
      ALLOCATE(tw_sed_s(nslot,kts:kte))
      ALLOCATE(tw_sed_g(nslot,kts:kte))
      ALLOCATE(tw_sed_i(nslot,kts:kte))
      ALLOCATE(tw_sed_n(nslot,kts:kte))
      ALLOCATE(tw_sed_c(nslot,kts:kte))
      ALLOCATE(tw_sed_b(nslot,kts:kte))
      ALLOCATE(tw_vtik(nslot,kts:kte+1))
      ALLOCATE(tw_vtnik(nslot,kts:kte+1))
      ALLOCATE(tw_vtrk(nslot,kts:kte+1))
      ALLOCATE(tw_vtnrk(nslot,kts:kte+1))
      ALLOCATE(tw_vtsk(nslot,kts:kte+1))
      ALLOCATE(tw_vtgk(nslot,kts:kte+1))
      ALLOCATE(tw_vtngk(nslot,kts:kte+1))
      ALLOCATE(tw_vtck(nslot,kts:kte+1))
      ALLOCATE(tw_vtnck(nslot,kts:kte+1))
      ALLOCATE(tw_vts_boost(nslot,kts:kte))
      ALLOCATE(tw_idx_bg(nslot,kts:kte))
      ALLOCATE(tw_l_qc(nslot,kts:kte))
      ALLOCATE(tw_l_qi(nslot,kts:kte))
      ALLOCATE(tw_l_qr(nslot,kts:kte))
      ALLOCATE(tw_l_qs(nslot,kts:kte))
      ALLOCATE(tw_l_qg(nslot,kts:kte))
      ALLOCATE(tw_drho(nslot,kts:kte))
      ALLOCATE(tw_dbz(nslot,kts:kte))
      ALLOCATE(tw_re_qc1d(nslot,kts:kte))
      ALLOCATE(tw_re_qi1d(nslot,kts:kte))
      ALLOCATE(tw_re_qs1d(nslot,kts:kte))
      ALLOCATE(te_rho(nslot,kts:kte))
      ALLOCATE(te_rc(nslot,kts:kte))
      ALLOCATE(te_nc(nslot,kts:kte))
      ALLOCATE(te_ri(nslot,kts:kte))
      ALLOCATE(te_ni(nslot,kts:kte))
      ALLOCATE(te_rs(nslot,kts:kte))
#if ( WRF_CHEM == 1 )
      ALLOCATE(tw_rainprod(nslot,kts:kte))
      ALLOCATE(tw_evapprod(nslot,kts:kte))
#endif
      thom_ws_nslot = nslot
      thom_ws_kts = kts
      thom_ws_kte = kte
      END SUBROUTINE thom_ws_alloc

      SUBROUTINE thompson_init(hgt, orho, nwfa2d, nbca2d, ng,           &
                          nwfa, nifa, nbca, wif_input_opt, frc_urb2d,   &
                          dx, dy, is_start,                             &
                          ids, ide, jds, jde, kds, kde,                 &
                          ims, ime, jms, jme, kms, kme,                 &
                          its, ite, jts, jte, kts, kte)

      IMPLICIT NONE

      INTEGER, INTENT(IN):: ids,ide, jds,jde, kds,kde, &
                            ims,ime, jms,jme, kms,kme, &
                            its,ite, jts,jte, kts,kte
      REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN):: hgt

!..OPTIONAL variables that control application of hail-aware scheme
      REAL, DIMENSION(ims:ime,kms:kme,jms:jme), OPTIONAL, INTENT(INOUT) :: ng

!..OPTIONAL variables that control application of aerosol-aware scheme

      REAL, DIMENSION(ims:ime,kms:kme,jms:jme), OPTIONAL, INTENT(INOUT) :: nwfa, nifa, nbca
      REAL, DIMENSION(ims:ime,jms:jme), OPTIONAL, INTENT(INOUT) :: nwfa2d, nbca2d
      REAL, DIMENSION(ims:ime,kms:kme,jms:jme), OPTIONAL, INTENT(IN) :: orho
      REAL, DIMENSION(ims:ime,jms:jme), OPTIONAL, INTENT(IN) :: frc_urb2d
      REAL, OPTIONAL, INTENT(IN) :: DX, DY
      LOGICAL, OPTIONAL, INTENT(IN) :: is_start
      INTEGER, OPTIONAL, INTENT(IN) :: wif_input_opt
      CHARACTER*256:: mp_debug


      INTEGER:: i, j, k, l, m, n
      REAL:: h_01, niIN3, niCCN3, niBC3, max_test, z1
      LOGICAL:: micro_init, has_CCN, has_IN

!+---+

      if (PRESENT(ng)) then
         is_hail_aware = .TRUE.
         dimNRHG = NRHG
      else
         av_g(idx_bg1) = av_g_old
         bv_g(idx_bg1) = bv_g_old
         dimNRHG = NRHG1
      endif

      is_aerosol_aware = .FALSE.
      micro_init = .FALSE.
      has_CCN    = .FALSE.
      has_IN     = .FALSE.

      write(mp_debug,*) ' DEBUG  checking column of hgt ', its+1,jts+1
      CALL wrf_debug(250, mp_debug)
      do k = kts, kte
         write(mp_debug,*) ' DEBUGT  k, hgt = ', k, hgt(its+1,k,jts+1)
         CALL wrf_debug(250, mp_debug)
      enddo

      if (PRESENT(nwfa2d) .AND. PRESENT(nwfa) .AND. PRESENT(nifa)) is_aerosol_aware = .TRUE.

      if (is_aerosol_aware) then

!..Check for existing aerosol data, both CCN and IN aerosols.  If missing
!.. fill in just a basic vertical profile, somewhat boundary-layer following.

#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
      max_test = wrf_dm_max_real ( MAXVAL(nwfa(its:ite-1,:,jts:jte-1)) )
#else
      max_test = MAXVAL ( nwfa(its:ite-1,:,jts:jte-1) )
#endif

      if (max_test .lt. eps) then
         write(mp_debug,*) ' Apparently there are no initial CCN aerosols.'
         CALL wrf_debug(100, mp_debug)
         write(mp_debug,*) '   checked column at point (i,j) = ', its,jts
         CALL wrf_debug(100, mp_debug)
         do j = jts, min(jde-1,jte)
         do i = its, min(ide-1,ite)
            if (hgt(i,1,j).le.1000.0) then
               h_01 = 0.8
            elseif (hgt(i,1,j).ge.2500.0) then
               h_01 = 0.01
            else
               h_01 = 0.8*cos(hgt(i,1,j)*0.001 - 1.0)
            endif
            niCCN3 = -1.0*ALOG(naCCN1/naCCN0)/h_01
            nwfa(i,1,j) = naCCN1+naCCN0*exp(-((hgt(i,2,j)-hgt(i,1,j))/1000.)*niCCN3)
            z1=hgt(i,2,j)-hgt(i,1,j)
            nwfa2d(i,j) = nwfa(i,1,j) * 0.000196 * (50./z1)
            do k = 2, kte
               nwfa(i,k,j) = naCCN1+naCCN0*exp(-((hgt(i,k,j)-hgt(i,1,j))/1000.)*niCCN3)
            enddo
         enddo
         enddo
      else
         has_CCN    = .TRUE.
         write(mp_debug,*) ' Apparently initial CCN aerosols are present.'
         CALL wrf_debug(100, mp_debug)
         write(mp_debug,*) '   column sum at point (i,j) = ', its,jts, SUM(nwfa(its,:,jts))
         CALL wrf_debug(100, mp_debug)
      endif


#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
      max_test = wrf_dm_max_real ( MAXVAL(nifa(its:ite-1,:,jts:jte-1)) )
#else
      max_test = MAXVAL ( nifa(its:ite-1,:,jts:jte-1) )
#endif

      if (max_test .lt. eps) then
         write(mp_debug,*) ' Apparently there are no initial IN aerosols.'
         CALL wrf_debug(100, mp_debug)
         write(mp_debug,*) '   checked column at point (i,j) = ', its,jts
         CALL wrf_debug(100, mp_debug)
         do j = jts, min(jde-1,jte)
         do i = its, min(ide-1,ite)
            if (hgt(i,1,j).le.1000.0) then
               h_01 = 0.8
            elseif (hgt(i,1,j).ge.2500.0) then
               h_01 = 0.01
            else
               h_01 = 0.8*cos(hgt(i,1,j)*0.001 - 1.0)
            endif
            niIN3 = -1.0*ALOG(naIN1/naIN0)/h_01
            nifa(i,1,j) = naIN1+naIN0*exp(-((hgt(i,2,j)-hgt(i,1,j))/1000.)*niIN3)
            do k = 2, kte
               nifa(i,k,j) = naIN1+naIN0*exp(-((hgt(i,k,j)-hgt(i,1,j))/1000.)*niIN3)
            enddo
         enddo
         enddo
      else
         has_IN     = .TRUE.
         write(mp_debug,*) ' Apparently initial IN aerosols are present.'
         CALL wrf_debug(100, mp_debug)
         write(mp_debug,*) '   column sum at point (i,j) = ', its,jts, SUM(nifa(its,:,jts))
         CALL wrf_debug(100, mp_debug)
      endif


      if ( wif_input_opt .eq. 2 ) then

#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
         max_test = wrf_dm_max_real ( MAXVAL(nbca(its:ite-1,:,jts:jte-1)) )
#else
         max_test = MAXVAL ( nbca(its:ite-1,:,jts:jte-1) )
#endif

         if (max_test .lt. eps) then
            write(mp_debug,*) ' Apparently there are no initial BC aerosols.'
            CALL wrf_debug(100, mp_debug)
            write(mp_debug,*) '   checked column at point (i,j) = ', its,jts
            CALL wrf_debug(100, mp_debug)
            do j = jts, min(jde-1,jte)
            do i = its, min(ide-1,ite)
               if (hgt(i,1,j).le.1000.0) then
                  h_01 = 0.8
               elseif (hgt(i,1,j).ge.2500.0) then
                  h_01 = 0.01
               else
                  h_01 = 0.8*cos(hgt(i,1,j)*0.001 - 1.0)
               endif
               niBC3 = -1.0*ALOG(naBC1/naBC0)/h_01
               nbca(i,1,j) = naBC1+naBC0*exp(-((hgt(i,2,j)-hgt(i,1,j))/1000.)*niBC3)
               z1=hgt(i,2,j)-hgt(i,1,j)
               nbca2d(i,j) = nbca(i,1,j) * 0.000098 * (50./z1) * (1. + frc_urb2d(i,j))
               do k = 2, kte
                  nbca(i,k,j) = naBC1+naBC0*exp(-((hgt(i,k,j)-hgt(i,1,j))/1000.)*niBC3)
               enddo
            enddo
            enddo
         else
            write(mp_debug,*) ' Apparently initial BC aerosols are present.'
            CALL wrf_debug(100, mp_debug)
            write(mp_debug,*) '   column sum at point (i,j) = ', its,jts, SUM(nbca(its,:,jts))
            CALL wrf_debug(100, mp_debug)
         endif

      endif

      endif


!..Allocate space for lookup tables (J. Michalakes 2009Jun08).

      if (.NOT. ALLOCATED(tcg_racg) ) then
         ALLOCATE(tcg_racg(ntb_g1,ntb_g,dimNRHG,ntb_r1,ntb_r))
         micro_init = .TRUE.
      endif

      if (.NOT. ALLOCATED(tmr_racg)) ALLOCATE(tmr_racg(ntb_g1,ntb_g,dimNRHG,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tcr_gacr)) ALLOCATE(tcr_gacr(ntb_g1,ntb_g,dimNRHG,ntb_r1,ntb_r))
      ! if (.NOT. ALLOCATED(tmg_gacr)) ALLOCATE(tmg_gacr(ntb_g1,ntb_g,dimNRHG,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tnr_racg)) ALLOCATE(tnr_racg(ntb_g1,ntb_g,dimNRHG,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tnr_gacr)) ALLOCATE(tnr_gacr(ntb_g1,ntb_g,dimNRHG,ntb_r1,ntb_r))

      if (.NOT. ALLOCATED(tcs_racs1)) ALLOCATE(tcs_racs1(ntb_s,ntb_t,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tmr_racs1)) ALLOCATE(tmr_racs1(ntb_s,ntb_t,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tcs_racs2)) ALLOCATE(tcs_racs2(ntb_s,ntb_t,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tmr_racs2)) ALLOCATE(tmr_racs2(ntb_s,ntb_t,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tcr_sacr1)) ALLOCATE(tcr_sacr1(ntb_s,ntb_t,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tms_sacr1)) ALLOCATE(tms_sacr1(ntb_s,ntb_t,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tcr_sacr2)) ALLOCATE(tcr_sacr2(ntb_s,ntb_t,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tms_sacr2)) ALLOCATE(tms_sacr2(ntb_s,ntb_t,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tnr_racs1)) ALLOCATE(tnr_racs1(ntb_s,ntb_t,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tnr_racs2)) ALLOCATE(tnr_racs2(ntb_s,ntb_t,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tnr_sacr1)) ALLOCATE(tnr_sacr1(ntb_s,ntb_t,ntb_r1,ntb_r))
      if (.NOT. ALLOCATED(tnr_sacr2)) ALLOCATE(tnr_sacr2(ntb_s,ntb_t,ntb_r1,ntb_r))

      if (.NOT. ALLOCATED(tpi_qcfz)) ALLOCATE(tpi_qcfz(ntb_c,nbc,45,ntb_IN))
      if (.NOT. ALLOCATED(tni_qcfz)) ALLOCATE(tni_qcfz(ntb_c,nbc,45,ntb_IN))

      if (.NOT. ALLOCATED(tpi_qrfz)) ALLOCATE(tpi_qrfz(ntb_r,ntb_r1,45,ntb_IN))
      if (.NOT. ALLOCATED(tpg_qrfz)) ALLOCATE(tpg_qrfz(ntb_r,ntb_r1,45,ntb_IN))
      if (.NOT. ALLOCATED(tni_qrfz)) ALLOCATE(tni_qrfz(ntb_r,ntb_r1,45,ntb_IN))
      if (.NOT. ALLOCATED(tnr_qrfz)) ALLOCATE(tnr_qrfz(ntb_r,ntb_r1,45,ntb_IN))

      if (.NOT. ALLOCATED(tps_iaus)) ALLOCATE(tps_iaus(ntb_i,ntb_i1))
      if (.NOT. ALLOCATED(tni_iaus)) ALLOCATE(tni_iaus(ntb_i,ntb_i1))
      if (.NOT. ALLOCATED(tpi_ide)) ALLOCATE(tpi_ide(ntb_i,ntb_i1))

      if (.NOT. ALLOCATED(t_Efrw)) ALLOCATE(t_Efrw(nbr,nbc))
      if (.NOT. ALLOCATED(t_Efsw)) ALLOCATE(t_Efsw(nbs,nbc))

      if (.NOT. ALLOCATED(tnr_rev)) ALLOCATE(tnr_rev(nbr, ntb_r1, ntb_r))
      if (.NOT. ALLOCATED(tpc_wev)) ALLOCATE(tpc_wev(nbc,ntb_c,nbc))
      if (.NOT. ALLOCATED(tnc_wev)) ALLOCATE(tnc_wev(nbc,ntb_c,nbc))

      if (.NOT. ALLOCATED(tnccn_act))                                   &
            ALLOCATE(tnccn_act(ntb_arc,ntb_arw,ntb_art,ntb_arr,ntb_ark))

      if (micro_init) then

!..From Martin et al. (1994), assign gamma shape parameter mu for cloud
!.. drops according to general dispersion characteristics (disp=~0.25
!.. for Maritime and 0.45 for Continental).
!.. disp=SQRT((mu+2)/(mu+1) - 1) so mu varies from 15 for Maritime
!.. to 2 for really dirty air.  This not used in 2-moment cloud water
!.. scheme and nu_c used instead and varies from 2 to 15 (integer-only).
      mu_c = MIN(15., (1000.E6/Nt_c + 2.))

!..Schmidt number to one-third used numerous times.
      Sc3 = Sc**(1./3.)

!..Compute min ice diam from mass, min snow/graupel mass from diam.
      D0i = (xm0i/am_i)**(1./bm_i)
      xm0s = am_s * D0s**bm_s
      xm0g = am_g(NRHG) * D0g**bm_g

!..These constants various exponents and gamma() assoc with cloud,
!.. rain, snow, and graupel.
      do n = 1, 15
         cce(1,n) = n + 1.
         cce(2,n) = bm_r + n + 1.
         cce(3,n) = bm_r + n + 4.
         cce(4,n) = n + bv_c + 1.
         cce(5,n) = bm_r + n + bv_c + 1.
         ccg(1,n) = WGAMMA(cce(1,n))
         ccg(2,n) = WGAMMA(cce(2,n))
         ccg(3,n) = WGAMMA(cce(3,n))
         ccg(4,n) = WGAMMA(cce(4,n))
         ccg(5,n) = WGAMMA(cce(5,n))
         ocg1(n) = 1./ccg(1,n)
         ocg2(n) = 1./ccg(2,n)
      enddo

      cie(1) = mu_i + 1.
      cie(2) = bm_i + mu_i + 1.
      cie(3) = bm_i + mu_i + bv_i + 1.
      cie(4) = mu_i + bv_i + 1.
      cie(5) = mu_i + 2.
      cie(6) = bm_i*0.5 + mu_i + bv_i + 1.
      cie(7) = bm_i*0.5 + mu_i + 1.
      cig(1) = WGAMMA(cie(1))
      cig(2) = WGAMMA(cie(2))
      cig(3) = WGAMMA(cie(3))
      cig(4) = WGAMMA(cie(4))
      cig(5) = WGAMMA(cie(5))
      cig(6) = WGAMMA(cie(6))
      cig(7) = WGAMMA(cie(7))
      oig1 = 1./cig(1)
      oig2 = 1./cig(2)
      obmi = 1./bm_i

      cre(1) = bm_r + 1.
      cre(2) = mu_r + 1.
      cre(3) = bm_r + mu_r + 1.
      cre(4) = bm_r*2. + mu_r + 1.
      cre(5) = mu_r + bv_r + 1.
      cre(6) = bm_r + mu_r + bv_r + 1.
      cre(7) = bm_r*0.5 + mu_r + bv_r + 1.
      cre(8) = bm_r + mu_r + bv_r + 3.
      cre(9) = mu_r + bv_r + 3.
      cre(10) = mu_r + 2.
      cre(11) = 0.5*(bv_r + 5. + 2.*mu_r)
      cre(12) = bm_r*0.5 + mu_r + 1.
      cre(13) = bm_r*2. + mu_r + bv_r + 1.
      do n = 1, 13
         crg(n) = WGAMMA(cre(n))
      enddo
      obmr = 1./bm_r
      ore1 = 1./cre(1)
      org1 = 1./crg(1)
      org2 = 1./crg(2)
      org3 = 1./crg(3)

      cse(1) = bm_s + 1.
      cse(2) = bm_s + 2.
      cse(3) = bm_s*2.
      cse(4) = bm_s + bv_s + 1.
      cse(5) = bm_s*2. + bv_s + 1.
      cse(6) = bm_s*2. + 1.
      cse(7) = bm_s + mu_s + 1.
      cse(8) = bm_s + mu_s + 2.
      cse(9) = bm_s + mu_s + 3.
      cse(10) = bm_s + mu_s + bv_s + 1.
      cse(11) = bm_s*2. + mu_s + bv_s + 1.
      cse(12) = bm_s*2. + mu_s + 1.
      cse(13) = bv_s + 2.
      cse(14) = bm_s + bv_s
      cse(15) = mu_s + 1.
      cse(16) = 1.0 + (1.0 + bv_s)/2.
      cse(17) = bm_s + bv_s + 2.
      do n = 1, 17
         csg(n) = WGAMMA(cse(n))
      enddo
      oams = 1./am_s
      obms = 1./bm_s
      ocms = oams**obms

      cge(1,:) = bm_g + 1.
      cge(2,:) = mu_g + 1.
      cge(3,:) = bm_g + mu_g + 1.
      cge(4,:) = bm_g*2. + mu_g + 1.
      cge(10,:) = mu_g + 2.
      cge(12,:) = bm_g*0.5 + mu_g + 1.
      do m = 1, NRHG
         cge(5,m) = bm_g*2. + mu_g + bv_g(m) + 1.
         cge(6,m) = bm_g + mu_g + bv_g(m) + 1.
         cge(7,m) = bm_g*0.5 + mu_g + bv_g(m) + 1.
         cge(8,m) = mu_g + bv_g(m) + 1.                                  ! not used
         cge(9,m) = mu_g + bv_g(m) + 3.
         cge(11,m) = 0.5*(bv_g(m) + 5. + 2.*mu_g)
      enddo
      do m = 1, NRHG
      do n = 1, 12
         cgg(n,m) = WGAMMA(cge(n,m))
      enddo
      enddo
      oamg = 1./am_g
      obmg = 1./bm_g
      do m = 1, NRHG
         oamg(m) = 1./am_g(m)
         ocmg(m) = oamg(m)**obmg
      enddo
      oge1 = 1./cge(1,1)
      ogg1 = 1./cgg(1,1)
      ogg2 = 1./cgg(2,1)
      ogg3 = 1./cgg(3,1)

!+---+-----------------------------------------------------------------+
!..Simplify various rate eqns the best we can now.
!+---+-----------------------------------------------------------------+

!..Rain collecting cloud water and cloud ice
      t1_qr_qc = PI*.25*av_r * crg(9)
      t1_qr_qi = PI*.25*av_r * crg(9)
      t2_qr_qi = PI*.25*am_r*av_r * crg(8)

!..Graupel collecting cloud water
!     t1_qg_qc = PI*.25*av_g * cgg(9)

!..Snow collecting cloud water
      t1_qs_qc = PI*.25*av_s

!..Snow collecting cloud ice
      t1_qs_qi = PI*.25*av_s

!..Evaporation of rain; ignore depositional growth of rain.
      t1_qr_ev = 0.78 * crg(10)
      t2_qr_ev = 0.308*Sc3*SQRT(av_r) * crg(11)

!..Sublimation/depositional growth of snow
      t1_qs_sd = 0.86
      t2_qs_sd = 0.28*Sc3*SQRT(av_s)

!..Melting of snow
      t1_qs_me = PI*4.*C_sqrd*olfus * 0.86
      t2_qs_me = PI*4.*C_sqrd*olfus * 0.28*Sc3*SQRT(av_s)

!..Sublimation/depositional growth of graupel
      t1_qg_sd = 0.86 * cgg(10,1)
!     t2_qg_sd = 0.28*Sc3*SQRT(av_g) * cgg(11)

!..Melting of graupel
      t1_qg_me = PI*4.*C_cube*olfus * 0.86 * cgg(10,1)
!     t2_qg_me = PI*4.*C_cube*olfus * 0.28*Sc3*SQRT(av_g) * cgg(11)

!..Constants for helping find lookup table indexes.
      nic2 = NINT(ALOG10(r_c(1)))
      nii2 = NINT(ALOG10(r_i(1)))
      nii3 = NINT(ALOG10(Nt_i(1)))
      nir2 = NINT(ALOG10(r_r(1)))
      nir3 = NINT(ALOG10(N0r_exp(1)))
      nis2 = NINT(ALOG10(r_s(1)))
      nig2 = NINT(ALOG10(r_g(1)))
      nig3 = NINT(ALOG10(N0g_exp(1)))
      niIN2 = NINT(ALOG10(Nt_IN(1)))

!..Create bins of cloud water (from min diameter up to 100 microns).
      Dc(1) = D0c*1.0d0
      dtc(1) = D0c*1.0d0
      do n = 2, nbc
         Dc(n) = Dc(n-1) + 1.0D-6
         dtc(n) = (Dc(n) - Dc(n-1))
      enddo

!..Create bins of cloud ice (from min diameter up to 5x min snow size).
      xDx(1) = D0i*1.0d0
      xDx(nbi+1) = 2.0d0*D0s
      do n = 2, nbi
         xDx(n) = DEXP(DFLOAT(n-1)/DFLOAT(nbi) &
                  *DLOG(xDx(nbi+1)/xDx(1)) +DLOG(xDx(1)))
      enddo
      do n = 1, nbi
         Di(n) = DSQRT(xDx(n)*xDx(n+1))
         dti(n) = xDx(n+1) - xDx(n)
      enddo

!..Create bins of rain (from min diameter up to 5 mm).
      xDx(1) = D0r*1.0d0
      xDx(nbr+1) = 0.005d0
      do n = 2, nbr
         xDx(n) = DEXP(DFLOAT(n-1)/DFLOAT(nbr) &
                  *DLOG(xDx(nbr+1)/xDx(1)) +DLOG(xDx(1)))
      enddo
      do n = 1, nbr
         Dr(n) = DSQRT(xDx(n)*xDx(n+1))
         dtr(n) = xDx(n+1) - xDx(n)
      enddo

!..Create bins of snow (from min diameter up to 2 cm).
      xDx(1) = D0s*1.0d0
      xDx(nbs+1) = 0.02d0
      do n = 2, nbs
         xDx(n) = DEXP(DFLOAT(n-1)/DFLOAT(nbs) &
                  *DLOG(xDx(nbs+1)/xDx(1)) +DLOG(xDx(1)))
      enddo
      do n = 1, nbs
         Ds(n) = DSQRT(xDx(n)*xDx(n+1))
         dts(n) = xDx(n+1) - xDx(n)
      enddo

!..Create bins of graupel (from min diameter up to 5 cm).
      xDx(1) = D0g*1.0d0
      xDx(nbg+1) = 0.05d0
      do n = 2, nbg
         xDx(n) = DEXP(DFLOAT(n-1)/DFLOAT(nbg) &
                  *DLOG(xDx(nbg+1)/xDx(1)) +DLOG(xDx(1)))
      enddo
      do n = 1, nbg
         Dg(n) = DSQRT(xDx(n)*xDx(n+1))
         dtg(n) = xDx(n+1) - xDx(n)
      enddo

!..Create bins of cloud droplet number concentration (1 to 3000 per cc).
      xDx(1) = 1.0d0
      xDx(nbc+1) = 3000.0d0
      do n = 2, nbc
         xDx(n) = DEXP(DFLOAT(n-1)/DFLOAT(nbc)                          &
                  *DLOG(xDx(nbc+1)/xDx(1)) +DLOG(xDx(1)))
      enddo
      do n = 1, nbc
         t_Nc(n) = DSQRT(xDx(n)*xDx(n+1)) * 1.D6
      enddo
      nic1 = DLOG(t_Nc(nbc)/t_Nc(1))

!+---+-----------------------------------------------------------------+
!..Create lookup tables for most costly calculations.
!+---+-----------------------------------------------------------------+

      do m = 1, ntb_r
         do k = 1, ntb_r1
            do n = 1, dimNRHG
            do j = 1, ntb_g
               do i = 1, ntb_g1
                     tcg_racg(i,j,n,k,m) = 0.0d0
                     tmr_racg(i,j,n,k,m) = 0.0d0
                     tcr_gacr(i,j,n,k,m) = 0.0d0
                     !tmg_gacr(i,j,n,k,m) = 0.0d0
                     tnr_racg(i,j,n,k,m) = 0.0d0
                     tnr_gacr(i,j,n,k,m) = 0.0d0
                  enddo
               enddo
            enddo
         enddo
      enddo

      do m = 1, ntb_r
         do k = 1, ntb_r1
            do j = 1, ntb_t
               do i = 1, ntb_s
                  tcs_racs1(i,j,k,m) = 0.0d0
                  tmr_racs1(i,j,k,m) = 0.0d0
                  tcs_racs2(i,j,k,m) = 0.0d0
                  tmr_racs2(i,j,k,m) = 0.0d0
                  tcr_sacr1(i,j,k,m) = 0.0d0
                  tms_sacr1(i,j,k,m) = 0.0d0
                  tcr_sacr2(i,j,k,m) = 0.0d0
                  tms_sacr2(i,j,k,m) = 0.0d0
                  tnr_racs1(i,j,k,m) = 0.0d0
                  tnr_racs2(i,j,k,m) = 0.0d0
                  tnr_sacr1(i,j,k,m) = 0.0d0
                  tnr_sacr2(i,j,k,m) = 0.0d0
               enddo
            enddo
         enddo
      enddo

      do m = 1, ntb_IN
         do k = 1, 45
            do j = 1, ntb_r1
               do i = 1, ntb_r
                  tpi_qrfz(i,j,k,m) = 0.0d0
                  tni_qrfz(i,j,k,m) = 0.0d0
                  tpg_qrfz(i,j,k,m) = 0.0d0
                  tnr_qrfz(i,j,k,m) = 0.0d0
               enddo
            enddo
            do j = 1, nbc
               do i = 1, ntb_c
                  tpi_qcfz(i,j,k,m) = 0.0d0
                  tni_qcfz(i,j,k,m) = 0.0d0
               enddo
            enddo
         enddo
      enddo

      do j = 1, ntb_i1
         do i = 1, ntb_i
            tps_iaus(i,j) = 0.0d0
            tni_iaus(i,j) = 0.0d0
            tpi_ide(i,j) = 0.0d0
         enddo
      enddo

      do j = 1, nbc
         do i = 1, nbr
            t_Efrw(i,j) = 0.0
         enddo
         do i = 1, nbs
            t_Efsw(i,j) = 0.0
         enddo
      enddo

      do k = 1, ntb_r
         do j = 1, ntb_r1
            do i = 1, nbr
               tnr_rev(i,j,k) = 0.0d0
            enddo
         enddo
      enddo

      do k = 1, nbc
         do j = 1, ntb_c
            do i = 1, nbc
               tpc_wev(i,j,k) = 0.0d0
               tnc_wev(i,j,k) = 0.0d0
            enddo
         enddo
      enddo

      do m = 1, ntb_ark
         do l = 1, ntb_arr
            do k = 1, ntb_art
               do j = 1, ntb_arw
                  do i = 1, ntb_arc
                     tnccn_act(i,j,k,l,m) = 1.0
                  enddo
               enddo
            enddo
         enddo
      enddo

      CALL wrf_debug(150, 'CREATING MICROPHYSICS LOOKUP TABLES ... ')
      WRITE (wrf_err_message, '(a, f5.2, a, f5.2, a, f5.2, a, f5.2)') &
          ' using: mu_c=',mu_c,' mu_i=',mu_i,' mu_r=',mu_r,' mu_g=',mu_g
      CALL wrf_debug(150, wrf_err_message)

!..Read a static file containing CCN activation of aerosols. The
!.. data were created from a parcel model by Feingold & Heymsfield with
!.. further changes by Eidhammer and Kriedenweis.
      if (is_aerosol_aware) then
         CALL wrf_debug(200, '  calling table_ccnAct routine')
         call table_ccnAct
      endif

!..Collision efficiency between rain/snow and cloud water.
      CALL wrf_debug(200, '  creating qc collision eff tables')
      call table_Efrw
      call table_Efsw

!..Drop evaporation.
      CALL wrf_debug(200, '  creating rain evap table')
      call table_dropEvap

!..Initialize various constants for computing radar reflectivity.
      xam_r = am_r
      xbm_r = bm_r
      xmu_r = mu_r
      xam_s = am_s
      xbm_s = bm_s
      xmu_s = mu_s
      xam_g = am_g(idx_bg1)
      xbm_g = bm_g
      xmu_g = mu_g
      call radar_init

      if (.not. iiwarm) then

!..Rain collecting graupel & graupel collecting rain.
      CALL wrf_debug(200, '  creating rain collecting graupel table')

         call qr_acr_qg(dimNRHG)

!..Rain collecting snow & snow collecting rain.
      CALL wrf_debug(200, '  creating rain collecting snow table')
      call qr_acr_qs

!..Cloud water and rain freezing (Bigg, 1953).
      CALL wrf_debug(200, '  creating freezing of water drops table')
      call freezeH2O

!..Conversion of some ice mass into snow category.
      CALL wrf_debug(200, '  creating ice converting to snow table')
      call qi_aut_qs

      endif

      CALL wrf_debug(150, ' ... DONE microphysical lookup tables')

      endif

      END SUBROUTINE thompson_init
!+---+-----------------------------------------------------------------+
!ctrlL
!+---+-----------------------------------------------------------------+
!..This is a wrapper routine designed to transfer values from 3D to 1D.
!+---+-----------------------------------------------------------------+
      SUBROUTINE mp_gt_driver(qv, qc, qr, qi, qs, qg, qb, ni, nr, nc, ng,&
                              nwfa, nifa, nbca, nwfa2d, nifa2d, nbca2d,  &
                              aer_init_opt, wif_input_opt,               &
                              th, pii, p, w, dz,                         &
                              dt_in, itimestep,                          &
                              RAINNC, RAINNCV, &
                              SNOWNC, SNOWNCV, &
                              GRAUPELNC, GRAUPELNCV, SR, &
#if ( WRF_CHEM == 1 )
                              wetscav_on, rainprod, evapprod, &
#endif
                              refl_10cm, diagflag, ke_diag, do_radar_ref,      &
                              re_cloud, re_ice, re_snow,              &
                              has_reqc, has_reqi, has_reqs,           &
                              ids,ide, jds,jde, kds,kde, &             ! domain dims
                              ims,ime, jms,jme, kms,kme, &             ! memory dims
                              its,ite, jts,jte, kts,kte)               ! tile dims

      implicit none

!..Subroutine arguments
      INTEGER, INTENT(IN):: ids,ide, jds,jde, kds,kde, &
                            ims,ime, jms,jme, kms,kme, &
                            its,ite, jts,jte, kts,kte
      REAL, DIMENSION(ims:ime, kms:kme, jms:jme), INTENT(INOUT):: &
                          qv, qc, qr, qi, qs, qg, ni, nr, th
      REAL, DIMENSION(ims:ime, kms:kme, jms:jme), OPTIONAL, INTENT(INOUT):: &
                          nc, nwfa, nifa, nbca, qb, ng
      REAL, DIMENSION(ims:ime, jms:jme), OPTIONAL, INTENT(IN):: nwfa2d, nifa2d, &
                                                                nbca2d
      REAL, DIMENSION(ims:ime, kms:kme, jms:jme), INTENT(INOUT):: &
                          re_cloud, re_ice, re_snow
      INTEGER, INTENT(IN):: has_reqc, has_reqi, has_reqs
#if ( WRF_CHEM == 1 )
      REAL, DIMENSION(ims:ime, kms:kme, jms:jme), INTENT(INOUT):: &
                          rainprod, evapprod
#endif
      REAL, DIMENSION(ims:ime, kms:kme, jms:jme), INTENT(IN):: &
                          pii, p, w, dz
      REAL, DIMENSION(ims:ime, jms:jme), INTENT(INOUT):: &
                          RAINNC, RAINNCV, SR
      REAL, DIMENSION(ims:ime, jms:jme), OPTIONAL, INTENT(INOUT)::      &
                          SNOWNC, SNOWNCV, GRAUPELNC, GRAUPELNCV
      REAL, DIMENSION(ims:ime, kms:kme, jms:jme), INTENT(INOUT)::       &
                          refl_10cm
      REAL, INTENT(IN):: dt_in
      INTEGER, INTENT(IN):: itimestep
      INTEGER, OPTIONAL, INTENT(IN):: aer_init_opt, wif_input_opt
#if ( WRF_CHEM == 1 )
      LOGICAL, INTENT(in) :: wetscav_on
#endif

!..Local variables
#if ( WRF_CHEM == 1 )
#endif
      REAL, DIMENSION(its:ite, jts:jte):: pcp_ra, pcp_sn, pcp_gr, pcp_ic
      REAL:: dt, pptrain, pptsnow, pptgraul, pptice
      REAL:: qc_max, qr_max, qs_max, qi_max, qg_max, ni_max, nr_max
      REAL:: nwfa1
      REAL:: ygra1, zans1
      DOUBLE PRECISION:: lamg, lam_exp, lamr, N0_min, N0_exp
      INTEGER:: i, j, k, k_0, k_inj
      INTEGER:: imax_qc,imax_qr,imax_qi,imax_qs,imax_qg,imax_ni,imax_nr
      INTEGER:: jmax_qc,jmax_qr,jmax_qi,jmax_qs,jmax_qg,jmax_ni,jmax_nr
      INTEGER:: kmax_qc,kmax_qr,kmax_qi,kmax_qs,kmax_qg,kmax_ni,kmax_nr
      INTEGER:: i_start, j_start, i_end, j_end
      LOGICAL, OPTIONAL, INTENT(IN) :: diagflag
      INTEGER, OPTIONAL, INTENT(IN) :: do_radar_ref, ke_diag
      CHARACTER*256:: mp_debug
      
      integer :: kediagloc
!..phase38 T14: chunk = one wave of resident threads on A100 at maxregcount 96 (108 SMs x 5 blocks x 128);
!.. with the heavy-first order each launch is one wave of similar-cost columns.
      INTEGER, PARAMETER :: THOM_NSLOT_MAX = 69120
      INTEGER :: ni_, ncol, c0, nb, ic, islot, lin
      LOGICAL :: thom_gpu
      INTEGER :: aer_opt_d, wif_opt_d
      INTEGER, PARAMETER :: THOM_NBIN_MAX = 512
      INTEGER :: nk, kb, nbin, ncnt
      INTEGER :: binpos(0:THOM_NBIN_MAX)

!+---+

      i_start = its
      j_start = jts
      i_end   = MIN(ite, ide-1)
      j_end   = MIN(jte, jde-1)

!..For idealized testing by developer.
!     if ( (ide-ids+1).gt.4 .and. (jde-jds+1).lt.4 .and.                &
!          ids.eq.its.and.ide.eq.ite.and.jds.eq.jts.and.jde.eq.jte) then
!        i_start = its + 2
!        i_end   = ite
!        j_start = jts
!        j_end   = jte
!     endif

      dt = dt_in
   
      qc_max = 0.
      qr_max = 0.
      qs_max = 0.
      qi_max = 0.
      qg_max = 0
      ni_max = 0.
      nr_max = 0.
      imax_qc = 0
      imax_qr = 0
      imax_qi = 0
      imax_qs = 0
      imax_qg = 0
      imax_ni = 0
      imax_nr = 0
      jmax_qc = 0
      jmax_qr = 0
      jmax_qi = 0
      jmax_qs = 0
      jmax_qg = 0
      jmax_ni = 0
      jmax_nr = 0
      kmax_qc = 0
      kmax_qr = 0
      kmax_qi = 0
      kmax_qs = 0
      kmax_qg = 0
      kmax_ni = 0
      kmax_nr = 0
      do i = 1, 256
         mp_debug(i:i) = char(0)
      enddo

      if (.NOT. is_aerosol_aware .AND. PRESENT(nc) .AND. PRESENT(nwfa)  &
                .AND. PRESENT(nifa) .AND. PRESENT(nwfa2d)) then
         write(mp_debug,*) 'WARNING, nc-nwfa-nifa-nwfa2d present but is_aerosol_aware is FALSE'
         CALL wrf_debug(0, mp_debug)
      endif

      thom_gpu = .not.is_hail_aware .and. PRESENT(snowncv) .and. PRESENT(snownc) &
                 .and. PRESENT(graupelncv) .and. PRESENT(graupelnc)
!..phase46 S1THOM: aerosol-aware (mp_physics=28) also on the device when every aerosol argument is present;
!.. for is_aerosol_aware=.false. (mp=8) thom_gpu is the same as before. Hail-aware (mp=38) stays on the host.
      IF (is_aerosol_aware) THEN
         IF (.NOT. (PRESENT(nc) .AND. PRESENT(nwfa) .AND. PRESENT(nifa) .AND. PRESENT(nbca) .AND.          &
                    PRESENT(nwfa2d) .AND. PRESENT(nifa2d) .AND. PRESENT(nbca2d) .AND.                       &
                    PRESENT(aer_init_opt) .AND. PRESENT(wif_input_opt))) thom_gpu = .false.
      ENDIF
      IF (PRESENT(diagflag) .AND. PRESENT(do_radar_ref)) THEN
         IF (diagflag .AND. do_radar_ref == 1) thom_gpu = .false.
      ENDIF
#if ( WRF_CHEM == 1 )
      thom_gpu = .false.
#endif
      ni_ = i_end-i_start+1
      ncol = ni_*(j_end-j_start+1)
      IF (thom_gpu) THEN
         CALL thom_ws_alloc(kts, kte, MIN(ncol, THOM_NSLOT_MAX))
!..Absent OPTIONAL scalars cannot enter the kernel; pass locals. Only use outside is_aerosol_aware is
!.. present(wif_input_opt) .and. wif_input_opt.eq.2 (wet scavenging): value 0 when absent gives the same result.
         aer_opt_d = 0
         wif_opt_d = 0
         IF (PRESENT(aer_init_opt)) aer_opt_d = aer_init_opt
         IF (PRESENT(wif_input_opt)) wif_opt_d = wif_input_opt
         IF (.NOT. thom_dev_ready) THEN
!$acc update device( &
!$acc& is_aerosol_aware, is_hail_aware, dimNRHG, mu_c, av_g, bv_g, &
!$acc& Sc3, D0i, xm0s, xm0g, nic1, nic2, &
!$acc& nii2, nii3, nir2, nir3, nis2, nig2, &
!$acc& nig3, niIN2, xDx, Dc, dtc, Di, &
!$acc& dti, Dr, dtr, Ds, dts, Dg, &
!$acc& dtg, t_Nc, tcg_racg, tmr_racg, tcr_gacr, tnr_racg, &
!$acc& tnr_gacr, tcs_racs1, tmr_racs1, tcs_racs2, tmr_racs2, tcr_sacr1, &
!$acc& tms_sacr1, tcr_sacr2, tms_sacr2, tnr_racs1, tnr_racs2, tnr_sacr1, &
!$acc& tnr_sacr2, tpi_qcfz, tni_qcfz, tpi_qrfz, tpg_qrfz, tni_qrfz, &
!$acc& tnr_qrfz, tps_iaus, tni_iaus, tpi_ide, t_Efrw, t_Efsw, &
!$acc& tnr_rev, tpc_wev, tnc_wev, tnccn_act, cce, ccg, &
!$acc& ocg1, ocg2, cie, cig, oig1, oig2, &
!$acc& obmi, cre, crg, ore1, org1, org2, &
!$acc& org3, obmr, cse, csg, oams, obms, &
!$acc& ocms, cge, cgg, oge1, ogg1, ogg2, &
!$acc& ogg3, obmg, oamg, ocmg, t1_qr_qc, t1_qr_qi, &
!$acc& t2_qr_qi, t1_qs_qc, t1_qs_qi, t1_qr_ev, t2_qr_ev, t1_qs_sd, &
!$acc& t2_qs_sd, t1_qg_sd, t1_qs_me, t2_qs_me, t1_qg_me)
            thom_dev_ready = .true.
         ENDIF
#if ( WRF_CHEM != 1 )
!..phase38 T3: heavy-first column order. key = number of levels with qc, qi, qr, qs or qg > R1; a host stable counting
!.. sort (descending key, raster order within a key) gives thom_perm; thread ic of a chunk does column thom_perm(c0+ic-1).
!.. Each column's arithmetic is unchanged; only which thread (and workspace slot) does it.
         IF (ALLOCATED(thom_perm)) THEN
            IF (SIZE(thom_perm) < ncol) DEALLOCATE(thom_key, thom_perm)
         ENDIF
         IF (.NOT. ALLOCATED(thom_perm)) ALLOCATE(thom_key(ncol), thom_perm(ncol))
         nbin = kte - kts + 1
         IF (nbin <= THOM_NBIN_MAX) THEN
!$acc parallel loop gang vector private(i, j, k, nk)
            DO lin = 1, ncol
               j = j_start + (lin-1)/ni_
               i = i_start + MOD(lin-1, ni_)
               nk = 0
               DO k = kts, kte
                  IF (qc(i,k,j).gt.R1 .or. qi(i,k,j).gt.R1 .or. qr(i,k,j).gt.R1 .or.           &
                      qs(i,k,j).gt.R1 .or. qg(i,k,j).gt.R1) nk = nk + 1
               ENDDO
               thom_key(lin) = nk
            ENDDO
!$acc update self(thom_key(1:ncol))
            binpos(0:nbin) = 0
            DO lin = 1, ncol
               binpos(thom_key(lin)) = binpos(thom_key(lin)) + 1
            ENDDO
            nk = 1
            DO kb = nbin, 0, -1
               ncnt = binpos(kb)
               binpos(kb) = nk
               nk = nk + ncnt
            ENDDO
            DO lin = 1, ncol
               kb = thom_key(lin)
               thom_perm(binpos(kb)) = lin
               binpos(kb) = binpos(kb) + 1
            ENDDO
         ELSE
            DO lin = 1, ncol
               thom_perm(lin) = lin
            ENDDO
         ENDIF
!$acc update device(thom_perm(1:ncol))
!..phase46 S1THOM: aerosol-aware Thompson (mp_physics=28) on the device. Statement-preserving copy of the host
!.. i_loop body for is_aerosol_aware (gather of nc/nwfa/nifa/nbca, surface emissions, scatter); the mp=8 kernel
!.. below is unchanged. nbca2d is a 1x1 placeholder unless wif_input_opt==2 (package use_wif_input_bc), so the
!.. black-carbon emission + nbca scatter of the wif_input_opt==2 case run in a second kernel that alone names nbca2d.
         IF (is_aerosol_aware) THEN
         DO c0 = 1, ncol, THOM_NSLOT_MAX
            nb = MIN(THOM_NSLOT_MAX, ncol-c0+1)
!$acc parallel loop gang vector default(present) &
!$acc& private(i, j, k, islot, lin, pptrain, pptsnow, pptgraul, pptice, &
!$acc&         ygra1, zans1, N0_exp, lam_exp, lamg)
            DO ic = 1, nb
               islot = ic
               lin = thom_perm(c0 + ic - 1)
               j = j_start + (lin-1)/ni_
               i = i_start + MOD(lin-1, ni_)
         pptrain = 0.
         pptsnow = 0.
         pptgraul = 0.
         pptice = 0.
         RAINNCV(i,j) = 0.
            SNOWNCV(i,j) = 0.
            GRAUPELNCV(i,j) = 0.
         SR(i,j) = 0.

         do k = kts, kte
            tw_t1d(islot,k) = th(i,k,j)*pii(i,k,j)
            tw_p1d(islot,k) = p(i,k,j)
            tw_w1d(islot,k) = w(i,k,j)
            tw_dz1d(islot,k) = dz(i,k,j)
            tw_qv1d(islot,k) = qv(i,k,j)
            tw_qc1d(islot,k) = qc(i,k,j)
            tw_qi1d(islot,k) = qi(i,k,j)
            tw_qr1d(islot,k) = qr(i,k,j)
            tw_qs1d(islot,k) = qs(i,k,j)
            tw_qg1d(islot,k) = qg(i,k,j)
            tw_ni1d(islot,k) = ni(i,k,j)
            tw_nr1d(islot,k) = nr(i,k,j)
            tw_drho(islot,k) = 0.622*tw_p1d(islot,k)/(R*tw_t1d(islot,k)*(tw_qv1d(islot,k)+0.622))
         enddo
            do k = kts, kte
               tw_nc1d(islot,k) = nc(i,k,j)
               tw_nwfa1d(islot,k) = nwfa(i,k,j)
               tw_nifa1d(islot,k) = nifa(i,k,j)
               if (wif_opt_d .eq. 2) then
                  tw_nbca1d(islot,k) = nbca(i,k,j)
               else
                  tw_nbca1d(islot,k) = 0.0
               endif
            enddo

!..If not the variable-density graupel-hail hybrid, then set the vol mixing
!.. ratio to mass mixing ratio divided by constant density (500kg/m3) value.


            do k = kte, kts, -1
               if (tw_qg1d(islot,k).gt.R1) then
                  ygra1 = alog10(max(1.E-9, tw_qg1d(islot,k)*tw_drho(islot,k)))
                  zans1 = 3.0 + 2./7.*(ygra1+8.)
                  zans1 = MAX(2., MIN(zans1, 6.))
                  N0_exp = 10.**(zans1)
                  lam_exp = (N0_exp*am_g(idx_bg1)*cgg(1,1)/(tw_drho(islot,k)*tw_qg1d(islot,k)))**oge1
                  lamg = lam_exp * (cgg(3,1)*ogg2*ogg1)**obmg
                  tw_ng1d(islot,k) = cgg(2,1)*ogg3*tw_drho(islot,k)*tw_qg1d(islot,k)*lamg**bm_g / am_g(idx_bg1)
                  tw_ng1d(islot,k) = MAX(R2, tw_ng1d(islot,k)/tw_drho(islot,k))
                  tw_qb1d(islot,k) = tw_qg1d(islot,k)/rho_g(idx_bg1)
               else
                  tw_ng1d(islot,k) = 0
                  tw_qb1d(islot,k) = 0
               endif
            enddo
         call mp_thompson(aer_opt_d, wif_opt_d, &
                      pptrain, pptsnow, pptgraul, pptice, &
                      kts, kte, dt, i, j, islot)
         RAINNCV(i,j) = pptrain + pptsnow + pptgraul + pptice
         RAINNC(i,j) = RAINNC(i,j) + pptrain + pptsnow + pptgraul + pptice
            SNOWNCV(i,j) = pptsnow + pptice
            SNOWNC(i,j) = SNOWNC(i,j) + pptsnow + pptice
            GRAUPELNCV(i,j) = pptgraul
            GRAUPELNC(i,j) = GRAUPELNC(i,j) + pptgraul
         SR(i,j) = (pptsnow + pptgraul + pptice)/(RAINNCV(i,j)+1.e-12)

!..BEGIN AEROSOL EMISSIONS (host i_loop order; the wif_input_opt==2 black-carbon part is in the next kernel)
            tw_nwfa1d(islot,kts) = tw_nwfa1d(islot,kts) + nwfa2d(i,j)*dt_in
            tw_nifa1d(islot,kts) = tw_nifa1d(islot,kts) + nifa2d(i,j)*dt_in
            if (wif_opt_d .ne. 2) then
               tw_nbca1d(islot,kts) = 0.0
            endif
!..END AEROSOL EMISSIONS
            do k = kts, kte
               nc(i,k,j) = tw_nc1d(islot,k)
               nwfa(i,k,j) = tw_nwfa1d(islot,k)
               nifa(i,k,j) = tw_nifa1d(islot,k)
               if (wif_opt_d .ne. 2) then
                  nbca(i,k,j) = 0.0
               endif
            enddo

         do k = kts, kte
            qv(i,k,j) = tw_qv1d(islot,k)
            qc(i,k,j) = tw_qc1d(islot,k)
            qi(i,k,j) = tw_qi1d(islot,k)
            qr(i,k,j) = tw_qr1d(islot,k)
            qs(i,k,j) = tw_qs1d(islot,k)
            qg(i,k,j) = tw_qg1d(islot,k)
            ni(i,k,j) = tw_ni1d(islot,k)
            nr(i,k,j) = tw_nr1d(islot,k)
            th(i,k,j) = tw_t1d(islot,k)/pii(i,k,j)
            if (tw_qv1d(islot,k) .lt. 0.0) then
             if (k.lt.kte-2 .and. k.gt.kts+1) then
                qv(i,k,j) = MAX(1.E-7, 0.5*(qv(i,k-1,j) + qv(i,k+1,j)))
             else
                qv(i,k,j) = 1.E-7
             endif
            endif
         enddo
         IF (has_reqc.ne.0 .and. has_reqi.ne.0 .and. has_reqs.ne.0) THEN
          do k = kts, kte
             tw_re_qc1d(islot,k) = RE_QC_BG
             tw_re_qi1d(islot,k) = RE_QI_BG
             tw_re_qs1d(islot,k) = RE_QS_BG
          enddo
          call calc_effectRad (kts, kte, islot)
          do k = kts, kte
             re_cloud(i,k,j) = MAX(RE_QC_BG, MIN(tw_re_qc1d(islot,k), 50.E-6))
             re_ice(i,k,j)   = MAX(RE_QI_BG, MIN(tw_re_qi1d(islot,k), 125.E-6))
             re_snow(i,k,j)  = MAX(RE_QS_BG, MIN(tw_re_qs1d(islot,k), 999.E-6))
          enddo
         ENDIF
            ENDDO
            IF (wif_opt_d .eq. 2) THEN
!$acc parallel loop gang vector default(present) private(i, j, k, islot, lin)
            DO ic = 1, nb
               islot = ic
               lin = thom_perm(c0 + ic - 1)
               j = j_start + (lin-1)/ni_
               i = i_start + MOD(lin-1, ni_)
               tw_nbca1d(islot,kts) = tw_nbca1d(islot,kts) + nbca2d(i,j)*dt_in
               do k = kts, kte
                  nbca(i,k,j) = tw_nbca1d(islot,k)
               enddo
            ENDDO
            ENDIF
         ENDDO
         ELSE
         DO c0 = 1, ncol, THOM_NSLOT_MAX
            nb = MIN(THOM_NSLOT_MAX, ncol-c0+1)
!$acc parallel loop gang vector &
!$acc& private(i, j, k, islot, lin, pptrain, pptsnow, pptgraul, pptice, &
!$acc&         ygra1, zans1, N0_exp, lam_exp, lamg)
            DO ic = 1, nb
               islot = ic
               lin = thom_perm(c0 + ic - 1)
               j = j_start + (lin-1)/ni_
               i = i_start + MOD(lin-1, ni_)
         pptrain = 0.
         pptsnow = 0.
         pptgraul = 0.
         pptice = 0.
         RAINNCV(i,j) = 0.
            SNOWNCV(i,j) = 0.
            GRAUPELNCV(i,j) = 0.
         SR(i,j) = 0.

         do k = kts, kte
            tw_t1d(islot,k) = th(i,k,j)*pii(i,k,j)
            tw_p1d(islot,k) = p(i,k,j)
            tw_w1d(islot,k) = w(i,k,j)
            tw_dz1d(islot,k) = dz(i,k,j)
            tw_qv1d(islot,k) = qv(i,k,j)
            tw_qc1d(islot,k) = qc(i,k,j)
            tw_qi1d(islot,k) = qi(i,k,j)
            tw_qr1d(islot,k) = qr(i,k,j)
            tw_qs1d(islot,k) = qs(i,k,j)
            tw_qg1d(islot,k) = qg(i,k,j)
            tw_ni1d(islot,k) = ni(i,k,j)
            tw_nr1d(islot,k) = nr(i,k,j)
            tw_drho(islot,k) = 0.622*tw_p1d(islot,k)/(R*tw_t1d(islot,k)*(tw_qv1d(islot,k)+0.622))
         enddo
            do k = kts, kte
               tw_nc1d(islot,k) = Nt_c/tw_drho(islot,k)
               tw_nwfa1d(islot,k) = 11.1E6/tw_drho(islot,k)
               tw_nifa1d(islot,k) = naIN1*0.01/tw_drho(islot,k)
               tw_nbca1d(islot,k) = 5.55E6/tw_drho(islot,k)
            enddo

!..If not the variable-density graupel-hail hybrid, then set the vol mixing
!.. ratio to mass mixing ratio divided by constant density (500kg/m3) value.


            do k = kte, kts, -1
               if (tw_qg1d(islot,k).gt.R1) then
                  ygra1 = alog10(max(1.E-9, tw_qg1d(islot,k)*tw_drho(islot,k)))
                  zans1 = 3.0 + 2./7.*(ygra1+8.)
                  zans1 = MAX(2., MIN(zans1, 6.))
                  N0_exp = 10.**(zans1)
                  lam_exp = (N0_exp*am_g(idx_bg1)*cgg(1,1)/(tw_drho(islot,k)*tw_qg1d(islot,k)))**oge1
                  lamg = lam_exp * (cgg(3,1)*ogg2*ogg1)**obmg
                  tw_ng1d(islot,k) = cgg(2,1)*ogg3*tw_drho(islot,k)*tw_qg1d(islot,k)*lamg**bm_g / am_g(idx_bg1)
                  tw_ng1d(islot,k) = MAX(R2, tw_ng1d(islot,k)/tw_drho(islot,k))
                  tw_qb1d(islot,k) = tw_qg1d(islot,k)/rho_g(idx_bg1)
               else
                  tw_ng1d(islot,k) = 0
                  tw_qb1d(islot,k) = 0
               endif
            enddo
         call mp_thompson(aer_opt_d, wif_opt_d, &
                      pptrain, pptsnow, pptgraul, pptice, &
                      kts, kte, dt, i, j, islot)
         RAINNCV(i,j) = pptrain + pptsnow + pptgraul + pptice
         RAINNC(i,j) = RAINNC(i,j) + pptrain + pptsnow + pptgraul + pptice
            SNOWNCV(i,j) = pptsnow + pptice
            SNOWNC(i,j) = SNOWNC(i,j) + pptsnow + pptice
            GRAUPELNCV(i,j) = pptgraul
            GRAUPELNC(i,j) = GRAUPELNC(i,j) + pptgraul
         SR(i,j) = (pptsnow + pptgraul + pptice)/(RAINNCV(i,j)+1.e-12)
         do k = kts, kte
            qv(i,k,j) = tw_qv1d(islot,k)
            qc(i,k,j) = tw_qc1d(islot,k)
            qi(i,k,j) = tw_qi1d(islot,k)
            qr(i,k,j) = tw_qr1d(islot,k)
            qs(i,k,j) = tw_qs1d(islot,k)
            qg(i,k,j) = tw_qg1d(islot,k)
            ni(i,k,j) = tw_ni1d(islot,k)
            nr(i,k,j) = tw_nr1d(islot,k)
            th(i,k,j) = tw_t1d(islot,k)/pii(i,k,j)
            if (tw_qv1d(islot,k) .lt. 0.0) then
             if (k.lt.kte-2 .and. k.gt.kts+1) then
                qv(i,k,j) = MAX(1.E-7, 0.5*(qv(i,k-1,j) + qv(i,k+1,j)))
             else
                qv(i,k,j) = 1.E-7
             endif
            endif
         enddo
         IF (has_reqc.ne.0 .and. has_reqi.ne.0 .and. has_reqs.ne.0) THEN
          do k = kts, kte
             tw_re_qc1d(islot,k) = RE_QC_BG
             tw_re_qi1d(islot,k) = RE_QI_BG
             tw_re_qs1d(islot,k) = RE_QS_BG
          enddo
          call calc_effectRad (kts, kte, islot)
          do k = kts, kte
             re_cloud(i,k,j) = MAX(RE_QC_BG, MIN(tw_re_qc1d(islot,k), 50.E-6))
             re_ice(i,k,j)   = MAX(RE_QI_BG, MIN(tw_re_qi1d(islot,k), 125.E-6))
             re_snow(i,k,j)  = MAX(RE_QS_BG, MIN(tw_re_qs1d(islot,k), 999.E-6))
          enddo
         ENDIF
            ENDDO
         ENDDO
         ENDIF
#endif
      ELSE
         CALL thom_ws_alloc(kts, kte, 1)
         islot = 1
      j_loop:  do j = j_start, j_end
      i_loop:  do i = i_start, i_end

         pptrain = 0.
         pptsnow = 0.
         pptgraul = 0.
         pptice = 0.
         RAINNCV(i,j) = 0.
         IF ( PRESENT (snowncv) ) THEN
            SNOWNCV(i,j) = 0.
         ENDIF
         IF ( PRESENT (graupelncv) ) THEN
            GRAUPELNCV(i,j) = 0.
         ENDIF
         SR(i,j) = 0.

         do k = kts, kte
            tw_t1d(islot,k) = th(i,k,j)*pii(i,k,j)
            tw_p1d(islot,k) = p(i,k,j)
            tw_w1d(islot,k) = w(i,k,j)
            tw_dz1d(islot,k) = dz(i,k,j)
            tw_qv1d(islot,k) = qv(i,k,j)
            tw_qc1d(islot,k) = qc(i,k,j)
            tw_qi1d(islot,k) = qi(i,k,j)
            tw_qr1d(islot,k) = qr(i,k,j)
            tw_qs1d(islot,k) = qs(i,k,j)
            tw_qg1d(islot,k) = qg(i,k,j)
            tw_ni1d(islot,k) = ni(i,k,j)
            tw_nr1d(islot,k) = nr(i,k,j)
            tw_drho(islot,k) = 0.622*tw_p1d(islot,k)/(R*tw_t1d(islot,k)*(tw_qv1d(islot,k)+0.622))
         enddo
         if (is_aerosol_aware) then
            do k = kts, kte
               tw_nc1d(islot,k) = nc(i,k,j)
               tw_nwfa1d(islot,k) = nwfa(i,k,j)
               tw_nifa1d(islot,k) = nifa(i,k,j)
               if (wif_input_opt .eq. 2) then
                  tw_nbca1d(islot,k) = nbca(i,k,j)
               else
                  tw_nbca1d(islot,k) = 0.0
               endif
            enddo
            nwfa1 = nwfa2d(i,j)
         else
            do k = kts, kte
               tw_nc1d(islot,k) = Nt_c/tw_drho(islot,k)
               tw_nwfa1d(islot,k) = 11.1E6/tw_drho(islot,k)
               tw_nifa1d(islot,k) = naIN1*0.01/tw_drho(islot,k)
               tw_nbca1d(islot,k) = 5.55E6/tw_drho(islot,k)
            enddo
         endif

!..If not the variable-density graupel-hail hybrid, then set the vol mixing
!.. ratio to mass mixing ratio divided by constant density (500kg/m3) value.

         if (is_hail_aware) then
            do k = kts, kte
               tw_ng1d(islot,k) = ng(i,k,j)
               tw_qb1d(islot,k) = qb(i,k,j)
            enddo
         else

            do k = kte, kts, -1
               if (tw_qg1d(islot,k).gt.R1) then
                  ygra1 = alog10(max(1.E-9, tw_qg1d(islot,k)*tw_drho(islot,k)))
                  zans1 = 3.0 + 2./7.*(ygra1+8.)
                  zans1 = MAX(2., MIN(zans1, 6.))
                  N0_exp = 10.**(zans1)
                  lam_exp = (N0_exp*am_g(idx_bg1)*cgg(1,1)/(tw_drho(islot,k)*tw_qg1d(islot,k)))**oge1
                  lamg = lam_exp * (cgg(3,1)*ogg2*ogg1)**obmg
                  tw_ng1d(islot,k) = cgg(2,1)*ogg3*tw_drho(islot,k)*tw_qg1d(islot,k)*lamg**bm_g / am_g(idx_bg1)
                  tw_ng1d(islot,k) = MAX(R2, tw_ng1d(islot,k)/tw_drho(islot,k))
                  tw_qb1d(islot,k) = tw_qg1d(islot,k)/rho_g(idx_bg1)
               else
                  tw_ng1d(islot,k) = 0
                  tw_qb1d(islot,k) = 0
               endif
            enddo
         endif

         call mp_thompson(aer_init_opt, wif_input_opt, &
                      pptrain, pptsnow, pptgraul, pptice, &
#if ( WRF_CHEM == 1 )
                      wetscav_on, &
#endif
                      kts, kte, dt, i, j, 1)

         pcp_ra(i,j) = pptrain
         pcp_sn(i,j) = pptsnow
         pcp_gr(i,j) = pptgraul
         pcp_ic(i,j) = pptice
         RAINNCV(i,j) = pptrain + pptsnow + pptgraul + pptice
         RAINNC(i,j) = RAINNC(i,j) + pptrain + pptsnow + pptgraul + pptice
         IF ( PRESENT(snowncv) .AND. PRESENT(snownc) ) THEN
            SNOWNCV(i,j) = pptsnow + pptice
            SNOWNC(i,j) = SNOWNC(i,j) + pptsnow + pptice
         ENDIF
         IF ( PRESENT(graupelncv) .AND. PRESENT(graupelnc) ) THEN
            GRAUPELNCV(i,j) = pptgraul
            GRAUPELNC(i,j) = GRAUPELNC(i,j) + pptgraul
         ENDIF
         SR(i,j) = (pptsnow + pptgraul + pptice)/(RAINNCV(i,j)+1.e-12)


!..
!..BEGIN AEROSOL EMISSIONS
!..
!..Reset lowest model level to initial state aerosols (fake sfc source).
!.. Changed 13 May 2013 to fake emissions in which nwfa2d is aerosol
!.. number tendency (number per kg per second).
         if (is_aerosol_aware) then
!..Add anthropogenic emissions
!-GT        nwfa1d(kts) = nwfa1
            tw_nwfa1d(islot,kts) = tw_nwfa1d(islot,kts) + nwfa2d(i,j)*dt_in
            tw_nifa1d(islot,kts) = tw_nifa1d(islot,kts) + nifa2d(i,j)*dt_in
            if (wif_input_opt .eq. 2) then
               tw_nbca1d(islot,kts) = tw_nbca1d(islot,kts) + nbca2d(i,j)*dt_in
            else
               tw_nbca1d(islot,kts) = 0.0
            endif
!..
!..END AEROSOL EMISSIONS
!..

            do k = kts, kte
               nc(i,k,j) = tw_nc1d(islot,k)
               nwfa(i,k,j) = tw_nwfa1d(islot,k)
               nifa(i,k,j) = tw_nifa1d(islot,k)
               if (wif_input_opt .eq. 2) then
                  nbca(i,k,j) = tw_nbca1d(islot,k)
               else
                  nbca(i,k,j) = 0.0
               endif
            enddo
         endif
         if (is_hail_aware) then
            do k = kts, kte
               ng(i,k,j) = tw_ng1d(islot,k)
               qb(i,k,j) = tw_qb1d(islot,k)
            enddo
         endif

         do k = kts, kte
            qv(i,k,j) = tw_qv1d(islot,k)
            qc(i,k,j) = tw_qc1d(islot,k)
            qi(i,k,j) = tw_qi1d(islot,k)
            qr(i,k,j) = tw_qr1d(islot,k)
            qs(i,k,j) = tw_qs1d(islot,k)
            qg(i,k,j) = tw_qg1d(islot,k)
            ni(i,k,j) = tw_ni1d(islot,k)
            nr(i,k,j) = tw_nr1d(islot,k)
            th(i,k,j) = tw_t1d(islot,k)/pii(i,k,j)
#if ( WRF_CHEM == 1 )
          IF ( wetscav_on ) THEN
            rainprod(i,k,j) = tw_rainprod(islot,k)
            evapprod(i,k,j) = tw_evapprod(islot,k)
          ENDIF
#endif
            if (tw_qc1d(islot,k) .gt. qc_max) then
             imax_qc = i
             jmax_qc = j
             kmax_qc = k
             qc_max = tw_qc1d(islot,k)
            elseif (tw_qc1d(islot,k) .lt. 0.0) then
             write(mp_debug,*) 'WARNING, negative qc ', tw_qc1d(islot,k),        &
                        ' at i,j,k=', i,j,k
             CALL wrf_debug(150, mp_debug)
            endif
            if (tw_qr1d(islot,k) .gt. qr_max) then
             imax_qr = i
             jmax_qr = j
             kmax_qr = k
             qr_max = tw_qr1d(islot,k)
            elseif (tw_qr1d(islot,k) .lt. 0.0) then
             write(mp_debug,*) 'WARNING, negative qr ', tw_qr1d(islot,k),        &
                        ' at i,j,k=', i,j,k
             CALL wrf_debug(150, mp_debug)
            endif
            if (tw_nr1d(islot,k) .gt. nr_max) then
             imax_nr = i
             jmax_nr = j
             kmax_nr = k
             nr_max = tw_nr1d(islot,k)
            elseif (tw_nr1d(islot,k) .lt. 0.0) then
             write(mp_debug,*) 'WARNING, negative nr ', tw_nr1d(islot,k),        &
                        ' at i,j,k=', i,j,k
             CALL wrf_debug(150, mp_debug)
            endif
            if (tw_qs1d(islot,k) .gt. qs_max) then
             imax_qs = i
             jmax_qs = j
             kmax_qs = k
             qs_max = tw_qs1d(islot,k)
            elseif (tw_qs1d(islot,k) .lt. 0.0) then
             write(mp_debug,*) 'WARNING, negative qs ', tw_qs1d(islot,k),        &
                        ' at i,j,k=', i,j,k
             CALL wrf_debug(150, mp_debug)
            endif
            if (tw_qi1d(islot,k) .gt. qi_max) then
             imax_qi = i
             jmax_qi = j
             kmax_qi = k
             qi_max = tw_qi1d(islot,k)
            elseif (tw_qi1d(islot,k) .lt. 0.0) then
             write(mp_debug,*) 'WARNING, negative qi ', tw_qi1d(islot,k),        &
                        ' at i,j,k=', i,j,k
             CALL wrf_debug(150, mp_debug)
            endif
            if (tw_qg1d(islot,k) .gt. qg_max) then
             imax_qg = i
             jmax_qg = j
             kmax_qg = k
             qg_max = tw_qg1d(islot,k)
            elseif (tw_qg1d(islot,k) .lt. 0.0) then
             write(mp_debug,*) 'WARNING, negative qg ', tw_qg1d(islot,k),        &
                        ' at i,j,k=', i,j,k
             CALL wrf_debug(150, mp_debug)
            endif
            if (tw_ni1d(islot,k) .gt. ni_max) then
             imax_ni = i
             jmax_ni = j
             kmax_ni = k
             ni_max = tw_ni1d(islot,k)
            elseif (tw_ni1d(islot,k) .lt. 0.0) then
             write(mp_debug,*) 'WARNING, negative ni ', tw_ni1d(islot,k),        &
                        ' at i,j,k=', i,j,k
             CALL wrf_debug(150, mp_debug)
            endif
            if (tw_qv1d(islot,k) .lt. 0.0) then
             write(mp_debug,*) 'WARNING, negative qv ', tw_qv1d(islot,k),        &
                        ' at i,j,k=', i,j,k
             CALL wrf_debug(150, mp_debug)
             if (k.lt.kte-2 .and. k.gt.kts+1) then
                write(mp_debug,*) '   below and above are: ', qv(i,k-1,j), qv(i,k+1,j)
                CALL wrf_debug(150, mp_debug)
                qv(i,k,j) = MAX(1.E-7, 0.5*(qv(i,k-1,j) + qv(i,k+1,j)))
             else
                qv(i,k,j) = 1.E-7
             endif
            endif
         enddo

         IF ( PRESENT (diagflag) ) THEN
         if (diagflag .and. do_radar_ref == 1) then
          
          IF ( present(ke_diag) ) THEN
            kediagloc = ke_diag
          ELSE
            kediagloc = kte
          ENDIF
          
          call calc_refl10cm (tw_qv1d(islot,:), tw_qc1d(islot,:), tw_qr1d(islot,:), tw_nr1d(islot,:), tw_qs1d(islot,:), tw_qg1d(islot,:),       &
                      tw_ng1d(islot,:), tw_qb1d(islot,:), tw_t1d(islot,:), tw_p1d(islot,:), tw_dbz(islot,:), kts, kte, i, j, kediagloc)
          do k = kts, kte
             refl_10cm(i,k,j) = MAX(-35., tw_dbz(islot,k))
          enddo
         endif
         ENDIF

         IF (has_reqc.ne.0 .and. has_reqi.ne.0 .and. has_reqs.ne.0) THEN
          do k = kts, kte
             tw_re_qc1d(islot,k) = RE_QC_BG
             tw_re_qi1d(islot,k) = RE_QI_BG
             tw_re_qs1d(islot,k) = RE_QS_BG
          enddo
          call calc_effectRad (kts, kte, 1)
          do k = kts, kte
             re_cloud(i,k,j) = MAX(RE_QC_BG, MIN(tw_re_qc1d(islot,k), 50.E-6))
             re_ice(i,k,j)   = MAX(RE_QI_BG, MIN(tw_re_qi1d(islot,k), 125.E-6))
             re_snow(i,k,j)  = MAX(RE_QS_BG, MIN(tw_re_qs1d(islot,k), 999.E-6))
          enddo
         ENDIF

      enddo i_loop
      enddo j_loop

! DEBUG - GT
      write(mp_debug,'(a,7(a,e13.6,1x,a,i3,a,i3,a,i3,a,1x))') 'MP-GT:', &
         'qc: ', qc_max, '(', imax_qc, ',', jmax_qc, ',', kmax_qc, ')', &
         'qr: ', qr_max, '(', imax_qr, ',', jmax_qr, ',', kmax_qr, ')', &
         'qi: ', qi_max, '(', imax_qi, ',', jmax_qi, ',', kmax_qi, ')', &
         'qs: ', qs_max, '(', imax_qs, ',', jmax_qs, ',', kmax_qs, ')', &
         'qg: ', qg_max, '(', imax_qg, ',', jmax_qg, ',', kmax_qg, ')', &
         'ni: ', ni_max, '(', imax_ni, ',', jmax_ni, ',', kmax_ni, ')', &
         'nr: ', nr_max, '(', imax_nr, ',', jmax_nr, ',', kmax_nr, ')'
      CALL wrf_debug(150, mp_debug)
! END DEBUG - GT

      do i = 1, 256
         mp_debug(i:i) = char(0)
      enddo
      ENDIF

      END SUBROUTINE mp_gt_driver

!+---+-----------------------------------------------------------------+
!ctrlL
!+---+-----------------------------------------------------------------+
!+---+-----------------------------------------------------------------+
!.. This subroutine computes the moisture tendencies of water vapor,
!.. cloud droplets, rain, cloud ice (pristine), snow, and graupel.
!.. Previously this code was based on Reisner et al (1998), but few of
!.. those pieces remain.  A complete description is now found in
!.. Thompson et al. (2004, 2008).
!+---+-----------------------------------------------------------------+
!
      subroutine mp_thompson (aer_init_opt, wif_input_opt, &
                          pptrain, pptsnow, pptgraul, pptice, &
#if ( WRF_CHEM == 1 )
                          wetscav_on, &
#endif
                          kts, kte, dt, ii, jj, islot)
!$acc routine seq

      implicit none

!..Sub arguments
      INTEGER, OPTIONAL, INTENT(IN):: aer_init_opt, wif_input_opt
      INTEGER, INTENT(IN):: kts, kte, ii, jj
      INTEGER, INTENT(IN):: islot
      LOGICAL :: has_sediment
      REAL, INTENT(INOUT):: pptrain, pptsnow, pptgraul, pptice
      REAL, INTENT(IN):: dt
#if ( WRF_CHEM == 1 )
      LOGICAL, INTENT(IN) :: wetscav_on
#endif

!..Local variables








      DOUBLE PRECISION, PARAMETER:: zeroD0 = 0.0d0


      DOUBLE PRECISION:: N0_melt


      REAL:: rgvm, delta_tp, orho, lfus2
      REAL, DIMENSION(5):: onstep
      DOUBLE PRECISION:: N0_exp, N0_min, lam_exp, lamc, lamr, lamg
      DOUBLE PRECISION:: lami, ilami, ilamc
      REAL:: xDc, Dc_b, Dc_g, xDi, xDr, xDs, xDg, Ds_m, Dg_m
      DOUBLE PRECISION:: Dr_star, Dc_star
      REAL:: zeta1, zeta, taud, tau
      REAL:: stoke_r, stoke_s, stoke_g, stoke_i
      REAL:: vti, vtr, vts, vtg, vtc
      REAL:: xrho_g, afall, vtg1, vtg2
      REAL:: bfall
      REAL:: rho_s, t1_qg_qc, t2_qg_sd, t2_qg_me
      REAL:: M0, slam1, slam2
      REAL:: Mrat, ils1, ils2, t1_vts, t2_vts, t3_vts, t4_vts, C_snow
      REAL:: a_, b_, loga_, A1, A2, tf
      REAL:: tempc, tc0, r_mvd1, r_mvd2, xkrat
      REAL:: dew_t, Tlcl, The
      REAL:: xnc, xri, xni, xmi, oxmi, xrc, xrr, xnr, xrg, xng, xrb
      REAL:: xsat, rate_max, sump, ratio
      REAL:: clap, fcd, dfcd
      REAL:: otemp, rvs, rvs_p, rvs_pp, gamsc, alphsc, t1_evap, t1_subl
      REAL:: r_frac, g_frac, const_Ri, rime_dens
      REAL:: Ef_rw, Ef_sw, Ef_gw, Ef_rr
      REAL:: Ef_ra, Ef_sa, Ef_ga
      REAL:: dtsave, odts, odt, odzq, hgt_agl
      REAL:: xslw1, ygra1, zans1, eva_factor
      REAL:: SR, melt_f
      INTEGER:: i, k, k2, n, nn, nstep, k_0, kbot, IT, iexfrq, k_melting
      INTEGER, DIMENSION(5):: ksed1
      INTEGER:: nir, nis, nig, nii, nic, niin
      INTEGER:: idx_tc, idx_t, idx_s, idx_g1, idx_g, idx_r1, idx_r,     &
                idx_i1, idx_i, idx_c, idx, idx_d, idx_n, idx_in

      LOGICAL:: melti, no_micro
      LOGICAL:: debug_flag
      INTEGER:: nu_c

!+---+

      bfall = 3*b_coeff - 1
      debug_flag = .false.
!     if (ii.eq.901 .and. jj.eq.379) debug_flag = .true.

      no_micro = .true.
      dtsave = dt
      odt = 1./dt
      odts = 1./dtsave
      iexfrq = 1

!+---+-----------------------------------------------------------------+
!.. Source/sink terms.  First 2 chars: "pr" represents source/sink of
!.. mass while "pn" represents source/sink of number.  Next char is one
!.. of "v" for water vapor, "r" for rain, "i" for cloud ice, "w" for
!.. cloud water, "s" for snow, and "g" for graupel.  Next chars
!.. represent processes: "de" for sublimation/deposition, "ev" for
!.. evaporation, "fz" for freezing, "ml" for melting, "au" for
!.. autoconversion, "nu" for ice nucleation, "hm" for Hallet/Mossop
!.. secondary ice production, and "c" for collection followed by the
!.. character for the species being collected.  ALL of these terms are
!.. positive (except for deposition/sublimation terms which can switch
!.. signs based on super/subsaturation) and are treated as negatives
!.. where necessary in the tendency equations.
!+---+-----------------------------------------------------------------+

!..phase38 C: the process-rate zeroing loop moved below the no_micro return (dead for no_micro columns).
#if ( WRF_CHEM == 1 )
    if ( wetscav_on ) then
      do k = kts, kte
         tw_rainprod(islot,k) = 0.
         tw_evapprod(islot,k) = 0.
      enddo
    endif
#endif

!..Bug fix (2016Jun15), prevent use of uninitialized value(s) of snow moments.
      do k = kts, kte
         tw_smo0(islot,k) = 0.
         tw_smo1(islot,k) = 0.
         tw_smo2(islot,k) = 0.
         tw_smob(islot,k) = 0.
         tw_smoc(islot,k) = 0.
         tw_smod(islot,k) = 0.
         tw_smoe(islot,k) = 0.
         tw_smof(islot,k) = 0.
         tw_smog(islot,k) = 0.
         tw_ns(islot,k)   = 0.
         tw_mvd_r(islot,k) = 0.
         tw_mvd_c(islot,k) = 0.
      enddo

!+---+-----------------------------------------------------------------+
!..Put column of data into local arrays.
!+---+-----------------------------------------------------------------+
      do k = kts, kte
         tw_temp(islot,k) = tw_t1d(islot,k)
         tw_qv(islot,k) = MAX(1.E-10, tw_qv1d(islot,k))
         tw_pres(islot,k) = tw_p1d(islot,k)
         tw_rho(islot,k) = 0.622*tw_pres(islot,k)/(R*tw_temp(islot,k)*(tw_qv(islot,k)+0.622))
         if (is_aerosol_aware) then
            if (aer_init_opt .lt. 2) then  ! Constant or climatology (e.g., GOCART)
               tw_nwfa(islot,k) = MAX(11.1E6, MIN(9999.E6, tw_nwfa1d(islot,k)*tw_rho(islot,k)))
               tw_nifa(islot,k) = MAX(naIN1*0.01, MIN(9999.E6, tw_nifa1d(islot,k)*tw_rho(islot,k)))
               if (wif_input_opt .eq. 2) then  ! Considering BC aerosol
                  tw_nbca(islot,k) = MAX(5.55E6, MIN(9999.E6, tw_nbca1d(islot,k)*tw_rho(islot,k)))
               else
                  tw_nbca(islot,k) = 0.0
               endif
            else   ! First guess (e.g., GEOS-5)
               tw_nwfa(islot,k) = MAX(0.0, tw_nwfa1d(islot,k)*tw_rho(islot,k))
               tw_nifa(islot,k) = MAX(0.0, tw_nifa1d(islot,k)*tw_rho(islot,k))
               if (wif_input_opt .eq. 2) then  ! Considering BC aerosol
                  tw_nbca(islot,k) = MAX(0.0, tw_nbca1d(islot,k)*tw_rho(islot,k))
               else
                  tw_nbca(islot,k) = 0.0
               endif
            endif
         else
            tw_nwfa(islot,k) = MAX(11.1E6, MIN(9999.E6, tw_nwfa1d(islot,k)*tw_rho(islot,k)))
            tw_nifa(islot,k) = MAX(naIN1*0.01, MIN(9999.E6, tw_nifa1d(islot,k)*tw_rho(islot,k)))
            tw_nbca(islot,k) = MAX(5.55E6, MIN(9999.E6, tw_nbca1d(islot,k)*tw_rho(islot,k)))
         endif

         if (tw_qc1d(islot,k) .gt. R1) then
            no_micro = .false.
            tw_rc(islot,k) = tw_qc1d(islot,k)*tw_rho(islot,k)
            tw_nc(islot,k) = MAX(2., MIN(tw_nc1d(islot,k)*tw_rho(islot,k), Nt_c_max))
            tw_l_qc(islot,k) = .true.
            nu_c = MIN(15, NINT(1000.E6/tw_nc(islot,k)) + 2)
            lamc = (tw_nc(islot,k)*am_r*ccg(2,nu_c)*ocg1(nu_c)/tw_rc(islot,k))**obmr
            xDc = (bm_r + nu_c + 1.) / lamc
            if (xDc.lt. D0c) then
             lamc = cce(2,nu_c)/D0c
            elseif (xDc.gt. D0r*2.) then
             lamc = cce(2,nu_c)/(D0r*2.)
            endif
            tw_nc(islot,k) = MIN( DBLE(Nt_c_max), ccg(1,nu_c)*ocg2(nu_c)*tw_rc(islot,k)   &
                  / am_r*lamc**bm_r)
            if (.NOT. is_aerosol_aware) tw_nc(islot,k) = Nt_c
         else
            tw_qc1d(islot,k) = 0.0
            tw_nc1d(islot,k) = 0.0
            tw_rc(islot,k) = R1
            tw_nc(islot,k) = 2.
            tw_l_qc(islot,k) = .false.
         endif

         if (tw_qi1d(islot,k) .gt. R1) then
            no_micro = .false.
            tw_ri(islot,k) = tw_qi1d(islot,k)*tw_rho(islot,k)
            tw_ni(islot,k) = MAX(R2, tw_ni1d(islot,k)*tw_rho(islot,k))
            if (tw_ni(islot,k).le. R2) then
               lami = cie(2)/5.E-6
               tw_ni(islot,k) = MIN(999.D3, cig(1)*oig2*tw_ri(islot,k)/am_i*lami**bm_i)
            endif
            tw_l_qi(islot,k) = .true.
            lami = (am_i*cig(2)*oig1*tw_ni(islot,k)/tw_ri(islot,k))**obmi
            ilami = 1./lami
            xDi = (bm_i + mu_i + 1.) * ilami
            if (xDi.lt. 5.E-6) then
             lami = cie(2)/5.E-6
             tw_ni(islot,k) = MIN(999.D3, cig(1)*oig2*tw_ri(islot,k)/am_i*lami**bm_i)
            elseif (xDi.gt. 300.E-6) then
             lami = cie(2)/300.E-6
             tw_ni(islot,k) = cig(1)*oig2*tw_ri(islot,k)/am_i*lami**bm_i
            endif
         else
            tw_qi1d(islot,k) = 0.0
            tw_ni1d(islot,k) = 0.0
            tw_ri(islot,k) = R1
            tw_ni(islot,k) = R2
            tw_l_qi(islot,k) = .false.
         endif

         if (tw_qr1d(islot,k) .gt. R1) then
            no_micro = .false.
            tw_rr(islot,k) = tw_qr1d(islot,k)*tw_rho(islot,k)
            tw_nr(islot,k) = MAX(R2, tw_nr1d(islot,k)*tw_rho(islot,k))
            if (tw_nr(islot,k).le. R2) then
               tw_mvd_r(islot,k) = 1.0E-3
               lamr = (3.0 + mu_r + 0.672) / tw_mvd_r(islot,k)
               tw_nr(islot,k) = crg(2)*org3*tw_rr(islot,k)*lamr**bm_r / am_r
            endif
            tw_l_qr(islot,k) = .true.
            lamr = (am_r*crg(3)*org2*tw_nr(islot,k)/tw_rr(islot,k))**obmr
            tw_mvd_r(islot,k) = (3.0 + mu_r + 0.672) / lamr
            if (tw_mvd_r(islot,k) .gt. 2.5E-3) then
               tw_mvd_r(islot,k) = 2.5E-3
               lamr = (3.0 + mu_r + 0.672) / tw_mvd_r(islot,k)
               tw_nr(islot,k) = crg(2)*org3*tw_rr(islot,k)*lamr**bm_r / am_r
            elseif (tw_mvd_r(islot,k) .lt. D0r*0.75) then
               tw_mvd_r(islot,k) = D0r*0.75
               lamr = (3.0 + mu_r + 0.672) / tw_mvd_r(islot,k)
               tw_nr(islot,k) = crg(2)*org3*tw_rr(islot,k)*lamr**bm_r / am_r
            endif
         else
            tw_qr1d(islot,k) = 0.0
            tw_nr1d(islot,k) = 0.0
            tw_rr(islot,k) = R1
            tw_nr(islot,k) = R2
            tw_l_qr(islot,k) = .false.
         endif
         if (tw_qs1d(islot,k) .gt. R1) then
            no_micro = .false.
            tw_rs(islot,k) = tw_qs1d(islot,k)*tw_rho(islot,k)
            tw_l_qs(islot,k) = .true.
         else
            tw_qs1d(islot,k) = 0.0
            tw_rs(islot,k) = R1
            tw_l_qs(islot,k) = .false.
         endif
         if (tw_qg1d(islot,k) .gt. R1) then
            no_micro = .false.
            tw_l_qg(islot,k) = .true.
            tw_rg(islot,k) = tw_qg1d(islot,k)*tw_rho(islot,k)
            tw_ng(islot,k) = MAX(R2, tw_ng1d(islot,k)*tw_rho(islot,k))
            tw_rb(islot,k) = MAX(tw_qg1d(islot,k)/rho_g(NRHG), tw_qb1d(islot,k))
            tw_rb(islot,k) = MIN(tw_qg1d(islot,k)/rho_g(1), tw_rb(islot,k))
            tw_qb1d(islot,k) = tw_rb(islot,k)
            tw_idx_bg(islot,k) = MAX(1,MIN(NINT(tw_qg1d(islot,k)/tw_rb(islot,k) *0.01)+1,NRHG))
            if (tw_ng(islot,k).le. R2) then
               tw_mvd_g(islot,k) = 1.5E-3
               lamg = (3.0 + mu_g + 0.672) / tw_mvd_g(islot,k)
               tw_ng(islot,k) = cgg(2,1)*ogg3*tw_rg(islot,k)*lamg**bm_g / am_g(tw_idx_bg(islot,k))
            endif
            lamg = (am_g(tw_idx_bg(islot,k))*cgg(3,1)*ogg2*tw_ng(islot,k)/tw_rg(islot,k))**obmg
            tw_mvd_g(islot,k) = (3.0 + mu_g + 0.672) / lamg
            if (tw_mvd_g(islot,k) .gt. 25.4E-3) then
               tw_mvd_g(islot,k) = 25.4E-3
               lamg = (3.0 + mu_g + 0.672) / tw_mvd_g(islot,k)
               tw_ng(islot,k) = cgg(2,1)*ogg3*tw_rg(islot,k)*lamg**bm_g / am_g(tw_idx_bg(islot,k))
            elseif (tw_mvd_g(islot,k) .lt. D0r) then
               tw_mvd_g(islot,k) = D0r
               lamg = (3.0 + mu_g + 0.672) / tw_mvd_g(islot,k)
               tw_ng(islot,k) = cgg(2,1)*ogg3*tw_rg(islot,k)*lamg**bm_g / am_g(tw_idx_bg(islot,k))
            endif
         else
            tw_qg1d(islot,k) = 0.0
            tw_ng1d(islot,k) = 0.0
            tw_qb1d(islot,k) = 0.0
            tw_idx_bg(islot,k) = idx_bg1
            tw_rg(islot,k) = R1
            tw_ng(islot,k) = R2
            tw_rb(islot,k) = R1/tw_rho(islot,k)/rho_g(NRHG)
            tw_l_qg(islot,k) = .false.
         endif
         if (.not. is_hail_aware) tw_idx_bg(islot,k) = idx_bg1
      enddo

!+---+-----------------------------------------------------------------+
!     if (debug_flag) then
!      write(mp_debug,*) 'DEBUG-VERBOSE at (i,j) ', ii, ', ', jj
!      CALL wrf_debug(550, mp_debug)
!      do k = kts, kte
!         write(mp_debug, '(a,i3,f8.2,1x,f7.2,1x, 13(1x,e13.6))')        &
!     &              'VERBOSE: ', k, pres(k)*0.01, temp(k)-273.15, qv(k), rc(k), rr(k), ri(k), rs(k), rg(k), nc(k), nr(k), ni(k), ng(k), rb(k), nwfa(k), nifa(k)
!        CALL wrf_debug(550, mp_debug)
!      enddo
!     endif
!+---+-----------------------------------------------------------------+

!+---+-----------------------------------------------------------------+
!..Derive various thermodynamic variables frequently used.
!.. Saturation vapor pressure (mixing ratio) over liquid/ice comes from
!.. Flatau et al. 1992; enthalpy (latent heat) of vaporization from
!.. Bohren & Albrecht 1998; others from Pruppacher & Klett 1978.
!+---+-----------------------------------------------------------------+
      k_melting = 0
      do k = kts, kte
         tempc = tw_temp(islot,k) - 273.15
         tw_rhof(islot,k) = SQRT(RHO_NOT/tw_rho(islot,k))
         tw_rhof2(islot,k) = SQRT(tw_rhof(islot,k))
         tw_qvs(islot,k) = rslf(tw_pres(islot,k), tw_temp(islot,k))
         tw_delqvs(islot,k) = MAX(0.0, rslf(tw_pres(islot,k), 273.15)-tw_qv(islot,k))
         if (tempc .le. 0.0) then
          tw_qvsi(islot,k) = rsif(tw_pres(islot,k), tw_temp(islot,k))
         else
          tw_qvsi(islot,k) = tw_qvs(islot,k)
          k_melting = MAX(k, k_melting)
         endif
         tw_satw(islot,k) = tw_qv(islot,k)/tw_qvs(islot,k)
         tw_sati(islot,k) = tw_qv(islot,k)/tw_qvsi(islot,k)
         tw_ssatw(islot,k) = tw_satw(islot,k) - 1.
         tw_ssati(islot,k) = tw_sati(islot,k) - 1.
         if (abs(tw_ssatw(islot,k)).lt. eps) tw_ssatw(islot,k) = 0.0
         if (abs(tw_ssati(islot,k)).lt. eps) tw_ssati(islot,k) = 0.0
         if (no_micro .and. tw_ssati(islot,k).gt. 0.0) no_micro = .false.
         tw_diffu(islot,k) = 2.11E-5*(tw_temp(islot,k)/273.15)**1.94 * (101325./tw_pres(islot,k))
         if (tempc .ge. 0.0) then
            tw_visco(islot,k) = (1.718+0.0049*tempc)*1.0E-5
         else
            tw_visco(islot,k) = (1.718+0.0049*tempc-1.2E-5*tempc*tempc)*1.0E-5
         endif
         tw_ocp(islot,k) = 1./(Cp*(1.+0.887*tw_qv(islot,k)))
         tw_vsc2(islot,k) = SQRT(tw_rho(islot,k)/tw_visco(islot,k))
         tw_lvap(islot,k) = lvap0 + (2106.0 - 4218.0)*tempc
         tw_tcond(islot,k) = (5.69 + 0.0168*tempc)*1.0E-5 * 418.936
         tw_twet(islot,k) = tw_temp(islot,k)
      enddo

!..phase38 C: no_micro is final here; the early return moved ahead of the wet-bulb refinement
!.. (compT_fr_The Newton solver) and of the rate zeroing, whose results only cloudy columns read.
      if (no_micro) return

      do k = kts, kte
         tw_tten(islot,k) = 0.
         tw_qvten(islot,k) = 0.
         tw_qcten(islot,k) = 0.
         tw_qiten(islot,k) = 0.
         tw_qrten(islot,k) = 0.
         tw_qsten(islot,k) = 0.
         tw_qgten(islot,k) = 0.
         tw_ngten(islot,k) = 0.
         tw_qbten(islot,k) = 0.
         tw_niten(islot,k) = 0.
         tw_nrten(islot,k) = 0.
         tw_ncten(islot,k) = 0.
         tw_nwfaten(islot,k) = 0.
         tw_nifaten(islot,k) = 0.
         tw_nbcaten(islot,k) = 0.

         tw_prw_vcd(islot,k) = 0.

         tw_pnc_wcd(islot,k) = 0.
         tw_pnc_wau(islot,k) = 0.
         tw_pnc_rcw(islot,k) = 0.
         tw_pnc_scw(islot,k) = 0.
         tw_pnc_gcw(islot,k) = 0.

         tw_prv_rev(islot,k) = 0.
         tw_prr_wau(islot,k) = 0.
         tw_prr_rcw(islot,k) = 0.
         tw_prr_rcs(islot,k) = 0.
         tw_prr_rcg(islot,k) = 0.
         tw_prr_sml(islot,k) = 0.
         tw_prr_gml(islot,k) = 0.
         tw_prr_rci(islot,k) = 0.
         tw_pnr_wau(islot,k) = 0.
         tw_pnr_rcs(islot,k) = 0.
         tw_pnr_rcg(islot,k) = 0.
         tw_pnr_rci(islot,k) = 0.
         tw_pnr_sml(islot,k) = 0.
         tw_pnr_gml(islot,k) = 0.
         tw_pnr_rev(islot,k) = 0.
         tw_pnr_rcr(islot,k) = 0.
         tw_pnr_rfz(islot,k) = 0.

         tw_pri_inu(islot,k) = 0.
         tw_pni_inu(islot,k) = 0.
         tw_pri_ihm(islot,k) = 0.
         tw_pni_ihm(islot,k) = 0.
         tw_pri_wfz(islot,k) = 0.
         tw_pni_wfz(islot,k) = 0.
         tw_pri_rfz(islot,k) = 0.
         tw_pni_rfz(islot,k) = 0.
         tw_pri_ide(islot,k) = 0.
         tw_pni_ide(islot,k) = 0.
         tw_pri_rci(islot,k) = 0.
         tw_pni_rci(islot,k) = 0.
         tw_pni_sci(islot,k) = 0.
         tw_pni_iau(islot,k) = 0.
         tw_pri_iha(islot,k) = 0.
         tw_pni_iha(islot,k) = 0.

         tw_prs_iau(islot,k) = 0.
         tw_prs_sci(islot,k) = 0.
         tw_prs_rcs(islot,k) = 0.
         tw_prs_scw(islot,k) = 0.
         tw_prs_sde(islot,k) = 0.
         tw_prs_ihm(islot,k) = 0.
         tw_prs_ide(islot,k) = 0.

         tw_prg_scw(islot,k) = 0.
         tw_prg_rfz(islot,k) = 0.
         tw_prg_gde(islot,k) = 0.
         tw_prg_gcw(islot,k) = 0.
         tw_prg_rci(islot,k) = 0.
         tw_prg_rcs(islot,k) = 0.
         tw_prg_rcg(islot,k) = 0.
         tw_prg_ihm(islot,k) = 0.
         !   new source/sink terms for 3-moment graupel
         tw_png_scw(islot,k) = 0.
         tw_png_rcs(islot,k) = 0.
         tw_png_rcg(islot,k) = 0.
         tw_png_gde(islot,k) = 0.

         tw_pbg_scw(islot,k) = 0.
         tw_pbg_rfz(islot,k) = 0.
         tw_pbg_gcw(islot,k) = 0.
         tw_pbg_rci(islot,k) = 0.
         tw_pbg_rcs(islot,k) = 0.
         tw_pbg_rcg(islot,k) = 0.
         tw_pbg_sml(islot,k) = 0.
         tw_pbg_gml(islot,k) = 0.

         tw_pna_rca(islot,k) = 0.
         tw_pna_sca(islot,k) = 0.
         tw_pna_gca(islot,k) = 0.

         tw_pnd_rcd(islot,k) = 0.
         tw_pnd_scd(islot,k) = 0.
         tw_pnd_gcd(islot,k) = 0.

         tw_pnb_rcb(islot,k) = 0.
         tw_pnb_scb(islot,k) = 0.
         tw_pnb_gcb(islot,k) = 0.
      enddo

      if (k_melting .gt. 0) then
         do k = kts, k_melting
            if (tw_satw(islot,k) .lt. 0.999) then
               dew_t = MIN(tw_temp(islot,k)-0.001, t_dew(tw_pres(islot,k), tw_qv(islot,k))) 
               Tlcl = t_lcl(tw_temp(islot,k), dew_t)
               The = theta_e(tw_pres(islot,k), tw_temp(islot,k), tw_qv(islot,k), Tlcl)
               tw_twet(islot,k) = MIN(tw_temp(islot,k), compT_fr_The(The, tw_pres(islot,k)))
            endif
      enddo
      endif

!+---+-----------------------------------------------------------------+
!..If no existing hydrometeor species and no chance to initiate ice or
!.. condense cloud water, just exit quickly!
!+---+-----------------------------------------------------------------+

!..phase38 C: early return moved above (before the wet-bulb refinement).

!+---+-----------------------------------------------------------------+
!..Calculate y-intercept, slope, and useful moments for snow.
!+---+-----------------------------------------------------------------+
      if (.not. iiwarm) then
      do k = kts, kte
         if (.not. tw_l_qs(islot,k)) CYCLE
         tc0 = MIN(-0.1, tw_temp(islot,k)-273.15)
         tw_smob(islot,k) = tw_rs(islot,k)*oams

!..All other moments based on reference, 2nd moment.  If bm_s.ne.2,
!.. then we must compute actual 2nd moment and use as reference.
         if (bm_s.gt.(2.0-1.e-3) .and. bm_s.lt.(2.0+1.e-3)) then
            tw_smo2(islot,k) = tw_smob(islot,k)
         else
            loga_ = sa(1) + sa(2)*tc0 + sa(3)*bm_s &
               + sa(4)*tc0*bm_s + sa(5)*tc0*tc0 &
               + sa(6)*bm_s*bm_s + sa(7)*tc0*tc0*bm_s &
               + sa(8)*tc0*bm_s*bm_s + sa(9)*tc0*tc0*tc0 &
               + sa(10)*bm_s*bm_s*bm_s
            a_ = 10.0**loga_
            b_ = sb(1) + sb(2)*tc0 + sb(3)*bm_s &
               + sb(4)*tc0*bm_s + sb(5)*tc0*tc0 &
               + sb(6)*bm_s*bm_s + sb(7)*tc0*tc0*bm_s &
               + sb(8)*tc0*bm_s*bm_s + sb(9)*tc0*tc0*tc0 &
               + sb(10)*bm_s*bm_s*bm_s
            tw_smo2(islot,k) = (tw_smob(islot,k)/a_)**(1./b_)
         endif

!..Calculate 0th moment.  Represents snow number concentration.
         loga_ = sa(1) + sa(2)*tc0 + sa(5)*tc0*tc0 + sa(9)*tc0*tc0*tc0
         a_ = 10.0**loga_
         b_ = sb(1) + sb(2)*tc0 + sb(5)*tc0*tc0 + sb(9)*tc0*tc0*tc0
         tw_smo0(islot,k) = a_ * tw_smo2(islot,k)**b_

!..Calculate 1st moment.  Useful for depositional growth and melting.
         loga_ = sa(1) + sa(2)*tc0 + sa(3) &
               + sa(4)*tc0 + sa(5)*tc0*tc0 &
               + sa(6) + sa(7)*tc0*tc0 &
               + sa(8)*tc0 + sa(9)*tc0*tc0*tc0 &
               + sa(10)
         a_ = 10.0**loga_
         b_ = sb(1)+ sb(2)*tc0 + sb(3) + sb(4)*tc0 &
              + sb(5)*tc0*tc0 + sb(6) &
              + sb(7)*tc0*tc0 + sb(8)*tc0 &
              + sb(9)*tc0*tc0*tc0 + sb(10)
         tw_smo1(islot,k) = a_ * tw_smo2(islot,k)**b_

!..Calculate bm_s+1 (th) moment.  Useful for diameter calcs.
         loga_ = sa(1) + sa(2)*tc0 + sa(3)*cse(1) &
               + sa(4)*tc0*cse(1) + sa(5)*tc0*tc0 &
               + sa(6)*cse(1)*cse(1) + sa(7)*tc0*tc0*cse(1) &
               + sa(8)*tc0*cse(1)*cse(1) + sa(9)*tc0*tc0*tc0 &
               + sa(10)*cse(1)*cse(1)*cse(1)
         a_ = 10.0**loga_
         b_ = sb(1)+ sb(2)*tc0 + sb(3)*cse(1) + sb(4)*tc0*cse(1) &
              + sb(5)*tc0*tc0 + sb(6)*cse(1)*cse(1) &
              + sb(7)*tc0*tc0*cse(1) + sb(8)*tc0*cse(1)*cse(1) &
              + sb(9)*tc0*tc0*tc0 + sb(10)*cse(1)*cse(1)*cse(1)
         tw_smoc(islot,k) = a_ * tw_smo2(islot,k)**b_

!..Calculate snow number concentration (explicit integral, not smo0)
         M0 = tw_smob(islot,k)/tw_smoc(islot,k)
         Mrat = tw_smob(islot,k)*M0*M0*M0
         slam1 = M0 * Lam0
         slam2 = M0 * Lam1
         tw_ns(islot,k) = Mrat*Kap0/slam1                                        &
                 + Mrat*Kap1*M0**mu_s*csg(15)/slam2**cse(15)

!..Calculate bv_s+2 (th) moment.  Useful for riming.
         loga_ = sa(1) + sa(2)*tc0 + sa(3)*cse(13) &
               + sa(4)*tc0*cse(13) + sa(5)*tc0*tc0 &
               + sa(6)*cse(13)*cse(13) + sa(7)*tc0*tc0*cse(13) &
               + sa(8)*tc0*cse(13)*cse(13) + sa(9)*tc0*tc0*tc0 &
               + sa(10)*cse(13)*cse(13)*cse(13)
         a_ = 10.0**loga_
         b_ = sb(1)+ sb(2)*tc0 + sb(3)*cse(13) + sb(4)*tc0*cse(13) &
              + sb(5)*tc0*tc0 + sb(6)*cse(13)*cse(13) &
              + sb(7)*tc0*tc0*cse(13) + sb(8)*tc0*cse(13)*cse(13) &
              + sb(9)*tc0*tc0*tc0 + sb(10)*cse(13)*cse(13)*cse(13)
         tw_smoe(islot,k) = a_ * tw_smo2(islot,k)**b_

!..Calculate 1+(bv_s+1)/2 (th) moment.  Useful for depositional growth.
         loga_ = sa(1) + sa(2)*tc0 + sa(3)*cse(16) &
               + sa(4)*tc0*cse(16) + sa(5)*tc0*tc0 &
               + sa(6)*cse(16)*cse(16) + sa(7)*tc0*tc0*cse(16) &
               + sa(8)*tc0*cse(16)*cse(16) + sa(9)*tc0*tc0*tc0 &
               + sa(10)*cse(16)*cse(16)*cse(16)
         a_ = 10.0**loga_
         b_ = sb(1)+ sb(2)*tc0 + sb(3)*cse(16) + sb(4)*tc0*cse(16) &
              + sb(5)*tc0*tc0 + sb(6)*cse(16)*cse(16) &
              + sb(7)*tc0*tc0*cse(16) + sb(8)*tc0*cse(16)*cse(16) &
              + sb(9)*tc0*tc0*tc0 + sb(10)*cse(16)*cse(16)*cse(16)
         tw_smof(islot,k) = a_ * tw_smo2(islot,k)**b_

!..Calculate bm_s + bv_s+2 (th) moment.  Useful for riming into graupel.
         loga_ = sa(1) + sa(2)*tc0 + sa(3)*cse(17) &
               + sa(4)*tc0*cse(17) + sa(5)*tc0*tc0 &
               + sa(6)*cse(17)*cse(17) + sa(7)*tc0*tc0*cse(17) &
               + sa(8)*tc0*cse(17)*cse(17) + sa(9)*tc0*tc0*tc0 &
               + sa(10)*cse(17)*cse(17)*cse(17)
         a_ = 10.0**loga_
         b_ = sb(1)+ sb(2)*tc0 + sb(3)*cse(17) + sb(4)*tc0*cse(17) &
              + sb(5)*tc0*tc0 + sb(6)*cse(17)*cse(17) &
              + sb(7)*tc0*tc0*cse(17) + sb(8)*tc0*cse(17)*cse(17) &
              + sb(9)*tc0*tc0*tc0 + sb(10)*cse(17)*cse(17)*cse(17)
         tw_smog(islot,k) = a_ * tw_smo2(islot,k)**b_

      enddo

!+---+-----------------------------------------------------------------+
!..Calculate y-intercept, slope values for graupel.
!+---+-----------------------------------------------------------------+

      do k = kte, kts, -1
         lamg = (am_g(tw_idx_bg(islot,k))*cgg(3,1)*ogg2*tw_ng(islot,k)/tw_rg(islot,k))**obmg
         tw_ilamg(islot,k) = 1./lamg
         tw_n0_g(islot,k) = tw_ng(islot,k)*ogg2*lamg**cge(2,1)
      enddo

      endif

!+---+-----------------------------------------------------------------+
!..Calculate y-intercept, slope values for rain.
!+---+-----------------------------------------------------------------+
      do k = kte, kts, -1
         lamr = (am_r*crg(3)*org2*tw_nr(islot,k)/tw_rr(islot,k))**obmr
         tw_ilamr(islot,k) = 1./lamr
         tw_mvd_r(islot,k) = (3.0 + mu_r + 0.672) / lamr
         tw_n0_r(islot,k) = tw_nr(islot,k)*org2*lamr**cre(2)
      enddo

!+---+-----------------------------------------------------------------+
!..Compute warm-rain process terms (except evap done later).
!+---+-----------------------------------------------------------------+

      do k = kts, kte

!..Rain self-collection follows Seifert, 1994 and drop break-up
!.. follows Verlinde and Cotton, 1993.                                        RAIN2M
         if (tw_l_qr(islot,k) .and. tw_mvd_r(islot,k).gt. D0r) then
!-GT      Ef_rr = 1.0
!-GT      if (mvd_r(k) .gt. 1500.0E-6) then
             Ef_rr = 1.0 - EXP(2300.0*(tw_mvd_r(islot,k)-1950.0E-6))
!-GT      endif
          tw_pnr_rcr(islot,k) = Ef_rr * 2.0*tw_nr(islot,k)*tw_rr(islot,k)
         endif

         tw_mvd_c(islot,k) = D0c
         if (tw_l_qc(islot,k)) then
          nu_c = MIN(15, NINT(1000.E6/tw_nc(islot,k)) + 2)
          xDc = MAX(D0c*1.E6, ((tw_rc(islot,k)/(am_r*tw_nc(islot,k)))**obmr) * 1.E6)
          lamc = (tw_nc(islot,k)*am_r* ccg(2,nu_c) * ocg1(nu_c) / tw_rc(islot,k))**obmr
          tw_mvd_c(islot,k) = (3.0+nu_c+0.672) / lamc
          tw_mvd_c(islot,k) = MAX(D0c, MIN(tw_mvd_c(islot,k), D0r))
         endif

!..Autoconversion follows Berry & Reinhardt (1974) with characteristic
!.. diameters correctly computed from gamma distrib of cloud droplets.
         if (tw_rc(islot,k).gt. 0.01e-3) then
          Dc_g = ((ccg(3,nu_c)*ocg2(nu_c))**obmr / lamc) * 1.E6
          Dc_b = (xDc*xDc*xDc*Dc_g*Dc_g*Dc_g - xDc*xDc*xDc*xDc*xDc*xDc) &
                 **(1./6.)
          zeta1 = 0.5*((6.25E-6*xDc*Dc_b*Dc_b*Dc_b - 0.4) &
                     + abs(6.25E-6*xDc*Dc_b*Dc_b*Dc_b - 0.4))
          zeta = 0.027*tw_rc(islot,k)*zeta1
          taud = 0.5*((0.5*Dc_b - 7.5) + abs(0.5*Dc_b - 7.5)) + R1
          tau  = 3.72/(tw_rc(islot,k)*taud)
          tw_prr_wau(islot,k) = zeta/tau
          tw_prr_wau(islot,k) = MIN(DBLE(tw_rc(islot,k)*odts), tw_prr_wau(islot,k))
          tw_pnr_wau(islot,k) = tw_prr_wau(islot,k) / (am_r*nu_c*10.*D0r*D0r*D0r)             ! RAIN2M
          tw_pnc_wau(islot,k) = MIN(DBLE(tw_nc(islot,k)*odts), tw_prr_wau(islot,k)                 &
                     / (am_r*tw_mvd_c(islot,k)*tw_mvd_c(islot,k)*tw_mvd_c(islot,k)))                   ! Qc2M
         endif

!..Rain collecting cloud water.  In CE, assume Dc<<Dr and vtc=~0.
         if (tw_l_qr(islot,k) .and. tw_mvd_r(islot,k).gt. D0r .and. tw_mvd_c(islot,k).gt. D0c) then
          lamr = 1./tw_ilamr(islot,k)
          idx = 1 + INT(nbr*DLOG(tw_mvd_r(islot,k)/Dr(1))/DLOG(Dr(nbr)/Dr(1)))
          idx = MIN(idx, nbr)
          Ef_rw = t_Efrw(idx, INT(tw_mvd_c(islot,k)*1.E6))
          tw_prr_rcw(islot,k) = tw_rhof(islot,k)*t1_qr_qc*Ef_rw*tw_rc(islot,k)*tw_n0_r(islot,k) &
                         *((lamr+fv_r)**(-cre(9)))
          tw_prr_rcw(islot,k) = MIN(DBLE(tw_rc(islot,k)*odts), tw_prr_rcw(islot,k))
          tw_pnc_rcw(islot,k) = tw_rhof(islot,k)*t1_qr_qc*Ef_rw*tw_nc(islot,k)*tw_n0_r(islot,k)             &
                         *((lamr+fv_r)**(-cre(9)))                          ! Qc2M
          tw_pnc_rcw(islot,k) = MIN(DBLE(tw_nc(islot,k)*odts), tw_pnc_rcw(islot,k))
         endif

!..Rain collecting aerosols, wet scavenging.
         if (tw_l_qr(islot,k) .and. tw_mvd_r(islot,k).gt. D0r) then
          Ef_ra = Eff_aero(tw_mvd_r(islot,k),0.04E-6,tw_visco(islot,k),tw_rho(islot,k),tw_temp(islot,k),1)
          lamr = 1./tw_ilamr(islot,k)
          tw_pna_rca(islot,k) = tw_rhof(islot,k)*t1_qr_qc*Ef_ra*tw_nwfa(islot,k)*tw_n0_r(islot,k)           &
                         *((lamr+fv_r)**(-cre(9)))
          tw_pna_rca(islot,k) = MIN(DBLE(tw_nwfa(islot,k)*odts), tw_pna_rca(islot,k))

          Ef_ra = Eff_aero(tw_mvd_r(islot,k),0.8E-6,tw_visco(islot,k),tw_rho(islot,k),tw_temp(islot,k),1)
          tw_pnd_rcd(islot,k) = tw_rhof(islot,k)*t1_qr_qc*Ef_ra*tw_nifa(islot,k)*tw_n0_r(islot,k)           &
                         *((lamr+fv_r)**(-cre(9)))
          tw_pnd_rcd(islot,k) = MIN(DBLE(tw_nifa(islot,k)*odts), tw_pnd_rcd(islot,k))

          if (present(wif_input_opt)) then
            if (wif_input_opt .eq. 2) then
              Ef_ra = Eff_aero(tw_mvd_r(islot,k),0.0236E-6, &
                                 tw_visco(islot,k),tw_rho(islot,k),tw_temp(islot,k),1)
              tw_pnb_rcb(islot,k) = tw_rhof(islot,k)*t1_qr_qc*Ef_ra*tw_nbca(islot,k)*tw_n0_r(islot,k)       &
                             *((lamr+fv_r)**(-cre(9)))
              tw_pnb_rcb(islot,k) = MIN(DBLE(tw_nbca(islot,k)*odts), tw_pnb_rcb(islot,k))
            endif
          endif
         endif

      enddo

!+---+-----------------------------------------------------------------+
!..Compute all frozen hydrometeor species' process terms.
!+---+-----------------------------------------------------------------+
      if (.not. iiwarm) then
      !..vts_boost is the factor applied to snow terminal
      !..fallspeed due to riming of snow
      do k = kts, kte
         tw_vts_boost(islot,k) = 1.0
         orho = 1./tw_rho(islot,k)

         if (tw_l_qs(islot,k)) then
            xDs = tw_smoc(islot,k) / tw_smob(islot,k)
            rho_s = MAX(rho_g(1), MIN(0.13/xDs, rho_i-100.))
         else
            xDs = 0.
            rho_s = 100.
         endif

!..Temperature lookup table indexes.
         tempc = tw_temp(islot,k) - 273.15
         idx_tc = MAX(1, MIN(NINT(-tempc), 45) )
         idx_t = INT( (tempc-2.5)/5. ) - 1
         idx_t = MAX(1, -idx_t)
         idx_t = MIN(idx_t, ntb_t)
         IT = MAX(1, MIN(NINT(-tempc), 31) )

!..Cloud water lookup table index.
         if (tw_rc(islot,k).gt. r_c(1)) then
          nic = NINT(ALOG10(tw_rc(islot,k)))
          do nn = nic-1, nic+1
             n = nn
             if ( (tw_rc(islot,k)/10.**nn).ge.1.0 .and. &
                  (tw_rc(islot,k)/10.**nn).lt.10.0) goto 141
          enddo
 141      continue
          idx_c = INT(tw_rc(islot,k)/10.**n) + 10*(n-nic2) - (n-nic2)
          idx_c = MAX(1, MIN(idx_c, ntb_c))
         else
          idx_c = 1
         endif

!..Cloud droplet number lookup table index.
         idx_n = NINT(1.0 + FLOAT(nbc) * DLOG(tw_nc(islot,k)/t_Nc(1)) / nic1)
         idx_n = MAX(1, MIN(idx_n, nbc))

!..Cloud ice lookup table indexes.
         if (tw_ri(islot,k).gt. r_i(1)) then
          nii = NINT(ALOG10(tw_ri(islot,k)))
          do nn = nii-1, nii+1
             n = nn
             if ( (tw_ri(islot,k)/10.**nn).ge.1.0 .and. &
                  (tw_ri(islot,k)/10.**nn).lt.10.0) goto 142
          enddo
 142      continue
          idx_i = INT(tw_ri(islot,k)/10.**n) + 10*(n-nii2) - (n-nii2)
          idx_i = MAX(1, MIN(idx_i, ntb_i))
         else
          idx_i = 1
         endif

         if (tw_ni(islot,k).gt. Nt_i(1)) then
          nii = NINT(ALOG10(tw_ni(islot,k)))
          do nn = nii-1, nii+1
             n = nn
             if ( (tw_ni(islot,k)/10.**nn).ge.1.0 .and. &
                  (tw_ni(islot,k)/10.**nn).lt.10.0) goto 143
          enddo
 143      continue
          idx_i1 = INT(tw_ni(islot,k)/10.**n) + 10*(n-nii3) - (n-nii3)
          idx_i1 = MAX(1, MIN(idx_i1, ntb_i1))
         else
          idx_i1 = 1
         endif

!..Rain lookup table indexes.
         if (tw_rr(islot,k).gt. r_r(1)) then
          nir = NINT(ALOG10(tw_rr(islot,k)))
          do nn = nir-1, nir+1
             n = nn
             if ( (tw_rr(islot,k)/10.**nn).ge.1.0 .and. &
                  (tw_rr(islot,k)/10.**nn).lt.10.0) goto 144
          enddo
 144      continue
          idx_r = INT(tw_rr(islot,k)/10.**n) + 10*(n-nir2) - (n-nir2)
          idx_r = MAX(1, MIN(idx_r, ntb_r))

          lamr = 1./tw_ilamr(islot,k)
          lam_exp = lamr * (crg(3)*org2*org1)**bm_r
          N0_exp = org1*tw_rr(islot,k)/am_r * lam_exp**cre(1)
          nir = NINT(DLOG10(N0_exp))
          do nn = nir-1, nir+1
             n = nn
             if ( (N0_exp/10.**nn).ge.1.0 .and. &
                  (N0_exp/10.**nn).lt.10.0) goto 145
          enddo
 145      continue
          idx_r1 = INT(N0_exp/10.**n) + 10*(n-nir3) - (n-nir3)
          idx_r1 = MAX(1, MIN(idx_r1, ntb_r1))
         else
          idx_r = 1
          idx_r1 = ntb_r1
         endif

!..Snow lookup table index.
         if (tw_rs(islot,k).gt. r_s(1)) then
          nis = NINT(ALOG10(tw_rs(islot,k)))
          do nn = nis-1, nis+1
             n = nn
             if ( (tw_rs(islot,k)/10.**nn).ge.1.0 .and. &
                  (tw_rs(islot,k)/10.**nn).lt.10.0) goto 146
          enddo
 146      continue
          idx_s = INT(tw_rs(islot,k)/10.**n) + 10*(n-nis2) - (n-nis2)
          idx_s = MAX(1, MIN(idx_s, ntb_s))
         else
          idx_s = 1
         endif

!..Graupel lookup table index.
         if (tw_rg(islot,k).gt. r_g(1)) then
          nig = NINT(ALOG10(tw_rg(islot,k)))
          do nn = nig-1, nig+1
             n = nn
             if ( (tw_rg(islot,k)/10.**nn).ge.1.0 .and. &
                  (tw_rg(islot,k)/10.**nn).lt.10.0) goto 147
          enddo
 147      continue
          idx_g = INT(tw_rg(islot,k)/10.**n) + 10*(n-nig2) - (n-nig2)
          idx_g = MAX(1, MIN(idx_g, ntb_g))

          lamg = 1./tw_ilamg(islot,k)
          lam_exp = lamg * (cgg(3,1)*ogg2*ogg1)**bm_g
          N0_exp = ogg1*tw_rg(islot,k)/am_g(tw_idx_bg(islot,k)) * lam_exp**cge(1,1)
          nig = NINT(DLOG10(N0_exp))
          do nn = nig-1, nig+1
             n = nn
             if ( (N0_exp/10.**nn).ge.1.0 .and. &
                  (N0_exp/10.**nn).lt.10.0) goto 148
          enddo
 148      continue
          idx_g1 = INT(N0_exp/10.**n) + 10*(n-nig3) - (n-nig3)
          idx_g1 = MAX(1, MIN(idx_g1, ntb_g1))
         else
          idx_g = 1
          idx_g1 = ntb_g1
         endif

!..Deposition/sublimation prefactor (from Srivastava & Coen 1992).
         otemp = 1./tw_temp(islot,k)
         rvs = tw_rho(islot,k)*tw_qvsi(islot,k)
         rvs_p = rvs*otemp*(lsub*otemp*oRv - 1.)
         rvs_pp = rvs * ( otemp*(lsub*otemp*oRv - 1.) &
                         *otemp*(lsub*otemp*oRv - 1.) &
                         + (-2.*lsub*otemp*otemp*otemp*oRv) &
                         + otemp*otemp)
         gamsc = lsub*tw_diffu(islot,k)/tw_tcond(islot,k) * rvs_p
         alphsc = 0.5*(gamsc/(1.+gamsc))*(gamsc/(1.+gamsc)) &
                    * rvs_pp/rvs_p * rvs/rvs_p
         alphsc = MAX(1.E-9, alphsc)
         xsat = tw_ssati(islot,k)
         if (abs(xsat).lt. 1.E-9) xsat=0.
         t1_subl = 4.*PI*( 1.0 - alphsc*xsat &
                + 2.*alphsc*alphsc*xsat*xsat &
                - 5.*alphsc*alphsc*alphsc*xsat*xsat*xsat ) &
                / (1.+gamsc)

!..Snow collecting cloud water.  In CE, assume Dc<<Ds and vtc=~0.
         if (tw_l_qc(islot,k) .and. tw_mvd_c(islot,k).gt. D0c) then
          if (xDs .gt. D0s) then
           idx = 1 + INT(nbs*DLOG(xDs/Ds(1))/DLOG(Ds(nbs)/Ds(1)))
           idx = MIN(idx, nbs)
           Ef_sw = t_Efsw(idx, INT(tw_mvd_c(islot,k)*1.E6))
           tw_prs_scw(islot,k) = tw_rhof(islot,k)*t1_qs_qc*Ef_sw*tw_rc(islot,k)*tw_smoe(islot,k)
           tw_prs_scw(islot,k) = MIN(DBLE(tw_rc(islot,k)*odts), tw_prs_scw(islot,k))
           tw_pnc_scw(islot,k) = tw_rhof(islot,k)*t1_qs_qc*Ef_sw*tw_nc(islot,k)*tw_smoe(islot,k)                ! Qc2M
           tw_pnc_scw(islot,k) = MIN(DBLE(tw_nc(islot,k)*odts), tw_pnc_scw(islot,k))
          endif

!..Graupel collecting cloud water.  In CE, assume Dc<<Dg and vtc=~0.
          if (tw_rg(islot,k).ge. r_g(1) .and. tw_mvd_c(islot,k).gt. D0c) then
           xDg = (bm_g + mu_g + 1.) * tw_ilamg(islot,k)
           vtg = tw_rhof(islot,k)*av_g(tw_idx_bg(islot,k))*cgg(6,tw_idx_bg(islot,k))*ogg3 * tw_ilamg(islot,k)**bv_g(tw_idx_bg(islot,k))
           stoke_g = tw_mvd_c(islot,k)*tw_mvd_c(islot,k)*vtg*rho_w/(9.*tw_visco(islot,k)*xDg)
!..Rime density formula of Cober and List (1993) also used by Milbrandt and Morrison (2014).
           const_Ri = -1.*(tw_mvd_c(islot,k)*0.5E6)*vtg/MIN(-0.1,tempc)
           const_Ri = MAX(0.1, MIN(const_Ri, 10.))
           rime_dens = (0.051 + 0.114*const_Ri - 0.0055*const_Ri*const_Ri)*1000.
            if (stoke_g.ge.0.4 .and. stoke_g.le.10.) then
             Ef_gw = 0.55*ALOG10(2.51*stoke_g)
            elseif (stoke_g.lt.0.4) then
             Ef_gw = 0.0
            elseif (stoke_g.gt.10) then
             Ef_gw = 0.77
            endif
!!! Not sure what to do here - hail increases size rapidly here below melting level.
            if (tw_twet(islot,k).gt.T_0) Ef_gw = Ef_gw*0.1
            t1_qg_qc = PI*.25*av_g(tw_idx_bg(islot,k)) * cgg(9,tw_idx_bg(islot,k))
            tw_prg_gcw(islot,k) = tw_rhof(islot,k)*t1_qg_qc*Ef_gw*tw_rc(islot,k)*tw_n0_g(islot,k) &
                          *tw_ilamg(islot,k)**cge(9,tw_idx_bg(islot,k))
            tw_pnc_gcw(islot,k) = tw_rhof(islot,k)*t1_qg_qc*Ef_gw*tw_nc(islot,k)*tw_n0_g(islot,k)           &
                          *tw_ilamg(islot,k)**cge(9,tw_idx_bg(islot,k))                    ! Qc2M
            tw_pnc_gcw(islot,k) = MIN(DBLE(tw_nc(islot,k)*odts), tw_pnc_gcw(islot,k))
            if (tw_twet(islot,k).lt.T_0) tw_pbg_gcw(islot,k) = tw_prg_gcw(islot,k)/rime_dens
          endif
         endif

!..Snow and graupel collecting aerosols, wet scavenging.
         if (tw_rs(islot,k) .gt. r_s(1)) then
          Ef_sa = Eff_aero(xDs,0.04E-6,tw_visco(islot,k),tw_rho(islot,k),tw_temp(islot,k),2)
          tw_pna_sca(islot,k) = tw_rhof(islot,k)*t1_qs_qc*Ef_sa*tw_nwfa(islot,k)*tw_smoe(islot,k)
          tw_pna_sca(islot,k) = MIN(DBLE(tw_nwfa(islot,k)*odts), tw_pna_sca(islot,k))

          Ef_sa = Eff_aero(xDs,0.8E-6,tw_visco(islot,k),tw_rho(islot,k),tw_temp(islot,k),2)
          tw_pnd_scd(islot,k) = tw_rhof(islot,k)*t1_qs_qc*Ef_sa*tw_nifa(islot,k)*tw_smoe(islot,k)
          tw_pnd_scd(islot,k) = MIN(DBLE(tw_nifa(islot,k)*odts), tw_pnd_scd(islot,k))

          if (present(wif_input_opt)) then
            if (wif_input_opt .eq. 2) then
              Ef_sa = Eff_aero(xDs,0.0236E-6,tw_visco(islot,k),tw_rho(islot,k),tw_temp(islot,k),2)
              tw_pnb_scb(islot,k) = tw_rhof(islot,k)*t1_qs_qc*Ef_sa*tw_nbca(islot,k)*tw_smoe(islot,k)
              tw_pnb_scb(islot,k) = MIN(DBLE(tw_nbca(islot,k)*odts), tw_pnb_scb(islot,k))
            endif
          endif
         endif
         if (tw_rg(islot,k) .gt. r_g(1)) then
          xDg = (bm_g + mu_g + 1.) * tw_ilamg(islot,k)
          Ef_ga = Eff_aero(xDg,0.04E-6,tw_visco(islot,k),tw_rho(islot,k),tw_temp(islot,k),3)
          t1_qg_qc = PI*.25*av_g(tw_idx_bg(islot,k)) * cgg(9,tw_idx_bg(islot,k))
          tw_pna_gca(islot,k) = tw_rhof(islot,k)*t1_qg_qc*Ef_ga*tw_nwfa(islot,k)*tw_n0_g(islot,k)           &
                        *tw_ilamg(islot,k)**cge(9,tw_idx_bg(islot,k))
          tw_pna_gca(islot,k) = MIN(DBLE(tw_nwfa(islot,k)*odts), tw_pna_gca(islot,k))

          Ef_ga = Eff_aero(xDg,0.8E-6,tw_visco(islot,k),tw_rho(islot,k),tw_temp(islot,k),3)
          tw_pnd_gcd(islot,k) = tw_rhof(islot,k)*t1_qg_qc*Ef_ga*tw_nifa(islot,k)*tw_n0_g(islot,k)           &
                        *tw_ilamg(islot,k)**cge(9,tw_idx_bg(islot,k))
          tw_pnd_gcd(islot,k) = MIN(DBLE(tw_nifa(islot,k)*odts), tw_pnd_gcd(islot,k))

          if (present(wif_input_opt)) then
            if (wif_input_opt .eq. 2) then
              Ef_ga = Eff_aero(xDg,0.0236E-6,tw_visco(islot,k),tw_rho(islot,k),tw_temp(islot,k),3)
              tw_pnb_gcb(islot,k) = tw_rhof(islot,k)*t1_qg_qc*Ef_ga*tw_nbca(islot,k)*tw_n0_g(islot,k)       &
                            *tw_ilamg(islot,k)**cge(9,tw_idx_bg(islot,k))
              tw_pnb_gcb(islot,k) = MIN(DBLE(tw_nbca(islot,k)*odts), tw_pnb_gcb(islot,k))
            endif
          endif
         endif

!..Rain collecting snow.  Cannot assume Wisner (1972) approximation
!.. or Mizuno (1990) approach so we solve the CE explicitly and store
!.. results in lookup table.
         if (tw_rr(islot,k).ge. r_r(1)) then
          if (tw_rs(islot,k).ge. r_s(1)) then
           if (tw_twet(islot,k).lt.T_0) then
            tw_prr_rcs(islot,k) = -(tmr_racs2(idx_s,idx_t,idx_r1,idx_r) &
                           + tcr_sacr2(idx_s,idx_t,idx_r1,idx_r) &
                           + tmr_racs1(idx_s,idx_t,idx_r1,idx_r) &
                           + tcr_sacr1(idx_s,idx_t,idx_r1,idx_r))
            tw_prs_rcs(islot,k) = tmr_racs2(idx_s,idx_t,idx_r1,idx_r) &
                         + tcr_sacr2(idx_s,idx_t,idx_r1,idx_r) &
                         - tcs_racs1(idx_s,idx_t,idx_r1,idx_r) &
                         - tms_sacr1(idx_s,idx_t,idx_r1,idx_r)
            tw_prg_rcs(islot,k) = tmr_racs1(idx_s,idx_t,idx_r1,idx_r) &
                         + tcr_sacr1(idx_s,idx_t,idx_r1,idx_r) &
                         + tcs_racs1(idx_s,idx_t,idx_r1,idx_r) &
                         + tms_sacr1(idx_s,idx_t,idx_r1,idx_r)
            tw_prr_rcs(islot,k) = MAX(DBLE(-tw_rr(islot,k)*odts), tw_prr_rcs(islot,k))
            tw_prs_rcs(islot,k) = MAX(DBLE(-tw_rs(islot,k)*odts), tw_prs_rcs(islot,k))
            tw_prg_rcs(islot,k) = MIN(DBLE((tw_rr(islot,k)+tw_rs(islot,k))*odts), tw_prg_rcs(islot,k))
            tw_pnr_rcs(islot,k) = tnr_racs1(idx_s,idx_t,idx_r1,idx_r)            &   ! RAIN2M
                         + tnr_racs2(idx_s,idx_t,idx_r1,idx_r)          &
                         + tnr_sacr1(idx_s,idx_t,idx_r1,idx_r)          &
                         + tnr_sacr2(idx_s,idx_t,idx_r1,idx_r)
            tw_pnr_rcs(islot,k) = MIN(DBLE(tw_nr(islot,k)*odts), tw_pnr_rcs(islot,k))
            tw_png_rcs(islot,k) = tw_pnr_rcs(islot,k)
!-GT        pbg_rcs(k) = prg_rcs(k)/(0.5*(rho_i+rho_s))
            tw_pbg_rcs(islot,k) = tw_prg_rcs(islot,k)/rho_i
           else
            tw_prs_rcs(islot,k) = -tcs_racs1(idx_s,idx_t,idx_r1,idx_r)           &
                         - tms_sacr1(idx_s,idx_t,idx_r1,idx_r)          &
                         + tmr_racs2(idx_s,idx_t,idx_r1,idx_r)          &
                         + tcr_sacr2(idx_s,idx_t,idx_r1,idx_r)
            tw_prs_rcs(islot,k) = MAX(DBLE(-tw_rs(islot,k)*odts), tw_prs_rcs(islot,k))
            tw_prr_rcs(islot,k) = -tw_prs_rcs(islot,k)
           endif
          endif

!..Rain collecting graupel.  Cannot assume Wisner (1972) approximation
!.. or Mizuno (1990) approach so we solve the CE explicitly and store
!.. results in lookup table.
          if (tw_rg(islot,k).ge. r_g(1)) then
           if (tw_twet(islot,k).lt.T_0) then
            tw_prg_rcg(islot,k) = tmr_racg(idx_g1,idx_g,tw_idx_bg(islot,k),idx_r1,idx_r)  &
                         + tcr_gacr(idx_g1,idx_g,tw_idx_bg(islot,k),idx_r1,idx_r)
            tw_prg_rcg(islot,k) = MIN(DBLE(tw_rr(islot,k)*odts), tw_prg_rcg(islot,k))
            tw_prr_rcg(islot,k) = -tw_prg_rcg(islot,k)
            tw_pnr_rcg(islot,k) = tnr_racg(idx_g1,idx_g,tw_idx_bg(islot,k),idx_r1,idx_r)  &   ! RAIN2M
                         + tnr_gacr(idx_g1,idx_g,tw_idx_bg(islot,k),idx_r1,idx_r)
            tw_pnr_rcg(islot,k) = MIN(DBLE(tw_nr(islot,k)*odts), tw_pnr_rcg(islot,k))
!-GT        pbg_rcg(k) = prg_rcg(k)/(0.5*(rho_i+rho_g(idx_bg(k))))
            tw_pbg_rcg(islot,k) = tw_prg_rcg(islot,k)/rho_i
           else
            tw_prr_rcg(islot,k) = tcg_racg(idx_g1,idx_g,tw_idx_bg(islot,k),idx_r1,idx_r)
            tw_prr_rcg(islot,k) = MIN(DBLE(tw_rg(islot,k)*odts), tw_prr_rcg(islot,k))
            tw_prg_rcg(islot,k) = -tw_prr_rcg(islot,k)
            tw_png_rcg(islot,k) = tnr_racg(idx_g1,idx_g,tw_idx_bg(islot,k),idx_r1,idx_r)
!!!                    + tnr_gacr(idx_g1,idx_g,idx_bg(k),idx_r1,idx_r)
            tw_png_rcg(islot,k) = MIN(DBLE(tw_ng(islot,k)*odts), tw_png_rcg(islot,k))
            tw_pbg_rcg(islot,k) = tw_prg_rcg(islot,k)/rho_g(tw_idx_bg(islot,k))
!..Put in explicit drop break-up due to collisions.
            tw_pnr_rcg(islot,k) = -1.5*tnr_gacr(idx_g1,idx_g,tw_idx_bg(islot,k),idx_r1,idx_r)  ! RAIN2M
           endif
          endif
         endif

!+---+-----------------------------------------------------------------+
!..Next IF block handles only those processes below 0C.
!+---+-----------------------------------------------------------------+

         if (tw_temp(islot,k).lt.T_0) then

          tw_vts_boost(islot,k) = 1.0
          rate_max = (tw_qv(islot,k)-tw_qvsi(islot,k))*tw_rho(islot,k)*odts*0.999

!+---+---------------- BEGIN NEW ICE NUCLEATION -----------------------+
!..Freezing of supercooled water (rain or cloud) is influenced by dust
!.. but still using Bigg 1953 with a temperature adjustment of a few
!.. degrees depending on dust concentration.  A default value by way
!.. of idx_IN is 1.0 per Liter of air is used when dustyIce flag is
!.. false.  Next, a combination of deposition/condensation freezing
!.. using DeMott et al (2010) dust nucleation when water saturated or
!.. Phillips et al (2008) when below water saturation; else, without
!.. dustyIce flag, use the previous Cooper (1986) temperature-dependent
!.. value.  Lastly, allow homogeneous freezing of deliquesced aerosols
!.. following Koop et al. (2001, Nature).
!.. Implemented by T. Eidhammer and G. Thompson 2012Dec18
!+---+-----------------------------------------------------------------+

          if (dustyIce .AND. is_aerosol_aware) then
           xni = iceDeMott(tempc,tw_qvs(islot,k),tw_qvs(islot,k),tw_qvsi(islot,k),tw_rho(islot,k),tw_nifa(islot,k))
          else
           xni = 1.0 *1000.                                               ! Default is 1.0 per Liter
          endif

!..Ice nuclei lookup table index.
          if (xni.gt. Nt_IN(1)) then
           niin = NINT(ALOG10(xni))
           do nn = niin-1, niin+1
              n = nn
              if ( (xni/10.**nn).ge.1.0 .and. &
                   (xni/10.**nn).lt.10.0) goto 149
           enddo
 149       continue
           idx_IN = INT(xni/10.**n) + 10*(n-niin2) - (n-niin2)
           idx_IN = MAX(1, MIN(idx_IN, ntb_IN))
          else
           idx_IN = 1
          endif

!..Freezing of water drops into graupel/cloud ice (Bigg 1953).
          if (tw_rr(islot,k).gt. r_r(1)) then
           tw_prg_rfz(islot,k) = tpg_qrfz(idx_r,idx_r1,idx_tc,idx_IN)*odts
           tw_pri_rfz(islot,k) = tpi_qrfz(idx_r,idx_r1,idx_tc,idx_IN)*odts
           tw_pni_rfz(islot,k) = tni_qrfz(idx_r,idx_r1,idx_tc,idx_IN)*odts
           tw_pnr_rfz(islot,k) = tnr_qrfz(idx_r,idx_r1,idx_tc,idx_IN)*odts          ! RAIN2M
           tw_pnr_rfz(islot,k) = MIN(DBLE(tw_nr(islot,k)*odts), tw_pnr_rfz(islot,k))
          elseif (tw_rr(islot,k).gt. R1 .and. tw_temp(islot,k).lt.HGFR) then
           tw_pri_rfz(islot,k) = tw_rr(islot,k)*odts
           tw_pni_rfz(islot,k) = tw_nr(islot,k)*odts                                         ! RAIN2M
          endif
          tw_pbg_rfz(islot,k) = tw_prg_rfz(islot,k)/rho_i

          if (tw_rc(islot,k).gt. r_c(1)) then
           tw_pri_wfz(islot,k) = tpi_qcfz(idx_c,idx_n,idx_tc,idx_IN)*odts
           tw_pri_wfz(islot,k) = MIN(DBLE(tw_rc(islot,k)*odts), tw_pri_wfz(islot,k))
           tw_pni_wfz(islot,k) = tni_qcfz(idx_c,idx_n,idx_tc,idx_IN)*odts
           tw_pni_wfz(islot,k) = MIN(DBLE(tw_nc(islot,k)*odts), tw_pri_wfz(islot,k)/(2.*xm0i),     &
                                tw_pni_wfz(islot,k))
          elseif (tw_rc(islot,k).gt. R1 .and. tw_temp(islot,k).lt.HGFR) then
           tw_pri_wfz(islot,k) = tw_rc(islot,k)*odts
           tw_pni_wfz(islot,k) = tw_nc(islot,k)*odts
          endif

!..Deposition nucleation of dust/mineral from DeMott et al (2010)
!.. we may need to relax the temperature and ssati constraints.
          if ( (tw_ssati(islot,k).ge. 0.25) .or. (tw_ssatw(islot,k).gt. eps &
                                .and. tw_temp(islot,k).lt.253.15) ) then
           if (dustyIce .AND. is_aerosol_aware) then
            xnc = iceDeMott(tempc,tw_qv(islot,k),tw_qvs(islot,k),tw_qvsi(islot,k),tw_rho(islot,k),tw_nifa(islot,k))
           else
            xnc = MIN(250.E3, TNO*EXP(ATO*(T_0-tw_temp(islot,k))))
           endif
           xni = tw_ni(islot,k) + (tw_pni_rfz(islot,k)+tw_pni_wfz(islot,k))*dtsave
           tw_pni_inu(islot,k) = 0.5*(xnc-xni + abs(xnc-xni))*odts
           tw_pri_inu(islot,k) = MIN(DBLE(rate_max), xm0i*tw_pni_inu(islot,k))
           tw_pni_inu(islot,k) = tw_pri_inu(islot,k)/xm0i
          endif

!..Freezing of aqueous aerosols based on Koop et al (2001, Nature)
          xni = tw_ns(islot,k)+tw_ni(islot,k) + (tw_pni_rfz(islot,k)+tw_pni_wfz(islot,k)+tw_pni_inu(islot,k))*dtsave
          if (is_aerosol_aware .AND. homogIce .AND. (xni.le.999.E3)     &
     &                .AND.(tw_temp(islot,k).lt.238).AND.(tw_ssati(islot,k).ge.0.4) ) then
            xnc = iceKoop(tw_temp(islot,k),tw_qv(islot,k),tw_qvs(islot,k),tw_nwfa(islot,k), dtsave)
            tw_pni_iha(islot,k) = xnc*odts
            tw_pri_iha(islot,k) = MIN(DBLE(rate_max), xm0i*0.1*tw_pni_iha(islot,k))
            tw_pni_iha(islot,k) = tw_pri_iha(islot,k)/(xm0i*0.1)
          endif
!+---+------------------ END NEW ICE NUCLEATION -----------------------+


!..Deposition/sublimation of cloud ice (Srivastava & Coen 1992).
          if (tw_l_qi(islot,k)) then
           lami = (am_i*cig(2)*oig1*tw_ni(islot,k)/tw_ri(islot,k))**obmi
           ilami = 1./lami
           xDi = MAX(DBLE(D0i), (bm_i + mu_i + 1.) * ilami)
           xmi = am_i*xDi**bm_i
           oxmi = 1./xmi
           tw_pri_ide(islot,k) = C_cube*t1_subl*tw_diffu(islot,k)*tw_ssati(islot,k)*rvs &
                  *oig1*cig(5)*tw_ni(islot,k)*ilami

           if (tw_pri_ide(islot,k) .lt. 0.0) then
            tw_pri_ide(islot,k) = MAX(DBLE(-tw_ri(islot,k)*odts), tw_pri_ide(islot,k), DBLE(rate_max))
            tw_pni_ide(islot,k) = tw_pri_ide(islot,k)*oxmi
            tw_pni_ide(islot,k) = MAX(DBLE(-tw_ni(islot,k)*odts), tw_pni_ide(islot,k))
           else
            tw_pri_ide(islot,k) = MIN(tw_pri_ide(islot,k), DBLE(rate_max))
            tw_prs_ide(islot,k) = (1.0D0-tpi_ide(idx_i,idx_i1))*tw_pri_ide(islot,k)
            tw_pri_ide(islot,k) = tpi_ide(idx_i,idx_i1)*tw_pri_ide(islot,k)
           endif

!..Some cloud ice needs to move into the snow category.  Use lookup
!.. table that resulted from explicit bin representation of distrib.
           if ( (idx_i.eq. ntb_i) .or. (xDi.gt. 5.0*D0s) ) then
            tw_prs_iau(islot,k) = tw_ri(islot,k)*.99*odts
            tw_pni_iau(islot,k) = tw_ni(islot,k)*.95*odts
           elseif (xDi.lt. 0.1*D0s) then
            tw_prs_iau(islot,k) = 0.
            tw_pni_iau(islot,k) = 0.
           else
            tw_prs_iau(islot,k) = tps_iaus(idx_i,idx_i1)*odts
            tw_prs_iau(islot,k) = MIN(DBLE(tw_ri(islot,k)*.99*odts), tw_prs_iau(islot,k))
            tw_pni_iau(islot,k) = tni_iaus(idx_i,idx_i1)*odts
            tw_pni_iau(islot,k) = MIN(DBLE(tw_ni(islot,k)*.95*odts), tw_pni_iau(islot,k))
           endif
          endif

!..Deposition/sublimation of snow/graupel follows Srivastava & Coen
!.. (1992).
          if (tw_l_qs(islot,k)) then
           C_snow = C_sqrd + (tempc+1.5)*(C_cube-C_sqrd)/(-30.+1.5)
           C_snow = MAX(C_sqrd, MIN(C_snow, C_cube))
           tw_prs_sde(islot,k) = C_snow*t1_subl*tw_diffu(islot,k)*tw_ssati(islot,k)*rvs &
                        * (t1_qs_sd*tw_smo1(islot,k) &
                         + t2_qs_sd*tw_rhof2(islot,k)*tw_vsc2(islot,k)*tw_smof(islot,k))
           if (tw_prs_sde(islot,k).lt. 0.) then
            tw_prs_sde(islot,k) = MAX(DBLE(-tw_rs(islot,k)*odts), tw_prs_sde(islot,k), DBLE(rate_max))
           else
            tw_prs_sde(islot,k) = MIN(tw_prs_sde(islot,k), DBLE(rate_max))
           endif
          endif

          if (tw_l_qg(islot,k) .and. tw_ssati(islot,k).lt. -eps) then
           t2_qg_sd = 0.28*Sc3*SQRT(av_g(tw_idx_bg(islot,k))) * cgg(11,tw_idx_bg(islot,k))
           tw_prg_gde(islot,k) = C_cube*t1_subl*tw_diffu(islot,k)*tw_ssati(islot,k)*rvs &
               * tw_n0_g(islot,k) * (t1_qg_sd*tw_ilamg(islot,k)**cge(10,1) &
               + t2_qg_sd*tw_vsc2(islot,k)*tw_rhof2(islot,k)*tw_ilamg(islot,k)**cge(11,tw_idx_bg(islot,k)))
           if (tw_prg_gde(islot,k).lt. 0.) then
            tw_prg_gde(islot,k) = MAX(DBLE(-tw_rg(islot,k)*odts), tw_prg_gde(islot,k), DBLE(rate_max))
            tw_png_gde(islot,k) = tw_prg_gde(islot,k) * tw_ng(islot,k)/tw_rg(islot,k)
           else
            tw_prg_gde(islot,k) = MIN(tw_prg_gde(islot,k), DBLE(rate_max))
           endif
          endif

!..Snow collecting cloud ice.  In CE, assume Di<<Ds and vti=~0.
          if (tw_l_qi(islot,k)) then
           lami = (am_i*cig(2)*oig1*tw_ni(islot,k)/tw_ri(islot,k))**obmi
           ilami = 1./lami
           xDi = MAX(DBLE(D0i), (bm_i + mu_i + 1.) * ilami)
           xmi = am_i*xDi**bm_i
           oxmi = 1./xmi
           if (tw_rs(islot,k).ge. r_s(1)) then
            tw_prs_sci(islot,k) = t1_qs_qi*tw_rhof(islot,k)*Ef_si*tw_ri(islot,k)*tw_smoe(islot,k)
            tw_pni_sci(islot,k) = tw_prs_sci(islot,k) * oxmi
           endif

!..Rain collecting cloud ice.  In CE, assume Di<<Dr and vti=~0.
           if (tw_rr(islot,k).ge. r_r(1) .and. tw_mvd_r(islot,k).gt. 4.*xDi) then
            lamr = 1./tw_ilamr(islot,k)
            tw_pri_rci(islot,k) = tw_rhof(islot,k)*t1_qr_qi*Ef_ri*tw_ri(islot,k)*tw_n0_r(islot,k) &
                           *((lamr+fv_r)**(-cre(9)))
            tw_pnr_rci(islot,k) = tw_rhof(islot,k)*t1_qr_qi*Ef_ri*tw_ni(islot,k)*tw_n0_r(islot,k)           &   ! RAIN2M
                           *((lamr+fv_r)**(-cre(9)))
            tw_pnr_rci(islot,k) = MIN(DBLE(tw_nr(islot,k)*odts), tw_pnr_rci(islot,k))
            tw_pni_rci(islot,k) = tw_pri_rci(islot,k) * oxmi
            tw_prr_rci(islot,k) = tw_rhof(islot,k)*t2_qr_qi*Ef_ri*tw_ni(islot,k)*tw_n0_r(islot,k) &
                           *((lamr+fv_r)**(-cre(8)))
            tw_prr_rci(islot,k) = MIN(DBLE(tw_rr(islot,k)*odts), tw_prr_rci(islot,k))
            tw_prg_rci(islot,k) = tw_pri_rci(islot,k) + tw_prr_rci(islot,k)
            tw_pbg_rci(islot,k) = tw_prg_rci(islot,k)/rho_i
           endif
          endif

!..Ice multiplication from rime-splinters (Hallet & Mossop 1974).
          if (tw_prg_gcw(islot,k).gt. eps .and. tempc.gt.-8.0) then
           tf = 0.
           if (tempc.ge.-5.0 .and. tempc.lt.-3.0) then
            tf = 0.5*(-3.0 - tempc)
           elseif (tempc.gt.-8.0 .and. tempc.lt.-5.0) then
            tf = 0.33333333*(8.0 + tempc)
           endif
           tw_pni_ihm(islot,k) = 3.5E8*tf*tw_prg_gcw(islot,k)
           tw_pri_ihm(islot,k) = xm0i*tw_pni_ihm(islot,k)
           tw_prs_ihm(islot,k) = tw_prs_scw(islot,k)/(tw_prs_scw(islot,k)+tw_prg_gcw(islot,k)) &
                          * tw_pri_ihm(islot,k)
           tw_prg_ihm(islot,k) = tw_prg_gcw(islot,k)/(tw_prs_scw(islot,k)+tw_prg_gcw(islot,k)) &
                          * tw_pri_ihm(islot,k)
          endif

!..A portion of rimed snow converts to graupel but some remains snow.
!.. Interp from 15 to 95% as riming factor increases from 2.0 to 30.0
!.. 0.028 came from (.95-.15)/(30.-2.).  This remains ad-hoc and should
!.. be revisited.
          if (tw_prs_scw(islot,k).gt.2.0*tw_prs_sde(islot,k) .and. &
                         tw_prs_sde(islot,k).gt.eps) then
           r_frac = MIN(30.0D0, tw_prs_scw(islot,k)/tw_prs_sde(islot,k))
           g_frac = MIN(0.95, 0.15 + (r_frac-2.)*.028)
           tw_vts_boost(islot,k) = MIN(1.5, 1.1 + (r_frac-2.)*.014)
           tw_prg_scw(islot,k) = g_frac*tw_prs_scw(islot,k)
           tw_png_scw(islot,k) = tw_prg_scw(islot,k)*tw_smo0(islot,k)/tw_rs(islot,k)
!..GT      png_scw(k) = prg_scw(k)*ns(k)/rs(k)
           vts = av_s*xDs**bv_s * EXP(-fv_s*xDs)
           const_Ri = -1.*(tw_mvd_c(islot,k)*0.5E6)*vts/MIN(-0.1,tempc)
           const_Ri = MAX(0.1, MIN(const_Ri, 10.))
           rime_dens = (0.051 + 0.114*const_Ri - 0.0055*const_Ri*const_Ri)*1000.
           if(rime_dens .lt. 150.) then                                  ! Idea of A. Jensen
              g_frac = 0.
              tw_prg_scw(islot,k)=0.
              tw_png_scw(islot,k)=0.
           endif
           tw_pbg_scw(islot,k) = tw_prg_scw(islot,k)/(0.5*(rime_dens+rho_s))
           tw_prs_scw(islot,k) = (1. - g_frac)*tw_prs_scw(islot,k)
          endif

         else

!..Melt snow and graupel and enhance from collisions with liquid.
!.. We also need to sublimate snow and graupel if subsaturated.
          if (tw_l_qs(islot,k)) then
           tw_prr_sml(islot,k) = (tempc*tw_tcond(islot,k)-lvap0*tw_diffu(islot,k)*tw_delqvs(islot,k))       &
                      * (t1_qs_me*tw_smo1(islot,k) + t2_qs_me*tw_rhof2(islot,k)*tw_vsc2(islot,k)*tw_smof(islot,k))
           if (tw_prr_sml(islot,k) .gt. 0.) then
              tw_prr_sml(islot,k) = tw_prr_sml(islot,k) + 4218.*olfus*(tw_twet(islot,k)-T_0)       &
                                      * (tw_prr_rcs(islot,k)+tw_prs_scw(islot,k))
           endif
           tw_prr_sml(islot,k) = MIN(DBLE(tw_rs(islot,k)*odts), MAX(0.D0, tw_prr_sml(islot,k)))

           if (tw_prr_sml(islot,k).gt.0.0) then
              tw_pnr_sml(islot,k) = tw_smo0(islot,k)/tw_rs(islot,k)*tw_prr_sml(islot,k) * 10.0**(-0.25*(tw_twet(islot,k)-T_0))
           elseif (tw_ssati(islot,k).lt. 0.) then
              tw_prs_sde(islot,k) = C_sqrd*t1_subl*tw_diffu(islot,k)*tw_ssati(islot,k)*rvs &
                         * (t1_qs_sd*tw_smo1(islot,k) &
                          + t2_qs_sd*tw_rhof2(islot,k)*tw_vsc2(islot,k)*tw_smof(islot,k))
            tw_prs_sde(islot,k) = MAX(DBLE(-tw_rs(islot,k)*odts), tw_prs_sde(islot,k))
           endif
          endif

          if (tw_l_qg(islot,k)) then
           N0_melt = tw_n0_g(islot,k)
           if ((tw_rg(islot,k)*tw_ng(islot,k)) .lt. 1.E-4) then
              lamg = 1./tw_ilamg(islot,k)
              N0_melt = (1.E-4/tw_rg(islot,k))*ogg2*lamg**cge(2,1)
           endif
           t2_qg_me = PI*4.*C_cube*olfus * 0.28*Sc3*SQRT(av_g(tw_idx_bg(islot,k))) * cgg(11,tw_idx_bg(islot,k))
           tw_prr_gml(islot,k) = (tempc*tw_tcond(islot,k)-lvap0*tw_diffu(islot,k)*tw_delqvs(islot,k))       &
                      * N0_melt*(t1_qg_me*tw_ilamg(islot,k)**cge(10,1)           &
                      + t2_qg_me*tw_rhof2(islot,k)*tw_vsc2(islot,k)*tw_ilamg(islot,k)**cge(11,tw_idx_bg(islot,k)))
!          if (prr_gml(k) .gt. 0.) then
!             prr_gml(k) = prr_gml(k) + 4218.*olfus*(twet(k)-T_0)       &
!                                     * (prr_rcg(k)+prg_gcw(k))
!          endif
           tw_prr_gml(islot,k) = MIN(DBLE(tw_rg(islot,k)*odts), MAX(0.D0, tw_prr_gml(islot,k)))
!           pnr_gml(k) = N0_g(k)*cgg(2)*ilamg(k)**cge(2) / rg(k)         &   ! RAIN2M
!                      * prr_gml(k) * 10.0**(-0.5*tempc)

           if (tw_prr_gml(islot,k) .gt. 0.0) then
            melt_f = MAX(0.05, MIN(tw_prr_gml(islot,k)*dt/tw_rg(islot,k),1.0))
            !..1000 is density water, 50 is lower limit (max ice density is 800)
            tw_pbg_gml(islot,k) = tw_prr_gml(islot,k) / MAX(MIN(melt_f*rho_g(tw_idx_bg(islot,k)),1000.),50.)
!-GT        pnr_gml(k) = prr_gml(k)*ng(k)/rg(k)
            tw_pnr_gml(islot,k) = tw_prr_gml(islot,k)*tw_ng(islot,k)/tw_rg(islot,k) * 10.0**(-0.33*(tw_twet(islot,k)-T_0))
           elseif (tw_ssati(islot,k).lt. 0.) then
            t2_qg_sd = 0.28*Sc3*SQRT(av_g(tw_idx_bg(islot,k))) * cgg(11,tw_idx_bg(islot,k))
            tw_prg_gde(islot,k) = C_cube*t1_subl*tw_diffu(islot,k)*tw_ssati(islot,k)*rvs &
                * tw_n0_g(islot,k) * (t1_qg_sd*tw_ilamg(islot,k)**cge(10,1) &
                + t2_qg_sd*tw_vsc2(islot,k)*tw_rhof2(islot,k)*tw_ilamg(islot,k)**cge(11,tw_idx_bg(islot,k)))
            tw_prg_gde(islot,k) = MAX(DBLE(-tw_rg(islot,k)*odts), tw_prg_gde(islot,k))
            tw_png_gde(islot,k) = tw_prg_gde(islot,k) * tw_ng(islot,k)/tw_rg(islot,k)
           endif
          endif

!.. This change will be required if users run adaptive time step that
!.. results in delta-t that is generally too long to allow cloud water
!.. collection by snow/graupel above melting temperature.
!.. Credit to Bjorn-Egil Nygaard for discovering.
          if (dt .gt. 120.) then
             tw_prr_rcw(islot,k)=tw_prr_rcw(islot,k)+tw_prs_scw(islot,k)+tw_prg_gcw(islot,k)
             tw_prs_scw(islot,k)=0.
             tw_prg_gcw(islot,k)=0.
          endif

         endif

         if (.not. is_hail_aware) tw_idx_bg(islot,k) = idx_bg1

      enddo
      endif

!+---+-----------------------------------------------------------------+
!..Ensure we do not deplete more hydrometeor species than exists.
!+---+-----------------------------------------------------------------+
      do k = kts, kte

!..If ice supersaturated, ensure sum of depos growth terms does not
!.. deplete more vapor than possibly exists.  If subsaturated, limit
!.. sum of sublimation terms such that vapor does not reproduce ice
!.. supersat again.
         sump = tw_pri_inu(islot,k) + tw_pri_ide(islot,k) + tw_prs_ide(islot,k) &
              + tw_prs_sde(islot,k) + tw_prg_gde(islot,k) + tw_pri_iha(islot,k)
         rate_max = (tw_qv(islot,k)-tw_qvsi(islot,k))*tw_rho(islot,k)*odts*0.999
         if ( (sump.gt. eps .and. sump.gt. rate_max) .or. &
              (sump.lt. -eps .and. sump.lt. rate_max) ) then
          ratio = rate_max/sump
          tw_pri_inu(islot,k) = tw_pri_inu(islot,k) * ratio
          tw_pri_ide(islot,k) = tw_pri_ide(islot,k) * ratio
          tw_pni_ide(islot,k) = tw_pni_ide(islot,k) * ratio
          tw_prs_ide(islot,k) = tw_prs_ide(islot,k) * ratio
          tw_prs_sde(islot,k) = tw_prs_sde(islot,k) * ratio
          tw_prg_gde(islot,k) = tw_prg_gde(islot,k) * ratio
          tw_pri_iha(islot,k) = tw_pri_iha(islot,k) * ratio
         endif

!..Cloud water conservation.
         sump = -tw_prr_wau(islot,k) - tw_pri_wfz(islot,k) - tw_prr_rcw(islot,k) &
                - tw_prs_scw(islot,k) - tw_prg_scw(islot,k) - tw_prg_gcw(islot,k)
         rate_max = -tw_rc(islot,k)*odts
         if (sump.lt. rate_max .and. tw_l_qc(islot,k)) then
          ratio = rate_max/sump
          tw_prr_wau(islot,k) = tw_prr_wau(islot,k) * ratio
          tw_pri_wfz(islot,k) = tw_pri_wfz(islot,k) * ratio
          tw_prr_rcw(islot,k) = tw_prr_rcw(islot,k) * ratio
          tw_prs_scw(islot,k) = tw_prs_scw(islot,k) * ratio
          tw_prg_scw(islot,k) = tw_prg_scw(islot,k) * ratio
          tw_prg_gcw(islot,k) = tw_prg_gcw(islot,k) * ratio
         endif

!..Cloud ice conservation.
         sump = tw_pri_ide(islot,k) - tw_prs_iau(islot,k) - tw_prs_sci(islot,k) &
                - tw_pri_rci(islot,k)
         rate_max = -tw_ri(islot,k)*odts
         if (sump.lt. rate_max .and. tw_l_qi(islot,k)) then
          ratio = rate_max/sump
          tw_pri_ide(islot,k) = tw_pri_ide(islot,k) * ratio
          tw_prs_iau(islot,k) = tw_prs_iau(islot,k) * ratio
          tw_prs_sci(islot,k) = tw_prs_sci(islot,k) * ratio
          tw_pri_rci(islot,k) = tw_pri_rci(islot,k) * ratio
         endif

!..Rain conservation.
         sump = -tw_prg_rfz(islot,k) - tw_pri_rfz(islot,k) - tw_prr_rci(islot,k) &
                + tw_prr_rcs(islot,k) + tw_prr_rcg(islot,k)
         rate_max = -tw_rr(islot,k)*odts
         if (sump.lt. rate_max .and. tw_l_qr(islot,k)) then
          ratio = rate_max/sump
          tw_prg_rfz(islot,k) = tw_prg_rfz(islot,k) * ratio
          tw_pri_rfz(islot,k) = tw_pri_rfz(islot,k) * ratio
          tw_prr_rci(islot,k) = tw_prr_rci(islot,k) * ratio
          tw_prr_rcs(islot,k) = tw_prr_rcs(islot,k) * ratio
          tw_prr_rcg(islot,k) = tw_prr_rcg(islot,k) * ratio
         endif

!..Snow conservation.
         sump = tw_prs_sde(islot,k) - tw_prs_ihm(islot,k) - tw_prr_sml(islot,k) &
                + tw_prs_rcs(islot,k)
         rate_max = -tw_rs(islot,k)*odts
         if (sump.lt. rate_max .and. tw_l_qs(islot,k)) then
          ratio = rate_max/sump
          tw_prs_sde(islot,k) = tw_prs_sde(islot,k) * ratio
          tw_prs_ihm(islot,k) = tw_prs_ihm(islot,k) * ratio
          tw_prr_sml(islot,k) = tw_prr_sml(islot,k) * ratio
          tw_prs_rcs(islot,k) = tw_prs_rcs(islot,k) * ratio
         endif

!..Graupel conservation.
         sump = tw_prg_gde(islot,k) - tw_prg_ihm(islot,k) - tw_prr_gml(islot,k) &
              + tw_prg_rcg(islot,k)
         rate_max = -tw_rg(islot,k)*odts
         if (sump.lt. rate_max .and. tw_l_qg(islot,k)) then
          ratio = rate_max/sump
          tw_prg_gde(islot,k) = tw_prg_gde(islot,k) * ratio
          tw_prg_ihm(islot,k) = tw_prg_ihm(islot,k) * ratio
          tw_prr_gml(islot,k) = tw_prr_gml(islot,k) * ratio
          tw_prg_rcg(islot,k) = tw_prg_rcg(islot,k) * ratio
         endif

!..Re-enforce proper mass conservation for subsequent elements in case
!.. any of the above terms were altered.  Thanks P. Blossey. 2009Sep28
         tw_pri_ihm(islot,k) = tw_prs_ihm(islot,k) + tw_prg_ihm(islot,k)
         ratio = MIN( ABS(tw_prr_rcg(islot,k)), ABS(tw_prg_rcg(islot,k)) )
         tw_prr_rcg(islot,k) = ratio * SIGN(1.0, SNGL(tw_prr_rcg(islot,k)))
         tw_prg_rcg(islot,k) = -tw_prr_rcg(islot,k)
         if (tw_twet(islot,k).gt.T_0) then
            ratio = MIN( ABS(tw_prr_rcs(islot,k)), ABS(tw_prs_rcs(islot,k)) )
            tw_prr_rcs(islot,k) = ratio * SIGN(1.0, SNGL(tw_prr_rcs(islot,k)))
            tw_prs_rcs(islot,k) = -tw_prr_rcs(islot,k)
         endif

      enddo

!+---+-----------------------------------------------------------------+
!..Calculate tendencies of all species but constrain the number of ice
!.. to reasonable values.
!+---+-----------------------------------------------------------------+
      do k = kts, kte
         orho = 1./tw_rho(islot,k)
         lfus2 = lsub - tw_lvap(islot,k)

!..Aerosol number tendency
         if (is_aerosol_aware) then
            tw_nwfaten(islot,k) = tw_nwfaten(islot,k) - (tw_pna_rca(islot,k) + tw_pna_sca(islot,k)          &
                       + tw_pna_gca(islot,k) + tw_pni_iha(islot,k)) * orho
            tw_nifaten(islot,k) = tw_nifaten(islot,k) - (tw_pnd_rcd(islot,k) + tw_pnd_scd(islot,k)          &
                       + tw_pnd_gcd(islot,k)) * orho
            if (wif_input_opt .eq. 2) then
               tw_nbcaten(islot,k) = tw_nbcaten(islot,k) - (tw_pnb_rcb(islot,k) + tw_pnb_scb(islot,k)       &
                          + tw_pnb_gcb(islot,k)) * orho
            else
               tw_nbcaten(islot,k) = 0.0
            endif
            if (dustyIce) then
               tw_nifaten(islot,k) = tw_nifaten(islot,k) - tw_pni_inu(islot,k)*orho
            else
               tw_nifaten(islot,k) = 0.
            endif
         endif

!..Water vapor tendency
         tw_qvten(islot,k) = tw_qvten(islot,k) + (-tw_pri_inu(islot,k) - tw_pri_iha(islot,k) - tw_pri_ide(islot,k)   &
                      - tw_prs_ide(islot,k) - tw_prs_sde(islot,k) - tw_prg_gde(islot,k)) &
                      * orho

!..Cloud water tendency
         tw_qcten(islot,k) = tw_qcten(islot,k) + (-tw_prr_wau(islot,k) - tw_pri_wfz(islot,k) &
                      - tw_prr_rcw(islot,k) - tw_prs_scw(islot,k) - tw_prg_scw(islot,k) &
                      - tw_prg_gcw(islot,k)) &
                      * orho

!..Cloud water number tendency
         tw_ncten(islot,k) = tw_ncten(islot,k) + (-tw_pnc_wau(islot,k) - tw_pnc_rcw(islot,k) &
                      - tw_pni_wfz(islot,k) - tw_pnc_scw(islot,k) - tw_pnc_gcw(islot,k)) &
                      * orho

!..Cloud water mass/number balance; keep mass-wt mean size between
!.. 1 and 50 microns.  Also no more than Nt_c_max drops total.
         xrc=MAX(R1, (tw_qc1d(islot,k) + tw_qcten(islot,k)*dtsave)*tw_rho(islot,k))
         xnc=MAX(2., (tw_nc1d(islot,k) + tw_ncten(islot,k)*dtsave)*tw_rho(islot,k))
         if (xrc .gt. R1) then
          nu_c = MIN(15, NINT(1000.E6/xnc) + 2)
          lamc = (xnc*am_r*ccg(2,nu_c)*ocg1(nu_c)/tw_rc(islot,k))**obmr
          xDc = (bm_r + nu_c + 1.) / lamc
          if (xDc.lt. D0c) then
           lamc = cce(2,nu_c)/D0c
           xnc = ccg(1,nu_c)*ocg2(nu_c)*xrc/am_r*lamc**bm_r
           tw_ncten(islot,k) = (xnc-tw_nc1d(islot,k)*tw_rho(islot,k))*odts*orho
          elseif (xDc.gt. D0r*2.) then
           lamc = cce(2,nu_c)/(D0r*2.)
           xnc = ccg(1,nu_c)*ocg2(nu_c)*xrc/am_r*lamc**bm_r
           tw_ncten(islot,k) = (xnc-tw_nc1d(islot,k)*tw_rho(islot,k))*odts*orho
          endif
         else
          tw_ncten(islot,k) = -tw_nc1d(islot,k)*odts
         endif
         xnc=MAX(0.,(tw_nc1d(islot,k) + tw_ncten(islot,k)*dtsave)*tw_rho(islot,k))
         if (xnc.gt.Nt_c_max) &
                tw_ncten(islot,k) = (Nt_c_max-tw_nc1d(islot,k)*tw_rho(islot,k))*odts*orho

!..Cloud ice mixing ratio tendency
         tw_qiten(islot,k) = tw_qiten(islot,k) + (tw_pri_inu(islot,k) + tw_pri_iha(islot,k) + tw_pri_ihm(islot,k)    &
                      + tw_pri_wfz(islot,k) + tw_pri_rfz(islot,k) + tw_pri_ide(islot,k) &
                      - tw_prs_iau(islot,k) - tw_prs_sci(islot,k) - tw_pri_rci(islot,k)) &
                      * orho

!..Cloud ice number tendency.
         tw_niten(islot,k) = tw_niten(islot,k) + (tw_pni_inu(islot,k) + tw_pni_iha(islot,k) + tw_pni_ihm(islot,k)    &
                      + tw_pni_wfz(islot,k) + tw_pni_rfz(islot,k) + tw_pni_ide(islot,k) &
                      - tw_pni_iau(islot,k) - tw_pni_sci(islot,k) - tw_pni_rci(islot,k)) &
                      * orho

!..Cloud ice mass/number balance; keep mass-wt mean size between
!.. 5 and 300 microns.  Also no more than 500 xtals per liter.
         xri=MAX(R1,(tw_qi1d(islot,k) + tw_qiten(islot,k)*dtsave)*tw_rho(islot,k))
         xni=MAX(R2,(tw_ni1d(islot,k) + tw_niten(islot,k)*dtsave)*tw_rho(islot,k))
         if (xri.gt. R1) then
           lami = (am_i*cig(2)*oig1*xni/xri)**obmi
           ilami = 1./lami
           xDi = (bm_i + mu_i + 1.) * ilami
           if (xDi.lt. 5.E-6) then
            lami = cie(2)/5.E-6
            xni = MIN(999.D3, cig(1)*oig2*xri/am_i*lami**bm_i)
            tw_niten(islot,k) = (xni-tw_ni1d(islot,k)*tw_rho(islot,k))*odts*orho
           elseif (xDi.gt. 300.E-6) then
            lami = cie(2)/300.E-6
            xni = cig(1)*oig2*xri/am_i*lami**bm_i
            tw_niten(islot,k) = (xni-tw_ni1d(islot,k)*tw_rho(islot,k))*odts*orho
           endif
         else
          tw_niten(islot,k) = -tw_ni1d(islot,k)*odts
         endif
         xni=MAX(0.,(tw_ni1d(islot,k) + tw_niten(islot,k)*dtsave)*tw_rho(islot,k))
         if (xni.gt.999.E3) &
                tw_niten(islot,k) = (999.E3-tw_ni1d(islot,k)*tw_rho(islot,k))*odts*orho

!..Rain tendency
         tw_qrten(islot,k) = tw_qrten(islot,k) + (tw_prr_wau(islot,k) + tw_prr_rcw(islot,k) &
                      + tw_prr_sml(islot,k) + tw_prr_gml(islot,k) + tw_prr_rcs(islot,k) &
                      + tw_prr_rcg(islot,k) - tw_prg_rfz(islot,k) &
                      - tw_pri_rfz(islot,k) - tw_prr_rci(islot,k)) &
                      * orho

!..Rain number tendency
         tw_nrten(islot,k) = tw_nrten(islot,k) + (tw_pnr_wau(islot,k) + tw_pnr_sml(islot,k) + tw_pnr_gml(islot,k)    &
                      - (tw_pnr_rfz(islot,k) + tw_pnr_rcr(islot,k) + tw_pnr_rcg(islot,k)           &
                      + tw_pnr_rcs(islot,k) + tw_pnr_rci(islot,k) + tw_pni_rfz(islot,k)) )         &
                      * orho

!..Rain mass/number balance; keep median volume diameter between
!.. 37 microns (D0r*0.75) and 2.5 mm.
         xrr=MAX(R1,(tw_qr1d(islot,k) + tw_qrten(islot,k)*dtsave)*tw_rho(islot,k))
         xnr=MAX(R2,(tw_nr1d(islot,k) + tw_nrten(islot,k)*dtsave)*tw_rho(islot,k))
         if (xrr.gt. R1) then
           lamr = (am_r*crg(3)*org2*xnr/xrr)**obmr
           tw_mvd_r(islot,k) = (3.0 + mu_r + 0.672) / lamr
           if (tw_mvd_r(islot,k) .gt. 2.5E-3) then
              tw_mvd_r(islot,k) = 2.5E-3
              lamr = (3.0 + mu_r + 0.672) / tw_mvd_r(islot,k)
              xnr = crg(2)*org3*xrr*lamr**bm_r / am_r
              tw_nrten(islot,k) = (xnr-tw_nr1d(islot,k)*tw_rho(islot,k))*odts*orho
           elseif (tw_mvd_r(islot,k) .lt. D0r*0.75) then
              tw_mvd_r(islot,k) = D0r*0.75
              lamr = (3.0 + mu_r + 0.672) / tw_mvd_r(islot,k)
              xnr = crg(2)*org3*xrr*lamr**bm_r / am_r
              tw_nrten(islot,k) = (xnr-tw_nr1d(islot,k)*tw_rho(islot,k))*odts*orho
           endif
         else
           tw_qrten(islot,k) = -tw_qr1d(islot,k)*odts
           tw_nrten(islot,k) = -tw_nr1d(islot,k)*odts
         endif

!..Snow tendency
         tw_qsten(islot,k) = tw_qsten(islot,k) + (tw_prs_iau(islot,k) + tw_prs_sde(islot,k) + tw_prs_sci(islot,k)    &
                      + tw_prs_scw(islot,k) + tw_prs_rcs(islot,k) + tw_prs_ide(islot,k)            &
                      - tw_prs_ihm(islot,k) - tw_prr_sml(islot,k))                        &
                      * orho

!..Graupel tendency
         tw_qgten(islot,k) = tw_qgten(islot,k) + (tw_prg_scw(islot,k) + tw_prg_rfz(islot,k) &
                      + tw_prg_gde(islot,k) + tw_prg_rcg(islot,k) + tw_prg_gcw(islot,k) &
                      + tw_prg_rci(islot,k) + tw_prg_rcs(islot,k) - tw_prg_ihm(islot,k) &
                      - tw_prr_gml(islot,k))                          &
                      * orho

!..Graupel number tendency
         tw_ngten(islot,k) = tw_ngten(islot,k) + (tw_png_scw(islot,k) + tw_pnr_rfz(islot,k) - tw_png_rcg(islot,k)    &
                      + tw_pnr_rci(islot,k) + tw_png_rcs(islot,k) + tw_png_gde(islot,k)            &
                      - tw_pnr_gml(islot,k)) * orho

!..Graupel volume mixing ratio tendency
         tw_qbten(islot,k) = tw_qbten(islot,k) + (tw_pbg_scw(islot,k) + tw_pbg_rfz(islot,k)                 &
                      + tw_pbg_gcw(islot,k) + tw_pbg_rci(islot,k) + tw_pbg_rcs(islot,k)            &
                      + tw_pbg_rcg(islot,k) + tw_pbg_sml(islot,k) - tw_pbg_gml(islot,k)            &
                      + (tw_prg_gde(islot,k) - tw_prg_ihm(islot,k)) /rho_g(tw_idx_bg(islot,k)) )   &
                      * orho

!..Graupel mass/number balance; keep its median volume diameter between
!.. 3.0 times minimum size (D0g) and 25 mm.
         xrg=MAX(R1,(tw_qg1d(islot,k) + tw_qgten(islot,k)*dtsave)*tw_rho(islot,k))
         xng=MAX(R2,(tw_ng1d(islot,k) + tw_ngten(islot,k)*dtsave)*tw_rho(islot,k))
         xrb=MAX(xrg/tw_rho(islot,k)/rho_g(NRHG),(tw_qb1d(islot,k) + tw_qbten(islot,k)*dtsave))
         xrb=MIN(xrg/tw_rho(islot,k)/rho_g(1), xrb)

         if (xrg .gt. R1) then
            lamg = (am_g(tw_idx_bg(islot,k))*cgg(3,1)*ogg2*xng/xrg)**obmg
            tw_mvd_g(islot,k) = (3.0 + mu_g + 0.672) / lamg


            if (tw_mvd_g(islot,k) .gt. 25.4E-3) then
               tw_mvd_g(islot,k) = 25.4E-3
               lamg = (3.0 + mu_g + 0.672) / tw_mvd_g(islot,k)
               xng = cgg(2,1)*ogg3*xrg*lamg**bm_g / am_g(tw_idx_bg(islot,k))
               tw_ngten(islot,k) = (xng-tw_ng1d(islot,k)*tw_rho(islot,k))*odts*orho
            elseif (tw_mvd_g(islot,k) .lt. D0r) then
               tw_mvd_g(islot,k) = D0r
               lamg = (3.0 + mu_g + 0.672) / tw_mvd_g(islot,k)
               xng = cgg(2,1)*ogg3*xrg*lamg**bm_g / am_g(tw_idx_bg(islot,k))
               tw_ngten(islot,k) = (xng-tw_ng1d(islot,k)*tw_rho(islot,k))*odts*orho
            endif

         else
           tw_qgten(islot,k) = -tw_qg1d(islot,k)*odts
           tw_ngten(islot,k) = -tw_ng1d(islot,k)*odts
           tw_qbten(islot,k) = -tw_qb1d(islot,k)*odts
         endif

!..Temperature tendency
         if (tw_temp(islot,k).lt.T_0) then
          tw_tten(islot,k) = tw_tten(islot,k) &
                    + ( lsub*tw_ocp(islot,k)*(tw_pri_inu(islot,k) + tw_pri_ide(islot,k) &
                                     + tw_prs_ide(islot,k) + tw_prs_sde(islot,k) &
                                     + tw_prg_gde(islot,k) + tw_pri_iha(islot,k)) &
                     + lfus2*tw_ocp(islot,k)*(tw_pri_wfz(islot,k) + tw_pri_rfz(islot,k) &
                                     + tw_prg_rfz(islot,k) + tw_prs_scw(islot,k) &
                                     + tw_prg_scw(islot,k) + tw_prg_gcw(islot,k) &
                                     + tw_prg_rcs(islot,k) + tw_prs_rcs(islot,k) &
                                     + tw_prr_rci(islot,k) + tw_prg_rcg(islot,k)) &
                       )*orho * (1-IFDRY)
         else
          tw_tten(islot,k) = tw_tten(islot,k) &
                    + ( lfus*tw_ocp(islot,k)*(-tw_prr_sml(islot,k) - tw_prr_gml(islot,k) &
                                     - tw_prr_rcg(islot,k) - tw_prr_rcs(islot,k)) &
                      + lsub*tw_ocp(islot,k)*(tw_prs_sde(islot,k) + tw_prg_gde(islot,k)) &
                       )*orho * (1-IFDRY)
         endif

      enddo

!+---+-----------------------------------------------------------------+
!..Update variables for TAU+1 before condensation & sedimention.
!+---+-----------------------------------------------------------------+
      do k = kts, kte
         tw_temp(islot,k) = tw_t1d(islot,k) + DT*tw_tten(islot,k)
         otemp = 1./tw_temp(islot,k)
         tempc = tw_temp(islot,k) - 273.15
         tw_qv(islot,k) = MAX(1.E-10, tw_qv1d(islot,k) + DT*tw_qvten(islot,k))
         tw_rho(islot,k) = 0.622*tw_pres(islot,k)/(R*tw_temp(islot,k)*(tw_qv(islot,k)+0.622))
         tw_rhof(islot,k) = SQRT(RHO_NOT/tw_rho(islot,k))
         tw_rhof2(islot,k) = SQRT(tw_rhof(islot,k))
         tw_qvs(islot,k) = rslf(tw_pres(islot,k), tw_temp(islot,k))
         tw_ssatw(islot,k) = tw_qv(islot,k)/tw_qvs(islot,k) - 1.
         if (abs(tw_ssatw(islot,k)).lt. eps) tw_ssatw(islot,k) = 0.0
         tw_diffu(islot,k) = 2.11E-5*(tw_temp(islot,k)/273.15)**1.94 * (101325./tw_pres(islot,k))
         if (tempc .ge. 0.0) then
            tw_visco(islot,k) = (1.718+0.0049*tempc)*1.0E-5
         else
            tw_visco(islot,k) = (1.718+0.0049*tempc-1.2E-5*tempc*tempc)*1.0E-5
         endif
         tw_vsc2(islot,k) = SQRT(tw_rho(islot,k)/tw_visco(islot,k))
         tw_lvap(islot,k) = lvap0 + (2106.0 - 4218.0)*tempc
         tw_tcond(islot,k) = (5.69 + 0.0168*tempc)*1.0E-5 * 418.936
         tw_ocp(islot,k) = 1./(Cp*(1.+0.887*tw_qv(islot,k)))
         tw_lvt2(islot,k)=tw_lvap(islot,k)*tw_lvap(islot,k)*tw_ocp(islot,k)*oRv*otemp*otemp

         tw_nwfa(islot,k) = MAX(11.1E6, (tw_nwfa1d(islot,k) + tw_nwfaten(islot,k)*DT)*tw_rho(islot,k))
      enddo

      do k = kts, kte
         if ((tw_qc1d(islot,k) + tw_qcten(islot,k)*DT) .gt. R1) then
            tw_rc(islot,k) = (tw_qc1d(islot,k) + tw_qcten(islot,k)*DT)*tw_rho(islot,k)
            tw_nc(islot,k) = MAX(2., MIN((tw_nc1d(islot,k)+tw_ncten(islot,k)*DT)*tw_rho(islot,k), Nt_c_max))
            if (.NOT. is_aerosol_aware) tw_nc(islot,k) = Nt_c
            tw_l_qc(islot,k) = .true.
         else
            tw_rc(islot,k) = R1
            tw_nc(islot,k) = 2.
            tw_l_qc(islot,k) = .false.
         endif

         if ((tw_qi1d(islot,k) + tw_qiten(islot,k)*DT) .gt. R1) then
            tw_ri(islot,k) = (tw_qi1d(islot,k) + tw_qiten(islot,k)*DT)*tw_rho(islot,k)
            tw_ni(islot,k) = MAX(R2, (tw_ni1d(islot,k) + tw_niten(islot,k)*DT)*tw_rho(islot,k))
            tw_l_qi(islot,k) = .true. 
         else
            tw_ri(islot,k) = R1
            tw_ni(islot,k) = R2
            tw_l_qi(islot,k) = .false.
         endif

         if ((tw_qr1d(islot,k) + tw_qrten(islot,k)*DT) .gt. R1) then
            tw_rr(islot,k) = (tw_qr1d(islot,k) + tw_qrten(islot,k)*DT)*tw_rho(islot,k)
            tw_nr(islot,k) = MAX(R2, (tw_nr1d(islot,k) + tw_nrten(islot,k)*DT)*tw_rho(islot,k))
            tw_l_qr(islot,k) = .true.
            lamr = (am_r*crg(3)*org2*tw_nr(islot,k)/tw_rr(islot,k))**obmr
            tw_mvd_r(islot,k) = (3.0 + mu_r + 0.672) / lamr
            if (tw_mvd_r(islot,k) .gt. 2.5E-3) then
               tw_mvd_r(islot,k) = 2.5E-3
               lamr = (3.0 + mu_r + 0.672) / tw_mvd_r(islot,k)
               tw_nr(islot,k) = crg(2)*org3*tw_rr(islot,k)*lamr**bm_r / am_r
            elseif (tw_mvd_r(islot,k) .lt. D0r*0.75) then
               tw_mvd_r(islot,k) = D0r*0.75
               lamr = (3.0 + mu_r + 0.672) / tw_mvd_r(islot,k)
               tw_nr(islot,k) = crg(2)*org3*tw_rr(islot,k)*lamr**bm_r / am_r
            endif
         else
            tw_rr(islot,k) = R1
            tw_nr(islot,k) = R2
            tw_l_qr(islot,k) = .false.
         endif
               
         if ((tw_qs1d(islot,k) + tw_qsten(islot,k)*DT) .gt. R1) then
            tw_rs(islot,k) = (tw_qs1d(islot,k) + tw_qsten(islot,k)*DT)*tw_rho(islot,k)
            tw_l_qs(islot,k) = .true.
         else
            tw_rs(islot,k) = R1
            tw_l_qs(islot,k) = .false.
         endif
      enddo

      if (is_hail_aware) then
         do k = kts, kte
            if ((tw_qg1d(islot,k) + tw_qgten(islot,k)*DT) .gt. R1) then
               tw_l_qg(islot,k) = .true.
               tw_rg(islot,k) = (tw_qg1d(islot,k) + tw_qgten(islot,k)*DT)*tw_rho(islot,k)
               tw_ng(islot,k) = MAX(R2, (tw_ng1d(islot,k) + tw_ngten(islot,k)*DT)*tw_rho(islot,k))
               tw_rb(islot,k) = MAX(tw_rg(islot,k)/tw_rho(islot,k)/rho_g(NRHG), tw_qb1d(islot,k) + tw_qbten(islot,k)*DT)
               tw_rb(islot,k) = MIN(tw_rg(islot,k)/tw_rho(islot,k)/rho_g(1), tw_rb(islot,k))
               tw_idx_bg(islot,k) = MAX(1,MIN(NINT(tw_rg(islot,k)/tw_rho(islot,k)/tw_rb(islot,k) *0.01)+1,NRHG))
            else
               tw_rg(islot,k) = R1
               tw_ng(islot,k) = R2
               tw_rb(islot,k) = R1/tw_rho(islot,k)/rho_g(NRHG)
               tw_idx_bg(islot,k) = idx_bg1
               tw_l_qg(islot,k) = .false.
            endif
         enddo
      else
         do k = kte, kts, -1
            tw_idx_bg(islot,k) = idx_bg1
         enddo
         do k = kte, kts, -1
         if ((tw_qg1d(islot,k) + tw_qgten(islot,k)*DT) .gt. R1) then
            tw_rg(islot,k) = (tw_qg1d(islot,k) + tw_qgten(islot,k)*DT)*tw_rho(islot,k)
               ygra1 = alog10(max(1.E-9, tw_rg(islot,k)))
               zans1 = 3.0 + 2./7.*(ygra1+8.)
               zans1 = MAX(2., MIN(zans1, 6.))
               N0_exp = 10.**(zans1)
               lam_exp = (N0_exp*am_g(tw_idx_bg(islot,k))*cgg(1,1)/tw_rg(islot,k))**oge1
               lamg = lam_exp * (cgg(3,1)*ogg2*ogg1)**obmg
               tw_ng(islot,k) = cgg(2,1)*ogg3*tw_rg(islot,k)*lamg**bm_g / am_g(tw_idx_bg(islot,k))
               tw_rb(islot,k) = tw_rg(islot,k)/tw_rho(islot,k)/rho_g(tw_idx_bg(islot,k))
         else
            tw_rg(islot,k) = R1
               tw_ng(islot,k) = R2
               tw_rb(islot,k) = R1/tw_rho(islot,k)/rho_g(NRHG)
            tw_l_qg(islot,k) = .false.
         endif
      enddo
      endif

!+---+-----------------------------------------------------------------+
!..With tendency-updated mixing ratios, recalculate snow moments and
!.. intercepts/slopes of graupel and rain.
!+---+-----------------------------------------------------------------+
      if (.not. iiwarm) then
      do k = kts, kte
         tw_smo2(islot,k) = 0.
         tw_smob(islot,k) = 0.
         tw_smoc(islot,k) = 0.
         tw_smod(islot,k) = 0.
      enddo
      do k = kts, kte
         if (.not. tw_l_qs(islot,k)) CYCLE
         tc0 = MIN(-0.1, tw_temp(islot,k)-273.15)
         tw_smob(islot,k) = tw_rs(islot,k)*oams

!..All other moments based on reference, 2nd moment.  If bm_s.ne.2,
!.. then we must compute actual 2nd moment and use as reference.
         if (bm_s.gt.(2.0-1.e-3) .and. bm_s.lt.(2.0+1.e-3)) then
            tw_smo2(islot,k) = tw_smob(islot,k)
         else
            loga_ = sa(1) + sa(2)*tc0 + sa(3)*bm_s &
               + sa(4)*tc0*bm_s + sa(5)*tc0*tc0 &
               + sa(6)*bm_s*bm_s + sa(7)*tc0*tc0*bm_s &
               + sa(8)*tc0*bm_s*bm_s + sa(9)*tc0*tc0*tc0 &
               + sa(10)*bm_s*bm_s*bm_s
            a_ = 10.0**loga_
            b_ = sb(1) + sb(2)*tc0 + sb(3)*bm_s &
               + sb(4)*tc0*bm_s + sb(5)*tc0*tc0 &
               + sb(6)*bm_s*bm_s + sb(7)*tc0*tc0*bm_s &
               + sb(8)*tc0*bm_s*bm_s + sb(9)*tc0*tc0*tc0 &
               + sb(10)*bm_s*bm_s*bm_s
            tw_smo2(islot,k) = (tw_smob(islot,k)/a_)**(1./b_)
         endif

!..Calculate bm_s+1 (th) moment.  Useful for diameter calcs.
         loga_ = sa(1) + sa(2)*tc0 + sa(3)*cse(1) &
               + sa(4)*tc0*cse(1) + sa(5)*tc0*tc0 &
               + sa(6)*cse(1)*cse(1) + sa(7)*tc0*tc0*cse(1) &
               + sa(8)*tc0*cse(1)*cse(1) + sa(9)*tc0*tc0*tc0 &
               + sa(10)*cse(1)*cse(1)*cse(1)
         a_ = 10.0**loga_
         b_ = sb(1)+ sb(2)*tc0 + sb(3)*cse(1) + sb(4)*tc0*cse(1) &
              + sb(5)*tc0*tc0 + sb(6)*cse(1)*cse(1) &
              + sb(7)*tc0*tc0*cse(1) + sb(8)*tc0*cse(1)*cse(1) &
              + sb(9)*tc0*tc0*tc0 + sb(10)*cse(1)*cse(1)*cse(1)
         tw_smoc(islot,k) = a_ * tw_smo2(islot,k)**b_

!..Calculate bm_s+bv_s (th) moment.  Useful for sedimentation.
         loga_ = sa(1) + sa(2)*tc0 + sa(3)*cse(14) &
               + sa(4)*tc0*cse(14) + sa(5)*tc0*tc0 &
               + sa(6)*cse(14)*cse(14) + sa(7)*tc0*tc0*cse(14) &
               + sa(8)*tc0*cse(14)*cse(14) + sa(9)*tc0*tc0*tc0 &
               + sa(10)*cse(14)*cse(14)*cse(14)
         a_ = 10.0**loga_
         b_ = sb(1)+ sb(2)*tc0 + sb(3)*cse(14) + sb(4)*tc0*cse(14) &
              + sb(5)*tc0*tc0 + sb(6)*cse(14)*cse(14) &
              + sb(7)*tc0*tc0*cse(14) + sb(8)*tc0*cse(14)*cse(14) &
              + sb(9)*tc0*tc0*tc0 + sb(10)*cse(14)*cse(14)*cse(14)
         tw_smod(islot,k) = a_ * tw_smo2(islot,k)**b_
      enddo

!+---+-----------------------------------------------------------------+
!..Calculate y-intercept, slope values for graupel.
!+---+-----------------------------------------------------------------+

      do k = kte, kts, -1
         lamg = (am_g(tw_idx_bg(islot,k))*cgg(3,1)*ogg2*tw_ng(islot,k)/tw_rg(islot,k))**obmg
         tw_ilamg(islot,k) = 1./lamg
         tw_n0_g(islot,k) = tw_ng(islot,k)*ogg2*lamg**cge(2,1)
      enddo

      endif

!+---+-----------------------------------------------------------------+
!..Calculate y-intercept, slope values for rain.
!+---+-----------------------------------------------------------------+
      do k = kte, kts, -1
         lamr = (am_r*crg(3)*org2*tw_nr(islot,k)/tw_rr(islot,k))**obmr
         tw_ilamr(islot,k) = 1./lamr
         tw_mvd_r(islot,k) = (3.0 + mu_r + 0.672) / lamr
         tw_n0_r(islot,k) = tw_nr(islot,k)*org2*lamr**cre(2)
      enddo

!+---+-----------------------------------------------------------------+
!..Cloud water condensation and evaporation.  Nucleate cloud droplets
!.. using explicit CCN aerosols with hygroscopicity like sulfates using
!.. parcel model lookup table results provided by T. Eidhammer.  Evap
!.. drops using calculation of max drop size capable of evaporating in
!.. single timestep and explicit number of drops smaller than Dc_star
!.. from lookup table.
!+---+-----------------------------------------------------------------+
      do k = kts, kte
         orho = 1./tw_rho(islot,k)
         if ( (tw_ssatw(islot,k).gt. eps) .or. (tw_ssatw(islot,k).lt. -eps .and. &
                   tw_l_qc(islot,k)) ) then
          clap = (tw_qv(islot,k)-tw_qvs(islot,k))/(1. + tw_lvt2(islot,k)*tw_qvs(islot,k))
          do n = 1, 3
             fcd = tw_qvs(islot,k)* EXP(tw_lvt2(islot,k)*clap) - tw_qv(islot,k) + clap
             dfcd = tw_qvs(islot,k)*tw_lvt2(islot,k)* EXP(tw_lvt2(islot,k)*clap) + 1.
             clap = clap - fcd/dfcd
          enddo
          xrc = tw_rc(islot,k) + clap*tw_rho(islot,k)
          xnc = 0.
          if (xrc.gt. R1) then
           tw_prw_vcd(islot,k) = clap*odt
!+---+-----------------------------------------------------------------+ !  DROPLET NUCLEATION
           if (clap .gt. eps) then
            if (is_aerosol_aware) then
               xnc = MAX(2., activ_ncloud(tw_temp(islot,k), tw_w1d(islot,k), tw_nwfa(islot,k)))
            else
               xnc = Nt_c
            endif
            tw_pnc_wcd(islot,k) = 0.5*(xnc-tw_nc(islot,k) + abs(xnc-tw_nc(islot,k)))*odts*orho

!+---+-----------------------------------------------------------------+ !  EVAPORATION
           elseif (clap .lt. -eps .AND. tw_ssatw(islot,k).lt.-1.E-6 .AND. is_aerosol_aware) then
            tempc = tw_temp(islot,k) - 273.15
            otemp = 1./tw_temp(islot,k)
            rvs = tw_rho(islot,k)*tw_qvs(islot,k)
            rvs_p = rvs*otemp*(tw_lvap(islot,k)*otemp*oRv - 1.)
            rvs_pp = rvs * ( otemp*(tw_lvap(islot,k)*otemp*oRv - 1.) &
                            *otemp*(tw_lvap(islot,k)*otemp*oRv - 1.) &
                            + (-2.*tw_lvap(islot,k)*otemp*otemp*otemp*oRv) &
                            + otemp*otemp)
            gamsc = tw_lvap(islot,k)*tw_diffu(islot,k)/tw_tcond(islot,k) * rvs_p
            alphsc = 0.5*(gamsc/(1.+gamsc))*(gamsc/(1.+gamsc)) &
                       * rvs_pp/rvs_p * rvs/rvs_p
            alphsc = MAX(1.E-9, alphsc)
            xsat = tw_ssatw(islot,k)
            if (abs(xsat).lt. 1.E-9) xsat=0.
            t1_evap = 2.*PI*( 1.0 - alphsc*xsat  &
                   + 2.*alphsc*alphsc*xsat*xsat  &
                   - 5.*alphsc*alphsc*alphsc*xsat*xsat*xsat ) &
                   / (1.+gamsc)

            Dc_star = DSQRT(-2.D0*DT * t1_evap/(2.*PI) &
                    * 4.*tw_diffu(islot,k)*tw_ssatw(islot,k)*rvs/rho_w)
            idx_d = MAX(1, MIN(INT(1.E6*Dc_star), nbc))

            idx_n = NINT(1.0 + FLOAT(nbc) * DLOG(tw_nc(islot,k)/t_Nc(1)) / nic1)
            idx_n = MAX(1, MIN(idx_n, nbc))

!..Cloud water lookup table index.
            if (tw_rc(islot,k).gt. r_c(1)) then
             nic = NINT(ALOG10(tw_rc(islot,k)))
             do nn = nic-1, nic+1
                n = nn
                if ( (tw_rc(islot,k)/10.**nn).ge.1.0 .and. &
                     (tw_rc(islot,k)/10.**nn).lt.10.0) goto 159
             enddo
 159         continue
             idx_c = INT(tw_rc(islot,k)/10.**n) + 10*(n-nic2) - (n-nic2)
             idx_c = MAX(1, MIN(idx_c, ntb_c))
            else
             idx_c = 1
            endif

           !prw_vcd(k) = MAX(DBLE(-rc(k)*orho*odt),                     &
           !           -tpc_wev(idx_d, idx_c, idx_n)*orho*odt)
            tw_prw_vcd(islot,k) = MAX(DBLE(-tw_rc(islot,k)*0.99*orho*odt), tw_prw_vcd(islot,k))
            tw_pnc_wcd(islot,k) = MAX(DBLE(-tw_nc(islot,k)*0.99*orho*odt),                &
                         DBLE(-tnc_wev(idx_d, idx_c, idx_n)*orho*odt))

           endif
          else
           tw_prw_vcd(islot,k) = -tw_rc(islot,k)*orho*odt
           tw_pnc_wcd(islot,k) = -tw_nc(islot,k)*orho*odt
          endif

!+---+-----------------------------------------------------------------+

          tw_qvten(islot,k) = tw_qvten(islot,k) - tw_prw_vcd(islot,k)
          tw_qcten(islot,k) = tw_qcten(islot,k) + tw_prw_vcd(islot,k)
          tw_ncten(islot,k) = tw_ncten(islot,k) + tw_pnc_wcd(islot,k)
          tw_nwfaten(islot,k) = tw_nwfaten(islot,k) - tw_pnc_wcd(islot,k)
          tw_tten(islot,k) = tw_tten(islot,k) + tw_lvap(islot,k)*tw_ocp(islot,k)*tw_prw_vcd(islot,k)*(1-IFDRY)
          tw_rc(islot,k) = MAX(R1, (tw_qc1d(islot,k) + DT*tw_qcten(islot,k))*tw_rho(islot,k))
          if (tw_rc(islot,k).eq.R1) tw_l_qc(islot,k) = .false.
          tw_nc(islot,k) = MAX(2., MIN((tw_nc1d(islot,k)+tw_ncten(islot,k)*DT)*tw_rho(islot,k), Nt_c_max))
          if (.NOT. is_aerosol_aware) tw_nc(islot,k) = Nt_c
          tw_qv(islot,k) = MAX(1.E-10, tw_qv1d(islot,k) + DT*tw_qvten(islot,k))
          tw_temp(islot,k) = tw_t1d(islot,k) + DT*tw_tten(islot,k)
          tw_rho(islot,k) = 0.622*tw_pres(islot,k)/(R*tw_temp(islot,k)*(tw_qv(islot,k)+0.622))
          tw_qvs(islot,k) = rslf(tw_pres(islot,k), tw_temp(islot,k))
          tw_ssatw(islot,k) = tw_qv(islot,k)/tw_qvs(islot,k) - 1.
         endif
      enddo

!+---+-----------------------------------------------------------------+
!.. If still subsaturated, allow rain to evaporate, following
!.. Srivastava & Coen (1992).
!+---+-----------------------------------------------------------------+
      do k = kts, kte
         if ( (tw_ssatw(islot,k).lt. -eps) .and. tw_l_qr(islot,k) &
                     .and. (.not.(tw_prw_vcd(islot,k).gt. 0.)) ) then
          tempc = tw_temp(islot,k) - 273.15
          otemp = 1./tw_temp(islot,k)
          orho = 1./tw_rho(islot,k)
          tw_rhof(islot,k) = SQRT(RHO_NOT*orho)
          tw_rhof2(islot,k) = SQRT(tw_rhof(islot,k))
          tw_diffu(islot,k) = 2.11E-5*(tw_temp(islot,k)/273.15)**1.94 * (101325./tw_pres(islot,k))
          if (tempc .ge. 0.0) then
             tw_visco(islot,k) = (1.718+0.0049*tempc)*1.0E-5
          else
             tw_visco(islot,k) = (1.718+0.0049*tempc-1.2E-5*tempc*tempc)*1.0E-5
          endif
          tw_vsc2(islot,k) = SQRT(tw_rho(islot,k)/tw_visco(islot,k))
          tw_lvap(islot,k) = lvap0 + (2106.0 - 4218.0)*tempc
          tw_tcond(islot,k) = (5.69 + 0.0168*tempc)*1.0E-5 * 418.936
          tw_ocp(islot,k) = 1./(Cp*(1.+0.887*tw_qv(islot,k)))

          rvs = tw_rho(islot,k)*tw_qvs(islot,k)
          rvs_p = rvs*otemp*(tw_lvap(islot,k)*otemp*oRv - 1.)
          rvs_pp = rvs * ( otemp*(tw_lvap(islot,k)*otemp*oRv - 1.) &
                          *otemp*(tw_lvap(islot,k)*otemp*oRv - 1.) &
                          + (-2.*tw_lvap(islot,k)*otemp*otemp*otemp*oRv) &
                          + otemp*otemp)
          gamsc = tw_lvap(islot,k)*tw_diffu(islot,k)/tw_tcond(islot,k) * rvs_p
          alphsc = 0.5*(gamsc/(1.+gamsc))*(gamsc/(1.+gamsc)) &
                     * rvs_pp/rvs_p * rvs/rvs_p
          alphsc = MAX(1.E-9, alphsc)
          xsat   = MIN(-1.E-9, tw_ssatw(islot,k))
          t1_evap = 2.*PI*( 1.0 - alphsc*xsat  &
                 + 2.*alphsc*alphsc*xsat*xsat  &
                 - 5.*alphsc*alphsc*alphsc*xsat*xsat*xsat ) &
                 / (1.+gamsc)

          lamr = 1./tw_ilamr(islot,k)
!..Rapidly eliminate near zero values when low humidity (<95%)
          if (tw_qv(islot,k)/tw_qvs(islot,k) .lt. 0.95 .AND. tw_rr(islot,k)*orho.le.1.E-8) then
          tw_prv_rev(islot,k) = tw_rr(islot,k)*orho*odts
          else
          tw_prv_rev(islot,k) = t1_evap*tw_diffu(islot,k)*(-tw_ssatw(islot,k))*tw_n0_r(islot,k)*rvs &
              * (t1_qr_ev*tw_ilamr(islot,k)**cre(10) &
              + t2_qr_ev*tw_vsc2(islot,k)*tw_rhof2(islot,k)*((lamr+0.5*fv_r)**(-cre(11))))
          rate_max = MIN((tw_rr(islot,k)*orho*odts), (tw_qvs(islot,k)-tw_qv(islot,k))*odts)
          tw_prv_rev(islot,k) = MIN(DBLE(rate_max), tw_prv_rev(islot,k)*orho)

!..TEST: G. Thompson  10 May 2013
!..Reduce the rain evaporation in same places as melting graupel occurs.
!..Rationale: falling and simultaneous melting graupel in subsaturated
!..regions will not melt as fast because particle temperature stays
!..at 0C.  Also not much shedding of the water from the graupel so
!..likely that the water-coated graupel evaporating much slower than
!..if the water was immediately shed off.
          IF (tw_prr_gml(islot,k).gt.0.0) THEN
             eva_factor = MIN(1.0, 0.01+(0.99-0.01)*(tempc/20.0))
             tw_prv_rev(islot,k) = tw_prv_rev(islot,k)*eva_factor
          ENDIF
          endif

          tw_pnr_rev(islot,k) = MIN(DBLE(tw_nr(islot,k)*0.99*orho*odts),                  &   ! RAIN2M
                       tw_prv_rev(islot,k) * tw_nr(islot,k)/tw_rr(islot,k))

          tw_qrten(islot,k) = tw_qrten(islot,k) - tw_prv_rev(islot,k)
          tw_qvten(islot,k) = tw_qvten(islot,k) + tw_prv_rev(islot,k)
          tw_nrten(islot,k) = tw_nrten(islot,k) - tw_pnr_rev(islot,k)
          tw_nwfaten(islot,k) = tw_nwfaten(islot,k) + tw_pnr_rev(islot,k)
          tw_tten(islot,k) = tw_tten(islot,k) - tw_lvap(islot,k)*tw_ocp(islot,k)*tw_prv_rev(islot,k)*(1-IFDRY)

          tw_rr(islot,k) = MAX(R1, (tw_qr1d(islot,k) + DT*tw_qrten(islot,k))*tw_rho(islot,k))
          tw_qv(islot,k) = MAX(1.E-10, tw_qv1d(islot,k) + DT*tw_qvten(islot,k))
          tw_nr(islot,k) = MAX(R2, (tw_nr1d(islot,k) + DT*tw_nrten(islot,k))*tw_rho(islot,k))
          tw_temp(islot,k) = tw_t1d(islot,k) + DT*tw_tten(islot,k)
          tw_rho(islot,k) = 0.622*tw_pres(islot,k)/(R*tw_temp(islot,k)*(tw_qv(islot,k)+0.622))
         endif
      enddo
#if ( WRF_CHEM == 1 )
      if( wetscav_on ) then
        do k = kts, kte
          tw_evapprod(islot,k) = tw_prv_rev(islot,k) - (min(zeroD0,tw_prs_sde(islot,k)) + &
                                      min(zeroD0,tw_prg_gde(islot,k)))
          tw_rainprod(islot,k) = tw_prr_wau(islot,k) + tw_prr_rcw(islot,k) + tw_prs_scw(islot,k) + &
                                     tw_prg_scw(islot,k) + tw_prs_iau(islot,k) + &
                                     tw_prg_gcw(islot,k) + tw_prs_sci(islot,k) + &
                                     tw_pri_rci(islot,k)
        enddo
      endif
#endif

!+---+-----------------------------------------------------------------+
!..Find max terminal fallspeed (distribution mass-weighted mean
!.. velocity) and use it to determine if we need to split the timestep
!.. (var nstep>1).  Either way, only bother to do sedimentation below
!.. 1st level that contains any sedimenting particles (k=ksed1 on down).
!.. New in v3.0+ is computing separate for rain, ice, snow, and
!.. graupel species thus making code faster with credit to J. Schmidt.
!+---+-----------------------------------------------------------------+
      nstep = 0
      DO n = 1, 5
         onstep(n) = 1.0
      ENDDO
      DO n = 1, 5
         ksed1(n) = 1
      ENDDO
      do k = kte+1, kts, -1
         tw_vtrk(islot,k) = 0.
         tw_vtnrk(islot,k) = 0.
         tw_vtik(islot,k) = 0.
         tw_vtnik(islot,k) = 0.
         tw_vtsk(islot,k) = 0.
         tw_vtgk(islot,k) = 0.
         tw_vtngk(islot,k) = 0.
         tw_vtck(islot,k) = 0.
         tw_vtnck(islot,k) = 0.
      enddo

      has_sediment = .false.
      DO k = kts, kte
         IF (tw_l_qr(islot,k) .eqv. .true.) has_sediment = .true.
      ENDDO
      if (has_sediment) then
      do k = kte, kts, -1
         vtr = 0.
         tw_rhof(islot,k) = SQRT(RHO_NOT/tw_rho(islot,k))

         if (tw_rr(islot,k).gt. R1) then
          lamr = (am_r*crg(3)*org2*tw_nr(islot,k)/tw_rr(islot,k))**obmr
          vtr = tw_rhof(islot,k)*av_r*crg(6)*org3 * lamr**cre(3)                 &
                      *((lamr+fv_r)**(-cre(6)))
          tw_vtrk(islot,k) = vtr
! First below is technically correct:
!         vtr = rhof(k)*av_r*crg(5)*org2 * lamr**cre(2)                 &
!                     *((lamr+fv_r)**(-cre(5)))
! Test: make number fall faster (but still slower than mass)
! Goal: less prominent size sorting
          vtr = tw_rhof(islot,k)*av_r*crg(7)/crg(12) * lamr**cre(12)             &
                      *((lamr+fv_r)**(-cre(7)))
          tw_vtnrk(islot,k) = vtr
         else
          tw_vtrk(islot,k) = tw_vtrk(islot,k+1)
          tw_vtnrk(islot,k) = tw_vtnrk(islot,k+1)
         endif

         if (MAX(tw_vtrk(islot,k),tw_vtnrk(islot,k)) .gt. 1.E-3) then
            ksed1(1) = MAX(ksed1(1), k)
            delta_tp = tw_dz1d(islot,k)/(MAX(tw_vtrk(islot,k),tw_vtnrk(islot,k)))
            nstep = MAX(nstep, INT(DT/delta_tp + 1.))
         endif
      enddo
      if (ksed1(1) .eq. kte) ksed1(1) = kte-1
      if (nstep .gt. 0) onstep(1) = 1./REAL(nstep)
      endif

!+---+-----------------------------------------------------------------+

      has_sediment = .false.
      DO k = kts, kte
         IF (tw_l_qc(islot,k) .eqv. .true.) has_sediment = .true.
      ENDDO
      if (has_sediment) then
      hgt_agl = 0.
      do k = kts, kte-1
         if (tw_rc(islot,k) .gt. R2) ksed1(5) = k
         hgt_agl = hgt_agl + tw_dz1d(islot,k)
         if (hgt_agl .gt. 500.0) goto 151
      enddo
 151  continue

      do k = ksed1(5), kts, -1
         vtc = 0.
         if (tw_rc(islot,k) .gt. R1 .and. tw_w1d(islot,k) .lt. 1.E-1) then
          nu_c = MIN(15, NINT(1000.E6/tw_nc(islot,k)) + 2)
          lamc = (tw_nc(islot,k)*am_r*ccg(2,nu_c)*ocg1(nu_c)/tw_rc(islot,k))**obmr
          ilamc = 1./lamc
          vtc = tw_rhof(islot,k)*av_c*ccg(5,nu_c)*ocg2(nu_c) * ilamc**bv_c
          tw_vtck(islot,k) = vtc
          vtc = tw_rhof(islot,k)*av_c*ccg(4,nu_c)*ocg1(nu_c) * ilamc**bv_c
          tw_vtnck(islot,k) = vtc
         endif
      enddo
      endif

!+---+-----------------------------------------------------------------+

      if (.not. iiwarm) then

       has_sediment = .false.
       DO k = kts, kte
          IF (tw_l_qi(islot,k) .eqv. .true.) has_sediment = .true.
       ENDDO
       if (has_sediment) then
       nstep = 0
       do k = kte, kts, -1
          vti = 0.

          if (tw_ri(islot,k).gt. R1) then
           lami = (am_i*cig(2)*oig1*tw_ni(islot,k)/tw_ri(islot,k))**obmi
           ilami = 1./lami
           vti = tw_rhof(islot,k)*av_i*cig(3)*oig2 * ilami**bv_i
           tw_vtik(islot,k) = vti
! First below is technically correct:
!          vti = rhof(k)*av_i*cig(4)*oig1 * ilami**bv_i
! Goal: less prominent size sorting
           vti = tw_rhof(islot,k)*av_i*cig(6)/cig(7) * ilami**bv_i
           tw_vtnik(islot,k) = vti
          else
           tw_vtik(islot,k) = tw_vtik(islot,k+1)
           tw_vtnik(islot,k) = tw_vtnik(islot,k+1)
          endif

          if (tw_vtik(islot,k) .gt. 1.E-3) then
             ksed1(2) = MAX(ksed1(2), k)
             delta_tp = tw_dz1d(islot,k)/tw_vtik(islot,k)
             nstep = MAX(nstep, INT(DT/delta_tp + 1.))
          endif
       enddo
       if (ksed1(2) .eq. kte) ksed1(2) = kte-1
       if (nstep .gt. 0) onstep(2) = 1./REAL(nstep)
       endif

!+---+-----------------------------------------------------------------+

       has_sediment = .false.
       DO k = kts, kte
          IF (tw_l_qs(islot,k) .eqv. .true.) has_sediment = .true.
       ENDDO
       if (has_sediment) then
       nstep = 0
       do k = kte, kts, -1
          vts = 0.

          if (tw_rs(islot,k).gt. R1) then
           xDs = tw_smoc(islot,k) / tw_smob(islot,k)
           Mrat = 1./xDs
           ils1 = 1./(Mrat*Lam0 + fv_s)
           ils2 = 1./(Mrat*Lam1 + fv_s)
           t1_vts = Kap0*csg(4)*ils1**cse(4)
           t2_vts = Kap1*Mrat**mu_s*csg(10)*ils2**cse(10)
           ils1 = 1./(Mrat*Lam0)
           ils2 = 1./(Mrat*Lam1)
           t3_vts = Kap0*csg(1)*ils1**cse(1)
           t4_vts = Kap1*Mrat**mu_s*csg(7)*ils2**cse(7)
           vts = tw_rhof(islot,k)*av_s * (t1_vts+t2_vts)/(t3_vts+t4_vts)
           if (tw_prr_sml(islot,k) .gt. 0.0) then 
            SR = tw_rs(islot,k)/(tw_rs(islot,k)+tw_rr(islot,k))
            tw_vtsk(islot,k) = vts*SR + (1.-SR)*tw_vtrk(islot,k)
           else
            tw_vtsk(islot,k) = vts*tw_vts_boost(islot,k)
           endif
          else
            tw_vtsk(islot,k) = tw_vtsk(islot,k+1)
          endif

          if (tw_vtsk(islot,k) .gt. 1.E-3) then
             ksed1(3) = MAX(ksed1(3), k)
             delta_tp = tw_dz1d(islot,k)/tw_vtsk(islot,k)
             nstep = MAX(nstep, INT(DT/delta_tp + 1.))
          endif
       enddo
       if (ksed1(3) .eq. kte) ksed1(3) = kte-1
       if (nstep .gt. 0) onstep(3) = 1./REAL(nstep)
       endif

!+---+-----------------------------------------------------------------+

       has_sediment = .false.
       DO k = kts, kte
          IF (tw_l_qg(islot,k) .eqv. .true.) has_sediment = .true.
       ENDDO
       if (has_sediment) then
       nstep = 0
       do k = kte, kts, -1
          vtg = 0.

          if (tw_rg(islot,k).gt. R1) then
           if (is_hail_aware) then
              xrho_g = MAX(rho_g(1),MIN(tw_rg(islot,k)/tw_rho(islot,k)/tw_rb(islot,k),rho_g(NRHG)))
              afall = a_coeff*((4.0*xrho_g*9.8)/(3.0*tw_rho(islot,k)))**b_coeff
              afall = afall * tw_visco(islot,k)**(1.0-2.0*b_coeff)
           else
              afall = av_g_old
              bfall = bv_g_old
           endif
           vtg = tw_rhof(islot,k)*afall*cgg(6,tw_idx_bg(islot,k))*ogg3 * tw_ilamg(islot,k)**bfall
            tw_vtgk(islot,k) = vtg
! Goal: less prominent size sorting
!    the ELSE section below is technically (mathematically) correct:
           if (mu_g .eq. 0) then
              vtg = tw_rhof(islot,k)*afall*cgg(7,tw_idx_bg(islot,k))/cgg(12,tw_idx_bg(islot,k)) * tw_ilamg(islot,k)**bfall
           else
              vtg = tw_rhof(islot,k)*afall*cgg(8,tw_idx_bg(islot,k))*ogg2 * tw_ilamg(islot,k)**bfall
           endif
           tw_vtngk(islot,k) = vtg
          else
            tw_vtgk(islot,k) = tw_vtgk(islot,k+1)
           tw_vtngk(islot,k) = tw_vtngk(islot,k+1)
          endif

          if (tw_vtgk(islot,k) .gt. 1.E-3) then
             ksed1(4) = MAX(ksed1(4), k)
             delta_tp = tw_dz1d(islot,k)/tw_vtgk(islot,k)
             nstep = MAX(nstep, INT(DT/delta_tp + 1.))
          endif
       enddo
       if (ksed1(4) .eq. kte) ksed1(4) = kte-1
       if (nstep .gt. 0) onstep(4) = 1./REAL(nstep)
       endif
      endif

!+---+-----------------------------------------------------------------+
!..Sedimentation of mixing ratio is the integral of v(D)*m(D)*N(D)*dD,
!.. whereas neglect m(D) term for number concentration.  Therefore,
!.. cloud ice has proper differential sedimentation.
!+---+-----------------------------------------------------------------+

      has_sediment = .false.
      DO k = kts, kte
         IF (tw_l_qr(islot,k) .eqv. .true.) has_sediment = .true.
      ENDDO
      if (has_sediment) then
      nstep = NINT(1./onstep(1))
      do n = 1, nstep
         do k = kte, kts, -1
            tw_sed_r(islot,k) = tw_vtrk(islot,k)*tw_rr(islot,k)
            tw_sed_n(islot,k) = tw_vtnrk(islot,k)*tw_nr(islot,k)
         enddo
         k = kte
         odzq = 1./tw_dz1d(islot,k)
         orho = 1./tw_rho(islot,k)
         tw_qrten(islot,k) = tw_qrten(islot,k) - tw_sed_r(islot,k)*odzq*onstep(1)*orho
         tw_nrten(islot,k) = tw_nrten(islot,k) - tw_sed_n(islot,k)*odzq*onstep(1)*orho
         tw_rr(islot,k) = MAX(R1, tw_rr(islot,k) - tw_sed_r(islot,k)*odzq*DT*onstep(1))
         tw_nr(islot,k) = MAX(R2, tw_nr(islot,k) - tw_sed_n(islot,k)*odzq*DT*onstep(1))
         do k = ksed1(1), kts, -1
            odzq = 1./tw_dz1d(islot,k)
            orho = 1./tw_rho(islot,k)
            tw_qrten(islot,k) = tw_qrten(islot,k) + (tw_sed_r(islot,k+1)-tw_sed_r(islot,k))                 &
                                               *odzq*onstep(1)*orho
            tw_nrten(islot,k) = tw_nrten(islot,k) + (tw_sed_n(islot,k+1)-tw_sed_n(islot,k))                 &
                                               *odzq*onstep(1)*orho
            tw_rr(islot,k) = MAX(R1, tw_rr(islot,k) + (tw_sed_r(islot,k+1)-tw_sed_r(islot,k)) &
                                           *odzq*DT*onstep(1))
            tw_nr(islot,k) = MAX(R2, tw_nr(islot,k) + (tw_sed_n(islot,k+1)-tw_sed_n(islot,k)) &
                                           *odzq*DT*onstep(1))
         enddo

         if (tw_rr(islot,kts).gt.R1*1000.) &
         pptrain = pptrain + tw_sed_r(islot,kts)*DT*onstep(1)
      enddo
      endif

!+---+-----------------------------------------------------------------+

      has_sediment = .false.
      DO k = kts, kte
         IF (tw_l_qc(islot,k) .eqv. .true.) has_sediment = .true.
      ENDDO
      if (has_sediment) then
      do k = kte, kts, -1
         tw_sed_c(islot,k) = tw_vtck(islot,k)*tw_rc(islot,k)
         tw_sed_n(islot,k) = tw_vtnck(islot,k)*tw_nc(islot,k)
      enddo
      do k = ksed1(5), kts, -1
         odzq = 1./tw_dz1d(islot,k)
         orho = 1./tw_rho(islot,k)
         tw_qcten(islot,k) = tw_qcten(islot,k) + (tw_sed_c(islot,k+1)-tw_sed_c(islot,k)) *odzq*orho
         tw_ncten(islot,k) = tw_ncten(islot,k) + (tw_sed_n(islot,k+1)-tw_sed_n(islot,k)) *odzq*orho
         tw_rc(islot,k) = MAX(R1, tw_rc(islot,k) + (tw_sed_c(islot,k+1)-tw_sed_c(islot,k)) *odzq*DT)
         tw_nc(islot,k) = MAX(10., tw_nc(islot,k) + (tw_sed_n(islot,k+1)-tw_sed_n(islot,k)) *odzq*DT)
      enddo
      endif

!+---+-----------------------------------------------------------------+

      has_sediment = .false.
      DO k = kts, kte
         IF (tw_l_qi(islot,k) .eqv. .true.) has_sediment = .true.
      ENDDO
      if (has_sediment) then
      nstep = NINT(1./onstep(2))
      do n = 1, nstep
         do k = kte, kts, -1
            tw_sed_i(islot,k) = tw_vtik(islot,k)*tw_ri(islot,k)
            tw_sed_n(islot,k) = tw_vtnik(islot,k)*tw_ni(islot,k)
         enddo
         k = kte
         odzq = 1./tw_dz1d(islot,k)
         orho = 1./tw_rho(islot,k)
         tw_qiten(islot,k) = tw_qiten(islot,k) - tw_sed_i(islot,k)*odzq*onstep(2)*orho
         tw_niten(islot,k) = tw_niten(islot,k) - tw_sed_n(islot,k)*odzq*onstep(2)*orho
         tw_ri(islot,k) = MAX(R1, tw_ri(islot,k) - tw_sed_i(islot,k)*odzq*DT*onstep(2))
         tw_ni(islot,k) = MAX(R2, tw_ni(islot,k) - tw_sed_n(islot,k)*odzq*DT*onstep(2))
         do k = ksed1(2), kts, -1
            odzq = 1./tw_dz1d(islot,k)
            orho = 1./tw_rho(islot,k)
            tw_qiten(islot,k) = tw_qiten(islot,k) + (tw_sed_i(islot,k+1)-tw_sed_i(islot,k))                 &
                                               *odzq*onstep(2)*orho
            tw_niten(islot,k) = tw_niten(islot,k) + (tw_sed_n(islot,k+1)-tw_sed_n(islot,k))                 &
                                               *odzq*onstep(2)*orho
            tw_ri(islot,k) = MAX(R1, tw_ri(islot,k) + (tw_sed_i(islot,k+1)-tw_sed_i(islot,k)) &
                                           *odzq*DT*onstep(2))
            tw_ni(islot,k) = MAX(R2, tw_ni(islot,k) + (tw_sed_n(islot,k+1)-tw_sed_n(islot,k)) &
                                           *odzq*DT*onstep(2))
         enddo

         if (tw_ri(islot,kts).gt.R1*1000.) &
         pptice = pptice + tw_sed_i(islot,kts)*DT*onstep(2)
      enddo
      endif

!+---+-----------------------------------------------------------------+

      has_sediment = .false.
      DO k = kts, kte
         IF (tw_l_qs(islot,k) .eqv. .true.) has_sediment = .true.
      ENDDO
      if (has_sediment) then
      nstep = NINT(1./onstep(3))
      do n = 1, nstep
         do k = kte, kts, -1
            tw_sed_s(islot,k) = tw_vtsk(islot,k)*tw_rs(islot,k)
         enddo
         k = kte
         odzq = 1./tw_dz1d(islot,k)
         orho = 1./tw_rho(islot,k)
         tw_qsten(islot,k) = tw_qsten(islot,k) - tw_sed_s(islot,k)*odzq*onstep(3)*orho
         tw_rs(islot,k) = MAX(R1, tw_rs(islot,k) - tw_sed_s(islot,k)*odzq*DT*onstep(3))
         do k = ksed1(3), kts, -1
            odzq = 1./tw_dz1d(islot,k)
            orho = 1./tw_rho(islot,k)
            tw_qsten(islot,k) = tw_qsten(islot,k) + (tw_sed_s(islot,k+1)-tw_sed_s(islot,k))                 &
                                               *odzq*onstep(3)*orho
            tw_rs(islot,k) = MAX(R1, tw_rs(islot,k) + (tw_sed_s(islot,k+1)-tw_sed_s(islot,k)) &
                                           *odzq*DT*onstep(3))
         enddo

         if (tw_rs(islot,kts).gt.R1*1000.) &
         pptsnow = pptsnow + tw_sed_s(islot,kts)*DT*onstep(3)
      enddo
      endif

!+---+-----------------------------------------------------------------+

      has_sediment = .false.
      DO k = kts, kte
         IF (tw_l_qg(islot,k) .eqv. .true.) has_sediment = .true.
      ENDDO
      if (has_sediment) then
      nstep = NINT(1./onstep(4))
      do n = 1, nstep
         do k = kte, kts, -1
            tw_sed_g(islot,k) = tw_vtgk(islot,k)*tw_rg(islot,k)
            tw_sed_n(islot,k) = tw_vtngk(islot,k)*tw_ng(islot,k)
            tw_sed_b(islot,k) = tw_vtgk(islot,k)*tw_rb(islot,k)
         enddo
         k = kte
         odzq = 1./tw_dz1d(islot,k)
         orho = 1./tw_rho(islot,k)
         tw_qgten(islot,k) = tw_qgten(islot,k) - tw_sed_g(islot,k)*odzq*onstep(4)*orho
         tw_ngten(islot,k) = tw_ngten(islot,k) - tw_sed_n(islot,k)*odzq*onstep(4)*orho
         tw_qbten(islot,k) = tw_qbten(islot,k) - tw_sed_b(islot,k)*odzq*onstep(4)
         tw_rg(islot,k) = MAX(R1, tw_rg(islot,k) - tw_sed_g(islot,k)*odzq*DT*onstep(4))
         tw_ng(islot,k) = MAX(R2, tw_ng(islot,k) - tw_sed_n(islot,k)*odzq*DT*onstep(4))
         tw_rb(islot,k) = MAX(R1/tw_rho(islot,k)/rho_g(NRHG), tw_rb(islot,k) - tw_sed_b(islot,k)*odzq*DT*onstep(4))
         do k = ksed1(4), kts, -1
            odzq = 1./tw_dz1d(islot,k)
            orho = 1./tw_rho(islot,k)
            tw_qgten(islot,k) = tw_qgten(islot,k) + (tw_sed_g(islot,k+1)-tw_sed_g(islot,k))                 &
                                               *odzq*onstep(4)*orho
            tw_ngten(islot,k) = tw_ngten(islot,k) + (tw_sed_n(islot,k+1)-tw_sed_n(islot,k))                 &
                                               *odzq*onstep(4)*orho
            tw_qbten(islot,k) = tw_qbten(islot,k) + (tw_sed_b(islot,k+1)-tw_sed_b(islot,k))                 &
                                               *odzq*onstep(4)
            tw_rg(islot,k) = MAX(R1, tw_rg(islot,k) + (tw_sed_g(islot,k+1)-tw_sed_g(islot,k)) &
                                           *odzq*DT*onstep(4))
            tw_ng(islot,k) = MAX(R2, tw_ng(islot,k) + (tw_sed_n(islot,k+1)-tw_sed_n(islot,k)) &
                                           *odzq*DT*onstep(4))
            tw_rb(islot,k) = MAX(tw_rg(islot,k)/tw_rho(islot,k)/rho_g(NRHG), tw_rb(islot,k) + (tw_sed_b(islot,k+1)-tw_sed_b(islot,k))  &
                                           *odzq*DT*onstep(4))
         enddo

         if (tw_rg(islot,kts).gt.R1*1000.) &
         pptgraul = pptgraul + tw_sed_g(islot,kts)*DT*onstep(4)
      enddo
      endif

!+---+-----------------------------------------------------------------+
!.. Instantly melt any cloud ice into cloud water if above 0C and
!.. instantly freeze any cloud water found below HGFR.
!+---+-----------------------------------------------------------------+
      if (.not. iiwarm) then
      do k = kts, kte
         xri = MAX(0.0, tw_qi1d(islot,k) + tw_qiten(islot,k)*DT)
         if ( (tw_temp(islot,k).gt. T_0) .and. (xri.gt. 0.0) ) then
          tw_qcten(islot,k) = tw_qcten(islot,k) + xri*odt
          tw_ncten(islot,k) = tw_ncten(islot,k) + tw_ni1d(islot,k)*odt
          tw_qiten(islot,k) = tw_qiten(islot,k) - xri*odt
          tw_niten(islot,k) = -tw_ni1d(islot,k)*odt
          tw_tten(islot,k) = tw_tten(islot,k) - lfus*tw_ocp(islot,k)*xri*odt*(1-IFDRY)
         endif

         xrc = MAX(0.0, tw_qc1d(islot,k) + tw_qcten(islot,k)*DT)
         if ( (tw_temp(islot,k).lt. HGFR) .and. (xrc.gt. 0.0) ) then
          lfus2 = lsub - tw_lvap(islot,k)
          xnc = tw_nc1d(islot,k) + tw_ncten(islot,k)*DT
          tw_qiten(islot,k) = tw_qiten(islot,k) + xrc*odt
          tw_niten(islot,k) = tw_niten(islot,k) + xnc*odt
          tw_qcten(islot,k) = tw_qcten(islot,k) - xrc*odt
          tw_ncten(islot,k) = tw_ncten(islot,k) - xnc*odt
          tw_tten(islot,k) = tw_tten(islot,k) + lfus2*tw_ocp(islot,k)*xrc*odt*(1-IFDRY)
         endif
      enddo
      endif

!+---+-----------------------------------------------------------------+
!.. All tendencies computed, apply and pass back final values to parent.
!+---+-----------------------------------------------------------------+
      do k = kts, kte
         tw_t1d(islot,k)  = tw_t1d(islot,k) + tw_tten(islot,k)*DT
         tw_qv1d(islot,k) = MAX(1.E-10, tw_qv1d(islot,k) + tw_qvten(islot,k)*DT)
         tw_qc1d(islot,k) = tw_qc1d(islot,k) + tw_qcten(islot,k)*DT
         tw_nc1d(islot,k) = MAX(2./tw_rho(islot,k), MIN(tw_nc1d(islot,k) + tw_ncten(islot,k)*DT, Nt_c_max))
         if (is_aerosol_aware) then
            if (aer_init_opt .lt. 2) then
               tw_nwfa1d(islot,k) = MAX(11.1E6, MIN(9999.E6,                           &
                             (tw_nwfa1d(islot,k)+tw_nwfaten(islot,k)*DT)))
               tw_nifa1d(islot,k) = MAX(naIN1*0.01, MIN(9999.E6,                       &
                             (tw_nifa1d(islot,k)+tw_nifaten(islot,k)*DT)))
               if (wif_input_opt .eq. 2) then
                  tw_nbca1d(islot,k) = MAX(5.55E6, MIN(9999.E6,                        &
                                (tw_nbca1d(islot,k)+tw_nbcaten(islot,k)*DT)))
               else
                  tw_nbca1d(islot,k) = 0.0
               endif
            else
               tw_nwfa1d(islot,k) = MAX(0.0, (tw_nwfa1d(islot,k)+tw_nwfaten(islot,k)*DT))
               tw_nifa1d(islot,k) = MAX(0.0, (tw_nifa1d(islot,k)+tw_nifaten(islot,k)*DT))
               if (wif_input_opt .eq. 2) then
                  tw_nbca1d(islot,k) = MAX(0.0, (tw_nbca1d(islot,k)+tw_nbcaten(islot,k)*DT))
               else
                  tw_nbca1d(islot,k) = 0.0
               endif
            endif
         else
            tw_nwfa1d(islot,k) = MAX(11.1E6, MIN(9999.E6,                           &
                          (tw_nwfa1d(islot,k)+tw_nwfaten(islot,k)*DT)))
            tw_nifa1d(islot,k) = MAX(naIN1*0.01, MIN(9999.E6,                       &
                          (tw_nifa1d(islot,k)+tw_nifaten(islot,k)*DT)))
            tw_nbca1d(islot,k) = MAX(5.55E6, MIN(9999.E6,                           &
                          (tw_nbca1d(islot,k)+tw_nbcaten(islot,k)*DT)))
         endif

         if (tw_qc1d(islot,k) .le. R1) then
           tw_qc1d(islot,k) = 0.0
           tw_nc1d(islot,k) = 0.0
         else
           nu_c = MIN(15, NINT(1000.E6/(tw_nc1d(islot,k)*tw_rho(islot,k))) + 2)
           lamc = (am_r*ccg(2,nu_c)*ocg1(nu_c)*tw_nc1d(islot,k)/tw_qc1d(islot,k))**obmr
           xDc = (bm_r + nu_c + 1.) / lamc
           if (xDc.lt. D0c) then
            lamc = cce(2,nu_c)/D0c
           elseif (xDc.gt. D0r*2.) then
            lamc = cce(2,nu_c)/(D0r*2.)
           endif
           tw_nc1d(islot,k) = MIN(ccg(1,nu_c)*ocg2(nu_c)*tw_qc1d(islot,k)/am_r*lamc**bm_r,&
                         DBLE(Nt_c_max)/tw_rho(islot,k))
         endif

         tw_qi1d(islot,k) = tw_qi1d(islot,k) + tw_qiten(islot,k)*DT
         tw_ni1d(islot,k) = MAX(R2/tw_rho(islot,k), tw_ni1d(islot,k) + tw_niten(islot,k)*DT)
         if (tw_qi1d(islot,k) .le. R1) then
           tw_qi1d(islot,k) = 0.0
           tw_ni1d(islot,k) = 0.0
         else
           lami = (am_i*cig(2)*oig1*tw_ni1d(islot,k)/tw_qi1d(islot,k))**obmi
           ilami = 1./lami
           xDi = (bm_i + mu_i + 1.) * ilami
           if (xDi.lt. 5.E-6) then
            lami = cie(2)/5.E-6
           elseif (xDi.gt. 300.E-6) then
            lami = cie(2)/300.E-6
           endif
           tw_ni1d(islot,k) = MIN(cig(1)*oig2*tw_qi1d(islot,k)/am_i*lami**bm_i,           &
                         999.D3/tw_rho(islot,k))
         endif
         tw_qr1d(islot,k) = tw_qr1d(islot,k) + tw_qrten(islot,k)*DT
         tw_nr1d(islot,k) = MAX(R2/tw_rho(islot,k), tw_nr1d(islot,k) + tw_nrten(islot,k)*DT)
         if (tw_qr1d(islot,k) .le. R1) then
           tw_qr1d(islot,k) = 0.0
           tw_nr1d(islot,k) = 0.0
         else
           lamr = (am_r*crg(3)*org2*tw_nr1d(islot,k)/tw_qr1d(islot,k))**obmr
           tw_mvd_r(islot,k) = (3.0 + mu_r + 0.672) / lamr
           if (tw_mvd_r(islot,k) .gt. 2.5E-3) then
              tw_mvd_r(islot,k) = 2.5E-3
           elseif (tw_mvd_r(islot,k) .lt. D0r*0.75) then
              tw_mvd_r(islot,k) = D0r*0.75
           endif
           lamr = (3.0 + mu_r + 0.672) / tw_mvd_r(islot,k)
           tw_nr1d(islot,k) = crg(2)*org3*tw_qr1d(islot,k)*lamr**bm_r / am_r
         endif
         tw_qs1d(islot,k) = tw_qs1d(islot,k) + tw_qsten(islot,k)*DT
         if (tw_qs1d(islot,k) .le. R1) tw_qs1d(islot,k) = 0.0
         tw_qg1d(islot,k) = tw_qg1d(islot,k) + tw_qgten(islot,k)*DT
         tw_ng1d(islot,k) = MAX(R2/tw_rho(islot,k), tw_ng1d(islot,k) + tw_ngten(islot,k)*DT)
         if (tw_qg1d(islot,k) .le. R1) then
           tw_qg1d(islot,k) = 0.0
           tw_ng1d(islot,k) = 0.0
           tw_qb1d(islot,k) = 0.0
         else
           tw_qb1d(islot,k) = MAX(tw_qg1d(islot,k)/rho_g(NRHG), tw_qb1d(islot,k) + tw_qbten(islot,k)*DT)
           tw_qb1d(islot,k) = MIN(tw_qg1d(islot,k)/rho_g(1), tw_qb1d(islot,k))
           tw_idx_bg(islot,k) = MAX(1,MIN(NINT(tw_qg1d(islot,k)/tw_qb1d(islot,k) *0.01)+1,NRHG))
           if (.not. is_hail_aware) tw_idx_bg(islot,k) = idx_bg1
           lamg = (am_g(tw_idx_bg(islot,k))*cgg(3,1)*ogg2*tw_ng1d(islot,k)/tw_qg1d(islot,k))**obmg
           tw_mvd_g(islot,k) = (3.0 + mu_g + 0.672) / lamg
           if (tw_mvd_g(islot,k) .gt. 25.4E-3) then
              tw_mvd_g(islot,k) = 25.4E-3
           elseif (tw_mvd_g(islot,k) .lt. D0r) then
              tw_mvd_g(islot,k) = D0r
           endif
           lamg = (3.0 + mu_g + 0.672) / tw_mvd_g(islot,k)
           tw_ng1d(islot,k) = cgg(2,1)*ogg3*tw_qg1d(islot,k)*lamg**bm_g / am_g(tw_idx_bg(islot,k))
         endif

      enddo

      end subroutine mp_thompson
!+---+-----------------------------------------------------------------+
!ctrlL
!+---+-----------------------------------------------------------------+
!..Creation of the lookup tables and support functions found below here.
!+---+-----------------------------------------------------------------+
!..Rain collecting graupel (and inverse).  Explicit CE integration.
!+---+-----------------------------------------------------------------+

      subroutine qr_acr_qg(NRHGtable)

      USE module_timing
      implicit none
      
      INTEGER, INTENT(IN) ::NRHGtable

!..Local variables
      INTEGER:: i, j, k, m, n, n2, n3, idx_bg
      INTEGER:: km, km_s, km_e
      DOUBLE PRECISION, DIMENSION(nbg):: N_g
      DOUBLE PRECISION, DIMENSION(nbg,NRHGtable):: vg
      DOUBLE PRECISION, DIMENSION(nbr):: vr, N_r
      DOUBLE PRECISION:: N0_r, N0_g, lam_exp, lamg, lamr
      DOUBLE PRECISION:: massg, massr, dvg, dvr, t1, t2, z1, z2, y1, y2
      LOGICAL force_read_thompson, write_thompson_tables, write_thompson_mp38table
      LOGICAL lexist,lopen
      INTEGER good
      LOGICAL, EXTERNAL :: wrf_dm_on_monitor
      CHARACTER (LEN=20):: qr_acr_qg_name
!+---+

      CALL nl_get_force_read_thompson(1,force_read_thompson)
      CALL nl_get_write_thompson_tables(1,write_thompson_tables)
      CALL nl_get_write_thompson_mp38table(1,write_thompson_mp38table)

      if (is_hail_aware) then
         ! Table for mp=38
         ! V1: new table dimension (NRHG), computes all, rho_g(1:NRHG)
         qr_acr_qg_name="qr_acr_qg_mp38V1.dat"
      else
         ! Table for mp=8 or mp=28
         ! V4: new table dimension (NRHG), computes only rho_g(idx_bg1)
         qr_acr_qg_name="qr_acr_qg_V4.dat" 
   endif

      good = 0
      IF ( wrf_dm_on_monitor() ) THEN
        INQUIRE(FILE=qr_acr_qg_name,EXIST=lexist)
        IF ( lexist ) THEN
          CALL wrf_message("ThompMP: read "//qr_acr_qg_name//" instead of computing")
          OPEN(63,file=qr_acr_qg_name,form="unformatted",err=1234)
          READ(63,err=1234) tcg_racg
          READ(63,err=1234) tmr_racg
          READ(63,err=1234) tcr_gacr
          !READ(63,err=1234) tmg_gacr
          READ(63,err=1234) tnr_racg
          READ(63,err=1234) tnr_gacr
          good = 1
 1234     CONTINUE
          IF ( good .NE. 1 ) THEN
            INQUIRE(63,opened=lopen)
            IF (lopen) THEN
              IF( force_read_thompson ) THEN
                CALL wrf_error_fatal("Error reading "//qr_acr_qg_name//". Aborting because force_read_thompson is .true.")
              ENDIF
              CLOSE(63)
            ELSE
              IF( force_read_thompson ) THEN
                CALL wrf_error_fatal("Error opening "//qr_acr_qg_name//". Aborting because force_read_thompson is .true.")
              ENDIF
            ENDIF
          ELSE
            INQUIRE(63,OPENED=lopen)
            IF (lopen) THEN
              CLOSE(63)
            ENDIF
          ENDIF
        ELSE
          IF( force_read_thompson ) THEN
            CALL wrf_error_fatal("Non-existent "//qr_acr_qg_name//". Aborting because force_read_thompson is .true.")
          ENDIF
          IF( (is_hail_aware) .AND. (.NOT. write_thompson_mp38table)) THEN
            CALL wrf_error_fatal("Non-existent "//qr_acr_qg_name//". Aborting because write_thompson_mp38table is .false.")
          ENDIF
        ENDIF
      ENDIF
#if defined(DM_PARALLEL) && !defined(STUBMPI)
      CALL wrf_dm_bcast_integer(good,1)
#endif

      IF ( good .EQ. 1 ) THEN
#if defined(DM_PARALLEL) && !defined(STUBMPI)
        CALL wrf_dm_bcast_double(tcg_racg,SIZE(tcg_racg))
        CALL wrf_dm_bcast_double(tmr_racg,SIZE(tmr_racg))
        CALL wrf_dm_bcast_double(tcr_gacr,SIZE(tcr_gacr))
        !CALL wrf_dm_bcast_double(tmg_gacr,SIZE(tmg_gacr))
        CALL wrf_dm_bcast_double(tnr_racg,SIZE(tnr_racg))
        CALL wrf_dm_bcast_double(tnr_gacr,SIZE(tnr_gacr))
#endif
      ELSE
        CALL wrf_message("ThompMP: computing qr_acr_qg table: "//qr_acr_qg_name)
!+---+-----------------------------------------------------------------+
        CALL start_timing

        do n2 = 1, nbr
!        vr(n2) = av_r*Dr(n2)**bv_r * DEXP(-fv_r*Dr(n2))
         vr(n2) = -0.1021 + 4.932E3*Dr(n2) - 0.9551E6*Dr(n2)*Dr(n2)     &
              + 0.07934E9*Dr(n2)*Dr(n2)*Dr(n2)                          &
              - 0.002362E12*Dr(n2)*Dr(n2)*Dr(n2)*Dr(n2)
        enddo
        do n3 = 1, NRHGtable
        do n = 1, nbg
         ! idx_bg indexes module coefficients, not vg
         if (.not. is_hail_aware) idx_bg = idx_bg1
         if (is_hail_aware) idx_bg = n3              
         vg(n,n3) = av_g(idx_bg)*Dg(n)**bv_g(idx_bg)
        enddo
        enddo

!..Note values returned from wrf_dm_decomp1d are zero-based, add 1 for
!.. fortran indices.  J. Michalakes, 2009Oct30.

#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
        CALL wrf_dm_decomp1d ( ntb_r*ntb_r1, km_s, km_e )
#else
        km_s = 0
        km_e = ntb_r*ntb_r1 - 1
#endif

        do km = km_s, km_e
         m = km / ntb_r1 + 1
         k = mod( km , ntb_r1 ) + 1

         lam_exp = (N0r_exp(k)*am_r*crg(1)/r_r(m))**ore1
         lamr = lam_exp * (crg(3)*org2*org1)**obmr
         N0_r = N0r_exp(k)/(crg(2)*lam_exp) * lamr**cre(2)
         do n2 = 1, nbr
            N_r(n2) = N0_r*Dr(n2)**mu_r *DEXP(-lamr*Dr(n2))*dtr(n2)
         enddo

         do n3 = 1, NRHGtable
          if (.not. is_hail_aware) idx_bg = idx_bg1
          if (is_hail_aware) idx_bg = n3              

         do j = 1, ntb_g
         do i = 1, ntb_g1
            lam_exp = (N0g_exp(i)*am_g(idx_bg)*cgg(1,1)/r_g(j))**oge1
            lamg = lam_exp * (cgg(3,1)*ogg2*ogg1)**obmg
            N0_g = N0g_exp(i)/(cgg(2,1)*lam_exp) * lamg**cge(2,1)
            do n = 1, nbg
               N_g(n) = N0_g*Dg(n)**mu_g * DEXP(-lamg*Dg(n))*dtg(n)
            enddo

            t1 = 0.0d0
            t2 = 0.0d0
            z1 = 0.0d0
            z2 = 0.0d0
            y1 = 0.0d0
            y2 = 0.0d0
            do n2 = 1, nbr
               massr = am_r * Dr(n2)**bm_r
               do n = 1, nbg
                  massg = am_g(idx_bg) * Dg(n)**bm_g

                  dvg = 0.5d0*((vr(n2) - vg(n,n3)) + DABS(vr(n2)-vg(n,n3)))
                  dvr = 0.5d0*((vg(n,n3) - vr(n2)) + DABS(vg(n,n3)-vr(n2)))

                  t1 = t1+ PI*.25*Ef_rg*(Dg(n)+Dr(n2))*(Dg(n)+Dr(n2)) &
                      *dvg*massg * N_g(n)* N_r(n2)
                  z1 = z1+ PI*.25*Ef_rg*(Dg(n)+Dr(n2))*(Dg(n)+Dr(n2)) &
                      *dvg*massr * N_g(n)* N_r(n2)
                  y1 = y1+ PI*.25*Ef_rg*(Dg(n)+Dr(n2))*(Dg(n)+Dr(n2)) &
                      *dvg       * N_g(n)* N_r(n2)

                  t2 = t2+ PI*.25*Ef_rg*(Dg(n)+Dr(n2))*(Dg(n)+Dr(n2)) &
                      *dvr*massr * N_g(n)* N_r(n2)
                  y2 = y2+ PI*.25*Ef_rg*(Dg(n)+Dr(n2))*(Dg(n)+Dr(n2)) &
                      *dvr       * N_g(n)* N_r(n2)
                  z2 = z2+ PI*.25*Ef_rg*(Dg(n)+Dr(n2))*(Dg(n)+Dr(n2)) &
                      *dvr*massg * N_g(n)* N_r(n2)
               enddo
 97            continue
            enddo
            tcg_racg(i,j,n3,k,m) = t1
            tmr_racg(i,j,n3,k,m) = DMIN1(z1, r_r(m)*1.0d0)
            tcr_gacr(i,j,n3,k,m) = t2
            !tmg_gacr(i,j,n3,k,m) = DMIN1(z2, r_g(j)*1.0d0)
            tnr_racg(i,j,n3,k,m) = y1
            tnr_gacr(i,j,n3,k,m) = y2
         enddo
         enddo
         enddo
        enddo

!..Note wrf_dm_gatherv expects zero-based km_s, km_e (J. Michalakes, 2009Oct30).

#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
        CALL wrf_dm_gatherv(tcg_racg, ntb_g*ntb_g1*NRHGtable, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tmr_racg, ntb_g*ntb_g1*NRHGtable, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tcr_gacr, ntb_g*ntb_g1*NRHGtable, km_s, km_e, R8SIZE)
       !CALL wrf_dm_gatherv(tmg_gacr, ntb_g*ntb_g1*NRHGtable, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tnr_racg, ntb_g*ntb_g1*NRHGtable, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tnr_gacr, ntb_g*ntb_g1*NRHGtable, km_s, km_e, R8SIZE)
#endif
        CALL end_timing ( TRIM("table computation "//qr_acr_qg_name//"") )
!+---+-----------------------------------------------------------------+


        IF ( write_thompson_tables .AND. wrf_dm_on_monitor() ) THEN
          CALL wrf_message("Writing "//qr_acr_qg_name//" in Thompson MP init")
          OPEN(63,file=qr_acr_qg_name,form="unformatted",err=9234)
          WRITE(63,err=9234) tcg_racg
          WRITE(63,err=9234) tmr_racg
          WRITE(63,err=9234) tcr_gacr
          !WRITE(63,err=9234) tmg_gacr
          WRITE(63,err=9234) tnr_racg
          WRITE(63,err=9234) tnr_gacr
          CLOSE(63)
          RETURN    ! ----- RETURN
 9234     CONTINUE
          CALL wrf_error_fatal("Error writing "//qr_acr_qg_name//"")
        ENDIF
      ENDIF

      end subroutine qr_acr_qg
!+---+-----------------------------------------------------------------+
!ctrlL
!+---+-----------------------------------------------------------------+
!..Rain collecting snow (and inverse).  Explicit CE integration.
!+---+-----------------------------------------------------------------+

      subroutine qr_acr_qs

      implicit none

!..Local variables
      INTEGER:: i, j, k, m, n, n2
      INTEGER:: km, km_s, km_e
      DOUBLE PRECISION, DIMENSION(nbr):: vr, D1, N_r
      DOUBLE PRECISION, DIMENSION(nbs):: vs, N_s
      DOUBLE PRECISION:: loga_, a_, b_, second, M0, M2, M3, Mrat, oM3
      DOUBLE PRECISION:: N0_r, lam_exp, lamr, slam1, slam2
      DOUBLE PRECISION:: dvs, dvr, masss, massr
      DOUBLE PRECISION:: t1, t2, t3, t4, z1, z2, z3, z4
      DOUBLE PRECISION:: y1, y2, y3, y4
      LOGICAL force_read_thompson, write_thompson_tables
      LOGICAL lexist,lopen
      INTEGER good
      LOGICAL, EXTERNAL :: wrf_dm_on_monitor

!+---+

      CALL nl_get_force_read_thompson(1,force_read_thompson)
      CALL nl_get_write_thompson_tables(1,write_thompson_tables)

      good = 0
      IF ( wrf_dm_on_monitor() ) THEN
        INQUIRE(FILE="qr_acr_qsV2.dat",EXIST=lexist)
        IF ( lexist ) THEN
          CALL wrf_message("ThompMP: read qr_acr_qsV2.dat instead of computing")
          OPEN(63,file="qr_acr_qsV2.dat",form="unformatted",err=1234)
          READ(63,err=1234)tcs_racs1
          READ(63,err=1234)tmr_racs1
          READ(63,err=1234)tcs_racs2
          READ(63,err=1234)tmr_racs2
          READ(63,err=1234)tcr_sacr1
          READ(63,err=1234)tms_sacr1
          READ(63,err=1234)tcr_sacr2
          READ(63,err=1234)tms_sacr2
          READ(63,err=1234)tnr_racs1
          READ(63,err=1234)tnr_racs2
          READ(63,err=1234)tnr_sacr1
          READ(63,err=1234)tnr_sacr2
          good = 1
 1234     CONTINUE
          IF ( good .NE. 1 ) THEN
            INQUIRE(63,opened=lopen)
            IF (lopen) THEN
              IF( force_read_thompson ) THEN
                CALL wrf_error_fatal("Error reading qr_acr_qsV2.dat. Aborting because force_read_thompson is .true.")
              ENDIF
              CLOSE(63)
            ELSE
              IF( force_read_thompson ) THEN
                CALL wrf_error_fatal("Error opening qr_acr_qsV2.dat. Aborting because force_read_thompson is .true.")
              ENDIF
            ENDIF
          ELSE
            INQUIRE(63,opened=lopen)
            IF (lopen) THEN
              CLOSE(63)
            ENDIF
          ENDIF
        ELSE
          IF( force_read_thompson ) THEN
            CALL wrf_error_fatal("Non-existent qr_acr_qsV2.dat. Aborting because force_read_thompson is .true.")
          ENDIF
        ENDIF
      ENDIF
#if defined(DM_PARALLEL) && !defined(STUBMPI)
      CALL wrf_dm_bcast_integer(good,1)
#endif

      IF ( good .EQ. 1 ) THEN
#if defined(DM_PARALLEL) && !defined(STUBMPI)
        CALL wrf_dm_bcast_double(tcs_racs1,SIZE(tcs_racs1))
        CALL wrf_dm_bcast_double(tmr_racs1,SIZE(tmr_racs1))
        CALL wrf_dm_bcast_double(tcs_racs2,SIZE(tcs_racs2))
        CALL wrf_dm_bcast_double(tmr_racs2,SIZE(tmr_racs2))
        CALL wrf_dm_bcast_double(tcr_sacr1,SIZE(tcr_sacr1))
        CALL wrf_dm_bcast_double(tms_sacr1,SIZE(tms_sacr1))
        CALL wrf_dm_bcast_double(tcr_sacr2,SIZE(tcr_sacr2))
        CALL wrf_dm_bcast_double(tms_sacr2,SIZE(tms_sacr2))
        CALL wrf_dm_bcast_double(tnr_racs1,SIZE(tnr_racs1))
        CALL wrf_dm_bcast_double(tnr_racs2,SIZE(tnr_racs2))
        CALL wrf_dm_bcast_double(tnr_sacr1,SIZE(tnr_sacr1))
        CALL wrf_dm_bcast_double(tnr_sacr2,SIZE(tnr_sacr2))
#endif
      ELSE
        CALL wrf_message("ThompMP: computing qr_acr_qs")
        do n2 = 1, nbr
!        vr(n2) = av_r*Dr(n2)**bv_r * DEXP(-fv_r*Dr(n2))
         vr(n2) = -0.1021 + 4.932E3*Dr(n2) - 0.9551E6*Dr(n2)*Dr(n2)     &
              + 0.07934E9*Dr(n2)*Dr(n2)*Dr(n2)                          &
              - 0.002362E12*Dr(n2)*Dr(n2)*Dr(n2)*Dr(n2)
         D1(n2) = (vr(n2)/av_s)**(1./bv_s)
        enddo
        do n = 1, nbs
         vs(n) = 1.5*av_s*Ds(n)**bv_s * DEXP(-fv_s*Ds(n))
        enddo

!..Note values returned from wrf_dm_decomp1d are zero-based, add 1 for
!.. fortran indices.  J. Michalakes, 2009Oct30.

#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
        CALL wrf_dm_decomp1d ( ntb_r*ntb_r1, km_s, km_e )
#else
        km_s = 0
        km_e = ntb_r*ntb_r1 - 1
#endif

        do km = km_s, km_e
         m = km / ntb_r1 + 1
         k = mod( km , ntb_r1 ) + 1

         lam_exp = (N0r_exp(k)*am_r*crg(1)/r_r(m))**ore1
         lamr = lam_exp * (crg(3)*org2*org1)**obmr
         N0_r = N0r_exp(k)/(crg(2)*lam_exp) * lamr**cre(2)
         do n2 = 1, nbr
            N_r(n2) = N0_r*Dr(n2)**mu_r * DEXP(-lamr*Dr(n2))*dtr(n2)
         enddo

         do j = 1, ntb_t
            do i = 1, ntb_s

!..From the bm_s moment, compute plus one moment.  If we are not
!.. using bm_s=2, then we must transform to the pure 2nd moment
!.. (variable called "second") and then to the bm_s+1 moment.

               M2 = r_s(i)*oams *1.0d0
               if (bm_s.gt.2.0-1.E-3 .and. bm_s.lt.2.0+1.E-3) then
                  loga_ = sa(1) + sa(2)*Tc(j) + sa(3)*bm_s &
                     + sa(4)*Tc(j)*bm_s + sa(5)*Tc(j)*Tc(j) &
                     + sa(6)*bm_s*bm_s + sa(7)*Tc(j)*Tc(j)*bm_s &
                     + sa(8)*Tc(j)*bm_s*bm_s + sa(9)*Tc(j)*Tc(j)*Tc(j) &
                     + sa(10)*bm_s*bm_s*bm_s
                  a_ = 10.0**loga_
                  b_ = sb(1) + sb(2)*Tc(j) + sb(3)*bm_s &
                     + sb(4)*Tc(j)*bm_s + sb(5)*Tc(j)*Tc(j) &
                     + sb(6)*bm_s*bm_s + sb(7)*Tc(j)*Tc(j)*bm_s &
                     + sb(8)*Tc(j)*bm_s*bm_s + sb(9)*Tc(j)*Tc(j)*Tc(j) &
                     + sb(10)*bm_s*bm_s*bm_s
                  second = (M2/a_)**(1./b_)
               else
                  second = M2
               endif

               loga_ = sa(1) + sa(2)*Tc(j) + sa(3)*cse(1) &
                  + sa(4)*Tc(j)*cse(1) + sa(5)*Tc(j)*Tc(j) &
                  + sa(6)*cse(1)*cse(1) + sa(7)*Tc(j)*Tc(j)*cse(1) &
                  + sa(8)*Tc(j)*cse(1)*cse(1) + sa(9)*Tc(j)*Tc(j)*Tc(j) &
                  + sa(10)*cse(1)*cse(1)*cse(1)
               a_ = 10.0**loga_
               b_ = sb(1)+sb(2)*Tc(j)+sb(3)*cse(1) + sb(4)*Tc(j)*cse(1) &
                  + sb(5)*Tc(j)*Tc(j) + sb(6)*cse(1)*cse(1) &
                  + sb(7)*Tc(j)*Tc(j)*cse(1) + sb(8)*Tc(j)*cse(1)*cse(1) &
                  + sb(9)*Tc(j)*Tc(j)*Tc(j)+sb(10)*cse(1)*cse(1)*cse(1)
               M3 = a_ * second**b_

               oM3 = 1./M3
               Mrat = M2*(M2*oM3)*(M2*oM3)*(M2*oM3)
               M0   = (M2*oM3)**mu_s
               slam1 = M2 * oM3 * Lam0
               slam2 = M2 * oM3 * Lam1

               do n = 1, nbs
                  N_s(n) = Mrat*(Kap0*DEXP(-slam1*Ds(n)) &
                      + Kap1*M0*Ds(n)**mu_s * DEXP(-slam2*Ds(n)))*dts(n)
               enddo

               t1 = 0.0d0
               t2 = 0.0d0
               t3 = 0.0d0
               t4 = 0.0d0
               z1 = 0.0d0
               z2 = 0.0d0
               z3 = 0.0d0
               z4 = 0.0d0
               y1 = 0.0d0
               y2 = 0.0d0
               y3 = 0.0d0
               y4 = 0.0d0
               do n2 = 1, nbr
                  massr = am_r * Dr(n2)**bm_r
                  do n = 1, nbs
                     masss = am_s * Ds(n)**bm_s
      
                     dvs = 0.5d0*((vr(n2) - vs(n)) + DABS(vr(n2)-vs(n)))
                     dvr = 0.5d0*((vs(n) - vr(n2)) + DABS(vs(n)-vr(n2)))

                     if (massr .gt. 1.5*masss) then
                     t1 = t1+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvs*masss * N_s(n)* N_r(n2)
                     z1 = z1+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvs*massr * N_s(n)* N_r(n2)
                     y1 = y1+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvs       * N_s(n)* N_r(n2)
                     else
                     t3 = t3+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvs*masss * N_s(n)* N_r(n2)
                     z3 = z3+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvs*massr * N_s(n)* N_r(n2)
                     y3 = y3+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvs       * N_s(n)* N_r(n2)
                     endif

                     if (massr .gt. 1.5*masss) then
                     t2 = t2+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvr*massr * N_s(n)* N_r(n2)
                     y2 = y2+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvr       * N_s(n)* N_r(n2)
                     z2 = z2+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvr*masss * N_s(n)* N_r(n2)
                     else
                     t4 = t4+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvr*massr * N_s(n)* N_r(n2)
                     y4 = y4+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvr       * N_s(n)* N_r(n2)
                     z4 = z4+ PI*.25*Ef_rs*(Ds(n)+Dr(n2))*(Ds(n)+Dr(n2)) &
                         *dvr*masss * N_s(n)* N_r(n2)
                     endif

                  enddo
               enddo
               tcs_racs1(i,j,k,m) = t1
               tmr_racs1(i,j,k,m) = DMIN1(z1, r_r(m)*1.0d0)
               tcs_racs2(i,j,k,m) = t3
               tmr_racs2(i,j,k,m) = z3
               tcr_sacr1(i,j,k,m) = t2
               tms_sacr1(i,j,k,m) = z2
               tcr_sacr2(i,j,k,m) = t4
               tms_sacr2(i,j,k,m) = z4
               tnr_racs1(i,j,k,m) = y1
               tnr_racs2(i,j,k,m) = y3
               tnr_sacr1(i,j,k,m) = y2
               tnr_sacr2(i,j,k,m) = y4
            enddo
         enddo
        enddo

!..Note wrf_dm_gatherv expects zero-based km_s, km_e (J. Michalakes, 2009Oct30).

#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
        CALL wrf_dm_gatherv(tcs_racs1, ntb_s*ntb_t, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tmr_racs1, ntb_s*ntb_t, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tcs_racs2, ntb_s*ntb_t, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tmr_racs2, ntb_s*ntb_t, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tcr_sacr1, ntb_s*ntb_t, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tms_sacr1, ntb_s*ntb_t, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tcr_sacr2, ntb_s*ntb_t, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tms_sacr2, ntb_s*ntb_t, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tnr_racs1, ntb_s*ntb_t, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tnr_racs2, ntb_s*ntb_t, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tnr_sacr1, ntb_s*ntb_t, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tnr_sacr2, ntb_s*ntb_t, km_s, km_e, R8SIZE)
#endif

        IF ( write_thompson_tables .AND. wrf_dm_on_monitor() ) THEN
          CALL wrf_message("Writing qr_acr_qsV2.dat in Thompson MP init")
          OPEN(63,file="qr_acr_qsV2.dat",form="unformatted",err=9234)
          WRITE(63,err=9234)tcs_racs1
          WRITE(63,err=9234)tmr_racs1
          WRITE(63,err=9234)tcs_racs2
          WRITE(63,err=9234)tmr_racs2
          WRITE(63,err=9234)tcr_sacr1
          WRITE(63,err=9234)tms_sacr1
          WRITE(63,err=9234)tcr_sacr2
          WRITE(63,err=9234)tms_sacr2
          WRITE(63,err=9234)tnr_racs1
          WRITE(63,err=9234)tnr_racs2
          WRITE(63,err=9234)tnr_sacr1
          WRITE(63,err=9234)tnr_sacr2
          CLOSE(63)
          RETURN    ! ----- RETURN
 9234     CONTINUE
          CALL wrf_error_fatal("Error writing qr_acr_qsV2.dat")
        ENDIF
      ENDIF

      end subroutine qr_acr_qs
!+---+-----------------------------------------------------------------+
!ctrlL
!+---+-----------------------------------------------------------------+
!..This is a literal adaptation of Bigg (1954) probability of drops of
!..a particular volume freezing.  Given this probability, simply freeze
!..the proportion of drops summing their masses.
!+---+-----------------------------------------------------------------+

      subroutine freezeH2O

      implicit none

!..Local variables
      INTEGER:: i, j, k, m, n, n2
      INTEGER:: km, km_s, km_e
      DOUBLE PRECISION:: N_r, N_c
      DOUBLE PRECISION, DIMENSION(nbr):: massr
      DOUBLE PRECISION, DIMENSION(nbc):: massc
      DOUBLE PRECISION:: sum1, sum2, sumn1, sumn2, &
                         prob, vol, Texp, orho_w, &
                         lam_exp, lamr, N0_r, lamc, N0_c, y
      INTEGER:: nu_c
      REAL:: T_adjust
      LOGICAL force_read_thompson, write_thompson_tables
      LOGICAL lexist,lopen
      INTEGER good
      LOGICAL, EXTERNAL :: wrf_dm_on_monitor

!+---+
      CALL nl_get_force_read_thompson(1,force_read_thompson)
      CALL nl_get_write_thompson_tables(1,write_thompson_tables)

      good = 0
      IF ( wrf_dm_on_monitor() ) THEN
        INQUIRE(FILE="freezeH2O.dat",EXIST=lexist)
        IF ( lexist ) THEN
          CALL wrf_message("ThompMP: read freezeH2O.dat instead of computing")
          OPEN(63,file="freezeH2O.dat",form="unformatted",err=1234)
          READ(63,err=1234)tpi_qrfz
          READ(63,err=1234)tni_qrfz
          READ(63,err=1234)tpg_qrfz
          READ(63,err=1234)tnr_qrfz
          READ(63,err=1234)tpi_qcfz
          READ(63,err=1234)tni_qcfz
          good = 1
 1234     CONTINUE
          IF ( good .NE. 1 ) THEN
            INQUIRE(63,opened=lopen)
            IF (lopen) THEN
              IF( force_read_thompson ) THEN
                CALL wrf_error_fatal("Error reading freezeH2O.dat. Aborting because force_read_thompson is .true.")
              ENDIF
              CLOSE(63)
            ELSE
              IF( force_read_thompson ) THEN
                CALL wrf_error_fatal("Error opening freezeH2O.dat. Aborting because force_read_thompson is .true.")
              ENDIF
            ENDIF
          ELSE
            INQUIRE(63,opened=lopen)
            IF (lopen) THEN
              CLOSE(63)
            ENDIF
          ENDIF
        ELSE
          IF( force_read_thompson ) THEN
            CALL wrf_error_fatal("Non-existent freezeH2O.dat. Aborting because force_read_thompson is .true.")
          ENDIF
        ENDIF
      ENDIF

#if defined(DM_PARALLEL) && !defined(STUBMPI)
      CALL wrf_dm_bcast_integer(good,1)
#endif

      IF ( good .EQ. 1 ) THEN
#if defined(DM_PARALLEL) && !defined(STUBMPI)
        CALL wrf_dm_bcast_double(tpi_qrfz,SIZE(tpi_qrfz))
        CALL wrf_dm_bcast_double(tni_qrfz,SIZE(tni_qrfz))
        CALL wrf_dm_bcast_double(tpg_qrfz,SIZE(tpg_qrfz))
        CALL wrf_dm_bcast_double(tnr_qrfz,SIZE(tnr_qrfz))
        CALL wrf_dm_bcast_double(tpi_qcfz,SIZE(tpi_qcfz))
        CALL wrf_dm_bcast_double(tni_qcfz,SIZE(tni_qcfz))
#endif
      ELSE
        CALL wrf_message("ThompMP: computing freezeH2O")

        orho_w = 1./rho_w

        do n2 = 1, nbr
         massr(n2) = am_r*Dr(n2)**bm_r
        enddo
        do n = 1, nbc
         massc(n) = am_r*Dc(n)**bm_r
        enddo

! Need to split loops between MPI processes to speedup
! (2017Jul26, Jason Do)
#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
        CALL wrf_dm_decomp1d ( ntb_IN*45, km_s, km_e )
#else
        km_s = 0
        km_e = ntb_IN*45 - 1
#endif

!..Freeze water (smallest drops become cloud ice, otherwise graupel).
        do km = km_s, km_e
         m = km / 45 + 1
         k = mod( km , 45 ) + 1
         T_adjust = MAX(-3.0, MIN(3.0 - ALOG10(Nt_IN(m)), 3.0))
!         print*, ' Freezing water for temp = ', -k
         Texp = DEXP( DFLOAT(k) - T_adjust*1.0D0 ) - 1.0D0
#ifdef THOMPSON_OMP
!$OMP PARALLEL DO SCHEDULE(dynamic) &
!$OMP PRIVATE(j,i,lam_exp,lamr,N0_r,sum1,sum2,sumn1,sumn2,n2,N_r,vol,prob)
#endif
         do j = 1, ntb_r1
            do i = 1, ntb_r
               lam_exp = (N0r_exp(j)*am_r*crg(1)/r_r(i))**ore1
               lamr = lam_exp * (crg(3)*org2*org1)**obmr
               N0_r = N0r_exp(j)/(crg(2)*lam_exp) * lamr**cre(2)
               sum1 = 0.0d0
               sum2 = 0.0d0
               sumn1 = 0.0d0
               sumn2 = 0.0d0
               do n2 = nbr, 1, -1
                  N_r = N0_r*Dr(n2)**mu_r*DEXP(-lamr*Dr(n2))*dtr(n2)
                  vol = massr(n2)*orho_w
                  prob = MAX(0.0D0, 1.0D0 - DEXP(-120.0D0*vol*5.2D-4 * Texp))
                  if (massr(n2) .lt. xm0g) then
                     sumn1 = sumn1 + prob*N_r
                     sum1 = sum1 + prob*N_r*massr(n2)
                  else
                     sumn2 = sumn2 + prob*N_r
                     sum2 = sum2 + prob*N_r*massr(n2)
                  endif
                  if ((sum1+sum2).ge.r_r(i)) EXIT
               enddo
               tpi_qrfz(i,j,k,m) = sum1
               tni_qrfz(i,j,k,m) = sumn1
               tpg_qrfz(i,j,k,m) = sum2
               tnr_qrfz(i,j,k,m) = sumn2
            enddo
         enddo
#ifdef THOMPSON_OMP
!$OMP END PARALLEL DO

!$OMP PARALLEL DO SCHEDULE(dynamic) &
!$OMP PRIVATE(j,i,nu_c,lamc,N0_c,sum1,sumn2,vol,prob,N_c)
#endif
         do j = 1, nbc
            nu_c = MIN(15, NINT(1000.E6/t_Nc(j)) + 2)
            do i = 1, ntb_c
               lamc = (t_Nc(j)*am_r* ccg(2,nu_c) * ocg1(nu_c) / r_c(i))**obmr
               N0_c = t_Nc(j)*ocg1(nu_c) * lamc**cce(1,nu_c)
               sum1 = 0.0d0
               sumn2 = 0.0d0
               do n = nbc, 1, -1
                  vol = massc(n)*orho_w
                  prob = MAX(0.0D0, 1.0D0 - DEXP(-120.0D0*vol*5.2D-4 * Texp))
                  N_c = N0_c*Dc(n)**nu_c*EXP(-lamc*Dc(n))*dtc(n)
                  sumn2 = MIN(t_Nc(j), sumn2 + prob*N_c)
                  sum1 = sum1 + prob*N_c*massc(n)
                  if (sum1 .ge. r_c(i)) EXIT
               enddo
               tpi_qcfz(i,j,k,m) = sum1
               tni_qcfz(i,j,k,m) = sumn2
            enddo
         enddo
#ifdef THOMPSON_OMP
!$OMP END PARALLEL DO
#endif
        enddo

#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
        CALL wrf_dm_gatherv(tpi_qrfz, ntb_r*ntb_r1, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tni_qrfz, ntb_r*ntb_r1, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tpg_qrfz, ntb_r*ntb_r1, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tnr_qrfz, ntb_r*ntb_r1, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tpi_qcfz, ntb_c*nbc, km_s, km_e, R8SIZE)
        CALL wrf_dm_gatherv(tni_qcfz, ntb_c*nbc, km_s, km_e, R8SIZE)
#endif

        IF ( write_thompson_tables .AND. wrf_dm_on_monitor() ) THEN
          CALL wrf_message("Writing freezeH2O.dat in Thompson MP init")
          OPEN(63,file="freezeH2O.dat",form="unformatted",err=9234)
          WRITE(63,err=9234)tpi_qrfz
          WRITE(63,err=9234)tni_qrfz
          WRITE(63,err=9234)tpg_qrfz
          WRITE(63,err=9234)tnr_qrfz
          WRITE(63,err=9234)tpi_qcfz
          WRITE(63,err=9234)tni_qcfz
          CLOSE(63)
          RETURN    ! ----- RETURN
 9234     CONTINUE
          CALL wrf_error_fatal("Error writing freezeH2O.dat")
        ENDIF
      ENDIF

      end subroutine freezeH2O

!+---+-----------------------------------------------------------------+
!ctrlL
!+---+-----------------------------------------------------------------+
!..Cloud ice converting to snow since portion greater than min snow
!.. size.  Given cloud ice content (kg/m**3), number concentration
!.. (#/m**3) and gamma shape parameter, mu_i, break the distrib into
!.. bins and figure out the mass/number of ice with sizes larger than
!.. D0s.  Also, compute incomplete gamma function for the integration
!.. of ice depositional growth from diameter=0 to D0s.  Amount of
!.. ice depositional growth is this portion of distrib while larger
!.. diameters contribute to snow growth (as in Harrington et al. 1995).
!+---+-----------------------------------------------------------------+

      subroutine qi_aut_qs

      implicit none

!..Local variables
      INTEGER:: i, j, n2
      DOUBLE PRECISION, DIMENSION(nbi):: N_i
      DOUBLE PRECISION:: N0_i, lami, Di_mean, t1, t2
      REAL:: xlimit_intg

!+---+

      do j = 1, ntb_i1
         do i = 1, ntb_i
            lami = (am_i*cig(2)*oig1*Nt_i(j)/r_i(i))**obmi
            Di_mean = (bm_i + mu_i + 1.) / lami
            N0_i = Nt_i(j)*oig1 * lami**cie(1)
            t1 = 0.0d0
            t2 = 0.0d0
            if (SNGL(Di_mean) .gt. 5.*D0s) then
             t1 = r_i(i)
             t2 = Nt_i(j)
             tpi_ide(i,j) = 0.0D0
            elseif (SNGL(Di_mean) .lt. D0i) then
             t1 = 0.0D0
             t2 = 0.0D0
             tpi_ide(i,j) = 1.0D0
            else
             xlimit_intg = lami*D0s
             tpi_ide(i,j) = GAMMP(mu_i+2.0, xlimit_intg) * 1.0D0
             do n2 = 1, nbi
               N_i(n2) = N0_i*Di(n2)**mu_i * DEXP(-lami*Di(n2))*dti(n2)
               if (Di(n2).ge.D0s) then
                  t1 = t1 + N_i(n2) * am_i*Di(n2)**bm_i
                  t2 = t2 + N_i(n2)
               endif
             enddo
            endif
            tps_iaus(i,j) = t1
            tni_iaus(i,j) = t2
         enddo
      enddo

      end subroutine qi_aut_qs
!ctrlL
!+---+-----------------------------------------------------------------+
!..Variable collision efficiency for rain collecting cloud water using
!.. method of Beard and Grover, 1974 if a/A less than 0.25; otherwise
!.. uses polynomials to get close match of Pruppacher & Klett Fig 14-9.
!+---+-----------------------------------------------------------------+

      subroutine table_Efrw

      implicit none

!..Local variables
      DOUBLE PRECISION:: vtr, stokes, reynolds, Ef_rw
      DOUBLE PRECISION:: p, yc0, F, G, H, z, K0, X
      INTEGER:: i, j

      do j = 1, nbc
      do i = 1, nbr
         Ef_rw = 0.0
         p = Dc(j)/Dr(i)
         if (Dr(i).lt.50.E-6 .or. Dc(j).lt.3.E-6) then
          t_Efrw(i,j) = 0.0
         elseif (p.gt.0.25) then
          X = Dc(j)*1.D6
          if (Dr(i) .lt. 75.e-6) then
             Ef_rw = 0.026794*X - 0.20604
          elseif (Dr(i) .lt. 125.e-6) then
             Ef_rw = -0.00066842*X*X + 0.061542*X - 0.37089
          elseif (Dr(i) .lt. 175.e-6) then
             Ef_rw = 4.091e-06*X*X*X*X - 0.00030908*X*X*X               &
                   + 0.0066237*X*X - 0.0013687*X - 0.073022
          elseif (Dr(i) .lt. 250.e-6) then
             Ef_rw = 9.6719e-5*X*X*X - 0.0068901*X*X + 0.17305*X        &
                   - 0.65988
          elseif (Dr(i) .lt. 350.e-6) then
             Ef_rw = 9.0488e-5*X*X*X - 0.006585*X*X + 0.16606*X         &
                   - 0.56125
          else
             Ef_rw = 0.00010721*X*X*X - 0.0072962*X*X + 0.1704*X        &
                   - 0.46929
          endif
         else
          vtr = -0.1021 + 4.932E3*Dr(i) - 0.9551E6*Dr(i)*Dr(i) &
              + 0.07934E9*Dr(i)*Dr(i)*Dr(i) &
              - 0.002362E12*Dr(i)*Dr(i)*Dr(i)*Dr(i)
          stokes = Dc(j)*Dc(j)*vtr*rho_w/(9.*1.718E-5*Dr(i))
          reynolds = 9.*stokes/(p*p*rho_w)

          F = DLOG(reynolds)
          G = -0.1007D0 - 0.358D0*F + 0.0261D0*F*F
          K0 = DEXP(G)
          z = DLOG(stokes/(K0+1.D-15))
          H = 0.1465D0 + 1.302D0*z - 0.607D0*z*z + 0.293D0*z*z*z
          yc0 = 2.0D0/PI * ATAN(H)
          Ef_rw = (yc0+p)*(yc0+p) / ((1.+p)*(1.+p))

         endif

         t_Efrw(i,j) = MAX(0.0, MIN(SNGL(Ef_rw), 0.95))

      enddo
      enddo

      end subroutine table_Efrw
!ctrlL
!+---+-----------------------------------------------------------------+
!..Variable collision efficiency for snow collecting cloud water using
!.. method of Wang and Ji, 2000 except equate melted snow diameter to
!.. their "effective collision cross-section."
!+---+-----------------------------------------------------------------+

      subroutine table_Efsw

      implicit none

!..Local variables
      DOUBLE PRECISION:: Ds_m, vts, vtc, stokes, reynolds, Ef_sw
      DOUBLE PRECISION:: p, yc0, F, G, H, z, K0
      INTEGER:: i, j

      do j = 1, nbc
      vtc = 1.19D4 * (1.0D4*Dc(j)*Dc(j)*0.25D0)
      do i = 1, nbs
         vts = av_s*Ds(i)**bv_s * DEXP(-fv_s*Ds(i)) - vtc
         Ds_m = (am_s*Ds(i)**bm_s / am_r)**obmr
         p = Dc(j)/Ds_m
         if (p.gt.0.25 .or. Ds(i).lt.D0s .or. Dc(j).lt.6.E-6 &
               .or. vts.lt.1.E-3) then
          t_Efsw(i,j) = 0.0
         else
          stokes = Dc(j)*Dc(j)*vts*rho_w/(9.*1.718E-5*Ds_m)
          reynolds = 9.*stokes/(p*p*rho_w)

          F = DLOG(reynolds)
          G = -0.1007D0 - 0.358D0*F + 0.0261D0*F*F
          K0 = DEXP(G)
          z = DLOG(stokes/(K0+1.D-15))
          H = 0.1465D0 + 1.302D0*z - 0.607D0*z*z + 0.293D0*z*z*z
          yc0 = 2.0D0/PI * ATAN(H)
          Ef_sw = (yc0+p)*(yc0+p) / ((1.+p)*(1.+p))

          t_Efsw(i,j) = MAX(0.0, MIN(SNGL(Ef_sw), 0.95))
         endif

      enddo
      enddo

      end subroutine table_Efsw
!ctrlL
!+---+-----------------------------------------------------------------+
!..Function to compute collision efficiency of collector species (rain,
!.. snow, graupel) of aerosols.  Follows Wang et al, 2010, ACP, which
!.. follows Slinn (1983).
!+---+-----------------------------------------------------------------+

      real function Eff_aero(D, Da, visc,rhoa,Temp,species)
!$acc routine seq

      implicit none
      real:: D, Da, visc, rhoa, Temp
      integer, intent(in):: species
      real:: aval, Cc, diff, Re, Sc, St, St2, vt, Eff
      real, parameter:: boltzman = 1.3806503E-23
      real, parameter:: meanPath = 0.0256E-6

      vt = 1.
      if (species .eq. 1) then
         vt = -0.1021 + 4.932E3*D - 0.9551E6*D*D                        &
              + 0.07934E9*D*D*D - 0.002362E12*D*D*D*D
      elseif (species .eq. 2) then
         vt = av_s*D**bv_s
      elseif (species .eq. 3) then
         vt = av_g(idx_bg1)*D**bv_g(idx_bg1)
      endif

      Cc    = 1. + 2.*meanPath/Da *(1.257+0.4*exp(-0.55*Da/meanPath))
      diff  = boltzman*Temp*Cc/(3.*PI*visc*Da)

      Re    = 0.5*rhoa*D*vt/visc
      Sc    = visc/(rhoa*diff)

      St    = Da*Da*vt*1000./(9.*visc*D)
      aval  = 1.+LOG(1.+Re)
      St2   = (1.2 + 1./12.*aval)/(1.+aval)

      Eff = 4./(Re*Sc) * (1. + 0.4*SQRT(Re)*Sc**0.3333                  &
                             + 0.16*SQRT(Re)*SQRT(Sc))                  &
               + 4.*Da/D * (0.02 + Da/D*(1.+2.*SQRT(Re)))

      if (St.gt.St2) Eff = Eff  + ( (St-St2)/(St-St2+0.666667))**1.5
      Eff_aero = MAX(1.E-5, MIN(Eff, 1.0))

      end function Eff_aero

!ctrlL
!+---+-----------------------------------------------------------------+
!..Integrate rain size distribution from zero to D-star to compute the
!.. number of drops smaller than D-star that evaporate in a single
!.. timestep.  Drops larger than D-star dont evaporate entirely so do
!.. not affect number concentration.
!+---+-----------------------------------------------------------------+

      subroutine table_dropEvap

      implicit none

!..Local variables
      INTEGER:: i, j, k, n
      DOUBLE PRECISION, DIMENSION(nbc):: N_c, massc
      DOUBLE PRECISION:: summ, summ2, lamc, N0_c
      INTEGER:: nu_c
!      DOUBLE PRECISION:: Nt_r, N0, lam_exp, lam
!      REAL:: xlimit_intg

      do n = 1, nbc
         massc(n) = am_r*Dc(n)**bm_r
      enddo

      do k = 1, nbc
         nu_c = MIN(15, NINT(1000.E6/t_Nc(k)) + 2)
         do j = 1, ntb_c
            lamc = (t_Nc(k)*am_r* ccg(2,nu_c)*ocg1(nu_c) / r_c(j))**obmr
            N0_c = t_Nc(k)*ocg1(nu_c) * lamc**cce(1,nu_c)
            do i = 1, nbc
!-GT           tnc_wev(i,j,k) = GAMMP(nu_c+1., SNGL(Dc(i)*lamc))*t_Nc(k)
               N_c(i) = N0_c* Dc(i)**nu_c*EXP(-lamc*Dc(i))*dtc(i)
!     if(j.eq.18 .and. k.eq.50) print*, ' N_c = ', N_c(i)
               summ = 0.
               summ2 = 0.
               do n = 1, i
                  summ = summ + massc(n)*N_c(n)
                  summ2 = summ2 + N_c(n)
               enddo
!      if(j.eq.18 .and. k.eq.50) print*, '  DEBUG-TABLE: ', r_c(j), t_Nc(k), summ2, summ
               tpc_wev(i,j,k) = summ
               tnc_wev(i,j,k) = summ2
            enddo
         enddo
      enddo

!
!..To do the same thing for rain.
!
!     do k = 1, ntb_r
!     do j = 1, ntb_r1
!        lam_exp = (N0r_exp(j)*am_r*crg(1)/r_r(k))**ore1
!        lam = lam_exp * (crg(3)*org2*org1)**obmr
!        N0 = N0r_exp(j)/(crg(2)*lam_exp) * lam**cre(2)
!        Nt_r = N0 * crg(2) / lam**cre(2)
!        do i = 1, nbr
!           xlimit_intg = lam*Dr(i)
!           tnr_rev(i,j,k) = GAMMP(mu_r+1.0, xlimit_intg) * Nt_r
!        enddo
!     enddo
!     enddo

! TO APPLY TABLE ABOVE
!..Rain lookup table indexes.
!         Dr_star = DSQRT(-2.D0*DT * t1_evap/(2.*PI) &
!                 * 0.78*4.*diffu(k)*xsat*rvs/rho_w)
!         idx_d = NINT(1.0 + FLOAT(nbr) * DLOG(Dr_star/D0r)             &
!               / DLOG(Dr(nbr)/D0r))
!         idx_d = MAX(1, MIN(idx_d, nbr))
!
!         nir = NINT(ALOG10(rr(k)))
!         do nn = nir-1, nir+1
!            n = nn
!            if ( (rr(k)/10.**nn).ge.1.0 .and. &
!                 (rr(k)/10.**nn).lt.10.0) goto 154
!         enddo
!154      continue
!         idx_r = INT(rr(k)/10.**n) + 10*(n-nir2) - (n-nir2)
!         idx_r = MAX(1, MIN(idx_r, ntb_r))
!
!         lamr = (am_r*crg(3)*org2*nr(k)/rr(k))**obmr
!         lam_exp = lamr * (crg(3)*org2*org1)**bm_r
!         N0_exp = org1*rr(k)/am_r * lam_exp**cre(1)
!         nir = NINT(DLOG10(N0_exp))
!         do nn = nir-1, nir+1
!            n = nn
!            if ( (N0_exp/10.**nn).ge.1.0 .and. &
!                 (N0_exp/10.**nn).lt.10.0) goto 155
!         enddo
!155      continue
!         idx_r1 = INT(N0_exp/10.**n) + 10*(n-nir3) - (n-nir3)
!         idx_r1 = MAX(1, MIN(idx_r1, ntb_r1))
!
!         pnr_rev(k) = MIN(nr(k)*odts, SNGL(tnr_rev(idx_d,idx_r1,idx_r) &   ! RAIN2M
!                    * odts))

      end subroutine table_dropEvap
!
!ctrlL
!+---+-----------------------------------------------------------------+
!..Fill the table of CCN activation data created from parcel model run
!.. by Trude Eidhammer with inputs of aerosol number concentration,
!.. vertical velocity, temperature, lognormal mean aerosol radius, and
!.. hygroscopicity, kappa.  The data are read from external file and
!.. contain activated fraction of CCN for given conditions.
!+---+-----------------------------------------------------------------+

      subroutine table_ccnAct

      USE module_domain
      USE module_dm
      implicit none

      LOGICAL, EXTERNAL:: wrf_dm_on_monitor

!..Local variables
      INTEGER:: iunit_mp_th1, i
      LOGICAL:: opened
      CHARACTER*64 errmess

      iunit_mp_th1 = -1
      IF ( wrf_dm_on_monitor() ) THEN
        DO i = 20,99
          INQUIRE ( i , OPENED = opened )
          IF ( .NOT. opened ) THEN
            iunit_mp_th1 = i
            GOTO 2010
          ENDIF
        ENDDO
 2010   CONTINUE
      ENDIF
#if defined(DM_PARALLEL) && !defined(STUBMPI)
      CALL wrf_dm_bcast_bytes ( iunit_mp_th1 , IWORDSIZE )
#endif
      IF ( iunit_mp_th1 < 0 ) THEN
        CALL wrf_error_fatal ( 'module_mp_thompson: table_ccnAct: '//   &
           'Can not find unused fortran unit to read in lookup table.')
      ENDIF

      IF ( wrf_dm_on_monitor() ) THEN
        WRITE(errmess, '(A,I2)') 'module_mp_thompson: opening CCN_ACTIVATE.BIN on unit ',iunit_mp_th1
        CALL wrf_debug(150, errmess)
        OPEN(iunit_mp_th1,FILE='CCN_ACTIVATE.BIN',                      &
             FORM='UNFORMATTED',STATUS='OLD',ERR=9009)
      ENDIF

#define DM_BCAST_MACRO(A) CALL wrf_dm_bcast_bytes(A, size(A)*R4SIZE)

      IF ( wrf_dm_on_monitor() ) READ(iunit_mp_th1,ERR=9010) tnccn_act
#if defined(DM_PARALLEL) && !defined(STUBMPI)
      DM_BCAST_MACRO(tnccn_act)
#endif


      RETURN
 9009 CONTINUE
      WRITE( errmess , '(A,I2)' ) 'module_mp_thompson: error opening CCN_ACTIVATE.BIN on unit ',iunit_mp_th1
      CALL wrf_error_fatal(errmess)
      RETURN
 9010 CONTINUE
      WRITE( errmess , '(A,I2)' ) 'module_mp_thompson: error reading CCN_ACTIVATE.BIN on unit ',iunit_mp_th1
      CALL wrf_error_fatal(errmess)

      end subroutine table_ccnAct
!^L
!+---+-----------------------------------------------------------------+
!..Retrieve fraction of CCN that gets activated given the model temp,
!.. vertical velocity, and available CCN concentration.  The lookup
!.. table (read from external file) has CCN concentration varying the
!.. quickest, then updraft, then temperature, then mean aerosol radius,
!.. and finally hygroscopicity, kappa.
!.. TO_DO ITEM:  For radiation cooling producing fog, in which case the
!.. updraft velocity could easily be negative, we could use the temp
!.. and its tendency to diagnose a pretend postive updraft velocity.
!+---+-----------------------------------------------------------------+
      real function activ_ncloud(Tt, Ww, NCCN)
!$acc routine seq

      implicit none
      REAL, INTENT(IN):: Tt, Ww, NCCN
      REAL:: n_local, w_local
      INTEGER:: i, j, k, l, m, n
      REAL:: A, B, C, D, t, u, x1, x2, y1, y2, nx, wy, fraction


!     ta_Na = (/10.0, 31.6, 100.0, 316.0, 1000.0, 3160.0, 10000.0/)  ntb_arc
!     ta_Ww = (/0.01, 0.0316, 0.1, 0.316, 1.0, 3.16, 10.0, 31.6, 100.0/)  ntb_arw
!     ta_Tk = (/243.15, 253.15, 263.15, 273.15, 283.15, 293.15, 303.15/)  ntb_art
!     ta_Ra = (/0.01, 0.02, 0.04, 0.08, 0.16/)  ntb_arr
!     ta_Ka = (/0.2, 0.4, 0.6, 0.8/)  ntb_ark

      n_local = NCCN * 1.E-6
      w_local = Ww

      if (n_local .ge. ta_Na(ntb_arc)) then
         n_local = ta_Na(ntb_arc) - 1.0
      elseif (n_local .le. ta_Na(1)) then
         n_local = ta_Na(1) + 1.0
      endif
      do n = 2, ntb_arc
         if (n_local.ge.ta_Na(n-1) .and. n_local.lt.ta_Na(n)) goto 8003
      enddo
 8003 continue
      i = n
      x1 = LOG(ta_Na(i-1))
      x2 = LOG(ta_Na(i))

      if (w_local .ge. ta_Ww(ntb_arw)) then
         w_local = ta_Ww(ntb_arw) - 1.0
      elseif (w_local .le. ta_Ww(1)) then
         w_local = ta_Ww(1) + 0.001
      endif
      do n = 2, ntb_arw
         if (w_local.ge.ta_Ww(n-1) .and. w_local.lt.ta_Ww(n)) goto 8005
      enddo
 8005 continue
      j = n
      y1 = LOG(ta_Ww(j-1))
      y2 = LOG(ta_Ww(j))

      k = MAX(1, MIN( NINT( (Tt - ta_Tk(1))*0.1) + 1, ntb_art))

!..The next two values are indexes of mean aerosol radius and
!.. hygroscopicity.  Currently these are constant but a future version
!.. should implement other variables to allow more freedom such as
!.. at least simple separation of tiny size sulfates from larger
!.. sea salts.
      l = 3
      m = 2

      A = tnccn_act(i-1,j-1,k,l,m)
      B = tnccn_act(i,j-1,k,l,m)
      C = tnccn_act(i,j,k,l,m)
      D = tnccn_act(i-1,j,k,l,m)
      nx = LOG(n_local)
      wy = LOG(w_local)

      t = (nx-x1)/(x2-x1)
      u = (wy-y1)/(y2-y1)

!     t = (n_local-ta(Na(i-1))/(ta_Na(i)-ta_Na(i-1))
!     u = (w_local-ta_Ww(j-1))/(ta_Ww(j)-ta_Ww(j-1))

      fraction = (1.0-t)*(1.0-u)*A + t*(1.0-u)*B + t*u*C + (1.0-t)*u*D

!     if (NCCN*fraction .gt. 0.75*Nt_c_max) then
!        write(*,*) ' DEBUG-GT ', n_local, w_local, Tt, i, j, k
!     endif

      activ_ncloud = NCCN*fraction

      end function activ_ncloud

!+---+-----------------------------------------------------------------+
!+---+-----------------------------------------------------------------+
      SUBROUTINE GCF(GAMMCF,A,X,GLN)
!     --- RETURNS THE INCOMPLETE GAMMA FUNCTION Q(A,X) EVALUATED BY ITS
!     --- CONTINUED FRACTION REPRESENTATION AS GAMMCF.  ALSO RETURNS
!     --- LN(GAMMA(A)) AS GLN.  THE CONTINUED FRACTION IS EVALUATED BY
!     --- A MODIFIED LENTZ METHOD.
!     --- USES GAMMLN
      IMPLICIT NONE
      INTEGER, PARAMETER:: ITMAX=100
      REAL, PARAMETER:: gEPS=3.E-7
      REAL, PARAMETER:: FPMIN=1.E-30
      REAL, INTENT(IN):: A, X
      REAL:: GAMMCF,GLN
      INTEGER:: I
      REAL:: AN,B,C,D,DEL,H
      GLN=GAMMLN(A)
      B=X+1.-A
      C=1./FPMIN
      D=1./B
      H=D
      DO 11 I=1,ITMAX
        AN=-I*(I-A)
        B=B+2.
        D=AN*D+B
        IF(ABS(D).LT.FPMIN)D=FPMIN
        C=B+AN/C
        IF(ABS(C).LT.FPMIN)C=FPMIN
        D=1./D
        DEL=D*C
        H=H*DEL
        IF(ABS(DEL-1.).LT.gEPS)GOTO 1
 11   CONTINUE
      PRINT *, 'A TOO LARGE, ITMAX TOO SMALL IN GCF'
 1    GAMMCF=EXP(-X+A*LOG(X)-GLN)*H
      END SUBROUTINE GCF
!  (C) Copr. 1986-92 Numerical Recipes Software 2.02
!+---+-----------------------------------------------------------------+
      SUBROUTINE GSER(GAMSER,A,X,GLN)
!     --- RETURNS THE INCOMPLETE GAMMA FUNCTION P(A,X) EVALUATED BY ITS
!     --- ITS SERIES REPRESENTATION AS GAMSER.  ALSO RETURNS LN(GAMMA(A)) 
!     --- AS GLN.
!     --- USES GAMMLN
      IMPLICIT NONE
      INTEGER, PARAMETER:: ITMAX=100
      REAL, PARAMETER:: gEPS=3.E-7
      REAL, INTENT(IN):: A, X
      REAL:: GAMSER,GLN
      INTEGER:: N
      REAL:: AP,DEL,SUM
      GLN=GAMMLN(A)
      IF(X.LE.0.)THEN
        IF(X.LT.0.) PRINT *, 'X < 0 IN GSER'
        GAMSER=0.
        RETURN
      ENDIF
      AP=A
      SUM=1./A
      DEL=SUM
      DO 11 N=1,ITMAX
        AP=AP+1.
        DEL=DEL*X/AP
        SUM=SUM+DEL
        IF(ABS(DEL).LT.ABS(SUM)*gEPS)GOTO 1
 11   CONTINUE
      PRINT *,'A TOO LARGE, ITMAX TOO SMALL IN GSER'
 1    GAMSER=SUM*EXP(-X+A*LOG(X)-GLN)
      END SUBROUTINE GSER
!  (C) Copr. 1986-92 Numerical Recipes Software 2.02
!+---+-----------------------------------------------------------------+
      REAL FUNCTION GAMMLN(XX)
!     --- RETURNS THE VALUE LN(GAMMA(XX)) FOR XX > 0.
      IMPLICIT NONE
      REAL, INTENT(IN):: XX
      DOUBLE PRECISION, PARAMETER:: STP = 2.5066282746310005D0
      DOUBLE PRECISION, DIMENSION(6), PARAMETER:: &
               COF = (/76.18009172947146D0, -86.50532032941677D0, &
                       24.01409824083091D0, -1.231739572450155D0, &
                      .1208650973866179D-2, -.5395239384953D-5/)
      DOUBLE PRECISION:: SER,TMP,X,Y
      INTEGER:: J

      X=XX
      Y=X
      TMP=X+5.5D0
      TMP=(X+0.5D0)*LOG(TMP)-TMP
      SER=1.000000000190015D0
      DO 11 J=1,6
        Y=Y+1.D0
        SER=SER+COF(J)/Y
11    CONTINUE
      GAMMLN=TMP+LOG(STP*SER/X)
      END FUNCTION GAMMLN
!  (C) Copr. 1986-92 Numerical Recipes Software 2.02
!+---+-----------------------------------------------------------------+
      REAL FUNCTION GAMMP(A,X)
!     --- COMPUTES THE INCOMPLETE GAMMA FUNCTION P(A,X)
!     --- SEE ABRAMOWITZ AND STEGUN 6.5.1
!     --- USES GCF,GSER
      IMPLICIT NONE
      REAL, INTENT(IN):: A,X
      REAL:: GAMMCF,GAMSER,GLN
      GAMMP = 0.
      IF((X.LT.0.) .OR. (A.LE.0.)) THEN
        PRINT *, 'BAD ARGUMENTS IN GAMMP'
        RETURN
      ELSEIF(X.LT.A+1.)THEN
        CALL GSER(GAMSER,A,X,GLN)
        GAMMP=GAMSER
      ELSE
        CALL GCF(GAMMCF,A,X,GLN)
        GAMMP=1.-GAMMCF
      ENDIF
      END FUNCTION GAMMP
!  (C) Copr. 1986-92 Numerical Recipes Software 2.02
!+---+-----------------------------------------------------------------+
      REAL FUNCTION WGAMMA(y)

      IMPLICIT NONE
      REAL, INTENT(IN):: y

      WGAMMA = EXP(GAMMLN(y))

      END FUNCTION WGAMMA
!+---+-----------------------------------------------------------------+
! THIS FUNCTION CALCULATES THE LIQUID SATURATION VAPOR MIXING RATIO AS
! A FUNCTION OF TEMPERATURE AND PRESSURE
!
      REAL FUNCTION RSLF(P,T)
!$acc routine seq

      IMPLICIT NONE
      REAL, INTENT(IN):: P, T
      REAL:: ESL,X
      REAL, PARAMETER:: C0= .611583699E03
      REAL, PARAMETER:: C1= .444606896E02
      REAL, PARAMETER:: C2= .143177157E01
      REAL, PARAMETER:: C3= .264224321E-1
      REAL, PARAMETER:: C4= .299291081E-3
      REAL, PARAMETER:: C5= .203154182E-5
      REAL, PARAMETER:: C6= .702620698E-8
      REAL, PARAMETER:: C7= .379534310E-11
      REAL, PARAMETER:: C8=-.321582393E-13

      X=MAX(-80.,T-273.16)

!      ESL=612.2*EXP(17.67*X/(T-29.65))
      ESL=C0+X*(C1+X*(C2+X*(C3+X*(C4+X*(C5+X*(C6+X*(C7+X*C8)))))))
      ESL=MIN(ESL, P*0.15)        ! Even with P=1050mb and T=55C, the sat. vap. pres only contributes to ~15% of total pres.
      RSLF=.622*ESL/(P-ESL)

!    ALTERNATIVE
!  ; Source: Murphy and Koop, Review of the vapour pressure of ice and
!             supercooled water for atmospheric applications, Q. J. R.
!             Meteorol. Soc (2005), 131, pp. 1539-1565.
!    ESL = EXP(54.842763 - 6763.22 / T - 4.210 * ALOG(T) + 0.000367 * T
!        + TANH(0.0415 * (T - 218.8)) * (53.878 - 1331.22
!        / T - 9.44523 * ALOG(T) + 0.014025 * T))

      END FUNCTION RSLF
!+---+-----------------------------------------------------------------+
! THIS FUNCTION CALCULATES THE ICE SATURATION VAPOR MIXING RATIO AS A
! FUNCTION OF TEMPERATURE AND PRESSURE
!
      REAL FUNCTION RSIF(P,T)
!$acc routine seq

      IMPLICIT NONE
      REAL, INTENT(IN):: P, T
      REAL:: ESI,X
      REAL, PARAMETER:: C0= .609868993E03
      REAL, PARAMETER:: C1= .499320233E02
      REAL, PARAMETER:: C2= .184672631E01
      REAL, PARAMETER:: C3= .402737184E-1
      REAL, PARAMETER:: C4= .565392987E-3
      REAL, PARAMETER:: C5= .521693933E-5
      REAL, PARAMETER:: C6= .307839583E-7
      REAL, PARAMETER:: C7= .105785160E-9
      REAL, PARAMETER:: C8= .161444444E-12

      X=MAX(-80.,T-273.16)
      ESI=C0+X*(C1+X*(C2+X*(C3+X*(C4+X*(C5+X*(C6+X*(C7+X*C8)))))))
      ESI=MIN(ESI, P*0.15)
      RSIF=.622*ESI/max(1.e-4,(P-ESI))

!    ALTERNATIVE
!  ; Source: Murphy and Koop, Review of the vapour pressure of ice and
!             supercooled water for atmospheric applications, Q. J. R.
!             Meteorol. Soc (2005), 131, pp. 1539-1565.
!     ESI = EXP(9.550426 - 5723.265/T + 3.53068*ALOG(T) - 0.00728332*T)

      END FUNCTION RSIF

!+---+-----------------------------------------------------------------+
      real function iceDeMott(tempc, qv, qvs, qvsi, rho, nifa)
!$acc routine seq
      implicit none

      REAL, INTENT(IN):: tempc, qv, qvs, qvsi, rho, nifa

!..Local vars
      REAL:: satw, sati, siw, p_x, si0x, dtt, dsi, dsw, dab, fc, hx
      REAL:: ntilde, n_in, nmax, nhat, mux, xni, nifa_cc
      REAL, PARAMETER:: p_c1    = 1000.
      REAL, PARAMETER:: p_rho_c = 0.76
      REAL, PARAMETER:: p_alpha = 1.0
      REAL, PARAMETER:: p_gam   = 2.
      REAL, PARAMETER:: delT    = 5.
      REAL, PARAMETER:: T0x     = -40.
      REAL, PARAMETER:: Sw0x    = 0.97
      REAL, PARAMETER:: delSi   = 0.1
      REAL, PARAMETER:: hdm     = 0.15
      REAL, PARAMETER:: p_psi   = 0.058707*p_gam/p_rho_c
      REAL, PARAMETER:: aap     = 1.
      REAL, PARAMETER:: bbp     = 0.
      REAL, PARAMETER:: y1p     = -35.
      REAL, PARAMETER:: y2p     = -25.
      REAL, PARAMETER:: rho_not0 = 101325./(287.05*273.15)

!+---+

      xni = 0.0
!     satw = qv/qvs
!     sati = qv/qvsi
!     siw = qvs/qvsi
!     p_x = -1.0261+(3.1656e-3*tempc)+(5.3938e-4*(tempc*tempc))         &
!                +  (8.2584e-6*(tempc*tempc*tempc))
!     si0x = 1.+(10.**p_x)
!     if (sati.ge.si0x .and. satw.lt.0.985) then
!        dtt = delta_p (tempc, T0x, T0x+delT, 1., hdm)
!        dsi = delta_p (sati, Si0x, Si0x+delSi, 0., 1.)
!        dsw = delta_p (satw, Sw0x, 1., 0., 1.)
!        fc = dtt*dsi*0.5
!        hx = min(fc+((1.-fc)*dsw), 1.)
!        ntilde = p_c1*p_gam*((exp(12.96*(sati-1.1)))**0.3) / p_rho_c
!        if (tempc .le. y1p) then
!           n_in = ntilde
!        elseif (tempc .ge. y2p) then
!           n_in = p_psi*p_c1*exp(12.96*(sati-1.)-0.639)
!        else
!           if (tempc .le. -30.) then
!              nmax = p_c1*p_gam*(exp(12.96*(siw-1.1)))**0.3/p_rho_c
!           else
!              nmax = p_psi*p_c1*exp(12.96*(siw-1.)-0.639)
!           endif
!           ntilde = MIN(ntilde, nmax)
!           nhat = MIN(p_psi*p_c1*exp(12.96*(sati-1.)-0.639), nmax)
!           dab = delta_p (tempc, y1p, y2p, aap, bbp)
!           n_in = MIN(nhat*(ntilde/nhat)**dab, nmax)
!        endif
!        mux = hx*p_alpha*n_in*rho
!        xni = mux*((6700.*nifa)-200.)/((6700.*5.E5)-200.)
!     elseif (satw.ge.0.985 .and. tempc.gt.HGFR-273.15) then
         nifa_cc = MAX(0.5, nifa*RHO_NOT0*1.E-6/rho)
!        xni  = 3.*nifa_cc**(1.25)*exp((0.46*(-tempc))-11.6)              !  [DeMott, 2015]
         xni = (5.94e-5*(-tempc)**3.33)                                 & !  [DeMott, 2010]
                    * (nifa_cc**((-0.0264*(tempc))+0.0033))
         xni = xni*rho/RHO_NOT0 * 1000.
!     endif

      iceDeMott = MAX(0., xni)

      end FUNCTION iceDeMott

!+---+-----------------------------------------------------------------+
!..Newer research since Koop et al (2001) suggests that the freezing
!.. rate should be lower than original paper, so J_rate is reduced
!.. by two orders of magnitude.

      real function iceKoop(temp, qv, qvs, naero, dt)
!$acc routine seq
      implicit none

      REAL, INTENT(IN):: temp, qv, qvs, naero, DT
      REAL:: mu_diff, a_w_i, delta_aw, log_J_rate, J_rate, prob_h, satw
      REAL:: xni

      xni = 0.0
      satw = qv/qvs
      mu_diff    = 210368.0 + (131.438*temp) - (3.32373E6/temp)         &
     &           - (41729.1*alog(temp))
      a_w_i      = exp(mu_diff/(R_uni*temp))
      delta_aw   = satw - a_w_i
      log_J_rate = -906.7 + (8502.0*delta_aw)                           &
     &           - (26924.0*delta_aw*delta_aw)                          &
     &           + (29180.0*delta_aw*delta_aw*delta_aw)
      log_J_rate = MIN(20.0, log_J_rate)
      J_rate     = 10.**log_J_rate                                       ! cm-3 s-1
      prob_h     = MIN(1.-exp(-J_rate*ar_volume*DT), 1.)
      if (prob_h .gt. 0.) then
         xni     = MIN(prob_h*naero, 1000.E3)
      endif

      iceKoop = MAX(0.0, xni)

      end FUNCTION iceKoop

!+---+-----------------------------------------------------------------+
!.. Helper routine for Phillips et al (2008) ice nucleation.  Trude

      REAL FUNCTION delta_p (yy, y1, y2, aa, bb)
      IMPLICIT NONE

      REAL, INTENT(IN):: yy, y1, y2, aa, bb
      REAL:: dab, A, B, a0, a1, a2, a3

      A   = 6.*(aa-bb)/((y2-y1)*(y2-y1)*(y2-y1))
      B   = aa+(A*y1*y1*y1/6.)-(A*y1*y1*y2*0.5)
      a0  = B
      a1  = A*y1*y2
      a2  = -A*(y1+y2)*0.5
      a3  = A/3.

      if (yy.le.y1) then 
         dab = aa
      else if (yy.ge.y2) then
         dab = bb
      else
         dab = a0+(a1*yy)+(a2*yy*yy)+(a3*yy*yy*yy)
      endif

      if (dab.lt.aa) then 
         dab = aa
      endif
      if (dab.gt.bb) then 
         dab = bb
      endif
      delta_p = dab

      END FUNCTION delta_p 

!+---+-----------------------------------------------------------------+
!ctrlL

!+---+-----------------------------------------------------------------+
!..Compute _radiation_ effective radii of cloud water, ice, and snow.
!.. These are entirely consistent with microphysics assumptions, not
!.. constant or otherwise ad hoc as is internal to most radiation
!.. schemes.  Since only the smallest snowflakes should impact
!.. radiation, compute from first portion of complicated Field number
!.. distribution, not the second part, which is the larger sizes.
!+---+-----------------------------------------------------------------+

      subroutine calc_effectRad (kts, kte, islot)
!$acc routine seq

      IMPLICIT NONE

!..Sub arguments
      INTEGER, INTENT(IN):: kts, kte
      INTEGER, INTENT(IN):: islot
!..Local variables
      INTEGER:: k
      REAL:: smo2, smob, smoc
      REAL:: tc0, loga_, a_, b_
      DOUBLE PRECISION:: lamc, lami
      LOGICAL:: has_qc, has_qi, has_qs
      INTEGER:: inu_c
      real, dimension(15), parameter:: g_ratio = (/24,60,120,210,336,   &
     &                504,720,990,1320,1716,2184,2730,3360,4080,4896/)

      has_qc = .false.
      has_qi = .false.
      has_qs = .false.

      DO k = kts, kte
         tw_re_qc1d(islot,k) = RE_QC_BG
      ENDDO
      DO k = kts, kte
         tw_re_qi1d(islot,k) = RE_QI_BG
      ENDDO
      DO k = kts, kte
         tw_re_qs1d(islot,k) = RE_QS_BG
      ENDDO

      do k = kts, kte
         te_rho(islot,k) = 0.622*tw_p1d(islot,k)/(R*tw_t1d(islot,k)*(tw_qv1d(islot,k)+0.622))
         te_rc(islot,k) = MAX(R1, tw_qc1d(islot,k)*te_rho(islot,k))
         te_nc(islot,k) = MAX(2., MIN(tw_nc1d(islot,k)*te_rho(islot,k), Nt_c_max))
         if (.NOT. is_aerosol_aware) te_nc(islot,k) = Nt_c
         if (te_rc(islot,k).gt.R1 .and. te_nc(islot,k).gt.R2) has_qc = .true.
         te_ri(islot,k) = MAX(R1, tw_qi1d(islot,k)*te_rho(islot,k))
         te_ni(islot,k) = MAX(R2, tw_ni1d(islot,k)*te_rho(islot,k))
         if (te_ri(islot,k).gt.R1 .and. te_ni(islot,k).gt.R2) has_qi = .true.
         te_rs(islot,k) = MAX(R1, tw_qs1d(islot,k)*te_rho(islot,k))
         if (te_rs(islot,k).gt.R1) has_qs = .true.
      enddo

      if (has_qc) then
      do k = kts, kte
         if (te_rc(islot,k).le.R1 .or. te_nc(islot,k).le.R2) CYCLE
         if (te_nc(islot,k).lt.100) then
            inu_c = 15
         elseif (te_nc(islot,k).gt.1.E10) then
            inu_c = 2
         else
            inu_c = MIN(15, NINT(1000.E6/te_nc(islot,k)) + 2)
         endif
         lamc = (te_nc(islot,k)*am_r*g_ratio(inu_c)/te_rc(islot,k))**obmr
         tw_re_qc1d(islot,k) = MAX(2.51E-6, MIN(SNGL(0.5D0 * DBLE(3.+inu_c)/lamc), 50.E-6))
      enddo
      endif

      if (has_qi) then
      do k = kts, kte
         if (te_ri(islot,k).le.R1 .or. te_ni(islot,k).le.R2) CYCLE
         lami = (am_i*cig(2)*oig1*te_ni(islot,k)/te_ri(islot,k))**obmi
         tw_re_qi1d(islot,k) = MAX(2.51E-6, MIN(SNGL(0.5D0 * DBLE(3.+mu_i)/lami), 125.E-6))
      enddo
      endif

      if (has_qs) then
      do k = kts, kte
         if (te_rs(islot,k).le.R1) CYCLE
         tc0 = MIN(-0.1, tw_t1d(islot,k)-273.15)
         smob = te_rs(islot,k)*oams

!..All other moments based on reference, 2nd moment.  If bm_s.ne.2,
!.. then we must compute actual 2nd moment and use as reference.
         if (bm_s.gt.(2.0-1.e-3) .and. bm_s.lt.(2.0+1.e-3)) then
            smo2 = smob
         else
            loga_ = sa(1) + sa(2)*tc0 + sa(3)*bm_s &
     &         + sa(4)*tc0*bm_s + sa(5)*tc0*tc0 &
     &         + sa(6)*bm_s*bm_s + sa(7)*tc0*tc0*bm_s &
     &         + sa(8)*tc0*bm_s*bm_s + sa(9)*tc0*tc0*tc0 &
     &         + sa(10)*bm_s*bm_s*bm_s
            a_ = 10.0**loga_
            b_ = sb(1) + sb(2)*tc0 + sb(3)*bm_s &
     &         + sb(4)*tc0*bm_s + sb(5)*tc0*tc0 &
     &         + sb(6)*bm_s*bm_s + sb(7)*tc0*tc0*bm_s &
     &         + sb(8)*tc0*bm_s*bm_s + sb(9)*tc0*tc0*tc0 &
     &         + sb(10)*bm_s*bm_s*bm_s
            smo2 = (smob/a_)**(1./b_)
         endif
!..Calculate bm_s+1 (th) moment.  Useful for diameter calcs.
         loga_ = sa(1) + sa(2)*tc0 + sa(3)*cse(1) &
     &         + sa(4)*tc0*cse(1) + sa(5)*tc0*tc0 &
     &         + sa(6)*cse(1)*cse(1) + sa(7)*tc0*tc0*cse(1) &
     &         + sa(8)*tc0*cse(1)*cse(1) + sa(9)*tc0*tc0*tc0 &
     &         + sa(10)*cse(1)*cse(1)*cse(1)
         a_ = 10.0**loga_
         b_ = sb(1)+ sb(2)*tc0 + sb(3)*cse(1) + sb(4)*tc0*cse(1) &
     &        + sb(5)*tc0*tc0 + sb(6)*cse(1)*cse(1) &
     &        + sb(7)*tc0*tc0*cse(1) + sb(8)*tc0*cse(1)*cse(1) &
     &        + sb(9)*tc0*tc0*tc0 + sb(10)*cse(1)*cse(1)*cse(1)
         smoc = a_ * smo2**b_
         tw_re_qs1d(islot,k) = MAX(5.01E-6, MIN(0.5*(smoc/smob), 999.E-6))
      enddo
      endif

      end subroutine calc_effectRad

!+---+-----------------------------------------------------------------+
!..Compute radar reflectivity assuming 10 cm wavelength radar and using
!.. Rayleigh approximation.  Only complication is melted snow/graupel
!.. which we treat as water-coated ice spheres and use Uli Blahak's
!.. library of routines.  The meltwater fraction is simply the amount
!.. of frozen species remaining from what initially existed at the
!.. melting level interface.
!+---+-----------------------------------------------------------------+

      subroutine calc_refl10cm (qv1d, qc1d, qr1d, nr1d, qs1d, qg1d,     &
                          ng1d, qb1d, t1d, p1d, dBZ, kts, kte, ii, jj, ke_diag)

      IMPLICIT NONE

!..Sub arguments
      INTEGER, INTENT(IN):: kts, kte, ii, jj, ke_diag
      REAL, DIMENSION(kts:kte), INTENT(IN)::                            &
                qv1d, qc1d, qr1d, nr1d, qs1d, qg1d, ng1d, qb1d, t1d, p1d
      REAL, DIMENSION(kts:kte), INTENT(INOUT):: dBZ
!     REAL, DIMENSION(kts:kte), INTENT(INOUT):: vt_dBZ

!..Local variables
      REAL, DIMENSION(kts:kte):: temp, pres, qv, rho, rhof
      REAL, DIMENSION(kts:kte):: rc, rr, nr, rs, rg, ng, rb

      DOUBLE PRECISION, DIMENSION(kts:kte):: ilamr, ilamg, N0_r, N0_g
      REAL, DIMENSION(kts:kte):: mvd_r
      REAL, DIMENSION(kts:kte):: smob, smo2, smoc, smoz
      REAL:: oM3, M0, Mrat, slam1, slam2, xDs
      REAL:: ils1, ils2, t1_vts, t2_vts, t3_vts, t4_vts
      REAL:: vtr_dbz_wt, vts_dbz_wt, vtg_dbz_wt

      REAL, DIMENSION(kts:kte):: ze_rain, ze_snow, ze_graupel
      INTEGER, DIMENSION(kts:kte):: idx_bg

      DOUBLE PRECISION:: N0_exp, N0_min, lam_exp, lamr, lamg
      REAL:: a_, b_, loga_, tc0
      DOUBLE PRECISION:: fmelt_s, fmelt_g

      INTEGER:: i, k, k_0, kbot, n, ktop
      LOGICAL:: melti
      LOGICAL, DIMENSION(kts:kte):: L_qr, L_qs, L_qg

      DOUBLE PRECISION:: cback, x, eta, f_d
      REAL:: xslw1, ygra1, zans1
      INTEGER :: k_0loop

!+---+

      do k = kts, kte
         dBZ(k) = -35.0
      enddo

!+---+-----------------------------------------------------------------+
!..Put column of data into local arrays.
!+---+-----------------------------------------------------------------+

      do k = kts, kte
         temp(k) = t1d(k)
         qv(k) = MAX(1.E-10, qv1d(k))
         pres(k) = p1d(k)
         rho(k) = 0.622*pres(k)/(R*temp(k)*(qv(k)+0.622))
         rhof(k) = SQRT(RHO_NOT/rho(k))
         rc(k) = MAX(R1, qc1d(k)*rho(k))
         if (qr1d(k) .gt. R1) then
            rr(k) = qr1d(k)*rho(k)
            nr(k) = MAX(R2, nr1d(k)*rho(k))
            lamr = (am_r*crg(3)*org2*nr(k)/rr(k))**obmr
            ilamr(k) = 1./lamr
            N0_r(k) = nr(k)*org2*lamr**cre(2)
            mvd_r(k) = (3.0 + mu_r + 0.672) * ilamr(k)
            L_qr(k) = .true.
         else
            rr(k) = R1
            nr(k) = R1
            mvd_r(k) = 50.E-6
            L_qr(k) = .false.
         endif
         if (qs1d(k) .gt. R2) then
            rs(k) = qs1d(k)*rho(k)
            L_qs(k) = .true.
         else
            rs(k) = R1
            L_qs(k) = .false.
         endif
         if (qg1d(k) .gt. R2) then
            rg(k) = qg1d(k)*rho(k)
            ng(k) = MAX(R2, ng1d(k)*rho(k))
            rb(k) = MAX(qg1d(k)/rho_g(NRHG), qb1d(k))
            rb(k) = MIN(qg1d(k)/rho_g(1), rb(k))
            idx_bg(k) = MAX(1,MIN(NINT(qg1d(k)/rb(k) *0.01)+1,NRHG))
            if (.not. is_hail_aware) idx_bg(k) = idx_bg1
            L_qg(k) = .true.
         else
            rg(k) = R1
            ng(k) = R2
            idx_bg(k) = idx_bg1
            L_qg(k) = .false.
         endif
      enddo

!+---+-----------------------------------------------------------------+
!..Calculate y-intercept, slope, and useful moments for snow.
!+---+-----------------------------------------------------------------+
      do k = kts, kte
         smo2(k) = 0.
         smob(k) = 0.
         smoc(k) = 0.
         smoz(k) = 0.
      enddo
      if ( ( ke_diag > kts .and. ANY(L_qs .eqv. .true.) ) .or.  &
            (ke_diag == kts .and. L_qs(kts) .eqv. .true. ) ) then
      do k = kts, ke_diag ! kte
         if (.not. L_qs(k)) CYCLE
         tc0 = MIN(-0.1, temp(k)-273.15)
         smob(k) = rs(k)*oams

!..All other moments based on reference, 2nd moment.  If bm_s.ne.2,
!.. then we must compute actual 2nd moment and use as reference.
         if (bm_s.gt.(2.0-1.e-3) .and. bm_s.lt.(2.0+1.e-3)) then
            smo2(k) = smob(k)
         else
            loga_ = sa(1) + sa(2)*tc0 + sa(3)*bm_s &
     &         + sa(4)*tc0*bm_s + sa(5)*tc0*tc0 &
     &         + sa(6)*bm_s*bm_s + sa(7)*tc0*tc0*bm_s &
     &         + sa(8)*tc0*bm_s*bm_s + sa(9)*tc0*tc0*tc0 &
     &         + sa(10)*bm_s*bm_s*bm_s
            a_ = 10.0**loga_
            b_ = sb(1) + sb(2)*tc0 + sb(3)*bm_s &
     &         + sb(4)*tc0*bm_s + sb(5)*tc0*tc0 &
     &         + sb(6)*bm_s*bm_s + sb(7)*tc0*tc0*bm_s &
     &         + sb(8)*tc0*bm_s*bm_s + sb(9)*tc0*tc0*tc0 &
     &         + sb(10)*bm_s*bm_s*bm_s
            smo2(k) = (smob(k)/a_)**(1./b_)
         endif

!..Calculate bm_s+1 (th) moment.  Useful for diameter calcs.
         loga_ = sa(1) + sa(2)*tc0 + sa(3)*cse(1) &
     &         + sa(4)*tc0*cse(1) + sa(5)*tc0*tc0 &
     &         + sa(6)*cse(1)*cse(1) + sa(7)*tc0*tc0*cse(1) &
     &         + sa(8)*tc0*cse(1)*cse(1) + sa(9)*tc0*tc0*tc0 &
     &         + sa(10)*cse(1)*cse(1)*cse(1)
         a_ = 10.0**loga_
         b_ = sb(1)+ sb(2)*tc0 + sb(3)*cse(1) + sb(4)*tc0*cse(1) &
     &        + sb(5)*tc0*tc0 + sb(6)*cse(1)*cse(1) &
     &        + sb(7)*tc0*tc0*cse(1) + sb(8)*tc0*cse(1)*cse(1) &
     &        + sb(9)*tc0*tc0*tc0 + sb(10)*cse(1)*cse(1)*cse(1)
         smoc(k) = a_ * smo2(k)**b_

!..Calculate bm_s*2 (th) moment.  Useful for reflectivity.
         loga_ = sa(1) + sa(2)*tc0 + sa(3)*cse(3) &
     &         + sa(4)*tc0*cse(3) + sa(5)*tc0*tc0 &
     &         + sa(6)*cse(3)*cse(3) + sa(7)*tc0*tc0*cse(3) &
     &         + sa(8)*tc0*cse(3)*cse(3) + sa(9)*tc0*tc0*tc0 &
     &         + sa(10)*cse(3)*cse(3)*cse(3)
         a_ = 10.0**loga_
         b_ = sb(1)+ sb(2)*tc0 + sb(3)*cse(3) + sb(4)*tc0*cse(3) &
     &        + sb(5)*tc0*tc0 + sb(6)*cse(3)*cse(3) &
     &        + sb(7)*tc0*tc0*cse(3) + sb(8)*tc0*cse(3)*cse(3) &
     &        + sb(9)*tc0*tc0*tc0 + sb(10)*cse(3)*cse(3)*cse(3)
         smoz(k) = a_ * smo2(k)**b_
      enddo
      endif

!+---+-----------------------------------------------------------------+
!..Calculate y-intercept, slope values for graupel.
!+---+-----------------------------------------------------------------+

      if (ANY(L_qg .eqv. .true.)) then
      do k = kte, kts, -1
         lamg = (am_g(idx_bg(k))*cgg(3,1)*ogg2*ng(k)/rg(k))**obmg
         ilamg(k) = 1./lamg
         N0_g(k) = ng(k)*ogg2*lamg**cge(2,1)
      enddo
      else
         ilamg(:) = 0.
         N0_g(:) = 0.
      endif

!+---+-----------------------------------------------------------------+
!..Locate K-level of start of melting (k_0 is level above).
!+---+-----------------------------------------------------------------+
      melti = .false.
      k_0 = kts
      do k = kte-1, kts, -1
         if ( (temp(k).gt.273.15) .and. L_qr(k)                         &
     &                            .and. (L_qs(k+1).or.L_qg(k+1)) ) then
            k_0 = MAX(k+1, k_0)
            melti=.true.
            goto 195
         endif
      enddo
 195  continue

! Set loop limit for wet ice according to whether the full 3D field is needed or just k=1
      k_0loop = Min(k_0, ke_diag+1)

!+---+-----------------------------------------------------------------+
!..Do not do the so-called bright band if using the variable density
!.. graupel-hail category since the density increases during melting and
!.. will account for bright band behavior explicitly.
!+---+-----------------------------------------------------------------+
!     if (is_hail_aware) melti = .false.

!+---+-----------------------------------------------------------------+
!..Assume Rayleigh approximation at 10 cm wavelength. Rain (all temps)
!.. and non-water-coated snow and graupel when below freezing are
!.. simple. Integrations of m(D)*m(D)*N(D)*dD.
!+---+-----------------------------------------------------------------+

      do k = kts, ke_diag ! kte
         ze_rain(k) = 1.e-22
         ze_snow(k) = 1.e-22
         ze_graupel(k) = 1.e-22
         if (L_qr(k)) ze_rain(k) = N0_r(k)*crg(4)*ilamr(k)**cre(4)
         if (L_qs(k)) ze_snow(k) = (0.176/0.93) * (6.0/PI)*(6.0/PI)     &
     &                           * (am_s/900.0)*(am_s/900.0)*smoz(k)
         if (L_qg(k)) ze_graupel(k) = (0.176/0.93) * (6.0/PI)*(6.0/PI)  &
     &               * (am_g(idx_bg(k))/900.0)*(am_g(idx_bg(k))/900.0)  &
     &               * N0_g(k)*cgg(4,1)*ilamg(k)**cge(4,1)
      enddo

!+---+-----------------------------------------------------------------+
!..Special case of melting ice (snow/graupel) particles.  Assume the
!.. ice is surrounded by the liquid water.  Fraction of meltwater is
!.. extremely simple based on amount found above the melting level.
!.. Uses code from Uli Blahak (rayleigh_soak_wetgraupel and supporting
!.. routines).
!+---+-----------------------------------------------------------------+

      if (.not. iiwarm .and. melti .and. k_0.ge.2) then
       do k = k_0loop-1, kts, -1

!..Reflectivity contributed by melting snow
          if (L_qs(k) .and. L_qs(k_0) ) then
           fmelt_s = MAX(0.05d0, MIN(1.0d0-rs(k)/rs(k_0), 0.99d0))
           eta = 0.d0
           oM3 = 1./smoc(k)
           M0 = (smob(k)*oM3)
           Mrat = smob(k)*M0*M0*M0
           slam1 = M0 * Lam0
           slam2 = M0 * Lam1
           do n = 1, nrbins
              x = am_s * xxDs(n)**bm_s
              call rayleigh_soak_wetgraupel (x, DBLE(ocms), DBLE(obms), &
     &              fmelt_s, melt_outside_s, m_w_0, m_i_0, lamda_radar, &
     &              CBACK, mixingrulestring_s, matrixstring_s,          &
     &              inclusionstring_s, hoststring_s,                    &
     &              hostmatrixstring_s, hostinclusionstring_s)
              f_d = Mrat*(Kap0*DEXP(-slam1*xxDs(n))                     &
     &              + Kap1*(M0*xxDs(n))**mu_s * DEXP(-slam2*xxDs(n)))
              eta = eta + f_d * CBACK * simpson(n) * xdts(n)
           enddo
           ze_snow(k) = SNGL(lamda4 / (pi5 * K_w) * eta)
          endif

!..Reflectivity contributed by melting graupel

!         if (L_qg(k) .and. L_qg(k_0) ) then
!          fmelt_g = MAX(0.05d0, MIN(1.0d0-rg(k)/rg(k_0), 0.99d0))
!          eta = 0.d0
!          lamg = 1./ilamg(k)
!          do n = 1, nrbins
!             x = am_g(idx_bg(k)) * xxDg(n)**bm_g
!             call rayleigh_soak_wetgraupel (x, DBLE(ocmg(idx_bg(k))), DBLE(obmg), &
!    &              fmelt_g, melt_outside_g, m_w_0, m_i_0, lamda_radar, &
!    &              CBACK, mixingrulestring_g, matrixstring_g,          &
!    &              inclusionstring_g, hoststring_g,                    &
!    &              hostmatrixstring_g, hostinclusionstring_g)
!             f_d = N0_g(k)*xxDg(n)**mu_g * DEXP(-lamg*xxDg(n))
!             eta = eta + f_d * CBACK * simpson(n) * xdtg(n)
!          enddo
!          ze_graupel(k) = SNGL(lamda4 / (pi5 * K_w) * eta)
!         endif

       enddo
      endif

      do k = ke_diag, kts, -1
         dBZ(k) = 10.*log10((ze_rain(k)+ze_snow(k)+ze_graupel(k))*1.d18)
      enddo


!..Reflectivity-weighted terminal velocity (snow, rain, graupel, mix).
!     do k = kte, kts, -1
!        vt_dBZ(k) = 1.E-3
!        if (rs(k).gt.R2) then
!         Mrat = smob(k) / smoc(k)
!         ils1 = 1./(Mrat*Lam0 + fv_s)
!         ils2 = 1./(Mrat*Lam1 + fv_s)
!         t1_vts = Kap0*csg(5)*ils1**cse(5)
!         t2_vts = Kap1*Mrat**mu_s*csg(11)*ils2**cse(11)
!         ils1 = 1./(Mrat*Lam0)
!         ils2 = 1./(Mrat*Lam1)
!         t3_vts = Kap0*csg(6)*ils1**cse(6)
!         t4_vts = Kap1*Mrat**mu_s*csg(12)*ils2**cse(12)
!         vts_dbz_wt = rhof(k)*av_s * (t1_vts+t2_vts)/(t3_vts+t4_vts)
!         if (temp(k).ge.273.15 .and. temp(k).lt.275.15) then
!            vts_dbz_wt = vts_dbz_wt*1.5
!         elseif (temp(k).ge.275.15) then
!            vts_dbz_wt = vts_dbz_wt*2.0
!         endif
!        else
!         vts_dbz_wt = 1.E-3
!        endif

!        if (rr(k).gt.R1) then
!         lamr = 1./ilamr(k)
!         vtr_dbz_wt = rhof(k)*av_r*crg(13)*(lamr+fv_r)**(-cre(13))      &
!    &               / (crg(4)*lamr**(-cre(4)))
!        else
!         vtr_dbz_wt = 1.E-3
!        endif

!        if (rg(k).gt.R2) then
!         lamg = 1./ilamg(k)
!         vtg_dbz_wt = rhof(k)*av_g(idx_bg(k))*cgg(5,idx_bg(k))*lamg**(-cge(5,idx_bg(k)))               &
!    &               / (cgg(4,1)*lamg**(-cge(4,1)))
!        else
!         vtg_dbz_wt = 1.E-3
!        endif

!        vt_dBZ(k) = (vts_dbz_wt*ze_snow(k) + vtr_dbz_wt*ze_rain(k)      &
!    &                + vtg_dbz_wt*ze_graupel(k))                        &
!    &                / (ze_rain(k)+ze_snow(k)+ze_graupel(k))
!     enddo

      end subroutine calc_refl10cm
!
!+---+-----------------------------------------------------------------+
!
      real function theta_e(pres_Pa,temp_K,w_non,tlcl_K)
!$acc routine seq
!..
!..         The following code was based on Bolton (1980) eqn #43
!..         and claims to have 0.3 K maximum error within -35 < T < 35 C
!..            pres_Pa = Pressure in Pascals
!..            temp_K  = Temperature in Kelvin
!..            w_non   = mixing ratio (non-dimensional = kg/kg)
!..            tlcl_K  = Temperature at Lifting Condensation Level (K)
!..
      IMPLICIT NONE

      real:: pres_Pa, temp_K, w_non, tlcl_K
      real:: pp, tt, rr, tlc, power, xx, p1, p2

!+---+

      pp = pres_Pa
      tt = temp_K
      rr = w_non + 1.e-8
      tlc = tlcl_K

      power=(0.2854*(1.0 - (0.28*rr) ))
      xx = tt * (100000.0/pp)**power

      p1 = (3.376/tlc) - 0.00254
      p2 = (rr*1000.0) * (1.0 + 0.81*rr)
      
      theta_e = xx * exp(p1*p2)

      return
      end
!
!+---+-----------------------------------------------------------------+
!
      real function t_lcl(temp_K,tdew_K)
!$acc routine seq
!..
!..         The following code was based on Bolton (1980) eqn #15
!..         and claims to have 0.1 K maximum error within -35 < T < 35 C
!..            temp_K  = Temperature in Kelvin
!..            tdew_K  = Dewpoint T at Lifting Condensation Level (K)
!..
      IMPLICIT NONE

      real:: temp_K, tdew_K
      real:: tt, tttd, denom

!+---+

      tt = temp_K
      tttd= tdew_K
      denom= ( 1.0/(tttd-56.0) ) + (log(tt/tttd)/800.)
      t_lcl = ( 1.0 / denom ) + 56.0
      return
      end
!
!+---+-----------------------------------------------------------------+
!
      real function t_dew(pres_Pa,w_non)
!$acc routine seq
!..
!..            pres_Pa = Pressure in Pascals
!..            w_non   = mixing ratio (non-dimensional = kg/kg)
!..
      IMPLICIT NONE

      real:: pres_Pa, w_non
      real:: p, RR, ES, ESLN

!+---+

      p = pres_Pa
      RR=w_non+1e-8
      ES=P*RR/(.622+RR)
      ESLN=LOG(ES)
      T_Dew=(35.86*ESLN-4947.2325)/(ESLN-23.6837)
      return
      end
!
!+---+-----------------------------------------------------------------+
!
      real function theta_wetb(thetae_K)
!$acc routine seq
!..
!..              Eqn below was gotten from polynomial fit to data in
!..              Smithsonian Meteorological Tables showing Theta-e
!..              and Theta-w
!..
      IMPLICIT NONE

      real:: thetae_K
      real:: x, answer

!+---+

      real*8, parameter :: c(0:6) = (/ -1.00922292e-10, -1.47945344e-8, -1.7303757e-6 &
     &      ,-0.00012709,      1.15849867e-6, -3.518296861e-9           &
     &      ,3.5741522e-12 /)
      real*8, parameter :: d(0:6) = (/ 0.00000000,   -3.5223513e-10, -5.7250807e-8 &
     &     ,-5.83975422e-6, 4.72445163e-8, -1.13402845e-10              &
     &     ,8.729580402e-14 /)

      x=min(475.0,thetae_K)
           
      if( x .le. 335.5 ) then
         answer = c(0)+x*(c(1)+x*(c(2)+x*(c(3)+x*(c(4)+x*(c(5)+         &
     &            x*c(6) )))))
      else
         answer = d(0)+x*(d(1)+x*(d(2)+x*(d(3)+x*(d(4)+x*(d(5)+         &
     &            x*d(6) )))))
      endif

      theta_wetb = answer + 273.15

      return
      end
!
!+---+-----------------------------------------------------------------+
!
      real function compT_fr_The(thelcl_K,pres_Pa)
!$acc routine seq
!..
!..            pres_Pa = Pressure in Pascals
!..            thelcl  = Theta-e at LCL (units in Kelvin)
!..
!..            Temperature (K) is returned given Theta-e at LCL
!..            and a pressure.  This describes a moist-adiabat.
!..            This temperature is the parcel temp at level Pres
!..            along moist adiabat described by theta-e.
!..
      IMPLICIT NONE

      real:: thelcl_K, pres_Pa
      real:: guess, epsilon, w1, w2, tenu, tenup, cor, thwlcl_K
      integer:: iter

!+---+

      guess= (thelcl_K - 0.5 * ( max(thelcl_K-270., 0.))**1.05)         &
     &     * (pres_Pa/100000.0)**.2
      epsilon=0.01
      do iter=1,100
         w1 = rslf(pres_Pa,guess)
         w2 = rslf(pres_Pa,guess+1.)
         tenu = theta_e(pres_Pa,guess,w1,guess)
         tenup = theta_e(pres_Pa,guess+1,w2,guess+1.)
         cor = (thelcl_K - tenu) / (tenup - tenu)
         guess = guess + cor
         if( (cor.lt.epsilon) .and. (-cor.lt.epsilon) ) then
            compT_fr_The=guess
            return
         endif
      enddo
!     print*, '  convergence not reached '
      thwlcl_K=theta_wetb(thelcl_K)
      compT_fr_The = thwlcl_K*((pres_Pa/100000.0)**0.286)

      return
      end

!+---+-----------------------------------------------------------------+
!+---+-----------------------------------------------------------------+
END MODULE module_mp_thompson
!+---+-----------------------------------------------------------------+
