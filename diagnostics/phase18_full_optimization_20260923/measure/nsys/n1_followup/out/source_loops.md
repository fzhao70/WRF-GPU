### `module_diffusion_em_horizontal_diffusion_s_4100_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:4100` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:4098`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 4100–4122:

```fortran
4100: !$acc parallel loop gang vector collapse(3) async(1)
4101:    DO j = j_start, j_end
4102:    DO k = kts+1, ktf
4103:    DO i = i_start, i_end
4104:       H1avg(i,k,j)=0.5*(fnm(k)*(H1(i+1,k  ,j)+H1(i,k  ,j))+  &
4105:                         fnp(k)*(H1(i+1,k-1,j)+H1(i,k-1,j)))
4106:       H2avg(i,k,j)=0.5*(fnm(k)*(H2(i,k  ,j+1)+H2(i,k  ,j))+  &
4107:                         fnp(k)*(H2(i,k-1,j+1)+H2(i,k-1,j)))
4108: 
4109: 
4110: 
4111: 
4112: 
4113: 
4114: 
4115:       zx_at_m(i, k, j) = 0.25*(zx(i,k,j)+ zx(i+1,k,j) + zx(i,k+1,j)+ zx(i+1,k+1,j))
4116:       zy_at_m(i, k, j) = 0.25*(zy(i,k,j)+ zy(i,k,j+1) + zy(i,k+1,j)+ zy(i,k+1,j+1))
4117: 
4118: 
4119: 
4120:    ENDDO
4121:    ENDDO
4122:    ENDDO
```

Original `.F` lines 4098–4120:

```fortran
4098: !$acc parallel loop gang vector collapse(3) async(1)
4099:    DO j = j_start, j_end
4100:    DO k = kts+1, ktf
4101:    DO i = i_start, i_end
4102:       H1avg(i,k,j)=0.5*(fnm(k)*(H1(i+1,k  ,j)+H1(i,k  ,j))+  &
4103:                         fnp(k)*(H1(i+1,k-1,j)+H1(i,k-1,j)))
4104:       H2avg(i,k,j)=0.5*(fnm(k)*(H2(i,k  ,j+1)+H2(i,k  ,j))+  &
4105:                         fnp(k)*(H2(i,k-1,j+1)+H2(i,k-1,j)))
4106: ! new
4107: !     zxavg(i,k,j)=fnm(k)*zx(i,k,j)+fnp(k)*zx(i,k-1,j)
4108: !     zyavg(i,k,j)=fnm(k)*zy(i,k,j)+fnp(k)*zy(i,k-1,j)
4109: 
4110: ! H1avg(i,k,j)=zx*H1avg*zeta_z
4111: ! H2avg(i,k,j)=zy*H2avg*zeta_z
4112: 
4113:       zx_at_m(i, k, j) = 0.25*(zx(i,k,j)+ zx(i+1,k,j) + zx(i,k+1,j)+ zx(i+1,k+1,j))
4114:       zy_at_m(i, k, j) = 0.25*(zy(i,k,j)+ zy(i,k,j+1) + zy(i,k+1,j)+ zy(i,k+1,j+1))
4115: 
4116: !      H1avg(i,k,j)=H1avg(i,k,j)*tmpzx*zeta_z(i,j)
4117: !      H2avg(i,k,j)=H2avg(i,k,j)*tmpzy*zeta_z(i,j)
4118:    ENDDO
4119:    ENDDO
4120:    ENDDO
```

### `module_advect_em_advect_scalar_pd_7870_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:7870` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:7978`. The script verifies a unique match of normalized executable statements and OpenACC directives.

MIN/MAX select flux contributions by sign. Every iteration evaluates the same fixed stencil; no conditional limiter body, moisture threshold, or field-dependent trip count appears here.

Preprocessed `.f90` lines 7870–7886:

```fortran
7870:    !$acc parallel loop collapse(3) async(1)
7871:    DO j=j_start, j_end
7872:    DO k=kts, ktf
7873: !DIR$ vector always
7874:    DO i=i_start, i_end
7875: 
7876:      flux_out(i,k,j) = dt*( (msftx(i,j)*msfty(i,j))*( &
7877:                                 rdx*(  max(0.,fqx (i+1,k,j))      &
7878:                                       -min(0.,fqx (i  ,k,j)) )    &
7879:                                +rdy*(  max(0.,fqy (i,k,j+1))      &
7880:                                       -min(0.,fqy (i,k,j  )) ) )  &
7881:                 +msfty(i,j)*rdzw(k)*(  min(0.,fqz (i,k+1,j))      &
7882:                                       -max(0.,fqz (i,k  ,j)) )   )
7883: 
7884:    ENDDO
7885:    ENDDO
7886:    ENDDO
```

Original `.F` lines 7978–7994:

```fortran
7978:    !$acc parallel loop collapse(3) async(1)
7979:    DO j=j_start, j_end
7980:    DO k=kts, ktf
7981: !DIR$ vector always
7982:    DO i=i_start, i_end
7983: 
7984:      flux_out(i,k,j) = dt*( (msftx(i,j)*msfty(i,j))*( &
7985:                                 rdx*(  max(0.,fqx (i+1,k,j))      &
7986:                                       -min(0.,fqx (i  ,k,j)) )    &
7987:                                +rdy*(  max(0.,fqy (i,k,j+1))      &
7988:                                       -min(0.,fqy (i,k,j  )) ) )  &
7989:                 +msfty(i,j)*rdzw(k)*(  min(0.,fqz (i,k+1,j))      &
7990:                                       -max(0.,fqz (i,k  ,j)) )   )
7991: 
7992:    ENDDO
7993:    ENDDO
7994:    ENDDO
```

### `module_diffusion_em_horizontal_diffusion_s_3996_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:3996` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:3994`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 3996–4003:

```fortran
3996: !$acc parallel loop gang vector collapse(3) async(1)
3997:    DO j = j_start, j_end
3998:    DO k = kts, ktf
3999:    DO i = i_start, i_end + 1
4000:       xkxavg(i,k,j)=0.5*(xkhh(i-1,k,j)+xkhh(i,k,j))*0.5*(rho(i-1,k,j)+rho(i,k,j))
4001:    ENDDO
4002:    ENDDO
4003:    ENDDO
```

Original `.F` lines 3994–4001:

```fortran
3994: !$acc parallel loop gang vector collapse(3) async(1)
3995:    DO j = j_start, j_end
3996:    DO k = kts, ktf
3997:    DO i = i_start, i_end + 1
3998:       xkxavg(i,k,j)=0.5*(xkhh(i-1,k,j)+xkhh(i,k,j))*0.5*(rho(i-1,k,j)+rho(i,k,j))
3999:    ENDDO
4000:    ENDDO
4001:    ENDDO
```

### `module_advect_em_advect_scalar_pd_7854_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:7854` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:7958`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed loop bounds and stencil arithmetic; no field-dependent branch or trip count in this kernel.

Preprocessed `.f90` lines 7854–7868:

```fortran
7854:    !$acc parallel loop collapse(3) async(1)
7855:    DO j=j_start, j_end
7856:    DO k=kts, ktf
7857: !DIR$ vector always
7858:    DO i=i_start, i_end
7859: 
7860:      ph_low(i,k,j) = ((c1(k)*mub(i,j)+c2(k))+(c1(k)*mu_old(i,j)))*field_old(i,k,j) &
7861:                 - dt*( msftx(i,j)*msfty(i,j)*(               &
7862:                        rdx*(fqxl(i+1,k,j)-fqxl(i,k,j)) +     &
7863:                        rdy*(fqyl(i,k,j+1)-fqyl(i,k,j))  )    &
7864:                       +msfty(i,j)*rdzw(k)*(fqzl(i,k+1,j)-fqzl(i,k,j)) )
7865: 
7866:    ENDDO
7867:    ENDDO
7868:    ENDDO
```

Original `.F` lines 7958–7976:

```fortran
7958:    !$acc parallel loop collapse(3) async(1)
7959:    DO j=j_start, j_end
7960:    DO k=kts, ktf
7961: #ifdef XEON_SIMD
7962: !DIR$ simd
7963: #else
7964: !DIR$ vector always
7965: #endif
7966:    DO i=i_start, i_end
7967: 
7968:      ph_low(i,k,j) = ((c1(k)*mub(i,j)+c2(k))+(c1(k)*mu_old(i,j)))*field_old(i,k,j) &
7969:                 - dt*( msftx(i,j)*msfty(i,j)*(               &
7970:                        rdx*(fqxl(i+1,k,j)-fqxl(i,k,j)) +     &
7971:                        rdy*(fqyl(i,k,j+1)-fqyl(i,k,j))  )    &
7972:                       +msfty(i,j)*rdzw(k)*(fqzl(i,k+1,j)-fqzl(i,k,j)) )
7973: 
7974:    ENDDO
7975:    ENDDO
7976:    ENDDO
```

### `module_diffusion_em_horizontal_diffusion_s_4081_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:4081` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:4079`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 4081–4098:

```fortran
4081: !$acc parallel loop gang vector collapse(3) private( tmpzy, rdzv ) async(1)
4082:    DO j = j_start, j_end + 1
4083:    DO k = kts, ktf
4084:    DO i = i_start, i_end
4085: 
4086:       tmpzy = 0.5*( zy(i,k,j)+ zy(i,k+1,j))
4087:       rdzv = 2./(1./rdzw(i,k,j) + 1./rdzw(i,k,j-1))
4088:       H2(i,k,j)=-msfvy(i,j)*xkxavg(i,k,j)*(                       &
4089:                  rdy*(var(i,k,j)-var(i,k,j-1)) - tmpzy*          &
4090:                      (H2avg(i ,k+1,j)-H2avg(i,k,j))*rdzv)
4091: 
4092: 
4093: 
4094: 
4095: 
4096:    ENDDO
4097:    ENDDO
4098:    ENDDO
```

Original `.F` lines 4079–4096:

```fortran
4079: !$acc parallel loop gang vector collapse(3) private( tmpzy, rdzv ) async(1)
4080:    DO j = j_start, j_end + 1
4081:    DO k = kts, ktf
4082:    DO i = i_start, i_end
4083: ! new
4084:       tmpzy = 0.5*( zy(i,k,j)+ zy(i,k+1,j))
4085:       rdzv = 2./(1./rdzw(i,k,j) + 1./rdzw(i,k,j-1))
4086:       H2(i,k,j)=-msfvy(i,j)*xkxavg(i,k,j)*(                       &
4087:                  rdy*(var(i,k,j)-var(i,k,j-1)) - tmpzy*          &
4088:                      (H2avg(i ,k+1,j)-H2avg(i,k,j))*rdzv)
4089: 
4090: !      tmpzeta_z = 0.5*(zeta_z(i,j)+zeta_z(i,j-1))
4091: !      H2(i,k,j)=-msfvy(i,j)*xkxavg(i,k,j)*(                         &
4092: !                 rdy*(var(i,k,j)-var(i,k,j-1)) - tmpzy*tmpzeta_z*  &
4093: !                     (H2avg(i ,k+1,j)-H2avg(i,k,j))/dnw(k))
4094:    ENDDO
4095:    ENDDO
4096:    ENDDO
```

### `module_diffusion_em_cal_titau_12_21_5785_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:5785` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:5779`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 5785–5796:

```fortran
5785: !$acc parallel loop gang vector collapse(3) async(1)
5786:     DO j = j_start, j_end
5787:     DO k = kts, ktf
5788:     DO i = i_start, i_end
5789:       rhoavg(i,k,j) = 0.25 * ( rho(i-1,k,j  ) + rho(i,k,j  ) +  &
5790:                                rho(i-1,k,j-1) + rho(i,k,j-1) )
5791:       xkxavg(i,k,j) = rhoavg(i,k,j) *                           &
5792:                       0.25 * ( xkx(i-1,k,j  ) + xkx(i,k,j  ) +  &
5793:                                xkx(i-1,k,j-1) + xkx(i,k,j-1) )
5794:     END DO
5795:     END DO
5796:     END DO
```

Original `.F` lines 5779–5790:

```fortran
5779: !$acc parallel loop gang vector collapse(3) async(1)
5780:     DO j = j_start, j_end
5781:     DO k = kts, ktf
5782:     DO i = i_start, i_end
5783:       rhoavg(i,k,j) = 0.25 * ( rho(i-1,k,j  ) + rho(i,k,j  ) +  &
5784:                                rho(i-1,k,j-1) + rho(i,k,j-1) )
5785:       xkxavg(i,k,j) = rhoavg(i,k,j) *                           &
5786:                       0.25 * ( xkx(i-1,k,j  ) + xkx(i,k,j  ) +  &
5787:                                xkx(i-1,k,j-1) + xkx(i,k,j-1) )
5788:     END DO
5789:     END DO
5790:     END DO
```

### `module_advect_em_advect_scalar_pd_7715_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:7715` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:7820`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Boundary-plane zero stores only; no field-value reads, conditional work, or data-dependent trip count.

Preprocessed `.f90` lines 7715–7723:

```fortran
7715:       !$acc parallel loop collapse(2) async(1)
7716:       DO j = j_start, j_end
7717:          DO i = i_start, i_end
7718:            fqz(i,1,j)  = 0.
7719:            fqzl(i,1,j) = 0.
7720:            fqz(i,kde,j)  = 0.
7721:            fqzl(i,kde,j) = 0.
7722:          ENDDO
7723:       ENDDO
```

Original `.F` lines 7820–7828:

```fortran
7820:       !$acc parallel loop collapse(2) async(1)
7821:       DO j = j_start, j_end
7822:          DO i = i_start, i_end
7823:            fqz(i,1,j)  = 0.
7824:            fqzl(i,1,j) = 0.
7825:            fqz(i,kde,j)  = 0.
7826:            fqzl(i,kde,j) = 0.
7827:          ENDDO
7828:       ENDDO
```

### `module_diffusion_em_cal_titau_23_32_6098_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:6098` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:6092`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 6098–6109:

```fortran
6098: !$acc parallel loop gang vector collapse(3) async(1)
6099:     DO j = j_start, j_end
6100:     DO k = kts+1, ktf
6101:     DO i = i_start, i_end
6102:       rhoavg(i,k,j) = 0.5 * ( fnm(k) * ( rho(i,k  ,j) + rho(i,k  ,j-1) ) + &
6103:                               fnp(k) * ( rho(i,k-1,j) + rho(i,k-1,j-1) ) )
6104:       xkxavg(i,k,j) = rhoavg(i,k,j)  *                                     &
6105:                       0.5 * ( fnm(k) * ( xkx(i,k  ,j) + xkx(i,k  ,j-1) ) + &
6106:                               fnp(k) * ( xkx(i,k-1,j) + xkx(i,k-1,j-1) ) )
6107:     END DO
6108:     END DO
6109:     END DO
```

Original `.F` lines 6092–6103:

```fortran
6092: !$acc parallel loop gang vector collapse(3) async(1)
6093:     DO j = j_start, j_end
6094:     DO k = kts+1, ktf
6095:     DO i = i_start, i_end
6096:       rhoavg(i,k,j) = 0.5 * ( fnm(k) * ( rho(i,k  ,j) + rho(i,k  ,j-1) ) + &
6097:                               fnp(k) * ( rho(i,k-1,j) + rho(i,k-1,j-1) ) )
6098:       xkxavg(i,k,j) = rhoavg(i,k,j)  *                                     &
6099:                       0.5 * ( fnm(k) * ( xkx(i,k  ,j) + xkx(i,k  ,j-1) ) + &
6100:                               fnp(k) * ( xkx(i,k-1,j) + xkx(i,k-1,j-1) ) )
6101:     END DO
6102:     END DO
6103:     END DO
```

### `module_diffusion_em_cal_titau_13_31_5939_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:5939` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:5933`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 5939–5950:

```fortran
5939: !$acc parallel loop gang vector collapse(3) async(1)
5940:     DO j = j_start, j_end
5941:     DO k = kts+1, ktf
5942:     DO i = i_start, i_end
5943:       rhoavg(i,k,j) = 0.5 * ( fnm(k) * ( rho(i-1,k  ,j) + rho(i,k  ,j) ) + &
5944:                               fnp(k) * ( rho(i-1,k-1,j) + rho(i,k-1,j) ) )
5945:       xkxavg(i,k,j) = rhoavg(i,k,j)  *                                     &
5946:                       0.5 * ( fnm(k) * ( xkx(i,k  ,j) + xkx(i-1,k  ,j) ) + &
5947:                               fnp(k) * ( xkx(i,k-1,j) + xkx(i-1,k-1,j) ) )
5948:     END DO
5949:     END DO
5950:     END DO
```

Original `.F` lines 5933–5944:

```fortran
5933: !$acc parallel loop gang vector collapse(3) async(1)
5934:     DO j = j_start, j_end
5935:     DO k = kts+1, ktf
5936:     DO i = i_start, i_end
5937:       rhoavg(i,k,j) = 0.5 * ( fnm(k) * ( rho(i-1,k  ,j) + rho(i,k  ,j) ) + &
5938:                               fnp(k) * ( rho(i-1,k-1,j) + rho(i,k-1,j) ) )
5939:       xkxavg(i,k,j) = rhoavg(i,k,j)  *                                     &
5940:                       0.5 * ( fnm(k) * ( xkx(i,k  ,j) + xkx(i-1,k  ,j) ) + &
5941:                               fnp(k) * ( xkx(i,k-1,j) + xkx(i-1,k-1,j) ) )
5942:     END DO
5943:     END DO
5944:     END DO
```

### `module_diffusion_em_horizontal_diffusion_v_2_3601_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:3601` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:3599`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 3601–3623:

```fortran
3601: !$acc parallel loop gang vector collapse(3) async(1)
3602:    DO j = j_start, j_end
3603:    DO k = kts+1,ktf
3604:    DO i = i_start, i_end
3605:       titau1avg(i,k,j)=0.5*(fnm(k)*(titau1(i+1,k  ,j)+titau1(i,k  ,j))+ &
3606:                             fnp(k)*(titau1(i+1,k-1,j)+titau1(i,k-1,j)))
3607:       titau2avg(i,k,j)=0.5*(fnm(k)*(titau2(i,k  ,j-1)+titau2(i,k  ,j))+ &
3608:                             fnp(k)*(titau2(i,k-1,j-1)+titau2(i,k-1,j)))
3609: 
3610: 
3611: 
3612:       zx_at_v(i, k, j) = 0.125 * (zx(i, k, j) + zx(i + 1, k, j) +     &
3613:           zx(i, k, j - 1) + zx(i + 1, k, j - 1) + zx(i, k + 1, j) +   &
3614:           zx(i + 1, k + 1, j) + zx(i, k + 1, j - 1) + zx(i + 1, k + 1, j - 1))
3615:       zy_at_v(i, k, j) = 0.5 * (zy(i, k, j) + zy(i, k + 1 , j))
3616: 
3617: 
3618: 
3619: 
3620: 
3621:    ENDDO
3622:    ENDDO
3623:    ENDDO
```

Original `.F` lines 3599–3621:

```fortran
3599: !$acc parallel loop gang vector collapse(3) async(1)
3600:    DO j = j_start, j_end
3601:    DO k = kts+1,ktf
3602:    DO i = i_start, i_end
3603:       titau1avg(i,k,j)=0.5*(fnm(k)*(titau1(i+1,k  ,j)+titau1(i,k  ,j))+ &
3604:                             fnp(k)*(titau1(i+1,k-1,j)+titau1(i,k-1,j)))
3605:       titau2avg(i,k,j)=0.5*(fnm(k)*(titau2(i,k  ,j-1)+titau2(i,k  ,j))+ &
3606:                             fnp(k)*(titau2(i,k-1,j-1)+titau2(i,k-1,j)))
3607: 
3608: !      tmpzx = 0.25*( zx(i,k,j  )+zx(i+1,k,j  )+ &
3609: !                     zx(i,k,j-1)+zx(i+1,k,j-1)  )
3610:       zx_at_v(i, k, j) = 0.125 * (zx(i, k, j) + zx(i + 1, k, j) +     &
3611:           zx(i, k, j - 1) + zx(i + 1, k, j - 1) + zx(i, k + 1, j) +   &
3612:           zx(i + 1, k + 1, j) + zx(i, k + 1, j - 1) + zx(i + 1, k + 1, j - 1))
3613:       zy_at_v(i, k, j) = 0.5 * (zy(i, k, j) + zy(i, k + 1 , j))
3614: 
3615: !     titau1avg(i,k,j)=titau1avg(i,k,j)*tmpzx
3616: !     titau2avg(i,k,j)=titau2avg(i,k,j)*zy(i,k,j)
3617: 
3618: 
3619:    ENDDO
3620:    ENDDO
3621:    ENDDO
```

### `module_diffusion_em_horizontal_diffusion_u_2_3396_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:3396` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:3394`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 3396–3420:

```fortran
3396: !$acc parallel loop gang vector collapse(3) async(1)
3397:    DO j = j_start, j_end
3398:    DO k = kts+1,ktf
3399:    DO i = i_start, i_end
3400:       titau1avg(i,k,j)=0.5*(fnm(k)*(titau1(i-1,k  ,j)+titau1(i,k  ,j))+ &
3401:                             fnp(k)*(titau1(i-1,k-1,j)+titau1(i,k-1,j)))
3402:       titau2avg(i,k,j)=0.5*(fnm(k)*(titau2(i,k  ,j+1)+titau2(i,k  ,j))+ &
3403:                             fnp(k)*(titau2(i,k-1,j+1)+titau2(i,k-1,j)))
3404: 
3405: 
3406: 
3407: 
3408: 
3409: 
3410:       zx_at_u(i, k, j) = 0.5 * (zx(i, k, j) + zx(i, k + 1 , j))
3411:       zy_at_u(i, k, j) = 0.125 * (zy(i - 1, k, j) + zy(i, k, j) + &
3412:           zy(i - 1, k, j + 1) + zy(i, k, j + 1) + zy(i - 1, k + 1, j) + &
3413:           zy(i, k + 1, j) + zy(i - 1, k + 1, j + 1) + zy(i, k + 1, j + 1))
3414: 
3415: 
3416: 
3417: 
3418:    ENDDO
3419:    ENDDO
3420:    ENDDO
```

Original `.F` lines 3394–3418:

```fortran
3394: !$acc parallel loop gang vector collapse(3) async(1)
3395:    DO j = j_start, j_end
3396:    DO k = kts+1,ktf
3397:    DO i = i_start, i_end
3398:       titau1avg(i,k,j)=0.5*(fnm(k)*(titau1(i-1,k  ,j)+titau1(i,k  ,j))+ &
3399:                             fnp(k)*(titau1(i-1,k-1,j)+titau1(i,k-1,j)))
3400:       titau2avg(i,k,j)=0.5*(fnm(k)*(titau2(i,k  ,j+1)+titau2(i,k  ,j))+ &
3401:                             fnp(k)*(titau2(i,k-1,j+1)+titau2(i,k-1,j)))
3402: !     tmpzy = 0.25*( zy(i-1,k,j  )+zy(i,k,j  )+ &
3403: !                    zy(i-1,k,j+1)+zy(i,k,j+1)  )
3404: !      tmpzeta_z = 0.5*(zeta_z(i,j)+zeta_z(i-1,j))
3405: !      titau1avg(i,k,j)=titau1avg(i,k,j)*zx(i,k,j)*tmpzeta_z
3406: !      titau2avg(i,k,j)=titau2avg(i,k,j)*tmpzy    *tmpzeta_z
3407: 
3408:       zx_at_u(i, k, j) = 0.5 * (zx(i, k, j) + zx(i, k + 1 , j))
3409:       zy_at_u(i, k, j) = 0.125 * (zy(i - 1, k, j) + zy(i, k, j) + &
3410:           zy(i - 1, k, j + 1) + zy(i, k, j + 1) + zy(i - 1, k + 1, j) + &
3411:           zy(i, k + 1, j) + zy(i - 1, k + 1, j + 1) + zy(i, k + 1, j + 1))
3412: 
3413: !     titau1avg(i,k,j)=titau1avg(i,k,j)*zx(i,k,j)
3414: !     titau2avg(i,k,j)=titau2avg(i,k,j)*tmpzy
3415: 
3416:    ENDDO
3417:    ENDDO
3418:    ENDDO
```

### `module_diffusion_em_horizontal_diffusion_w_2_3806_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:3806` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:3804`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 3806–3828:

```fortran
3806: !$acc parallel loop gang vector collapse(3) async(1)
3807:    DO j = j_start, j_end
3808:    DO k = kts,ktf
3809:    DO i = i_start, i_end
3810:       titau1avg(i,k,j)=0.25*(titau1(i+1,k+1,j)+titau1(i,k+1,j)+ &
3811:                              titau1(i+1,k  ,j)+titau1(i,k  ,j))
3812:       titau2avg(i,k,j)=0.25*(titau2(i,k+1,j+1)+titau2(i,k+1,j)+ &
3813:                              titau2(i,k  ,j+1)+titau2(i,k  ,j))
3814:       zx_at_w(i, k, j) = 0.5 * (zx(i, k, j) + zx(i + 1, k, j))
3815:       zy_at_w(i, k, j) = 0.5 * (zy(i, k, j) + zy(i, k, j + 1))
3816: 
3817: 
3818: 
3819: 
3820: 
3821: 
3822: 
3823: 
3824: 
3825: 
3826:    ENDDO
3827:    ENDDO
3828:    ENDDO
```

Original `.F` lines 3804–3826:

```fortran
3804: !$acc parallel loop gang vector collapse(3) async(1)
3805:    DO j = j_start, j_end
3806:    DO k = kts,ktf
3807:    DO i = i_start, i_end
3808:       titau1avg(i,k,j)=0.25*(titau1(i+1,k+1,j)+titau1(i,k+1,j)+ &
3809:                              titau1(i+1,k  ,j)+titau1(i,k  ,j))
3810:       titau2avg(i,k,j)=0.25*(titau2(i,k+1,j+1)+titau2(i,k+1,j)+ &
3811:                              titau2(i,k  ,j+1)+titau2(i,k  ,j))
3812:       zx_at_w(i, k, j) = 0.5 * (zx(i, k, j) + zx(i + 1, k, j))
3813:       zy_at_w(i, k, j) = 0.5 * (zy(i, k, j) + zy(i, k, j + 1))
3814: ! new
3815: !      tmpzx  =0.25*( zx(i,k  ,j)+zx(i+1,k  ,j)+ &
3816: !                     zx(i,k+1,j)+zx(i+1,k+1,j)  )
3817: !      tmpzy  =0.25*( zy(i,k  ,j)+zy(i,k  ,j+1)+ &
3818: !                     zy(i,k+1,j)+zy(i,k+1,j+1)  )
3819: 
3820: !      titau1avg(i,k,j)=titau1avg(i,k,j)*tmpzx
3821: !      titau2avg(i,k,j)=titau2avg(i,k,j)*tmpzy
3822: !      titau1avg(i,k,j)=titau1avg(i,k,j)*tmpzx*zeta_z(i,j)
3823: !      titau2avg(i,k,j)=titau2avg(i,k,j)*tmpzy*zeta_z(i,j)
3824:    ENDDO
3825:    ENDDO
3826:    ENDDO
```

### `module_diffusion_em_cal_titau_11_22_33_5681_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:5681` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:5675`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 5681–5690:

```fortran
5681: !$acc parallel loop gang vector collapse(3) async(1)
5682:         DO j = j_start, j_end
5683:         DO k = kts, ktf
5684:         DO i = i_start, i_end
5685: 
5686:           titau(i,k,j) = - rho(i,k,j) * xkx(i,k,j) * defor(i,k,j)
5687: 
5688:         END DO
5689:         END DO
5690:         END DO
```

Original `.F` lines 5675–5684:

```fortran
5675: !$acc parallel loop gang vector collapse(3) async(1)
5676:         DO j = j_start, j_end
5677:         DO k = kts, ktf
5678:         DO i = i_start, i_end
5679: 
5680:           titau(i,k,j) = - rho(i,k,j) * xkx(i,k,j) * defor(i,k,j)
5681: 
5682:         END DO
5683:         END DO
5684:         END DO
```

### `module_diffusion_em_cal_titau_12_21_5830_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:5830` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:5824`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 5830–5839:

```fortran
5830: !$acc parallel loop gang vector collapse(3) async(1)
5831:         DO j = j_start, j_end
5832:         DO k = kts, ktf
5833:         DO i = i_start, i_end
5834: 
5835:           titau(i,k,j) = - xkxavg(i,k,j) * defor(i,k,j)
5836: 
5837:         END DO
5838:         END DO
5839:         END DO
```

Original `.F` lines 5824–5833:

```fortran
5824: !$acc parallel loop gang vector collapse(3) async(1)
5825:         DO j = j_start, j_end
5826:         DO k = kts, ktf
5827:         DO i = i_start, i_end
5828: 
5829:           titau(i,k,j) = - xkxavg(i,k,j) * defor(i,k,j)
5830: 
5831:         END DO
5832:         END DO
5833:         END DO
```

### `module_diffusion_em_cal_titau_23_32_6142_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:6142` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:6136`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 6142–6151:

```fortran
6142: !$acc parallel loop gang vector collapse(3) async(1)
6143:         DO j = j_start, j_end
6144:         DO k = kts+1, ktf
6145:         DO i = i_start, i_end
6146: 
6147:           titau(i,k,j) = -  xkxavg(i,k,j) * defor(i,k,j)
6148: 
6149:         END DO
6150:         END DO
6151:         END DO
```

Original `.F` lines 6136–6145:

```fortran
6136: !$acc parallel loop gang vector collapse(3) async(1)
6137:         DO j = j_start, j_end
6138:         DO k = kts+1, ktf
6139:         DO i = i_start, i_end
6140: 
6141:           titau(i,k,j) = -  xkxavg(i,k,j) * defor(i,k,j)
6142: 
6143:         END DO
6144:         END DO
6145:         END DO
```

### `module_advect_em_advect_scalar_pd_6768_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:6768` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:6874`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Boundary/index conditions select a fixed stencil. flux_upwind uses MIN/MAX/ABS of the Courant number; flux3 uses SIGN of velocity. No field-dependent loop count or moisture threshold.

Preprocessed `.f90` lines 6768–6842:

```fortran
6768:       !$acc parallel loop gang vector private(cr,dx,mu,vel) async(1)
6769:       DO j = j_start, j_end
6770: 
6771:         IF( degrade_xs ) THEN
6772: 
6773:           DO i=i_start,i_start_f-1
6774: 
6775:             IF(i == ids+1) THEN 
6776:               DO k=kts,ktf
6777:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  
6778:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6779:                 vel = ru(i,k,j)/mu
6780:                 cr = vel*dt/dx
6781:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6782:                 fqx(i,k,j) = 0.5*(ru(i,k,j)) &
6783:                        *(field(i,k,j)+field(i-1,k,j))
6784:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6785:               ENDDO
6786:             ENDIF
6787: 
6788:             IF(i == ids+2) THEN  
6789:               DO k=kts,ktf
6790:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  
6791:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6792:                 vel = ru(i,k,j)
6793:                 cr = vel*dt/dx/mu
6794:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6795:                 fqx( i,k,j ) = vel*flux3( field(i-2,k,j), field(i-1,k,j),  &
6796:                                           field(i  ,k,j), field(i+1,k,j),  &
6797:                                           vel                             )
6798:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6799:               ENDDO
6800:             ENDIF
6801: 
6802:           ENDDO
6803: 
6804:         ENDIF
6805: 
6806:         IF( degrade_xe ) THEN
6807: 
6808:           DO i = i_end_f+1, i_end+1
6809: 
6810:             IF( i == ide-1 ) THEN 
6811:               DO k=kts,ktf
6812:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  
6813:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6814:                 vel = ru(i,k,j)
6815:                 cr = vel*dt/dx/mu
6816:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6817:                 fqx(i,k,j) = 0.5*(ru(i,k,j))      &
6818:                        *(field(i,k,j)+field(i-1,k,j))
6819:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6820:               ENDDO
6821:             ENDIF
6822: 
6823: 
6824:             IF( i == ide-2 ) THEN 
6825:               DO k=kts,ktf
6826:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  
6827:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6828:                 vel = ru(i,k,j)
6829:                 cr = vel*dt/dx/mu
6830:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6831:                 fqx( i,k,j ) = vel*flux3( field(i-2,k,j), field(i-1,k,j),  &
6832:                                           field(i  ,k,j), field(i+1,k,j),  &
6833:                                           vel                             )
6834:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6835:               ENDDO
6836:             ENDIF
6837: 
6838:           ENDDO
6839: 
6840:         ENDIF
6841: 
6842:       ENDDO  
```

Original `.F` lines 6874–6948:

```fortran
6874:       !$acc parallel loop gang vector private(cr,dx,mu,vel) async(1)
6875:       DO j = j_start, j_end
6876: 
6877:         IF( degrade_xs ) THEN
6878: 
6879:           DO i=i_start,i_start_f-1
6880: 
6881:             IF(i == ids+1) THEN ! second order
6882:               DO k=kts,ktf
6883:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  ! ADT eqn 48 d/dx
6884:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6885:                 vel = ru(i,k,j)/mu
6886:                 cr = vel*dt/dx
6887:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6888:                 fqx(i,k,j) = 0.5*(ru(i,k,j)) &
6889:                        *(field(i,k,j)+field(i-1,k,j))
6890:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6891:               ENDDO
6892:             ENDIF
6893: 
6894:             IF(i == ids+2) THEN  ! third order
6895:               DO k=kts,ktf
6896:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  ! ADT eqn 48 d/dx
6897:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6898:                 vel = ru(i,k,j)
6899:                 cr = vel*dt/dx/mu
6900:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6901:                 fqx( i,k,j ) = vel*flux3( field(i-2,k,j), field(i-1,k,j),  &
6902:                                           field(i  ,k,j), field(i+1,k,j),  &
6903:                                           vel                             )
6904:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6905:               ENDDO
6906:             ENDIF
6907: 
6908:           ENDDO
6909: 
6910:         ENDIF
6911: 
6912:         IF( degrade_xe ) THEN
6913: 
6914:           DO i = i_end_f+1, i_end+1
6915: 
6916:             IF( i == ide-1 ) THEN ! second order flux next to the boundary
6917:               DO k=kts,ktf
6918:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  ! ADT eqn 48 d/dx
6919:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6920:                 vel = ru(i,k,j)
6921:                 cr = vel*dt/dx/mu
6922:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6923:                 fqx(i,k,j) = 0.5*(ru(i,k,j))      &
6924:                        *(field(i,k,j)+field(i-1,k,j))
6925:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6926:               ENDDO
6927:             ENDIF
6928: 
6929: 
6930:             IF( i == ide-2 ) THEN ! third order flux one in from the boundary
6931:               DO k=kts,ktf
6932:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  ! ADT eqn 48 d/dx
6933:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6934:                 vel = ru(i,k,j)
6935:                 cr = vel*dt/dx/mu
6936:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6937:                 fqx( i,k,j ) = vel*flux3( field(i-2,k,j), field(i-1,k,j),  &
6938:                                           field(i  ,k,j), field(i+1,k,j),  &
6939:                                           vel                             )
6940:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6941:               ENDDO
6942:             ENDIF
6943: 
6944:           ENDDO
6945: 
6946:         ENDIF
6947: 
6948:       ENDDO  ! enddo for outer J loop
```

### `module_advect_em_advect_scalar_pd_6676_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:6676` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:6782`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed stencil and bounds; flux_upwind contains MIN/MAX/ABS of the Courant number, and flux3, when used, contains SIGN of velocity. No conditional limiter body or field-dependent trip count occurs here.

Preprocessed `.f90` lines 6676–6692:

```fortran
6676:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6677:             DO k=kts,ktf
6678:             DO i = i_start, i_end
6679: 
6680:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  
6681:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6682:               vel = rv(i,k,j)
6683:               cr = vel*dt/dy/mu
6684:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6685: 
6686:               fqy( i, k, j) = vel*flux3(             &
6687:                    field(i,k,j-2),field(i,k,j-1),    &
6688:                    field(i,k,j),field(i,k,j+1),vel )
6689:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6690: 
6691:             ENDDO
6692:             ENDDO
```

Original `.F` lines 6782–6798:

```fortran
6782:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6783:             DO k=kts,ktf
6784:             DO i = i_start, i_end
6785: 
6786:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  ! ADT eqn 48 d/dy
6787:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6788:               vel = rv(i,k,j)
6789:               cr = vel*dt/dy/mu
6790:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6791: 
6792:               fqy( i, k, j) = vel*flux3(             &
6793:                    field(i,k,j-2),field(i,k,j-1),    &
6794:                    field(i,k,j),field(i,k,j+1),vel )
6795:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6796: 
6797:             ENDDO
6798:             ENDDO
```

### `module_advect_em_advect_scalar_pd_6618_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:6618` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:6724`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed stencil and bounds; flux_upwind contains MIN/MAX/ABS of the Courant number, and flux3, when used, contains SIGN of velocity. No conditional limiter body or field-dependent trip count occurs here.

Preprocessed `.f90` lines 6618–6634:

```fortran
6618:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6619:             DO k=kts,ktf
6620:             DO i = i_start, i_end
6621: 
6622:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  
6623:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6624:               vel = rv(i,k,j)
6625:               cr = vel*dt/dy/mu
6626:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6627: 
6628:               fqy(i,k, j) = 0.5*rv(i,k,j)*          &
6629:                      (field(i,k,j)+field(i,k,j-1))
6630: 
6631:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6632: 
6633:             ENDDO
6634:             ENDDO
```

Original `.F` lines 6724–6740:

```fortran
6724:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6725:             DO k=kts,ktf
6726:             DO i = i_start, i_end
6727: 
6728:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  ! ADT eqn 48 d/dy
6729:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6730:               vel = rv(i,k,j)
6731:               cr = vel*dt/dy/mu
6732:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6733: 
6734:               fqy(i,k, j) = 0.5*rv(i,k,j)*          &
6735:                      (field(i,k,j)+field(i,k,j-1))
6736: 
6737:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6738: 
6739:             ENDDO
6740:             ENDDO
```

### `module_diffusion_em_calculate_n2_1673_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:1673` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:1672`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 1673–1679:

```fortran
1673: !$acc parallel loop gang vector collapse(2) async(1)
1674:     DO j = jts,jte
1675:     DO i = its,ite
1676:       tmp1sfc(i,j) = 0.0
1677:       tmp1top(i,j) = 0.0
1678:     END DO
1679:     END DO
```

Original `.F` lines 1672–1678:

```fortran
1672: !$acc parallel loop gang vector collapse(2) async(1)
1673:     DO j = jts,jte
1674:     DO i = its,ite
1675:       tmp1sfc(i,j) = 0.0
1676:       tmp1top(i,j) = 0.0
1677:     END DO
1678:     END DO
```

### `module_advect_em_advect_scalar_pd_6657_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:6657` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:6763`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed stencil and bounds; flux_upwind contains MIN/MAX/ABS of the Courant number, and flux3, when used, contains SIGN of velocity. No conditional limiter body or field-dependent trip count occurs here.

Preprocessed `.f90` lines 6657–6672:

```fortran
6657:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6658:             DO k=kts,ktf
6659:             DO i = i_start, i_end
6660: 
6661:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  
6662:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6663:               vel = rv(i,k,j)
6664:               cr = vel*dt/dy/mu
6665:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6666: 
6667:               fqy(i, k, j ) = 0.5*rv(i,k,j)*      &
6668:                      (field(i,k,j)+field(i,k,j-1))
6669:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6670: 
6671:             ENDDO
6672:             ENDDO
```

Original `.F` lines 6763–6778:

```fortran
6763:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6764:             DO k=kts,ktf
6765:             DO i = i_start, i_end
6766: 
6767:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  ! ADT eqn 48 d/dy
6768:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6769:               vel = rv(i,k,j)
6770:               cr = vel*dt/dy/mu
6771:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6772: 
6773:               fqy(i, k, j ) = 0.5*rv(i,k,j)*      &
6774:                      (field(i,k,j)+field(i,k,j-1))
6775:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6776: 
6777:             ENDDO
6778:             ENDDO
```

### `module_advect_em_advect_scalar_pd_7895_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:7895` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:8003`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Field-dependent limiter: flux_out > ph_low enables scaling; flux signs select writes. The enclosing bounds are fixed by the tile; there is no data-dependent loop count.

Preprocessed `.f90` lines 7895–7915:

```fortran
7895:    !$acc parallel loop collapse(3) independent private(scale) async(1)
7896:    DO j=j_start, j_end
7897:    DO k=kts, ktf
7898: !DIR$ vector always
7899:    DO i=i_start, i_end
7900:      IF( flux_out(i,k,j) .gt. ph_low(i,k,j) ) THEN
7901:        scale = max(0.,ph_low(i,k,j)/(flux_out(i,k,j)+eps))
7902:        IF( fqx (i+1,k,j) .gt. 0.) fqx(i+1,k,j) = scale*fqx(i+1,k,j)
7903:        IF( fqx (i  ,k,j) .lt. 0.) fqx(i  ,k,j) = scale*fqx(i  ,k,j)
7904:        IF( fqy (i,k,j+1) .gt. 0.) fqy(i,k,j+1) = scale*fqy(i,k,j+1)
7905:        IF( fqy (i,k,j  ) .lt. 0.) fqy(i,k,j  ) = scale*fqy(i,k,j  )
7906: 
7907: 
7908:        IF( fqz (i,k+1,j) .lt. 0.) fqz(i,k+1,j) = scale*fqz(i,k+1,j)
7909:        IF( fqz (i,k  ,j) .gt. 0.) fqz(i,k  ,j) = scale*fqz(i,k  ,j)
7910: 
7911:      END IF
7912: 
7913:    ENDDO
7914:    ENDDO
7915:    ENDDO
```

Original `.F` lines 8003–8023:

```fortran
8003:    !$acc parallel loop collapse(3) independent private(scale) async(1)
8004:    DO j=j_start, j_end
8005:    DO k=kts, ktf
8006: !DIR$ vector always
8007:    DO i=i_start, i_end
8008:      IF( flux_out(i,k,j) .gt. ph_low(i,k,j) ) THEN
8009:        scale = max(0.,ph_low(i,k,j)/(flux_out(i,k,j)+eps))
8010:        IF( fqx (i+1,k,j) .gt. 0.) fqx(i+1,k,j) = scale*fqx(i+1,k,j)
8011:        IF( fqx (i  ,k,j) .lt. 0.) fqx(i  ,k,j) = scale*fqx(i  ,k,j)
8012:        IF( fqy (i,k,j+1) .gt. 0.) fqy(i,k,j+1) = scale*fqy(i,k,j+1)
8013:        IF( fqy (i,k,j  ) .lt. 0.) fqy(i,k,j  ) = scale*fqy(i,k,j  )
8014: !  note: z flux is opposite sign in mass coordinate because
8015: !  vertical coordinate decreases with increasing k
8016:        IF( fqz (i,k+1,j) .lt. 0.) fqz(i,k+1,j) = scale*fqz(i,k+1,j)
8017:        IF( fqz (i,k  ,j) .gt. 0.) fqz(i,k  ,j) = scale*fqz(i,k  ,j)
8018: 
8019:      END IF
8020: 
8021:    ENDDO
8022:    ENDDO
8023:    ENDDO
```

