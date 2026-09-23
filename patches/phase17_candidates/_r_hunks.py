
# --------------------------------------------------------------------------- R
# module_radiation_driver.F's own live host tile loops.  Generated from HEAD, anchors verified
# unique.  The file's convention is `if(residency_supported)` (the guard is set at :1191 and is
# true for this configuration); calc_coszen is a separate SUBROUTINE so the guard is not in
# scope there and its directive is unconditional.
R = [
  ('2318 RTHRATENLW, split around the PRESENT(OLR) test', RAD, 'stmt',
   '     IF (lw_physics .gt. 0 .and. .not.gfdl_lw .and. .not.flg_lw) THEN\n        DO j=jts,jte\n        DO k=kts,kte\n        DO i=its,ite\n           RTHRATENLW(I,K,J)=RTHRATEN(I,K,J)\n! OLR ALSO WILL CONTAIN OUTGOING LONGWAVE FOR RRTM \n           IF(PRESENT(OLR) .AND. K .EQ. 1)OLR(I,J)=RLWTOA(I,J)\n        ENDDO\n        ENDDO\n        ENDDO\n     ENDIF\n',
   '     IF (lw_physics .gt. 0 .and. .not.gfdl_lw .and. .not.flg_lw) THEN\n        !$acc parallel loop gang vector collapse(3) if(residency_supported)\n        DO j=jts,jte\n        DO k=kts,kte\n        DO i=its,ite\n           RTHRATENLW(I,K,J)=RTHRATEN(I,K,J)\n        ENDDO\n        ENDDO\n        ENDDO\n! OLR ALSO WILL CONTAIN OUTGOING LONGWAVE FOR RRTM \n        IF(PRESENT(OLR) .AND. kts .LE. 1 .AND. kte .GE. 1)THEN\n        !$acc parallel loop gang vector collapse(2) if(residency_supported)\n        DO j=jts,jte\n        DO i=its,ite\n           OLR(I,J)=RLWTOA(I,J)\n        ENDDO\n        ENDDO\n        ENDIF\n     ENDIF\n'),
  ('2934 RTHRATENSW = RTHRATEN - RTHRATENLW', RAD, 'acc',
   '        DO j=jts,jte\n        DO k=kts,kte\n        DO i=its,ite\n           RTHRATENSW(I,K,J)=RTHRATEN(I,K,J)-RTHRATENLW(I,K,J)\n        ENDDO\n        ENDDO\n        ENDDO\n',
   '        !$acc parallel loop gang vector collapse(3) if(residency_supported)\n        DO j=jts,jte\n        DO k=kts,kte\n        DO i=its,ite\n           RTHRATENSW(I,K,J)=RTHRATEN(I,K,J)-RTHRATENLW(I,K,J)\n        ENDDO\n        ENDDO\n        ENDDO\n'),
  ('2942 SWDOWN = GSW/(1-ALBEDO)', RAD, 'acc',
   '        DO j=jts,jte\n        DO i=its,ite\n           SWDOWN(I,J)=GSW(I,J)/(1.-ALBEDO(I,J))\n        ENDDO\n        ENDDO\n',
   '        !$acc parallel loop gang vector collapse(2) if(residency_supported)\n        DO j=jts,jte\n        DO i=its,ite\n           SWDOWN(I,J)=GSW(I,J)/(1.-ALBEDO(I,J))\n        ENDDO\n        ENDDO\n'),
  ('2985 diffuse_frac = swddif/swdown', RAD, 'acc',
   '     IF ( PRESENT( diffuse_frac ) ) THEN \n         DO j=jts,jte\n         DO i=its,ite\n           if (swdown(i,j).gt.0.001) then\n              diffuse_frac(i,j) = swddif(i,j)/swdown(i,j)\n              diffuse_frac(i,j) = min(diffuse_frac(i,j),1.0)\n           else\n              diffuse_frac(i,j) = 0.\n           endif\n         ENDDO\n         ENDDO\n     ENDIF\n',
   '     IF ( PRESENT( diffuse_frac ) ) THEN \n         !$acc parallel loop gang vector collapse(2) if(residency_supported)\n         DO j=jts,jte\n         DO i=its,ite\n           if (swdown(i,j).gt.0.001) then\n              diffuse_frac(i,j) = swddif(i,j)/swdown(i,j)\n              diffuse_frac(i,j) = min(diffuse_frac(i,j),1.0)\n           else\n              diffuse_frac(i,j) = 0.\n           endif\n         ENDDO\n         ENDDO\n     ENDIF\n'),
  ('3603 calc_coszen', RAD, 'acc',
   '       do j=jts,jte\n          do i=its,ite\n             tloctm=gmt+xt24/60.+xlon(i,j)/15.\n             hrang(i,j)=15.*(tloctm-12.)*degrad\n             xxlat=xlat(i,j)*degrad\n             coszen(i,j)=sin(xxlat)*sin(declin) &\n                        +cos(xxlat)*cos(declin) *cos(hrang(i,j))\n             coszen(i, j) = min (max (coszen(i, j), -1.0), 1.0)\n          enddo\n       enddo\n',
   '       !$acc parallel loop gang vector collapse(2) private(tloctm,xxlat)\n       do j=jts,jte\n          do i=its,ite\n             tloctm=gmt+xt24/60.+xlon(i,j)/15.\n             hrang(i,j)=15.*(tloctm-12.)*degrad\n             xxlat=xlat(i,j)*degrad\n             coszen(i,j)=sin(xxlat)*sin(declin) &\n                        +cos(xxlat)*cos(declin) *cos(hrang(i,j))\n             coszen(i, j) = min (max (coszen(i, j), -1.0), 1.0)\n          enddo\n       enddo\n'),
]
