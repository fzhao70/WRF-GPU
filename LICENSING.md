# Licensing of WRF-GPU

WRF-GPU is the OpenACC GPU port of the Weather Research and Forecasting model (WRF) v4.8.0. It is licensed under the GNU General Public License, version 3 (SPDX: `GPL-3.0-only`); the full text is in [LICENSE-GPL-3.0.txt](LICENSE-GPL-3.0.txt).

Copyright © 2026 University of Wyoming and University Corporation for Atmospheric Research (UCAR). The University of Wyoming and UCAR jointly own the GPU port and release it under the GNU General Public License, version 3.

Under the GPL anyone may use, modify and redistribute the software. Whoever conveys the software or a modified version, as source or as an executable, must make the corresponding source available under the same license. The software comes without warranty (GPL Sects. 15 and 16).

This release was first published under the Reciprocal Public License 1.5 (RPL-1.5) and was re-licensed by its copyright holders under `GPL-3.0-only` in December 2026.

## What the license covers

The GPL applies to the GPU port: the source changes and new files written for WRF-GPU by its authors. Parts of this repository come from other sources and keep their own terms. The GPL does not replace those terms.

| Component | Location | Terms |
| --- | --- | --- |
| WRF v4.8.0 as released by NCAR/UCAR | the whole source tree | UCAR considers WRF to be in the public domain; its notice must accompany every copy: [LICENSE.txt](LICENSE.txt). WRF® is a registered trademark of UCAR. |
| Noah-MP land-surface model, including its GPU version | `phys/noahmp` | UCAR Noah-MP license, `phys/noahmp/LICENSE.txt`. It forbids selling, licensing or transferring for a fee the software "or any work that in any manner contains the Software". |
| MMM physics (WSM6, YSU, revised MM5 surface layer, New Tiedtke) and their GPU versions | `phys/physics_mmm` | BSD 3-Clause, `phys/physics_mmm/LICENSE` |
| WRF-Fire (fire_behavior) | `phys/fire_behavior` (in tree, upstream commit eb775805) | Apache License 2.0 |
| TEMPO microphysics | `phys/TEMPO` (in tree, upstream commit 881614f6) | Apache License 2.0 |
| Fraunhofer IWES code | see `doc/licenses/fraunhofer_license.txt` | MIT |
| MYNN-EDMF, MYNN-SFC, GFL | `phys/MYNN-EDMF`, `phys/MYNN-SFC`, `phys/GFL` (in tree) | no license file in the upstream repository |
| other third-party code shipped with WRF | `external/`, `tools/`, `doc/licenses/` | the terms in those directories |

## Additional permission for Noah-MP

Noah-MP (`phys/noahmp`) is distributed by UCAR under its own license, which is not the GPL, and it is compiled into `wrf.exe`.

Additional permission under GNU GPL version 3 section 7: If you modify this Program, or any covered work, by linking or combining it with Noah-MP (or a modified version of that model), containing parts covered by the terms of the UCAR Noah-MP license (`phys/noahmp/LICENSE.txt`), the licensors of this Program grant you additional permission to convey the resulting work.

## Citation

If you use WRF-GPU in published work, please cite the WRF-GPU description paper (in preparation) and the WRF technical note (Skamarock et al., 2019).
