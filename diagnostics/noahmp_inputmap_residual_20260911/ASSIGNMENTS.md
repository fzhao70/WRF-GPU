# Input assignment classification (created before candidate editing)

Baseline SHA256: `79088488ad3a67c70517167fd8832a186561d3971b15bfd8ac3f51d579337245`.

Complete input loop: lines 541–750; 156 source assignment statements.
Categories are mutually exclusive: a runtime or preprocessor guard takes precedence.
Subscript arithmetic such as KTS+1 does not compute a new field value.

| Category | Count | Planned action |
|---|---:|---|
| plain copy | 118 | Hoist all |
| guarded | 38 | Retain verbatim |
| computed | 0 | Retain verbatim |

34 commented-out assignments are excluded. Five WRF_HYDRO statements are counted as guarded and are inactive in the measured build.

| # | Baseline line | Assignment | Class | Guard | Action |
|---:|---:|---|---|---|---|
| 1 | 545 | `NoahmpIO%SOILCOMP(I,:,J) = SOILCOMP(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_SOIL > 1 ) then` | retain verbatim |
| 2 | 546 | `NoahmpIO%SOILCL1(I,J) = SOILCL1(I,J)` | guarded | `if ( NoahmpIO%IOPT_SOIL > 1 ) then` | retain verbatim |
| 3 | 547 | `NoahmpIO%SOILCL2(I,J) = SOILCL2(I,J)` | guarded | `if ( NoahmpIO%IOPT_SOIL > 1 ) then` | retain verbatim |
| 4 | 548 | `NoahmpIO%SOILCL3(I,J) = SOILCL3(I,J)` | guarded | `if ( NoahmpIO%IOPT_SOIL > 1 ) then` | retain verbatim |
| 5 | 549 | `NoahmpIO%SOILCL4(I,J) = SOILCL4(I,J)` | guarded | `if ( NoahmpIO%IOPT_SOIL > 1 ) then` | retain verbatim |
| 6 | 551 | `NoahmpIO%IVGTYP(I,J) = IVGTYP(I,J)` | plain copy | `` | hoist |
| 7 | 552 | `NoahmpIO%ISLTYP(I,J) = ISLTYP(I,J)` | plain copy | `` | hoist |
| 8 | 553 | `NoahmpIO%VEGFRA(I,J) = VEGFRA(I,J)` | plain copy | `` | hoist |
| 9 | 554 | `NoahmpIO%GVFMAX(I,J) = VEGMAX(I,J)` | plain copy | `` | hoist |
| 10 | 555 | `NoahmpIO%TMN(I,J) = TMN(I,J)` | plain copy | `` | hoist |
| 11 | 556 | `NoahmpIO%XLAND(I,J) = XLAND(I,J)` | plain copy | `` | hoist |
| 12 | 557 | `NoahmpIO%XICE(I,J) = XICE(I,J)` | plain copy | `` | hoist |
| 13 | 558 | `NoahmpIO%CROPCAT(I,J) = CROPCAT(I,J)` | plain copy | `` | hoist |
| 14 | 559 | `NoahmpIO%PLANTING(I,J) = PLANTING(I,J)` | plain copy | `` | hoist |
| 15 | 560 | `NoahmpIO%HARVEST(I,J) = HARVEST(I,J)` | plain copy | `` | hoist |
| 16 | 561 | `NoahmpIO%SEASON_GDD(I,J) = SEASON_GDD(I,J)` | plain copy | `` | hoist |
| 17 | 562 | `NoahmpIO%XLAT(I,J) = XLAT(I,J)` | plain copy | `` | hoist |
| 18 | 563 | `NoahmpIO%XLONG(I,J) = XLONG(I,J)` | plain copy | `` | hoist |
| 19 | 564 | `NoahmpIO%COSZEN(I,J) = COSZIN(I,J)` | plain copy | `` | hoist |
| 20 | 565 | `NoahmpIO%DZ8W(I,1,J) = DZ8W(I,1,J)` | plain copy | `` | hoist |
| 21 | 566 | `NoahmpIO%T_PHY(I,1,J) = T3D(I,1,J)` | plain copy | `` | hoist |
| 22 | 567 | `NoahmpIO%QV_CURR(I,1,J) = QV3D(I,1,J)` | plain copy | `` | hoist |
| 23 | 568 | `NoahmpIO%U_PHY(I,1,J) = U_PHY(I,1,J)` | plain copy | `` | hoist |
| 24 | 569 | `NoahmpIO%V_PHY(I,1,J) = V_PHY(I,1,J)` | plain copy | `` | hoist |
| 25 | 570 | `NoahmpIO%SWDOWN(I,J) = SWDOWN(I,J)` | plain copy | `` | hoist |
| 26 | 571 | `NoahmpIO%SWDDIR(I,J) = SWDDIR(I,J)` | plain copy | `` | hoist |
| 27 | 572 | `NoahmpIO%SWDDIF(I,J) = SWDDIF(I,J)` | plain copy | `` | hoist |
| 28 | 573 | `NoahmpIO%GLW(I,J) = GLW(I,J)` | plain copy | `` | hoist |
| 29 | 574 | `NoahmpIO%P8W(I,1,J) = P8W3D(I,1,J)` | plain copy | `` | hoist |
| 30 | 575 | `NoahmpIO%P8W(I,NoahmpIO%KTS,J) = P8W3D(I,NoahmpIO%KTS,J)` | plain copy | `` | hoist |
| 31 | 576 | `NoahmpIO%P8W(I,NoahmpIO%KTS+1,J) = P8W3D(I,NoahmpIO%KTS+1,J)` | plain copy | `` | hoist |
| 32 | 577 | `NoahmpIO%RAINBL(I,J) = PRECIP_IN(I,J)` | plain copy | `` | hoist |
| 33 | 578 | `NoahmpIO%SR(I,J) = SR(I,J)` | plain copy | `` | hoist |
| 34 | 579 | `NoahmpIO%IRFRACT(I,J) = IRFRACT(I,J)` | plain copy | `` | hoist |
| 35 | 580 | `NoahmpIO%SIFRACT(I,J) = SIFRACT(I,J)` | plain copy | `` | hoist |
| 36 | 581 | `NoahmpIO%MIFRACT(I,J) = MIFRACT(I,J)` | plain copy | `` | hoist |
| 37 | 582 | `NoahmpIO%FIFRACT(I,J) = FIFRACT(I,J)` | plain copy | `` | hoist |
| 38 | 583 | `NoahmpIO%TD_FRACTION(I,J) = TD_FRACTION(I,J)` | plain copy | `` | hoist |
| 39 | 587 | `NoahmpIO%MP_RAINC(I,J) = MP_RAINC(I,J)` | guarded | `if (present(MP_RAINC) .and. present(MP_RAINNC) .and. present(MP_SHCV)  .and. present(MP_SNOW)   .and. present(MP_GRAUP) .and. present(MP_HAIL) ) then` | retain verbatim |
| 40 | 588 | `NoahmpIO%MP_RAINNC(I,J) = MP_RAINNC(I,J)` | guarded | `if (present(MP_RAINC) .and. present(MP_RAINNC) .and. present(MP_SHCV)  .and. present(MP_SNOW)   .and. present(MP_GRAUP) .and. present(MP_HAIL) ) then` | retain verbatim |
| 41 | 589 | `NoahmpIO%MP_SHCV(I,J) = MP_SHCV(I,J)` | guarded | `if (present(MP_RAINC) .and. present(MP_RAINNC) .and. present(MP_SHCV)  .and. present(MP_SNOW)   .and. present(MP_GRAUP) .and. present(MP_HAIL) ) then` | retain verbatim |
| 42 | 590 | `NoahmpIO%MP_SNOW(I,J) = MP_SNOW(I,J)` | guarded | `if (present(MP_RAINC) .and. present(MP_RAINNC) .and. present(MP_SHCV)  .and. present(MP_SNOW)   .and. present(MP_GRAUP) .and. present(MP_HAIL) ) then` | retain verbatim |
| 43 | 591 | `NoahmpIO%MP_GRAUP(I,J) = MP_GRAUP(I,J)` | guarded | `if (present(MP_RAINC) .and. present(MP_RAINNC) .and. present(MP_SHCV)  .and. present(MP_SNOW)   .and. present(MP_GRAUP) .and. present(MP_HAIL) ) then` | retain verbatim |
| 44 | 592 | `NoahmpIO%MP_HAIL(I,J) = MP_HAIL(I,J)` | guarded | `if (present(MP_RAINC) .and. present(MP_RAINNC) .and. present(MP_SHCV)  .and. present(MP_SNOW)   .and. present(MP_GRAUP) .and. present(MP_HAIL) ) then` | retain verbatim |
| 45 | 630 | `NoahmpIO%TSK(I,J) = TSK(I,J)` | plain copy | `` | hoist |
| 46 | 631 | `NoahmpIO%HFX(I,J) = HFX(I,J)` | plain copy | `` | hoist |
| 47 | 632 | `NoahmpIO%QFX(I,J) = QFX(I,J)` | plain copy | `` | hoist |
| 48 | 633 | `NoahmpIO%LH(I,J) = LH(I,J)` | plain copy | `` | hoist |
| 49 | 634 | `NoahmpIO%GRDFLX(I,J) = GRDFLX(I,J)` | plain copy | `` | hoist |
| 50 | 635 | `NoahmpIO%SMSTAV(I,J) = SMSTAV(I,J)` | plain copy | `` | hoist |
| 51 | 636 | `NoahmpIO%SMSTOT(I,J) = SMSTOT(I,J)` | plain copy | `` | hoist |
| 52 | 637 | `NoahmpIO%SFCRUNOFF(I,J) = SFCRUNOFF(I,J)` | plain copy | `` | hoist |
| 53 | 638 | `NoahmpIO%UDRUNOFF(I,J) = UDRUNOFF(I,J)` | plain copy | `` | hoist |
| 54 | 639 | `NoahmpIO%ALBEDO(I,J) = ALBEDO(I,J)` | plain copy | `` | hoist |
| 55 | 640 | `NoahmpIO%SNOWC(I,J) = SNOWC(I,J)` | plain copy | `` | hoist |
| 56 | 641 | `NoahmpIO%SMOIS(I,:,J) = SMOIS(I,:,J)` | plain copy | `` | hoist |
| 57 | 642 | `NoahmpIO%SH2O(I,:,J) = SH2O(I,:,J)` | plain copy | `` | hoist |
| 58 | 643 | `NoahmpIO%TSLB(I,:,J) = TSLB(I,:,J)` | plain copy | `` | hoist |
| 59 | 644 | `NoahmpIO%SNOW(I,J) = SNOW(I,J)` | plain copy | `` | hoist |
| 60 | 645 | `NoahmpIO%SNOWH(I,J) = SNOWH(I,J)` | plain copy | `` | hoist |
| 61 | 646 | `NoahmpIO%CANWAT(I,J) = CANWAT(I,J)` | plain copy | `` | hoist |
| 62 | 647 | `NoahmpIO%CANICEXY(I,J) = CANICEXY(I,J)` | plain copy | `` | hoist |
| 63 | 648 | `NoahmpIO%CANLIQXY(I,J) = CANLIQXY(I,J)` | plain copy | `` | hoist |
| 64 | 649 | `NoahmpIO%ACSNOM(I,J) = ACSNOM(I,J)` | plain copy | `` | hoist |
| 65 | 650 | `NoahmpIO%ACSNOW(I,J) = ACSNOW(I,J)` | plain copy | `` | hoist |
| 66 | 651 | `NoahmpIO%EMISS(I,J) = EMISS(I,J)` | plain copy | `` | hoist |
| 67 | 652 | `NoahmpIO%QSFC(I,J) = QSFC(I,J)` | plain copy | `` | hoist |
| 68 | 653 | `NoahmpIO%Z0(I,J) = Z0(I,J)` | plain copy | `` | hoist |
| 69 | 654 | `NoahmpIO%ZNT(I,J) = ZNT(I,J)` | plain copy | `` | hoist |
| 70 | 655 | `NoahmpIO%IRNUMSI(I,J) = IRNUMSI(I,J)` | plain copy | `` | hoist |
| 71 | 656 | `NoahmpIO%IRNUMMI(I,J) = IRNUMMI(I,J)` | plain copy | `` | hoist |
| 72 | 657 | `NoahmpIO%IRNUMFI(I,J) = IRNUMFI(I,J)` | plain copy | `` | hoist |
| 73 | 658 | `NoahmpIO%IRWATSI(I,J) = IRWATSI(I,J)` | plain copy | `` | hoist |
| 74 | 659 | `NoahmpIO%IRWATMI(I,J) = IRWATMI(I,J)` | plain copy | `` | hoist |
| 75 | 660 | `NoahmpIO%IRWATFI(I,J) = IRWATFI(I,J)` | plain copy | `` | hoist |
| 76 | 661 | `NoahmpIO%IRELOSS(I,J) = IRELOSS(I,J)` | plain copy | `` | hoist |
| 77 | 662 | `NoahmpIO%IRSIVOL(I,J) = IRSIVOL(I,J)` | plain copy | `` | hoist |
| 78 | 663 | `NoahmpIO%IRMIVOL(I,J) = IRMIVOL(I,J)` | plain copy | `` | hoist |
| 79 | 664 | `NoahmpIO%IRFIVOL(I,J) = IRFIVOL(I,J)` | plain copy | `` | hoist |
| 80 | 665 | `NoahmpIO%IRRSPLH(I,J) = IRRSPLH(I,J)` | plain copy | `` | hoist |
| 81 | 666 | `NoahmpIO%ISNOWXY(I,J) = ISNOWXY(I,J)` | plain copy | `` | hoist |
| 82 | 667 | `NoahmpIO%TVXY(I,J) = TVXY(I,J)` | plain copy | `` | hoist |
| 83 | 668 | `NoahmpIO%TGXY(I,J) = TGXY(I,J)` | plain copy | `` | hoist |
| 84 | 669 | `NoahmpIO%EAHXY(I,J) = EAHXY(I,J)` | plain copy | `` | hoist |
| 85 | 670 | `NoahmpIO%TAHXY(I,J) = TAHXY(I,J)` | plain copy | `` | hoist |
| 86 | 671 | `NoahmpIO%CMXY(I,J) = CMXY(I,J)` | plain copy | `` | hoist |
| 87 | 672 | `NoahmpIO%CHXY(I,J) = CHXY(I,J)` | plain copy | `` | hoist |
| 88 | 673 | `NoahmpIO%FWETXY(I,J) = FWETXY(I,J)` | plain copy | `` | hoist |
| 89 | 674 | `NoahmpIO%SNEQVOXY(I,J) = SNEQVOXY(I,J)` | plain copy | `` | hoist |
| 90 | 675 | `NoahmpIO%ALBOLDXY(I,J) = ALBOLDXY(I,J)` | plain copy | `` | hoist |
| 91 | 676 | `NoahmpIO%QSNOWXY(I,J) = QSNOWXY(I,J)` | plain copy | `` | hoist |
| 92 | 677 | `NoahmpIO%QRAINXY(I,J) = QRAINXY(I,J)` | plain copy | `` | hoist |
| 93 | 678 | `NoahmpIO%WSLAKEXY(I,J) = WSLAKEXY(I,J)` | plain copy | `` | hoist |
| 94 | 679 | `NoahmpIO%ZWTXY(I,J) = ZWTXY(I,J)` | plain copy | `` | hoist |
| 95 | 680 | `NoahmpIO%WAXY(I,J) = WAXY(I,J)` | plain copy | `` | hoist |
| 96 | 681 | `NoahmpIO%WTXY(I,J) = WTXY(I,J)` | plain copy | `` | hoist |
| 97 | 682 | `NoahmpIO%TSNOXY(I,:,J) = TSNOXY(I,:,J)` | plain copy | `` | hoist |
| 98 | 683 | `NoahmpIO%ZSNSOXY(I,:,J) = ZSNSOXY(I,:,J)` | plain copy | `` | hoist |
| 99 | 684 | `NoahmpIO%SNICEXY(I,:,J) = SNICEXY(I,:,J)` | plain copy | `` | hoist |
| 100 | 685 | `NoahmpIO%SNLIQXY(I,:,J) = SNLIQXY(I,:,J)` | plain copy | `` | hoist |
| 101 | 686 | `NoahmpIO%LFMASSXY(I,J) = LFMASSXY(I,J)` | plain copy | `` | hoist |
| 102 | 687 | `NoahmpIO%RTMASSXY(I,J) = RTMASSXY(I,J)` | plain copy | `` | hoist |
| 103 | 688 | `NoahmpIO%STMASSXY(I,J) = STMASSXY(I,J)` | plain copy | `` | hoist |
| 104 | 689 | `NoahmpIO%WOODXY(I,J) = WOODXY(I,J)` | plain copy | `` | hoist |
| 105 | 690 | `NoahmpIO%STBLCPXY(I,J) = STBLCPXY(I,J)` | plain copy | `` | hoist |
| 106 | 691 | `NoahmpIO%FASTCPXY(I,J) = FASTCPXY(I,J)` | plain copy | `` | hoist |
| 107 | 692 | `NoahmpIO%LAI(I,J) = XLAIXY(I,J)` | plain copy | `` | hoist |
| 108 | 693 | `NoahmpIO%XSAIXY(I,J) = XSAIXY(I,J)` | plain copy | `` | hoist |
| 109 | 694 | `NoahmpIO%TAUSSXY(I,J) = TAUSSXY(I,J)` | plain copy | `` | hoist |
| 110 | 695 | `NoahmpIO%SMOISEQ(I,:,J) = SMOISEQ(I,:,J)` | plain copy | `` | hoist |
| 111 | 696 | `NoahmpIO%SMCWTDXY(I,J) = SMCWTDXY(I,J)` | plain copy | `` | hoist |
| 112 | 697 | `NoahmpIO%DEEPRECHXY(I,J) = DEEPRECHXY(I,J)` | plain copy | `` | hoist |
| 113 | 698 | `NoahmpIO%RECHXY(I,J) = RECHXY(I,J)` | plain copy | `` | hoist |
| 114 | 699 | `NoahmpIO%GRAINXY(I,J) = GRAINXY(I,J)` | plain copy | `` | hoist |
| 115 | 700 | `NoahmpIO%GDDXY(I,J) = GDDXY(I,J)` | plain copy | `` | hoist |
| 116 | 701 | `NoahmpIO%PGSXY(I,J) = PGSXY(I,J)` | plain copy | `` | hoist |
| 117 | 702 | `NoahmpIO%QTDRAIN(I,J) = QTDRAIN(I,J)` | plain copy | `` | hoist |
| 118 | 703 | `NoahmpIO%RS(I,J) = RS(I,J)` | plain copy | `` | hoist |
| 119 | 704 | `NoahmpIO%ACC_SSOILXY(I,J) = ACC_SSOILXY(I,J)` | plain copy | `` | hoist |
| 120 | 705 | `NoahmpIO%ACC_QINSURXY(I,J) = ACC_QINSURXY(I,J)` | plain copy | `` | hoist |
| 121 | 706 | `NoahmpIO%ACC_QSEVAXY(I,J) = ACC_QSEVAXY(I,J)` | plain copy | `` | hoist |
| 122 | 707 | `NoahmpIO%ACC_ETRANIXY(I,:,J) = ACC_ETRANIXY(I,:,J)` | plain copy | `` | hoist |
| 123 | 708 | `NoahmpIO%ACC_DWATERXY(I,J) = ACC_DWATERXY(I,J)` | plain copy | `` | hoist |
| 124 | 709 | `NoahmpIO%ACC_PRCPXY(I,J) = ACC_PRCPXY(I,J)` | plain copy | `` | hoist |
| 125 | 710 | `NoahmpIO%ACC_ECANXY(I,J) = ACC_ECANXY(I,J)` | plain copy | `` | hoist |
| 126 | 711 | `NoahmpIO%ACC_ETRANXY(I,J) = ACC_ETRANXY(I,J)` | plain copy | `` | hoist |
| 127 | 712 | `NoahmpIO%ACC_EDIRXY(I,J) = ACC_EDIRXY(I,J)` | plain copy | `` | hoist |
| 128 | 713 | `NoahmpIO%ALBSOILDIRXY(I,:,J) = ALBSOILDIRXY(I,:,J)` | plain copy | `` | hoist |
| 129 | 714 | `NoahmpIO%ALBSOILDIFXY(I,:,J) = ALBSOILDIFXY(I,:,J)` | plain copy | `` | hoist |
| 130 | 716 | `NoahmpIO%FSATXY(I,J) = FSATXY(I,J)` | guarded | `if ( NoahmpIO%IOPT_WETLAND > 0 ) then` | retain verbatim |
| 131 | 717 | `NoahmpIO%WSURFXY(I,J) = WSURFXY(I,J)` | guarded | `if ( NoahmpIO%IOPT_WETLAND > 0 ) then` | retain verbatim |
| 132 | 720 | `NoahmpIO%SNRDSXY(I,:,J) = SNRDSXY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 133 | 721 | `NoahmpIO%SNFRXY(I,:,J) = SNFRXY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 134 | 722 | `NoahmpIO%BCPHIXY(I,:,J) = BCPHIXY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 135 | 723 | `NoahmpIO%BCPHOXY(I,:,J) = BCPHOXY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 136 | 724 | `NoahmpIO%OCPHIXY(I,:,J) = OCPHIXY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 137 | 725 | `NoahmpIO%OCPHOXY(I,:,J) = OCPHOXY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 138 | 726 | `NoahmpIO%DUST1XY(I,:,J) = DUST1XY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 139 | 727 | `NoahmpIO%DUST2XY(I,:,J) = DUST2XY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 140 | 728 | `NoahmpIO%DUST3XY(I,:,J) = DUST3XY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 141 | 729 | `NoahmpIO%DUST4XY(I,:,J) = DUST4XY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 142 | 730 | `NoahmpIO%DUST5XY(I,:,J) = DUST5XY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 143 | 731 | `NoahmpIO%MassConcBCPHIXY(I,:,J) = MassConcBCPHIXY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 144 | 732 | `NoahmpIO%MassConcBCPHOXY(I,:,J) = MassConcBCPHOXY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 145 | 733 | `NoahmpIO%MassConcOCPHIXY(I,:,J) = MassConcOCPHIXY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 146 | 734 | `NoahmpIO%MassConcOCPHOXY(I,:,J) = MassConcOCPHOXY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 147 | 735 | `NoahmpIO%MassConcDUST1XY(I,:,J) = MassConcDUST1XY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 148 | 736 | `NoahmpIO%MassConcDUST2XY(I,:,J) = MassConcDUST2XY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 149 | 737 | `NoahmpIO%MassConcDUST3XY(I,:,J) = MassConcDUST3XY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 150 | 738 | `NoahmpIO%MassConcDUST4XY(I,:,J) = MassConcDUST4XY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 151 | 739 | `NoahmpIO%MassConcDUST5XY(I,:,J) = MassConcDUST5XY(I,:,J)` | guarded | `if ( NoahmpIO%IOPT_ALB == 3 ) then` | retain verbatim |
| 152 | 742 | `NoahmpIO%sfcheadrt(I,J) = sfcheadrt(I,J)` | guarded | `#ifdef WRF_HYDRO` | retain verbatim |
| 153 | 743 | `NoahmpIO%INFXSRT(I,J) = INFXSRT(I,J)` | guarded | `#ifdef WRF_HYDRO` | retain verbatim |
| 154 | 744 | `NoahmpIO%soldrain(I,J) = soldrain(I,J)` | guarded | `#ifdef WRF_HYDRO` | retain verbatim |
| 155 | 745 | `NoahmpIO%qtiledrain(I,J) = qtiledrain(I,J)` | guarded | `#ifdef WRF_HYDRO` | retain verbatim |
| 156 | 746 | `NoahmpIO%ZWATBLE2D(I,J) = ZWATBLE2D(I,J)` | guarded | `#ifdef WRF_HYDRO` | retain verbatim |

Hoisted copies retain their statement order. Unhoisted statements and guards retain their exact text and relative order in the original I/J loop. Copies read separate WRF arrays and write allocated NoahmpIO components. No field copied here is used by another right-hand side or guard. The only repeated destination is P8W(1)/P8W(KTS); both copies and their order are retained, as is the KTS==1 assertion. All whole-column state copies retain their original middle-dimension extent. No profiler boundary moves.
