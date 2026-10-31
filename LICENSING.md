# Licensing of WRF-GPU

WRF-GPU is the OpenACC GPU port of the Weather Research and Forecasting model (WRF) v4.8.0. It is licensed under the Reciprocal Public License 1.5 (RPL-1.5); the full text is in [LICENSE-RPL-1.5.txt](LICENSE-RPL-1.5.txt).

Copyright © 2026 University of Wyoming and University Corporation for Atmospheric Research (UCAR). The University of Wyoming and UCAR jointly own the GPU port and release it under RPL-1.5 as the Licensors.

Under RPL-1.5 anyone may use, modify and redistribute the software. Modifications and extensions that are *Deployed* must be made available in source form under RPL-1.5. RPL-1.5 Sect. 1.2 defines Deploy to include internal use, except internal research use and personal use.

## What the license covers

RPL-1.5 applies to the GPU port: the source changes and new files written for WRF-GPU by its authors. Parts of this repository come from other sources and keep their own terms. RPL-1.5 does not replace those terms.

| Component | Location | Terms |
| --- | --- | --- |
| WRF v4.8.0 as released by NCAR/UCAR | the whole source tree | UCAR considers WRF to be in the public domain; its notice must accompany every copy: [LICENSE.txt](LICENSE.txt). WRF® is a registered trademark of UCAR. |
| Noah-MP land-surface model, including its GPU version | `phys/noahmp` (submodule) and `patches/noahmp/` | UCAR Noah-MP license, `phys/noahmp/LICENSE.txt`. It forbids selling, licensing or transferring for a fee the software "or any work that in any manner contains the Software". |
| MMM physics (WSM6, YSU, revised MM5 surface layer, New Tiedtke) and their GPU versions | `phys/physics_mmm` (submodule), `patches/` | BSD 3-Clause, `phys/physics_mmm/LICENSE` |
| WRF-Fire (fire_behavior) | `phys/fire_behavior` (submodule) | Apache License 2.0 |
| TEMPO microphysics | `phys/TEMPO` (submodule) | Apache License 2.0 |
| Fraunhofer IWES code | see `doc/licenses/fraunhofer_license.txt` | MIT |
| MYNN-EDMF, MYNN-SFC, GFL | `phys/MYNN-EDMF`, `phys/MYNN-SFC`, `phys/GFL` (submodules) | no license file in the submodule |
| other third-party code shipped with WRF | `external/`, `tools/`, `doc/licenses/` | the terms in those directories |

## Citation

If you use WRF-GPU in published work, please cite the WRF-GPU description paper (in preparation) and the WRF technical note (Skamarock et al., 2019).
