`module_advect_em.f90:6179–6196`

```fortran
6179:       flux4(q_im2, q_im1, q_i, q_ip1, ua) =                     &
6180:             (7./12.)*(q_i + q_im1) - (1./12.)*(q_ip1 + q_im2)
6181: 
6182:       flux3(q_im2, q_im1, q_i, q_ip1, ua) =                     &
6183:            flux4(q_im2, q_im1, q_i, q_ip1, ua) +                &
6184:            sign(1,time_step)*sign(1.,ua)*(1./12.)*((q_ip1 - q_im2)-3.*(q_i-q_im1))
6185: 
6186:       flux6(q_im3, q_im2, q_im1, q_i, q_ip1, q_ip2, ua) =       &
6187:             (37./60.)*(q_i+q_im1) - (2./15.)*(q_ip1+q_im2)      &
6188:             +(1./60.)*(q_ip2+q_im3)
6189: 
6190:       flux5(q_im3, q_im2, q_im1, q_i, q_ip1, q_ip2, ua) =       &
6191:            flux6(q_im3, q_im2, q_im1, q_i, q_ip1, q_ip2, ua)    &
6192:             -sign(1,time_step)*sign(1.,ua)*(1./60.)*(           &
6193:               (q_ip2-q_im3)-5.*(q_ip1-q_im2)+10.*(q_i-q_im1) )
6194: 
6195:       flux_upwind(q_im1, q_i, cr ) = 0.5*min( 1.0,(cr+abs(cr)))*q_im1 &
6196:                                     +0.5*max(-1.0,(cr-abs(cr)))*q_i
```

`module_advect_em.f90:6242–6253`

```fortran
6242:    !$acc data create(fqx,fqy,fqz,fqxl,fqyl,fqzl,flux_out,ph_low)
6243: 
6244:     
6245:     IF (config_flags%polar) THEN
6246:        fqx(:,:,:)  = 0.
6247:        fqy(:,:,:)  = 0.
6248:        fqz(:,:,:)  = 0.
6249:        fqxl(:,:,:) = 0.
6250:        fqyl(:,:,:) = 0.
6251:        fqzl(:,:,:) = 0.
6252:        !$acc update device(fqx,fqy,fqz,fqxl,fqyl,fqzl)
6253:     END IF
```

`module_advect_em.f90:6255–6314`

```fortran
6255:   ktf=MIN(kte,kde-1)
6256:   horz_order = config_flags%h_sca_adv_order
6257:   vert_order = config_flags%v_sca_adv_order
6258: 
6259: 
6260: 
6261: 
6262: 
6263: 
6264: 
6265: 
6266:    degrade_xs = .true.
6267:    degrade_xe = .true.
6268:    degrade_ys = .true.
6269:    degrade_ye = .true.
6270: 
6271: 
6272: 
6273: 
6274: 
6275:   horizontal_order_test : IF( horz_order == 6 ) THEN
6276: 
6277:    IF( config_flags%periodic_x   .or. &
6278:        config_flags%symmetric_xs .or. &
6279:        (its > ids+3)                ) degrade_xs = .false.
6280:    IF( config_flags%periodic_x   .or. &
6281:        config_flags%symmetric_xe .or. &
6282:        (ite < ide-4)                ) degrade_xe = .false.
6283:    IF( config_flags%periodic_y   .or. &
6284:        config_flags%symmetric_ys .or. &
6285:        (jts > jds+3)                ) degrade_ys = .false.
6286:    IF( config_flags%periodic_y   .or. &
6287:        config_flags%symmetric_ye .or. &
6288:        (jte < jde-4)                ) degrade_ye = .false.
6289: 
6290: 
6291: 
6292: 
6293: 
6294:       ktf=MIN(kte,kde-1)
6295:       i_start = its-1
6296:       i_end   = MIN(ite,ide-1)+1
6297:       j_start = jts-1
6298:       j_end   = MIN(jte,jde-1)+1
6299:       j_start_f = j_start
6300:       j_end_f   = j_end+1
6301: 
6302: 
6303: 
6304: 
6305: 
6306:       IF(degrade_xs) i_start = MAX(its-1,ids)
6307:       IF(degrade_xe) i_end   = MIN(ite+1,ide-1)
6308: 
6309:       IF(degrade_ys) then
6310:         j_start = MAX(jts-1,jds+1)
6311:         j_start_f = jds+3
6312:       ENDIF
6313: 
6314:       IF(degrade_ye) then
```

`module_diffusion_em.f90:3924–3942`

```fortran
3924:    REAL , DIMENSION( its-1:ite+1, kts:kte, jts-1:jte+1)    ::     H1avg, &
3925:                                                                   H2avg, &
3926:                                                                      H1, &
3927:                                                                      H2, &
3928:                                                                  xkxavg, &
3929:                                                                 zx_at_m, &
3930:                                                                 zy_at_m
3931: 
3932:    REAL , DIMENSION( its:ite, kts:kte, jts:jte)            ::  tmptendf
3933: 
3934:    REAL    :: mrdx, mrdy, rcoup
3935:    REAL    :: tmpzx, tmpzy, tmpzeta_z, rdzu, rdzv
3936:    INTEGER :: ktes1,ktes2
3937: 
3938: 
3939: 
3940: 
3941: !$acc data create( H1, H2, H1avg, H2avg, xkxavg, zx_at_m, zy_at_m, tmptendf )
3942:    ktf=MIN(kte,kde-1)
```

`module_diffusion_em.f90:5753–5759`

```fortran
5753:     REAL, DIMENSION( its-1:ite+1, kts:kte, jts-1:jte+1 )  &
5754:     :: xkxavg, rhoavg
5755: 
5756: 
5757: 
5758: 
5759: !$acc data create( xkxavg, rhoavg )
```

