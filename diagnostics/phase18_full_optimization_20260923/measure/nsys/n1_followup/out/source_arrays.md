| Kernel | Arrays read | Arrays written | Referenced arrays in local create | Referenced arrays with implicit local data handling |
| --- | --- | --- | --- | --- |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | fnm, fnp, h1, h2, zx, zy | h1avg, h2avg, zx_at_m, zy_at_m | h1, h1avg, h2, h2avg, zx_at_m, zy_at_m | fnm, fnp, zx, zy |
| module_advect_em_advect_scalar_pd_7870_gpu | fqx, fqy, fqz, msftx, msfty, rdzw | flux_out | flux_out, fqx, fqy, fqz | msftx, msfty, rdzw |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | rho, xkhh | xkxavg | xkxavg | rho, xkhh |
| module_advect_em_advect_scalar_pd_7854_gpu | c1, c2, field_old, fqxl, fqyl, fqzl, msftx, msfty, mu_old, mub, rdzw | ph_low | fqxl, fqyl, fqzl, ph_low | c1, c2, field_old, msftx, msfty, mu_old, mub, rdzw |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | h2avg, msfvy, rdzw, var, xkxavg, zy | h2 | h2, h2avg, xkxavg | msfvy, rdzw, var, zy |
| module_diffusion_em_cal_titau_12_21_5785_gpu | rho, rhoavg, xkx | rhoavg, xkxavg | rhoavg, xkxavg | rho, xkx |
| module_advect_em_advect_scalar_pd_7715_gpu | none | fqz, fqzl | fqz, fqzl | none |
| module_diffusion_em_cal_titau_23_32_6098_gpu | fnm, fnp, rho, rhoavg, xkx | rhoavg, xkxavg | rhoavg, xkxavg | fnm, fnp, rho, xkx |
| module_diffusion_em_cal_titau_13_31_5939_gpu | fnm, fnp, rho, rhoavg, xkx | rhoavg, xkxavg | rhoavg, xkxavg | fnm, fnp, rho, xkx |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | fnm, fnp, titau1, titau2, zx, zy | titau1avg, titau2avg, zx_at_v, zy_at_v | titau1, titau1avg, titau2, titau2avg, zx_at_v, zy_at_v | fnm, fnp, zx, zy |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | fnm, fnp, titau1, titau2, zx, zy | titau1avg, titau2avg, zx_at_u, zy_at_u | titau1, titau1avg, titau2, titau2avg, zx_at_u, zy_at_u | fnm, fnp, zx, zy |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | titau1, titau2, zx, zy | titau1avg, titau2avg, zx_at_w, zy_at_w | titau1, titau1avg, titau2, titau2avg, zx_at_w, zy_at_w | zx, zy |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | defor, rho, xkx | titau | none | defor, rho, titau, xkx |
| module_diffusion_em_cal_titau_12_21_5830_gpu | defor, xkxavg | titau | xkxavg | defor, titau |
| module_diffusion_em_cal_titau_23_32_6142_gpu | defor, xkxavg | titau | xkxavg | defor, titau |
| module_advect_em_advect_scalar_pd_6768_gpu | c1, c2, field, field_old, fqx, fqxl, msfty, mut, ru | fqx, fqxl | fqx, fqxl | c1, c2, field, field_old, msfty, mut, ru |
| module_advect_em_advect_scalar_pd_6676_gpu | c1, c2, field, field_old, fqy, fqyl, msftx, mut, rv | fqy, fqyl | fqy, fqyl | c1, c2, field, field_old, msftx, mut, rv |
| module_advect_em_advect_scalar_pd_6618_gpu | c1, c2, field, field_old, fqy, fqyl, msftx, mut, rv | fqy, fqyl | fqy, fqyl | c1, c2, field, field_old, msftx, mut, rv |
| module_diffusion_em_calculate_n2_1673_gpu | none | tmp1sfc, tmp1top | tmp1sfc, tmp1top | none |
| module_advect_em_advect_scalar_pd_6657_gpu | c1, c2, field, field_old, fqy, fqyl, msftx, mut, rv | fqy, fqyl | fqy, fqyl | c1, c2, field, field_old, msftx, mut, rv |
| module_advect_em_advect_scalar_pd_7895_gpu | flux_out, fqx, fqy, fqz, ph_low | fqx, fqy, fqz | flux_out, fqx, fqy, fqz, ph_low | none |
