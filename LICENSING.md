# Licensing of WRF-GPU

> **Draft, pending approval by the University of Wyoming and UCAR.** This file describes the intended licensing model.
> It is not in force until both institutions approve it.

WRF-GPU is the OpenACC GPU port of the Weather Research and Forecasting model (WRF) v4.8.0. It is offered under two licenses.

| License | For | Terms |
| --- | --- | --- |
| Reciprocal Public License 1.5 (RPL-1.5), [LICENSE-RPL-1.5.txt](LICENSE-RPL-1.5.txt) | the research community, institutions and companies that accept the RPL terms | free use, modification and redistribution. Modifications and extensions that are *Deployed* (RPL-1.5 Sect. 1.2, which includes internal use other than research and personal use) must be made available in source form under RPL-1.5. |
| Commercial license | organizations that need to keep modifications proprietary, include the software in closed-source products, or avoid the RPL-1.5 source-disclosure obligations | negotiated separately with the University of Wyoming and UCAR, the copyright holders |

Commercial licensing contact: *to be designated by the University of Wyoming and UCAR.*

## What the two licenses cover

The dual license applies to the GPU port: the source changes and new files written for WRF-GPU by its authors at the University of Wyoming and UCAR. Parts of this repository come from other sources and keep their own terms. Neither license replaces those terms.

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
