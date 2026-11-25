module NoahmpGpuConfigVarOutTransferMod

! S4c GENERATED TRANSFER CLONE: capability-false branches and dead parameter copies are absent.
! Source file: ConfigVarOutTransferMod.F90; regenerate with generate_s4c_specialized.py.

!!! To transfer 1D Noah-MP column Config variables to 2D NoahmpIO for output

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpIOVarType, only : NoahmpIO_type
  use NoahmpGpuVarType
  use NoahmpGpuConfigSoaVarType, only : config_soa

  implicit none

contains

!=== Transfer model states to output=====

  subroutine ConfigVarOutTransfer(noahmp, NoahmpIO)

    !$acc routine seq

    implicit none

    type(NoahmpIO_type) , intent(inout) :: NoahmpIO
    type(noahmp_type),    intent(inout) :: noahmp
    integer :: soa_icol_

! ----------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                         &
              I               => noahmp%config%domain%GridIndexI      ,&
              J               => noahmp%config%domain%GridIndexJ      ,&
              NumSnowLayerMax => config_soa%domain%NumSnowLayerMax(soa_icol_) ,&
              NumSoilLayer    => config_soa%domain%NumSoilLayer(soa_icol_)     &
             )
! ----------------------------------------------------------------------

    ! config domain variables
    NoahmpIO%ISNOWXY(I,J)  = config_soa%domain%NumSnowLayerNeg(soa_icol_)
    NoahmpIO%ZSNSOXY(I,-NumSnowLayerMax+1:NumSoilLayer,J) = &
                            config_soa%domain%DepthSnowSoilLayer(soa_icol_, -NumSnowLayerMax+1:NumSoilLayer)
    NoahmpIO%FORCZLSM(I,J) = config_soa%domain%RefHeightAboveSfc(soa_icol_)

    end associate

  end subroutine ConfigVarOutTransfer

end module NoahmpGpuConfigVarOutTransferMod
