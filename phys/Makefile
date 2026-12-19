

LN      =       ln -sf
MAKE    =       make -i -r
RM      =       rm -f


MODULES = \
	ccpp_kind_types.o \
	module_bep_bem_helper.o \
	complex_number_module.o \
	module_cam_shr_kind_mod.o \
	module_cam_support.o \
	module_cam_shr_const_mod.o \
	module_cam_physconst.o \
	module_cam_cldwat.o \
	module_cam_wv_saturation.o \
	module_cam_esinti.o \
	module_cam_gffgch.o \
	module_cam_error_function.o \
	module_cam_constituents.o \
	module_cam_trb_mtn_stress.o \
	module_cam_molec_diff.o \
	module_cam_upper_bc.o \
	module_cam_bl_diffusion_solver.o \
	module_cam_bl_eddy_diff.o \
	module_cam_mp_microp_aero.o \
	module_cam_mp_cldwat2m_micro.o \
	module_cam_mp_ndrop.o \
	module_cam_mp_modal_aero_initialize_data_phys.o \
	module_cam_mp_radconstants.o \
	module_cam_mp_conv_water.o \
	module_cam_mp_qneg3.o \
	module_data_cam_mam_aero.o \
	module_data_cam_mam_asect.o \
	module_cam_infnan.o \
	$(PHYS_PLUS) \
	module_ysu_gpu_workspace.o \
	module_bl_ysu.o \
	module_bl_shinhong.o \
	module_bl_mrf.o \
	module_bl_gfs.o \
        module_bl_gfsedmf.o \
	module_bl_myjpbl.o \
	module_bl_qnsepbl.o \
	module_bl_acm.o \
        module_bl_mynnedmf_common.o \
        module_bl_mynnedmf.o \
        module_bl_mynnedmf_driver.o \
        module_bl_mynnedmf_gpu.o \
	module_bl_fogdes.o \
	module_bl_gwdo.o \
	module_bl_gwdo_gsl.o \
	module_bl_myjurb.o \
	module_bl_boulac.o \
	module_checkerror.o \
	module_bl_camuwpbl_driver.o \
	module_bl_mfshconvpbl.o \
	module_bl_eepsilon.o \
	module_bl_keps.o \
        module_shcu_camuwshcu_driver.o \
	module_shcu_camuwshcu.o \
	module_shcu_deng.o          \
	module_shcu_grims.o \
	module_shcu_nscv.o \
	module_cu_camzm_driver.o \
	module_cu_camzm.o \
	module_bl_temf.o \
	module_bl_gbmpbl.o \
	module_cu_g3.o \
	module_cu_kf.o  \
	module_cu_bmj.o \
	module_cu_kfeta.o \
	module_cu_mskf.o \
	module_cu_tiedtke.o\
	module_cu_ntiedtke.o\
	module_cu_gd.o \
	module_cu_gfl_common.o \
	module_cu_gfl_deep.o \
	module_cu_gfl_sh.o \
	module_cu_gfl_wrf.o \
	module_cu_ksas.o \
	module_cu_nsas.o \
	module_cu_sas.o \
	module_gocart_coupling.o \
	module_cu_scalesas.o \
	module_cu_osas.o \
	module_cu_kfcup.o \
	module_madwrf.o \
	module_mp_radar.o \
	module_mp_kessler.o \
	module_mp_lin.o  \
	module_mp_sbu_ylin.o  \
	module_mp_wsm3.o \
	module_mp_wsm5.o \
	module_mp_wsm6.o \
	module_mp_wsm6r.o \
	module_mp_wsm7.o \
	module_mp_etanew.o \
	module_mp_fer_hires.o \
	module_mp_thompson.o \
	module_mp_tempo_cfgs.o \
	module_mp_tempo_params.o \
	module_mp_tempo_utils.o \
	module_mp_tempo_diags.o \
	module_mp_tempo_ml.o \
	module_mp_tempo_aerosols.o \
	module_mp_tempo_main.o \
	module_mp_tempo_driver.o \
	module_mp_rcon.o \
        module_fire_emis.o \
	module_mp_SBM_polar_radar.o \
	module_mp_full_sbm.o \
	module_mp_fast_sbm.o \
	module_ltng_lpi.o \
	module_mp_gsfcgce.o \
	module_mp_gsfcgce_4ice_nuwrf.o \
	module_mp_morr_two_moment.o \
        module_mp_p3.o \
        module_mp_jensen_ishmael.o \
        module_mp_morr_two_moment_aero.o \
	module_mp_milbrandt2mom.o \
	module_mp_nssl_2mom.o \
	module_mp_wdm5.o \
	module_mp_wdm6.o \
	module_mp_wdm7.o \
	module_mp_udm.o \
	module_mp_ntu.o \
	module_mp_cammgmp_driver.o \
	module_ra_sw.o  \
	module_ra_clWRF_support.o  \
	module_ra_gsfcsw.o \
	module_ra_goddard.o \
        module_ra_effective_radius.o \
	module_ra_rrtm.o  \
	module_ra_rrtmg_lw.o  \
	module_ra_rrtmg_sw.o  \
	module_ra_rrtmg_aero_optical_util_cmaq.o \
	module_ra_rrtmg_lwf.o  \
	module_ra_rrtmg_swf.o  \
	module_ra_rrtmg_lwk.o  \
	module_ra_rrtmg_swk.o  \
	module_ra_cam_support.o \
	module_ra_cam.o \
	module_ra_gfdleta.o \
	module_ra_flg.o \
	module_ra_hs.o  \
	module_ra_eclipse.o \
	module_ra_aerosol.o  \
	module_ra_farms.o  \
	module_sf_sfclay.o \
	module_sf_sfclayrev.o \
	module_sf_gfs.o \
	module_sf_exchcoef.o \
	module_sf_gfdl.o \
	module_sf_slab.o  \
	module_sf_noahdrv.o  \
	module_sf_noahlsm.o  \
	module_sf_clm.o  \
	module_sf_ctsm.o \
        module_sf_ssib.o  \
	module_sf_noah_seaice.o \
	module_sf_noah_seaice_drv.o \
	module_sf_noahlsm_glacial_only.o \
        module_sf_gecros.o \
        module_sf_urban.o  \
        module_sf_bep.o  \
        module_sf_bep_bem.o \
        module_sf_bem.o \
	module_sf_pxlsm.o \
	module_sf_pxlsm_data.o \
	module_sf_ruclsm.o \
	module_sf_sfcdiags.o \
	module_sf_sfcdiags_ruclsm.o \
	module_sf_sstskin.o \
	module_sf_tmnupdate.o \
	module_sf_ocean_driver.o \
	module_sf_oml.o \
	module_sf_3dpwp.o \
	module_sf_myjsfc.o \
	module_sf_qnsesfc.o \
	module_sf_mynnsfc_common.o \
	module_sf_mynnsfc_driver.o \
	module_sf_mynnsfc_land.o \
	module_sf_mynnsfc_water.o \
	module_sf_mynnsfc_ice.o \
	module_sf_fogdes.o \
	module_sf_pxsfclay.o \
	module_sf_temfsfclay.o \
	module_sf_idealscmsfclay.o \
	module_sf_scmflux.o \
	module_sf_scmskintemp.o \
	module_physics_addtendc.o \
	module_physics_init.o \
	module_gfs_machine.o \
	module_gfs_funcphys.o \
	module_gfs_physcons.o \
	module_progtm.o \
	module_pbl_driver.o \
	module_data_gocart_dust.o \
        module_dust_emis.o \
	module_cumulus_driver.o \
	module_shallowcu_driver.o \
	module_microphysics_driver.o \
	module_microphysics_zero_out.o \
	module_mixactivate.o \
	module_radiation_driver.o \
	module_surface_driver.o \
	module_lightning_driver.o \
	module_ltng_cpmpr92z.o \
	module_ltng_crmpr92.o \
	module_ltng_iccg.o \
	module_calc_lpi_new.o \
	module_ltng_pe.o \
	module_ltng_strokes.o \
	module_fdda_psufddagd.o \
	module_fdda_spnudging.o \
	module_fddagd_driver.o  \
        module_fddaobs_rtfdda.o \
	module_fddaobs_driver.o \
	module_wind_fitch.o \
	module_wind_mav.o \
	module_sf_lake.o \
	module_diagnostics_driver.o \
	module_diagvar_cordex.o \
	module_irrigation.o

FIRE_MODULES = \
        module_fr_fire_driver.o \
        module_fr_fire_driver_wrf.o \
        module_fr_fire_atm.o \
        module_fr_fire_model.o \
        module_fr_fire_core.o \
        module_fr_fire_phys.o \
        module_fr_fire_util.o \
        module_firebrand_spotting_mpi.o \
        module_firebrand_spotting.o

DIAGNOSTIC_MODULES_EM = \
	module_diag_afwa.o \
	module_diag_cl.o \
	module_diag_functions.o \
	module_diag_cordex.o \
        module_diag_hailcast.o \
	module_diag_misc.o \
	module_diag_nwp.o \
        module_diag_rasm.o \
	module_diag_pld.o \
	module_diag_zld.o \
	module_diag_trad_fields.o \
        module_diag_solar.o

PHYSMMM_MODULES = \
	physics_mmm/sf_sfclayrev.o \
	physics_mmm/cu_ntiedtke.o \
	physics_mmm/module_libmassv.o \
	physics_mmm/mp_wsm6.o \
	physics_mmm/mp_wsm6_effectRad.o \
	physics_mmm/mp_radar.o \
    physics_mmm/bl_gwdo.o \
    physics_mmm/bl_shinhong.o \
    physics_mmm/bl_ysu.o

NOAHMP_MODULES = \
        noahmp/utility/Machine.o \
        noahmp/src/GpuStatusMod.o \
        noahmp/drivers/wrf/GpuC4ParameterTypeMod.o \
        noahmp/src/GpuBiochemSoaVarType.o \
        noahmp/src/GpuConfigSoaVarType.o \
        noahmp/src/GpuEnergySoaVarType.o \
        noahmp/src/GpuForcingSoaVarType.o \
        noahmp/src/GpuWaterSoaVarType.o \
        noahmp/src/GpuWaterSoaAllocMod.o \
        noahmp/src/GpuSoaAllocMod.o \
        noahmp/drivers/wrf/NoahmpIOVarType.o \
        noahmp/drivers/wrf/GpuIOVarInitMod.o \
        noahmp/drivers/wrf/GpuReadTableMod.o \
        noahmp/drivers/wrf/GpuSnowInitMod.o \
        noahmp/drivers/wrf/GpuInitMainMod.o \
        noahmp/drivers/wrf/GroundWaterMmfMod.o \
        noahmp/drivers/wrf/NoahmpGroundwaterInitMod.o \
        noahmp/drivers/wrf/NoahmpIOVarInitMod.o \
        noahmp/drivers/wrf/NoahmpReadTableMod.o \
        noahmp/drivers/wrf/NoahmpSnowInitMod.o \
        noahmp/drivers/wrf/NoahmpInitMainMod.o \
        noahmp/drivers/wrf/NoahmpUrbanDriverMainMod.o \
        noahmp/src/BiochemVarType.o \
        noahmp/src/ConfigVarType.o \
        noahmp/src/ConstantDefineMod.o \
        noahmp/src/EnergyVarType.o \
        noahmp/src/ForcingVarType.o \
        noahmp/src/GpuBiochemVarType.o \
        noahmp/src/GpuConfigVarType.o \
        noahmp/src/GpuEnergyVarType.o \
        noahmp/src/GpuForcingVarType.o \
        noahmp/src/GpuSnowLayerWaterComboMod.o \
        noahmp/src/GpuWaterVarType.o \
        noahmp/src/GpuVarType.o \
        noahmp/drivers/wrf/GpuBiochemVarInTransferMod.o \
        noahmp/drivers/wrf/GpuBiochemVarOutTransferMod.o \
        noahmp/drivers/wrf/GpuConfigVarInTransferMod.o \
        noahmp/drivers/wrf/GpuConfigVarOutTransferMod.o \
        noahmp/drivers/wrf/GpuEnergyVarInTransferMod.o \
        noahmp/drivers/wrf/GpuEnergyVarOutTransferMod.o \
        noahmp/drivers/wrf/GpuForcingVarInTransferMod.o \
        noahmp/drivers/wrf/GpuForcingVarOutTransferMod.o \
        noahmp/drivers/wrf/GpuPedoTransferSR2006Mod.o \
        noahmp/drivers/wrf/GpuWaterVarInTransferMod.o \
        noahmp/drivers/wrf/GpuWaterVarOutTransferMod.o \
        noahmp/src/GpuAtmosForcingMod.o \
        noahmp/src/GpuBalanceErrorCheckGlacierMod.o \
        noahmp/src/GpuBalanceErrorCheckMod.o \
        noahmp/src/GpuBiochemVarInitMod.o \
        noahmp/src/GpuCanopyHydrologyMod.o \
        noahmp/src/GpuCanopyRadiationTwoStreamMod.o \
        noahmp/src/GpuCanopyWaterInterceptMod.o \
        noahmp/src/GpuCarbonFluxCropMod.o \
        noahmp/src/GpuCarbonFluxNatureVegMod.o \
        noahmp/src/GpuBiochemNatureVegMainMod.o \
        noahmp/src/GpuConfigVarInitMod.o \
        noahmp/src/GpuCropGrowDegreeDayMod.o \
        noahmp/src/GpuCropPhotosynthesisMod.o \
        noahmp/src/GpuBiochemCropMainMod.o \
        noahmp/src/GpuEnergyVarInitMod.o \
        noahmp/src/GpuForcingVarInitMod.o \
        noahmp/src/GpuGeneralInitGlacierMod.o \
        noahmp/src/GpuGeneralInitMod.o \
        noahmp/src/GpuGlacierIceThermalPropertyMod.o \
        noahmp/src/GpuGlacierPhaseChangeMod.o \
        noahmp/src/GpuGlacierThermalDiffusionMod.o \
        noahmp/src/GpuGroundAlbedoGlacierMod.o \
        noahmp/src/GpuGroundAlbedoMod.o \
        noahmp/src/GpuGroundRoughnessPropertyGlacierMod.o \
        noahmp/src/GpuGroundRoughnessPropertyMod.o \
        noahmp/src/GpuGroundWaterTopModelMod.o \
        noahmp/src/GpuHumiditySaturationMod.o \
        noahmp/src/GpuIrrigationTriggerMod.o \
        noahmp/src/GpuIrrigationPrepareMod.o \
        noahmp/src/GpuMatrixSolverTriDiagonalMod.o \
        noahmp/src/GpuGlacierTemperatureSolverMod.o \
        noahmp/src/GpuGlacierTemperatureMainMod.o \
        noahmp/src/GpuPhenologyMainMod.o \
        noahmp/src/GpuPrecipitationHeatAdvectGlacierMod.o \
        noahmp/src/GpuPrecipitationHeatAdvectMod.o \
        noahmp/src/GpuPsychrometricVariableGlacierMod.o \
        noahmp/src/GpuPsychrometricVariableMod.o \
        noahmp/src/GpuResistanceAboveCanopyChen97Mod.o \
        noahmp/src/GpuResistanceAboveCanopyMostMod.o \
        noahmp/src/GpuResistanceBareGroundChen97Mod.o \
        noahmp/src/GpuResistanceBareGroundMostMod.o \
        noahmp/src/GpuResistanceCanopyStomataBallBerryMod.o \
        noahmp/src/GpuResistanceCanopyStomataJarvisMod.o \
        noahmp/src/GpuResistanceGroundEvaporationGlacierMod.o \
        noahmp/src/GpuResistanceGroundEvaporationMod.o \
        noahmp/src/GpuResistanceLeafToGroundMod.o \
        noahmp/src/GpuRunoffSubSurfaceDrainageMod.o \
        noahmp/src/GpuRunoffSubSurfaceGroundWaterMod.o \
        noahmp/src/GpuRunoffSurfaceBatsMod.o \
        noahmp/src/GpuRunoffSurfaceExcessDynamicVicMod.o \
        noahmp/src/GpuRunoffSurfaceTopModelEquiMod.o \
        noahmp/src/GpuRunoffSurfaceTopModelGrdMod.o \
        noahmp/src/GpuRunoffSurfaceTopModelMmfMod.o \
        noahmp/src/GpuRunoffSurfaceVicMod.o \
        noahmp/src/GpuRunoffSurfaceWetlandMod.o \
        noahmp/src/GpuRunoffSurfaceXinAnJiangMod.o \
        noahmp/src/GpuShallowWaterTableMmfMod.o \
        noahmp/src/GpuRunoffSubSurfaceShallowMmfMod.o \
        noahmp/src/GpuSnowAerosolSnicarMod.o \
        noahmp/src/GpuSnowAgingBatsMod.o \
        noahmp/src/GpuSnowAgingSnicarMod.o \
        noahmp/src/GpuSnowAlbedoBatsMod.o \
        noahmp/src/GpuSnowAlbedoClassMod.o \
        noahmp/src/GpuSnowCoverGlacierMod.o \
        noahmp/src/GpuSnowCoverGroundAR25Mod.o \
        noahmp/src/GpuSnowCoverGroundNiu07Mod.o \
        noahmp/src/GpuSnowFreshRadiusMod.o \
        noahmp/src/GpuSnowLayerCombineMod.o \
        noahmp/src/GpuSnowLayerDivideMod.o \
        noahmp/src/GpuSnowThermalPropertyMod.o \
        noahmp/src/GpuGroundThermalPropertyGlacierMod.o \
        noahmp/src/GpuSnowfallBelowCanopyMod.o \
        noahmp/src/GpuSnowpackCompactionAR24Mod.o \
        noahmp/src/GpuSnowpackCompactionMod.o \
        noahmp/src/GpuSnowpackHydrologyGlacierMod.o \
        noahmp/src/GpuSnowWaterMainGlacierMod.o \
        noahmp/src/GpuSnowpackHydrologyMod.o \
        noahmp/src/GpuSnowWaterMainMod.o \
        noahmp/src/GpuSoilHydraulicPropertyMod.o \
        noahmp/src/GpuIrrigationInfilPhilipMod.o \
        noahmp/src/GpuIrrigationFloodMod.o \
        noahmp/src/GpuIrrigationMicroMod.o \
        noahmp/src/GpuRunoffSurfaceFreeDrainMod.o \
        noahmp/src/GpuSoilMoistureSolverMod.o \
        noahmp/src/GpuSoilSnowTemperatureSolverMod.o \
        noahmp/src/GpuSoilSnowThermalDiffusionMod.o \
        noahmp/src/GpuSoilSnowTemperatureMainMod.o \
        noahmp/src/GpuSoilThermalPropertyMod.o \
        noahmp/src/GpuGroundThermalPropertyMod.o \
        noahmp/src/GpuSoilWaterDiffusionRichardsMod.o \
        noahmp/src/GpuSoilWaterInfilGreenAmptMod.o \
        noahmp/src/GpuSoilWaterInfilPhilipMod.o \
        noahmp/src/GpuSoilWaterInfilSmithParlangeMod.o \
        noahmp/src/GpuRunoffSurfaceDynamicVicMod.o \
        noahmp/src/GpuSoilWaterMainMod.o \
        noahmp/src/GpuSoilWaterSupercoolKoren99Mod.o \
        noahmp/src/GpuSoilWaterSupercoolNiu06Mod.o \
        noahmp/src/GpuSoilSnowWaterPhaseChangeMod.o \
        noahmp/src/GpuSoilWaterTranspirationMod.o \
        noahmp/src/GpuSurfaceAlbedoMod.o \
        noahmp/src/GpuSurfaceEmissivityGlacierMod.o \
        noahmp/src/GpuSurfaceEmissivityMod.o \
        noahmp/src/GpuSurfaceRadiationGlacierMod.o \
        noahmp/src/GpuSurfaceRadiationMod.o \
        noahmp/src/GpuTileDrainageEquiDepthMod.o \
        noahmp/src/GpuTileDrainageSimpleMod.o \
        noahmp/src/GpuVaporPressureSaturationMod.o \
        noahmp/src/GpuSurfaceEnergyFluxBareGroundMod.o \
        noahmp/src/GpuSurfaceEnergyFluxGlacierMod.o \
        noahmp/src/GpuSurfaceEnergyFluxVegetatedMod.o \
        noahmp/src/GpuEnergyMainMod.o \
        noahmp/src/GpuWaterMainGlacierMod.o \
        noahmp/src/GpuWaterMainMod.o \
        noahmp/src/GpuMainMod.o \
        noahmp/src/GpuWaterTableDepthSearchMod.o \
        noahmp/src/GpuWaterTableEquilibriumMod.o \
        noahmp/src/GpuRunoffSubSurfaceEquiWaterTableMod.o \
        noahmp/src/GpuTileDrainageHooghoudtMod.o \
        noahmp/src/GpuWaterVarInitMod.o \
        noahmp/drivers/wrf/NoahmpGpuDriverMod.o \
        noahmp/drivers/wrf/GpuDriverMainMod.o \
        noahmp/src/GpuWetlandWaterZhang22Mod.o \
        noahmp/src/SnowInputSnicarMod.o \
        noahmp/drivers/wrf/NoahmpWRFinitMod.o \
        noahmp/src/SnowLayerWaterComboMod.o \
        noahmp/src/WaterVarType.o \
        noahmp/src/NoahmpVarType.o \
        noahmp/drivers/wrf/BiochemVarInTransferMod.o \
        noahmp/drivers/wrf/BiochemVarOutTransferMod.o \
        noahmp/drivers/wrf/ConfigVarInTransferMod.o \
        noahmp/drivers/wrf/ConfigVarOutTransferMod.o \
        noahmp/drivers/wrf/EnergyVarInTransferMod.o \
        noahmp/drivers/wrf/EnergyVarOutTransferMod.o \
        noahmp/drivers/wrf/ForcingVarInTransferMod.o \
        noahmp/drivers/wrf/ForcingVarOutTransferMod.o \
        noahmp/drivers/wrf/PedoTransferSR2006Mod.o \
        noahmp/drivers/wrf/WaterVarInTransferMod.o \
        noahmp/drivers/wrf/WaterVarOutTransferMod.o \
        noahmp/src/AtmosForcingMod.o \
        noahmp/src/BalanceErrorCheckGlacierMod.o \
        noahmp/src/BalanceErrorCheckMod.o \
        noahmp/src/BiochemVarInitMod.o \
        noahmp/src/CanopyHydrologyMod.o \
        noahmp/src/CanopyRadiationTwoStreamMod.o \
        noahmp/src/CanopyWaterInterceptMod.o \
        noahmp/src/CarbonFluxCropMod.o \
        noahmp/src/CarbonFluxNatureVegMod.o \
        noahmp/src/BiochemNatureVegMainMod.o \
        noahmp/src/ConfigVarInitMod.o \
        noahmp/src/CropGrowDegreeDayMod.o \
        noahmp/src/CropPhotosynthesisMod.o \
        noahmp/src/BiochemCropMainMod.o \
        noahmp/src/EnergyVarInitMod.o \
        noahmp/src/ForcingVarInitMod.o \
        noahmp/src/GeneralInitGlacierMod.o \
        noahmp/src/GeneralInitMod.o \
        noahmp/src/GlacierIceThermalPropertyMod.o \
        noahmp/src/GlacierPhaseChangeMod.o \
        noahmp/src/GlacierThermalDiffusionMod.o \
        noahmp/src/GroundAlbedoGlacierMod.o \
        noahmp/src/GroundAlbedoMod.o \
        noahmp/src/GroundRoughnessPropertyGlacierMod.o \
        noahmp/src/GroundRoughnessPropertyMod.o \
        noahmp/src/GroundWaterTopModelMod.o \
        noahmp/src/HumiditySaturationMod.o \
        noahmp/src/IrrigationTriggerMod.o \
        noahmp/src/IrrigationPrepareMod.o \
        noahmp/src/MatrixSolverTriDiagonalMod.o \
        noahmp/src/GlacierTemperatureSolverMod.o \
        noahmp/src/GlacierTemperatureMainMod.o \
        noahmp/src/PhenologyMainMod.o \
        noahmp/src/PrecipitationHeatAdvectGlacierMod.o \
        noahmp/src/PrecipitationHeatAdvectMod.o \
        noahmp/src/PsychrometricVariableGlacierMod.o \
        noahmp/src/PsychrometricVariableMod.o \
        noahmp/src/ResistanceAboveCanopyChen97Mod.o \
        noahmp/src/ResistanceAboveCanopyMostMod.o \
        noahmp/src/ResistanceBareGroundChen97Mod.o \
        noahmp/src/ResistanceBareGroundMostMod.o \
        noahmp/src/ResistanceCanopyStomataBallBerryMod.o \
        noahmp/src/ResistanceCanopyStomataJarvisMod.o \
        noahmp/src/ResistanceGroundEvaporationGlacierMod.o \
        noahmp/src/ResistanceGroundEvaporationMod.o \
        noahmp/src/ResistanceLeafToGroundMod.o \
        noahmp/src/RunoffSubSurfaceDrainageMod.o \
        noahmp/src/RunoffSubSurfaceGroundWaterMod.o \
        noahmp/src/RunoffSurfaceBatsMod.o \
        noahmp/src/RunoffSurfaceExcessDynamicVicMod.o \
        noahmp/src/RunoffSurfaceTopModelEquiMod.o \
        noahmp/src/RunoffSurfaceTopModelGrdMod.o \
        noahmp/src/RunoffSurfaceTopModelMmfMod.o \
        noahmp/src/RunoffSurfaceVicMod.o \
        noahmp/src/RunoffSurfaceWetlandMod.o \
        noahmp/src/RunoffSurfaceXinAnJiangMod.o \
        noahmp/src/ShallowWaterTableMmfMod.o \
        noahmp/src/RunoffSubSurfaceShallowMmfMod.o \
        noahmp/src/SnowAerosolSnicarMod.o \
        noahmp/src/SnowAgingBatsMod.o \
        noahmp/src/SnowAgingSnicarMod.o \
        noahmp/src/SnowAlbedoBatsMod.o \
        noahmp/src/SnowAlbedoClassMod.o \
        noahmp/src/SnowCoverGlacierMod.o \
        noahmp/src/SnowCoverGroundAR25Mod.o \
        noahmp/src/SnowCoverGroundNiu07Mod.o \
        noahmp/src/SnowFreshRadiusMod.o \
        noahmp/src/SnowLayerCombineMod.o \
        noahmp/src/SnowLayerDivideMod.o \
        noahmp/src/SnowThermalPropertyMod.o \
        noahmp/src/GroundThermalPropertyGlacierMod.o \
        noahmp/src/SnowfallBelowCanopyMod.o \
        noahmp/src/SnowpackCompactionAR24Mod.o \
        noahmp/src/SnowpackCompactionMod.o \
        noahmp/src/SnowpackHydrologyGlacierMod.o \
        noahmp/src/SnowWaterMainGlacierMod.o \
        noahmp/src/SnowpackHydrologyMod.o \
        noahmp/src/SnowWaterMainMod.o \
        noahmp/src/SoilHydraulicPropertyMod.o \
        noahmp/src/IrrigationInfilPhilipMod.o \
        noahmp/src/IrrigationFloodMod.o \
        noahmp/src/IrrigationMicroMod.o \
        noahmp/src/RunoffSurfaceFreeDrainMod.o \
        noahmp/src/SoilMoistureSolverMod.o \
        noahmp/src/SoilSnowTemperatureSolverMod.o \
        noahmp/src/SoilSnowThermalDiffusionMod.o \
        noahmp/src/SoilSnowTemperatureMainMod.o \
        noahmp/src/SoilThermalPropertyMod.o \
        noahmp/src/GroundThermalPropertyMod.o \
        noahmp/src/SoilWaterDiffusionRichardsMod.o \
        noahmp/src/SoilWaterInfilGreenAmptMod.o \
        noahmp/src/SoilWaterInfilPhilipMod.o \
        noahmp/src/SoilWaterInfilSmithParlangeMod.o \
        noahmp/src/RunoffSurfaceDynamicVicMod.o \
        noahmp/src/SoilWaterSupercoolKoren99Mod.o \
        noahmp/src/SoilWaterSupercoolNiu06Mod.o \
        noahmp/src/SoilSnowWaterPhaseChangeMod.o \
        noahmp/src/SoilWaterTranspirationMod.o \
        noahmp/src/SurfaceEmissivityGlacierMod.o \
        noahmp/src/SurfaceEmissivityMod.o \
        noahmp/src/SurfaceRadiationGlacierMod.o \
        noahmp/src/SurfaceRadiationMod.o \
        noahmp/src/TileDrainageEquiDepthMod.o \
        noahmp/src/TileDrainageSimpleMod.o \
        noahmp/src/VaporPressureSaturationMod.o \
        noahmp/src/SurfaceEnergyFluxBareGroundMod.o \
        noahmp/src/SurfaceEnergyFluxGlacierMod.o \
        noahmp/src/SurfaceEnergyFluxVegetatedMod.o \
        noahmp/src/WaterMainGlacierMod.o \
        noahmp/src/WaterTableDepthSearchMod.o \
        noahmp/src/WaterTableEquilibriumMod.o \
        noahmp/src/RunoffSubSurfaceEquiWaterTableMod.o \
        noahmp/src/TileDrainageHooghoudtMod.o \
        noahmp/src/SoilWaterMainMod.o \
        noahmp/src/WaterVarInitMod.o \
        noahmp/src/WetlandWaterZhang22Mod.o \
        noahmp/src/WaterMainMod.o \
        noahmp/utility/CheckNanMod.o \
        noahmp/src/IrrigationSprinklerMod.o \
        noahmp/utility/GpuCheckNanMod.o \
        noahmp/src/GpuIrrigationSprinklerMod.o \
        noahmp/utility/GpuPiecewiseLinearInterp1dMod.o \
        noahmp/src/GpuSnowRadiationSnicarMod.o \
        noahmp/src/GpuSnowAlbedoSnicarMod.o \
        noahmp/src/GpuSurfaceAlbedoGlacierMod.o \
        noahmp/src/GpuEnergyMainGlacierMod.o \
        noahmp/src/GpuMainGlacierMod.o \
        noahmp/utility/PiecewiseLinearInterp1dMod.o \
        noahmp/src/SnowRadiationSnicarMod.o \
        noahmp/src/SnowAlbedoSnicarMod.o \
        noahmp/src/SurfaceAlbedoGlacierMod.o \
        noahmp/src/EnergyMainGlacierMod.o \
        noahmp/src/NoahmpMainGlacierMod.o \
        noahmp/src/SurfaceAlbedoMod.o \
        noahmp/src/EnergyMainMod.o \
        noahmp/src/NoahmpMainMod.o \
        noahmp/drivers/wrf/NoahmpDriverMainMod.o \
        noahmp/drivers/wrf/NoahmpWRFmainMod.o

OBJS    =

LIBTARGET    =  physics
TARGETDIR    =  ./

$(LIBTARGET) :
	(cd .. && ./tools/manage_externals/checkout_externals --externals ./arch/Externals.cfg)
	$(MAKE) $(J) non_nmm ; \
	$(AR) $(ARFLAGS) ../main/$(LIBWRFLIB) $(MODULES) $(OBJS)  \
		$(FIRE_MODULES) $(DIAGNOSTIC_MODULES_EM) $(PHYSMMM_MODULES) $(NOAHMP_MODULES)

include ../configure.wrf

# --- WRF-GPU OpenACC port: isolate broken upstream ACC scheme from -acc ---
# The Grell-Freitas cumulus family (module_cu_gfl_deep + module_cu_gfl_sh) ships native
# !$acc directives that are structurally broken under nvfortran 25.9 + WRF external cpp:
#   deep: undeclared symbol in `declare create`, unmatched ACC LOOP / END KERNELS;
#   sh:   calls get_cloud_bc (defined in deep) inside acc regions -> needs acc routine info.
# The two are interdependent, so they must be isolated together (isolating deep alone
# strips the acc-routine metadata sh relies on). Neither is in the LES target
# (cu_physics=0). Compile both WITHOUT -acc so their !$acc lines revert to inert comments
# (the clean CPU path). Override drops the acc flags via FCOPTIM
# (FCFLAGS = $(FCOPTIM) $(FCBASEOPTS)); keep -O2 and the selected host CPU target
# when compiling on a different node type. (gfl_common/gfl_wrf have no !$acc.)
# See gpu_implement.md §3 Stage 5.
# YSU GPU scratch pool (phase 13 P1a/P1b): the driver USEs this module, so it must
# compile first.
module_bl_ysu.o: module_ysu_gpu_workspace.o
# phase 44 MYNN: register cap for the MYNN column kernel (CONUS 6 km: 255 -> 128 regs, -9.5% ordinary step, output identical)
module_bl_mynnedmf_gpu.o: FCOPTIM := -O2 $(GPU_TP) -acc=gpu $(GPU_TARGET),maxregcount:128 -Minfo=accel

module_cu_gfl_deep.o module_cu_gfl_sh.o: FCOPTIM := -O2 $(GPU_TP)
# phase38 track: register cap for the Thompson kernel (254 regs = 8 warps/SM on A100).
module_mp_thompson.o: FCOPTIM := -O2 $(GPU_TP) -acc=gpu $(GPU_TARGET),maxregcount:96 -Minfo=accel
# phase58 step 6 tuning: register cap for the Morrison kernel
module_mp_morr_two_moment.o: FCOPTIM := -O2 $(GPU_TP) -acc=gpu $(GPU_TARGET),maxregcount:128 -Minfo=accel
# H100 register caps (REGCAP_* from the WRF_GPU_ARCH switch in configure.wrf; empty on every other
# target, so no override exists there).  YSU's column kernels live in physics_mmm/ but are
# compiled here as physics_mmm/bl_ysu.o.  'private' keeps the cap off prerequisites.
# Measured on 1 H100 (em_les 500x500x60; regs before->after, kernel ms per 45-step nsys run):
#   YSU 80:       bl_ysu_gpu_staged 144->80 regs (24 B spill) 322->251 ms, 96->80 181->157.  Step -0.9%.
#   RRTMG_LW 128: rrtmg_lw main kernel 255->128 regs 651->544 ms (spills grow; still faster).  Radiation step -2.5%.
#                 96 and 168 were slower than 128.
#   RRTMG_SW 64:  rrtmg_sw main kernel 88->64 regs 1055->728 ms; others slower, net -4.8% radiation step.
ifneq ($(REGCAP_YSU),)
physics_mmm/bl_ysu.o: private FCOPTIM := $(patsubst $(GPU_TARGET),$(GPU_TARGET)$(REGCAP_YSU),$(FCOPTIM))
endif
ifneq ($(REGCAP_RRTMG_LW),)
module_ra_rrtmg_lw.o: private FCOPTIM := $(patsubst $(GPU_TARGET),$(GPU_TARGET)$(REGCAP_RRTMG_LW),$(FCOPTIM))
endif
ifneq ($(REGCAP_RRTMG_SW),)
module_ra_rrtmg_sw.o: private FCOPTIM := $(patsubst $(GPU_TARGET),$(GPU_TARGET)$(REGCAP_RRTMG_SW),$(FCOPTIM))
endif

non_nmm : $(MODULES) $(FIRE_MODULES) $(OBJS) $(DIAGNOSTIC_MODULES_EM) $(NOAHMP_MODULES)

submodules :
	@if [ \( ! -f run/NoahmpTable.TBL \) -o \
	      \( ! -f noahmp/drivers/wrf/NoahmpWRFmainMod.F90 \) -o \( ! -f noahmp/drivers/wrf/NoahmpWRFinitMod.F90 \) -o \
              \( ! -f noahmp/drivers/wrf/NoahmpIOVarInitMod.F90 \) -o \( ! -f noahmp/drivers/wrf/NoahmpIOVarType.F90 \) -o \
	      \( ! -f noahmp/drivers/wrf/GroundWaterMmfMod.F90 \) -o \( ! -f noahmp/drivers/wrf/NoahmpUrbanDriverMainMod.F90 \) -o \
	      \( ! -f noahmp/src/NoahmpMainMod.F90 \) -o \( ! -f noahmp/src/NoahmpVarType.F90 \) ] ; then \
		echo Pulling in NoahMP submodule ; \
		( cd .. ; git submodule update --init --recursive ) ; \
		( cd ../run ; ln -sf ../phys/noahmp/parameters/NoahmpTable.TBL . ) ; \
		( cd ../run ; ln -sf ../phys/noahmp/parameters/snicar_drdt_bst_fit_60_c070416.nc . ) ; \
		( cd ../run ; ln -sf ../phys/noahmp/parameters/snicar_optics_480bnd_c012422.nc . ) ; \
		( cd ../run ; ln -sf ../phys/noahmp/parameters/snicar_optics_5bnd_c013122.nc . ) ; \
	else \
		echo No action required for NoahMP submodule ; \
	fi
	@if [ \( ! -f phys/physics_mmm/README.md \) ] ; then \
		echo Pulling in MMM-physics submodule ; \
		( cd .. ; git submodule update --init --recursive ) ; \
	else \
		echo No action required for MMM-physics submodule ; \
	fi
	@if [ \( ! -f module_bl_mynnedmf.F \) -o \( ! -f module_bl_mynnedmf_common.F \) -o \
	      \( ! -f module_bl_mynnedmf_driver.F \) ] ; then \
	      	echo Pulling in MYNN-EDMF submodule ; \
		( cd .. ; git submodule update --init --recursive ) ; \
		ln -sf MYNN-EDMF/module_bl_mynnedmf.F90 module_bl_mynnedmf.F ; \
		ln -sf MYNN-EDMF/WRF/module_bl_mynnedmf_common.F90 module_bl_mynnedmf_common.F ; \
		ln -sf MYNN-EDMF/WRF/module_bl_mynnedmf_driver.F90 module_bl_mynnedmf_driver.F ; \
	else \
		echo No action required for MYNN-EDMF submodule ; \
	fi
	@if [ \( ! -f module_sf_mynnsfc_driver.F \) -o \( ! -f module_sf_mynnsfc_common.F \) -o \
	      \( ! -f module_sf_mynnsfc_land.F \) -o \( ! -f module_sf_mynnsfc_water.F \) -o \
	      \( ! -f module_sf_mynnsfc_ice.F \) ] ; then \
		echo Pulling in MYNN-SFC submodule ; \
		( cd .. ; git submodule update --init --recursive ) ; \
		ln -sf MYNN-SFC/WRF/module_sf_mynnsfc_driver.F90 module_sf_mynnsfc_driver.F ; \
		ln -sf MYNN-SFC/WRF/module_sf_mynnsfc_common.F90 module_sf_mynnsfc_common.F ; \
		ln -sf MYNN-SFC/module_sf_mynnsfc_land.F90 module_sf_mynnsfc_land.F ; \
		ln -sf MYNN-SFC/module_sf_mynnsfc_water.F90 module_sf_mynnsfc_water.F ; \
		ln -sf MYNN-SFC/module_sf_mynnsfc_ice.F90 module_sf_mynnsfc_ice.F ; \
	else \
		echo No action required for MYNN-SFC submodule ; \
	fi
	@if [ \( ! -f module_cu_gfl_wrf.F \) -o \( ! -f module_cu_gfl_common.F \) -o \
	      \( ! -f module_cu_gfl_deep.F \) -o \( ! -f module_cu_gfl_sh.F \) ] ; then \
	      	echo Pulling in GFL submodule ; \
		( cd .. ; git submodule update --init --recursive ) ; \
		ln -sf GFL/module_cu_gfl_sh.F90  module_cu_gfl_sh.F; \
		ln -sf GFL/module_cu_gfl_deep.F90  module_cu_gfl_deep.F; \
		ln -sf GFL/WRF/module_cu_gfl_common.F90 module_cu_gfl_common.F ; \
		ln -sf GFL/WRF/module_cu_gfl_wrf.F90 module_cu_gfl_wrf.F ; \
	else \
		echo No action required for GFL submodule ; \
    fi
	@if [ \( ! -f module_mp_tempo_driver.F90 \) -o \( ! -f module_mp_tempo_main.F90 \) -o \
	      \( ! -f module_mp_tempo_cfgs.F90 \) -o \( ! -f module_mp_tempo_aerosols.F90 \) -o \
	      \( ! -f module_mp_tempo_ml.F90 \) -o \( ! -f module_mp_tempo_diags.F90 \) -o \
              \( ! -f module_mp_tempo_utils.F90 \) -o \( ! -f module_mp_tempo_params.F90 \) ] ; then \
                echo Pulling in TEMPO submodule ; \
		( cd .. ; git submodule update --init --recursive ) ; \
		ln -sf TEMPO/src/module_mp_tempo_cfgs.F90 module_mp_tempo_cfgs.F90 ; \
		ln -sf TEMPO/src/module_mp_tempo_params.F90 module_mp_tempo_params.F90 ; \
		ln -sf TEMPO/src/module_mp_tempo_utils.F90 module_mp_tempo_utils.F90 ; \
		ln -sf TEMPO/src/module_mp_tempo_diags.F90 module_mp_tempo_diags.F90 ; \
		ln -sf TEMPO/src/module_mp_tempo_ml.F90 module_mp_tempo_ml.F90 ; \
		ln -sf TEMPO/src/module_mp_tempo_aerosols.F90 module_mp_tempo_aerosols.F90 ; \
		ln -sf TEMPO/src/module_mp_tempo_main.F90 module_mp_tempo_main.F90 ; \
		ln -sf TEMPO/src/module_mp_tempo_driver.F90 module_mp_tempo_driver.F90 ; \
	else \
		echo No action required for TEMPO submodule ; \
	fi

# phase 60: Community Fire Behavior Model (CFBM, ifire = 1), sources as phys/fire_behavior/CMakeLists.txt lists
# them for WRF (no nuopc/, tests/ or driver/fire_behavior.F90).  Order follows the USE statements.  Built
# only through the top-level 'cfbm' target (WRF_CFBM=1 at configure time), before frame/.
CFBM_MODULES = \
	fire_behavior/share/constants_mod.o \
	fire_behavior/share/proj_lc_mod.o \
	fire_behavior/share/datetime_mod.o \
	fire_behavior/share/emis_mod.o \
	fire_behavior/io/stderrout_mod.o \
	fire_behavior/share/fuel_mod.o \
	fire_behavior/share/ros_mod.o \
	fire_behavior/share/fmc_mod.o \
	fire_behavior/share/interp_mod.o \
	fire_behavior/share/mpi_mod.o \
	fire_behavior/share/mpi_dev_mod.o \
	fire_behavior/io/netcdf_mod.o \
	fire_behavior/io/namelist_mod.o \
	fire_behavior/io/coupling_mod.o \
	fire_behavior/io/geogrid_mod.o \
	fire_behavior/io/wrfdata_mod.o \
	fire_behavior/io/wrf_mod.o \
	fire_behavior/state/tiles_mod.o \
	fire_behavior/state/ignition_line_mod.o \
	fire_behavior/state/state_mod.o \
	fire_behavior/io/fire_output_d_mod.o \
	fire_behavior/physics/fmc_wrffire_mod.o \
	fire_behavior/state/state_restart_submod.o \
	fire_behavior/physics/fuel_anderson_mod.o \
	fire_behavior/physics/ros_wrffire_mod.o \
	fire_behavior/physics/level_set_mod.o \
	fire_behavior/physics/fire_physics_mod.o \
	fire_behavior/physics/fire_model_mod.o \
	fire_behavior/physics/fire_driver_mod.o \
	fire_behavior/driver/advance_mod.o \
	fire_behavior/driver/initialize_mod.o

cfbm : $(CFBM_MODULES)
	$(AR) $(ARFLAGS) ../main/$(LIBWRFLIB) $(CFBM_MODULES)
	$(RANLIB) ../main/$(LIBWRFLIB)

clean:
	@ echo 'use the clean script'

# DEPENDENCIES : only dependencies after this line (don't remove the word DEPENDENCIES)
# DO NOT DELETE

include ../main/depend.common

# W5: prerequisites derived from USE statements (serial build still required).
noahmp/src/GpuStatusMod.o: noahmp/utility/Machine.o
noahmp/drivers/wrf/GpuC4ParameterTypeMod.o: noahmp/utility/Machine.o
noahmp/src/GpuBiochemSoaVarType.o: noahmp/utility/Machine.o
noahmp/src/GpuConfigSoaVarType.o: noahmp/utility/Machine.o
noahmp/src/GpuEnergySoaVarType.o: noahmp/utility/Machine.o
noahmp/src/GpuForcingSoaVarType.o: noahmp/utility/Machine.o
noahmp/src/GpuWaterSoaVarType.o: noahmp/utility/Machine.o
noahmp/src/GpuWaterSoaAllocMod.o: noahmp/src/GpuWaterSoaVarType.o
noahmp/src/GpuSoaAllocMod.o: noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaAllocMod.o
noahmp/drivers/wrf/GpuIOVarInitMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/NoahmpIOVarType.o
noahmp/drivers/wrf/GpuReadTableMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/NoahmpIOVarType.o
noahmp/drivers/wrf/GpuSnowInitMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/NoahmpIOVarType.o
noahmp/drivers/wrf/GpuInitMainMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/drivers/wrf/GpuSnowInitMod.o
noahmp/src/GpuBiochemVarType.o: noahmp/utility/Machine.o
noahmp/src/GpuConfigVarType.o: noahmp/utility/Machine.o
noahmp/src/GpuEnergyVarType.o: noahmp/utility/Machine.o
noahmp/src/GpuForcingVarType.o: noahmp/utility/Machine.o
noahmp/src/GpuSnowLayerWaterComboMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o
noahmp/src/GpuWaterVarType.o: noahmp/utility/Machine.o
noahmp/src/GpuVarType.o: noahmp/src/GpuBiochemVarType.o noahmp/src/GpuConfigVarType.o noahmp/src/GpuEnergyVarType.o noahmp/src/GpuForcingVarType.o noahmp/src/GpuWaterVarType.o
noahmp/drivers/wrf/GpuBiochemVarInTransferMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/GpuC4ParameterTypeMod.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
noahmp/drivers/wrf/GpuBiochemVarOutTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
noahmp/drivers/wrf/GpuConfigVarInTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/drivers/wrf/GpuC4ParameterTypeMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
noahmp/drivers/wrf/GpuConfigVarOutTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
noahmp/drivers/wrf/GpuEnergyVarInTransferMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/GpuC4ParameterTypeMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
noahmp/drivers/wrf/GpuEnergyVarOutTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
noahmp/drivers/wrf/GpuForcingVarInTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuForcingSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
noahmp/drivers/wrf/GpuForcingVarOutTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuForcingSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
noahmp/drivers/wrf/GpuPedoTransferSR2006Mod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
noahmp/drivers/wrf/GpuWaterVarInTransferMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/GpuC4ParameterTypeMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
noahmp/drivers/wrf/GpuWaterVarOutTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
noahmp/src/GpuAtmosForcingMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuBalanceErrorCheckGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuStatusMod.o
noahmp/src/GpuBalanceErrorCheckMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuBiochemVarInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuVarType.o
noahmp/src/GpuCanopyHydrologyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuCanopyRadiationTwoStreamMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuCanopyWaterInterceptMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuCarbonFluxCropMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuCarbonFluxNatureVegMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuBiochemNatureVegMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuCarbonFluxNatureVegMod.o
noahmp/src/GpuConfigVarInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuVarType.o
noahmp/src/GpuCropGrowDegreeDayMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuCropPhotosynthesisMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuBiochemCropMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuCarbonFluxCropMod.o noahmp/src/GpuCropGrowDegreeDayMod.o noahmp/src/GpuCropPhotosynthesisMod.o
noahmp/src/GpuEnergyVarInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuVarType.o
noahmp/src/GpuForcingVarInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuVarType.o
noahmp/src/GpuGeneralInitGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGeneralInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGlacierIceThermalPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGlacierPhaseChangeMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGlacierThermalDiffusionMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGroundAlbedoGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGroundAlbedoMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGroundRoughnessPropertyGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGroundRoughnessPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGroundWaterTopModelMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuHumiditySaturationMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuIrrigationTriggerMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuIrrigationPrepareMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuIrrigationTriggerMod.o
noahmp/src/GpuMatrixSolverTriDiagonalMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGlacierTemperatureSolverMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuMatrixSolverTriDiagonalMod.o
noahmp/src/GpuGlacierTemperatureMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGlacierThermalDiffusionMod.o noahmp/src/GpuGlacierTemperatureSolverMod.o
noahmp/src/GpuPhenologyMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuPrecipitationHeatAdvectGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuPrecipitationHeatAdvectMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuPsychrometricVariableGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuPsychrometricVariableMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuResistanceAboveCanopyChen97Mod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuResistanceAboveCanopyMostMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuResistanceBareGroundChen97Mod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuResistanceBareGroundMostMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuResistanceCanopyStomataBallBerryMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuResistanceCanopyStomataJarvisMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuHumiditySaturationMod.o
noahmp/src/GpuResistanceGroundEvaporationGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuResistanceGroundEvaporationMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuResistanceLeafToGroundMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuRunoffSubSurfaceDrainageMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuRunoffSubSurfaceGroundWaterMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGroundWaterTopModelMod.o
noahmp/src/GpuRunoffSurfaceBatsMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuRunoffSurfaceExcessDynamicVicMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuRunoffSurfaceTopModelEquiMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuRunoffSurfaceTopModelGrdMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuRunoffSurfaceTopModelMmfMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuRunoffSurfaceVicMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuRunoffSurfaceWetlandMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuRunoffSurfaceXinAnJiangMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuShallowWaterTableMmfMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuRunoffSubSurfaceShallowMmfMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuShallowWaterTableMmfMod.o
noahmp/src/GpuSnowAerosolSnicarMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowAgingBatsMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowAgingSnicarMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowAlbedoBatsMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowAlbedoClassMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowCoverGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowCoverGroundAR25Mod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowCoverGroundNiu07Mod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowFreshRadiusMod.o: noahmp/utility/Machine.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowLayerCombineMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuSnowLayerWaterComboMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowLayerDivideMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuSnowLayerWaterComboMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowThermalPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGroundThermalPropertyGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGlacierIceThermalPropertyMod.o noahmp/src/GpuSnowThermalPropertyMod.o
noahmp/src/GpuSnowfallBelowCanopyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowpackCompactionAR24Mod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowpackCompactionMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSnowpackHydrologyGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowLayerCombineMod.o
noahmp/src/GpuSnowWaterMainGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowAerosolSnicarMod.o noahmp/src/GpuSnowLayerCombineMod.o noahmp/src/GpuSnowLayerDivideMod.o noahmp/src/GpuSnowfallBelowCanopyMod.o noahmp/src/GpuSnowpackCompactionAR24Mod.o noahmp/src/GpuSnowpackCompactionMod.o noahmp/src/GpuSnowpackHydrologyGlacierMod.o
noahmp/src/GpuSnowpackHydrologyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowLayerCombineMod.o
noahmp/src/GpuSnowWaterMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowLayerCombineMod.o noahmp/src/GpuSnowLayerDivideMod.o noahmp/src/GpuSnowfallBelowCanopyMod.o noahmp/src/GpuSnowpackCompactionAR24Mod.o noahmp/src/GpuSnowpackHydrologyMod.o
noahmp/src/GpuSoilHydraulicPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuIrrigationInfilPhilipMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
noahmp/src/GpuIrrigationFloodMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuIrrigationInfilPhilipMod.o
noahmp/src/GpuIrrigationMicroMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuIrrigationInfilPhilipMod.o
noahmp/src/GpuRunoffSurfaceFreeDrainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
noahmp/src/GpuSoilMoistureSolverMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSoilSnowTemperatureSolverMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuMatrixSolverTriDiagonalMod.o
noahmp/src/GpuSoilSnowThermalDiffusionMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSoilSnowTemperatureMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilSnowTemperatureSolverMod.o noahmp/src/GpuSoilSnowThermalDiffusionMod.o
noahmp/src/GpuSoilThermalPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuGroundThermalPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowThermalPropertyMod.o noahmp/src/GpuSoilThermalPropertyMod.o
noahmp/src/GpuSoilWaterDiffusionRichardsMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
noahmp/src/GpuSoilWaterInfilGreenAmptMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
noahmp/src/GpuSoilWaterInfilPhilipMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
noahmp/src/GpuSoilWaterInfilSmithParlangeMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
noahmp/src/GpuRunoffSurfaceDynamicVicMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuRunoffSurfaceExcessDynamicVicMod.o noahmp/src/GpuSoilWaterInfilGreenAmptMod.o noahmp/src/GpuSoilWaterInfilPhilipMod.o noahmp/src/GpuSoilWaterInfilSmithParlangeMod.o
noahmp/src/GpuSoilWaterMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuRunoffSubSurfaceDrainageMod.o noahmp/src/GpuRunoffSurfaceFreeDrainMod.o noahmp/src/GpuSoilMoistureSolverMod.o noahmp/src/GpuSoilWaterDiffusionRichardsMod.o noahmp/src/GpuRunoffSurfaceTopModelGrdMod.o noahmp/src/GpuRunoffSurfaceTopModelEquiMod.o noahmp/src/GpuRunoffSurfaceBatsMod.o noahmp/src/GpuRunoffSurfaceTopModelMmfMod.o noahmp/src/GpuRunoffSurfaceVicMod.o noahmp/src/GpuRunoffSurfaceXinAnJiangMod.o noahmp/src/GpuRunoffSurfaceDynamicVicMod.o noahmp/src/GpuRunoffSubSurfaceEquiWaterTableMod.o noahmp/src/GpuRunoffSubSurfaceGroundWaterMod.o noahmp/src/GpuRunoffSubSurfaceShallowMmfMod.o
noahmp/src/GpuSoilWaterSupercoolKoren99Mod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSoilWaterSupercoolNiu06Mod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSoilSnowWaterPhaseChangeMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilWaterSupercoolNiu06Mod.o
noahmp/src/GpuSoilWaterTranspirationMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSurfaceAlbedoMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuCanopyRadiationTwoStreamMod.o noahmp/src/GpuGroundAlbedoMod.o noahmp/src/GpuSnowAlbedoClassMod.o noahmp/src/GpuSnowFreshRadiusMod.o
noahmp/src/GpuSurfaceEmissivityGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSurfaceEmissivityMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSurfaceRadiationGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSurfaceRadiationMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuTileDrainageEquiDepthMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuTileDrainageSimpleMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuVaporPressureSaturationMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuSurfaceEnergyFluxBareGroundMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuResistanceBareGroundMostMod.o noahmp/src/GpuVaporPressureSaturationMod.o
noahmp/src/GpuSurfaceEnergyFluxGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuResistanceBareGroundMostMod.o noahmp/src/GpuVaporPressureSaturationMod.o
noahmp/src/GpuSurfaceEnergyFluxVegetatedMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuResistanceAboveCanopyMostMod.o noahmp/src/GpuResistanceCanopyStomataBallBerryMod.o noahmp/src/GpuResistanceLeafToGroundMod.o noahmp/src/GpuVaporPressureSaturationMod.o
noahmp/src/GpuEnergyMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGroundRoughnessPropertyMod.o noahmp/src/GpuPsychrometricVariableMod.o noahmp/src/GpuResistanceGroundEvaporationMod.o noahmp/src/GpuSnowCoverGroundNiu07Mod.o noahmp/src/GpuSoilSnowTemperatureMainMod.o noahmp/src/GpuGroundThermalPropertyMod.o noahmp/src/GpuSoilSnowWaterPhaseChangeMod.o noahmp/src/GpuSoilWaterTranspirationMod.o noahmp/src/GpuSurfaceAlbedoMod.o noahmp/src/GpuSurfaceEmissivityMod.o noahmp/src/GpuSurfaceRadiationMod.o noahmp/src/GpuSurfaceEnergyFluxBareGroundMod.o noahmp/src/GpuSurfaceEnergyFluxVegetatedMod.o
noahmp/src/GpuWaterMainGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowWaterMainGlacierMod.o noahmp/src/GpuStatusMod.o
noahmp/src/GpuWaterMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuCanopyHydrologyMod.o noahmp/src/GpuSnowWaterMainMod.o noahmp/src/GpuSoilWaterMainMod.o
noahmp/src/GpuMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuAtmosForcingMod.o noahmp/src/GpuBalanceErrorCheckMod.o noahmp/src/GpuCanopyWaterInterceptMod.o noahmp/src/GpuBiochemNatureVegMainMod.o noahmp/src/GpuGeneralInitMod.o noahmp/src/GpuPhenologyMainMod.o noahmp/src/GpuPrecipitationHeatAdvectMod.o noahmp/src/GpuEnergyMainMod.o noahmp/src/GpuWaterMainMod.o
noahmp/src/GpuWaterTableDepthSearchMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuWaterTableEquilibriumMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/src/GpuRunoffSubSurfaceEquiWaterTableMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuWaterTableEquilibriumMod.o
noahmp/src/GpuTileDrainageHooghoudtMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuTileDrainageEquiDepthMod.o noahmp/src/GpuWaterTableDepthSearchMod.o noahmp/src/GpuWaterTableEquilibriumMod.o
noahmp/src/GpuWaterVarInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/GpuVarType.o
noahmp/drivers/wrf/NoahmpGpuDriverMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/drivers/wrf/GpuC4ParameterTypeMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuSoaAllocMod.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o noahmp/drivers/wrf/GpuBiochemVarInTransferMod.o noahmp/drivers/wrf/GpuBiochemVarOutTransferMod.o noahmp/drivers/wrf/GpuConfigVarInTransferMod.o noahmp/drivers/wrf/GpuConfigVarOutTransferMod.o noahmp/drivers/wrf/GpuEnergyVarInTransferMod.o noahmp/drivers/wrf/GpuEnergyVarOutTransferMod.o noahmp/drivers/wrf/GpuForcingVarInTransferMod.o noahmp/drivers/wrf/GpuForcingVarOutTransferMod.o noahmp/drivers/wrf/GpuWaterVarInTransferMod.o noahmp/drivers/wrf/GpuWaterVarOutTransferMod.o noahmp/src/GpuBiochemVarInitMod.o noahmp/src/GpuConfigVarInitMod.o noahmp/src/GpuEnergyVarInitMod.o noahmp/src/GpuForcingVarInitMod.o noahmp/src/GpuMainMod.o noahmp/src/GpuWaterVarInitMod.o ../frame/module_configure.o noahmp/src/GpuMainGlacierMod.o noahmp/src/GpuForcingSoaVarType.o
noahmp/drivers/wrf/GpuDriverMainMod.o: noahmp/drivers/wrf/NoahmpGpuDriverMod.o
noahmp/src/GpuWetlandWaterZhang22Mod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
noahmp/utility/GpuCheckNanMod.o: noahmp/utility/Machine.o
noahmp/src/GpuIrrigationSprinklerMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuIrrigationInfilPhilipMod.o noahmp/utility/GpuCheckNanMod.o
noahmp/utility/GpuPiecewiseLinearInterp1dMod.o: noahmp/utility/Machine.o
noahmp/src/GpuSnowRadiationSnicarMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/utility/GpuPiecewiseLinearInterp1dMod.o
noahmp/src/GpuSnowAlbedoSnicarMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowRadiationSnicarMod.o
noahmp/src/GpuSurfaceAlbedoGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGroundAlbedoGlacierMod.o noahmp/src/GpuSnowAgingBatsMod.o noahmp/src/GpuSnowAgingSnicarMod.o noahmp/src/GpuSnowAlbedoBatsMod.o noahmp/src/GpuSnowAlbedoClassMod.o noahmp/src/GpuSnowFreshRadiusMod.o noahmp/src/GpuSnowAlbedoSnicarMod.o
noahmp/src/GpuEnergyMainGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGlacierPhaseChangeMod.o noahmp/src/GpuGroundRoughnessPropertyGlacierMod.o noahmp/src/GpuGlacierTemperatureMainMod.o noahmp/src/GpuPsychrometricVariableGlacierMod.o noahmp/src/GpuResistanceGroundEvaporationGlacierMod.o noahmp/src/GpuSnowCoverGlacierMod.o noahmp/src/GpuGroundThermalPropertyGlacierMod.o noahmp/src/GpuSurfaceEmissivityGlacierMod.o noahmp/src/GpuSurfaceRadiationGlacierMod.o noahmp/src/GpuSurfaceEnergyFluxGlacierMod.o noahmp/src/GpuSurfaceAlbedoGlacierMod.o noahmp/src/GpuStatusMod.o
noahmp/src/GpuMainGlacierMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuAtmosForcingMod.o noahmp/src/GpuBalanceErrorCheckGlacierMod.o noahmp/src/GpuGeneralInitGlacierMod.o noahmp/src/GpuPrecipitationHeatAdvectGlacierMod.o noahmp/src/GpuWaterMainGlacierMod.o noahmp/src/GpuEnergyMainGlacierMod.o noahmp/src/GpuStatusMod.o
noahmp/drivers/wrf/NoahmpDriverMainMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/drivers/wrf/NoahmpGpuDriverMod.o noahmp/src/NoahmpVarType.o noahmp/drivers/wrf/BiochemVarInTransferMod.o noahmp/drivers/wrf/BiochemVarOutTransferMod.o noahmp/drivers/wrf/ConfigVarInTransferMod.o noahmp/drivers/wrf/ConfigVarOutTransferMod.o noahmp/drivers/wrf/EnergyVarInTransferMod.o noahmp/drivers/wrf/EnergyVarOutTransferMod.o noahmp/drivers/wrf/ForcingVarInTransferMod.o noahmp/drivers/wrf/ForcingVarOutTransferMod.o noahmp/drivers/wrf/WaterVarInTransferMod.o noahmp/drivers/wrf/WaterVarOutTransferMod.o noahmp/src/BiochemVarInitMod.o noahmp/src/ConfigVarInitMod.o noahmp/src/EnergyVarInitMod.o noahmp/src/ForcingVarInitMod.o noahmp/src/WaterVarInitMod.o noahmp/src/NoahmpMainGlacierMod.o noahmp/src/NoahmpMainMod.o module_ra_gfdleta.o

# phase 60: CFBM prerequisites derived from USE statements (serial build).
fire_behavior/share/fuel_mod.o: fire_behavior/io/stderrout_mod.o
fire_behavior/share/ros_mod.o: fire_behavior/share/fuel_mod.o
fire_behavior/share/fmc_mod.o: fire_behavior/share/fuel_mod.o fire_behavior/share/ros_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/share/interp_mod.o: fire_behavior/share/proj_lc_mod.o
fire_behavior/io/netcdf_mod.o: fire_behavior/share/mpi_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/share/mpi_dev_mod.o: fire_behavior/share/mpi_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/io/namelist_mod.o: fire_behavior/share/emis_mod.o fire_behavior/share/fmc_mod.o fire_behavior/share/fuel_mod.o fire_behavior/share/interp_mod.o fire_behavior/share/mpi_mod.o fire_behavior/share/ros_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/io/coupling_mod.o: fire_behavior/share/interp_mod.o fire_behavior/share/proj_lc_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/io/geogrid_mod.o: fire_behavior/io/netcdf_mod.o fire_behavior/share/proj_lc_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/io/wrfdata_mod.o: fire_behavior/io/coupling_mod.o fire_behavior/share/datetime_mod.o fire_behavior/share/interp_mod.o fire_behavior/io/namelist_mod.o fire_behavior/io/netcdf_mod.o fire_behavior/share/proj_lc_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/io/wrf_mod.o: fire_behavior/share/constants_mod.o fire_behavior/io/coupling_mod.o fire_behavior/share/emis_mod.o fire_behavior/io/namelist_mod.o fire_behavior/share/proj_lc_mod.o fire_behavior/io/stderrout_mod.o fire_behavior/share/interp_mod.o
fire_behavior/state/tiles_mod.o: fire_behavior/io/stderrout_mod.o
fire_behavior/state/ignition_line_mod.o: fire_behavior/io/namelist_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/state/state_mod.o: fire_behavior/share/constants_mod.o fire_behavior/share/datetime_mod.o fire_behavior/share/fmc_mod.o fire_behavior/share/fuel_mod.o fire_behavior/io/geogrid_mod.o fire_behavior/state/ignition_line_mod.o fire_behavior/share/interp_mod.o fire_behavior/share/mpi_mod.o fire_behavior/io/namelist_mod.o fire_behavior/io/netcdf_mod.o fire_behavior/share/proj_lc_mod.o fire_behavior/share/ros_mod.o fire_behavior/io/stderrout_mod.o fire_behavior/state/tiles_mod.o fire_behavior/io/wrfdata_mod.o
fire_behavior/io/fire_output_d_mod.o: fire_behavior/share/mpi_mod.o fire_behavior/io/namelist_mod.o fire_behavior/io/netcdf_mod.o fire_behavior/state/state_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/physics/fmc_wrffire_mod.o: fire_behavior/share/fmc_mod.o fire_behavior/share/fuel_mod.o fire_behavior/io/netcdf_mod.o fire_behavior/share/ros_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/state/state_restart_submod.o: fire_behavior/state/state_mod.o fire_behavior/physics/fmc_wrffire_mod.o fire_behavior/share/mpi_mod.o fire_behavior/io/netcdf_mod.o
fire_behavior/physics/fuel_anderson_mod.o: fire_behavior/share/fuel_mod.o
fire_behavior/physics/ros_wrffire_mod.o: fire_behavior/share/constants_mod.o fire_behavior/share/fuel_mod.o fire_behavior/io/namelist_mod.o fire_behavior/share/ros_mod.o fire_behavior/state/state_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/physics/level_set_mod.o: fire_behavior/share/constants_mod.o fire_behavior/state/ignition_line_mod.o fire_behavior/share/mpi_mod.o fire_behavior/share/mpi_dev_mod.o fire_behavior/share/ros_mod.o fire_behavior/physics/ros_wrffire_mod.o fire_behavior/state/state_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/physics/fire_physics_mod.o: fire_behavior/share/constants_mod.o fire_behavior/share/emis_mod.o fire_behavior/io/namelist_mod.o fire_behavior/state/state_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/physics/fire_model_mod.o: fire_behavior/physics/fire_physics_mod.o fire_behavior/state/ignition_line_mod.o fire_behavior/physics/level_set_mod.o fire_behavior/share/mpi_mod.o fire_behavior/share/mpi_dev_mod.o fire_behavior/io/namelist_mod.o fire_behavior/share/ros_mod.o fire_behavior/state/state_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/physics/fire_driver_mod.o: fire_behavior/physics/fire_model_mod.o fire_behavior/share/fmc_mod.o fire_behavior/physics/fmc_wrffire_mod.o fire_behavior/physics/fuel_anderson_mod.o fire_behavior/share/fuel_mod.o fire_behavior/physics/level_set_mod.o fire_behavior/share/mpi_mod.o fire_behavior/io/namelist_mod.o fire_behavior/share/ros_mod.o fire_behavior/physics/ros_wrffire_mod.o fire_behavior/state/state_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/driver/advance_mod.o: fire_behavior/physics/fire_driver_mod.o fire_behavior/io/namelist_mod.o fire_behavior/state/state_mod.o fire_behavior/io/stderrout_mod.o
fire_behavior/driver/initialize_mod.o: fire_behavior/physics/fire_driver_mod.o fire_behavior/io/geogrid_mod.o fire_behavior/share/mpi_mod.o fire_behavior/io/namelist_mod.o fire_behavior/state/state_mod.o fire_behavior/io/stderrout_mod.o fire_behavior/io/wrfdata_mod.o
