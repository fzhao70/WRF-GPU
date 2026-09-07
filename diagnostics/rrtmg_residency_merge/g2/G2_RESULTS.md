# G2 controlled relink

Overall: **PASS**.

Scratch directory: `/glade/derecho/scratch/fzhao/tmp/rrtmg-g2-relink.oyk954qv`. H = `3cad70d`; G objects = `a7e95a5`.

The base command is transcribed from the supplied command and checked against H compile.log line 16482. Only the output pathname differs between link commands. Full member hashes, ordered membership, directory snapshots and process argv are in G2_RESULTS.json. Original-build binary matches are informational.

| Check | Passed |
|---|---|
| base_link_matches_log | true |
| full_build_reference_hashes_verified | true |
| H_archive_byte_identical | true |
| archive_member_count_745 | true |
| G_membership_and_order_unchanged | true |
| G_text_diff_exactly_three | true |
| G_raw_member_diff_exactly_three | true |
| G_replaced_text_matches_objects | true |
| G_replaced_bytes_match_objects | true |
| preparation_ar_count_one | true |
| preparation_ranlib_count_one | true |
| link_commands_identical_except_output | true |
| link_commands_match_supplied_base | true |
| H_link_succeeded | true |
| G_link_succeeded | true |
| link_exec_traces_valid | true |
| no_compiles_in_link_logs | true |
| no_source_compile_execs | true |
| no_o_or_mod_changes | true |
| no_ar_during_links | true |
| no_ranlib_during_links | true |
| binaries_regular_nonempty | true |
| binaries_sha256_differ | true |
| link_archives_unchanged | true |
| common_archive_read_only_and_unchanged | true |
| source_inputs_unchanged | true |
| overall | true |

| Phase | ar invocations | ranlib invocations |
|---|---:|---:|
| Archive preparation | 1 | 1 |
| H | 0 | 0 |
| G | 0 | 0 |

Link counts include all matching execve attempts in the link process trees; unparsed entries fail the audit.

| Archive before link | SHA256 |
|---|---|
| immutable | `4de4f4ba287555cffb19422f321f7575914328dbf3e90eef190ca668d11270b7` |
| H | `4de4f4ba287555cffb19422f321f7575914328dbf3e90eef190ca668d11270b7` |
| G | `ce0755f57457096a354cf6fdf6140631d361a7ee588e885e24f7d7ca569e1e5f` |

| Member comparison | Result |
|---|---|
| Immutable / H / G member counts | 745 / 745 / 745 |
| Preserved baseline duplicate names | {'track_driver.o': 2} |
| Changed .text members | module_ra_rrtmg_lw.o, module_ra_rrtmg_sw.o, module_radiation_driver.o |
| Changed raw members | module_ra_rrtmg_lw.o, module_ra_rrtmg_sw.o, module_radiation_driver.o |

| Replaced member | Immutable .text SHA256 | G archive .text SHA256 | G object .text SHA256 | Matches object |
|---|---|---|---|---|
| module_ra_rrtmg_lw.o | `252e17d0b64b939dce233389e0d5a1ce6263a919ac173c93a91a35a907280891` | `d5ebc86b3c492d144d6897c82c91042932fac38263eb3e7d409310bcfc6a1e81` | `d5ebc86b3c492d144d6897c82c91042932fac38263eb3e7d409310bcfc6a1e81` | True |
| module_ra_rrtmg_sw.o | `142ad7895e6e3e2f5a8cb0508167dc3e053b6e8c3570e11be4c5c52486f44c06` | `9abd04aa869d03794acc35c3461d5c9675ef715dcf7c029d7f8c63734f0df489` | `9abd04aa869d03794acc35c3461d5c9675ef715dcf7c029d7f8c63734f0df489` | True |
| module_radiation_driver.o | `433e5fee8e182da3db3a581814e01c5b49910226dee4d8b50fa7acada7dffb7d` | `87a0bc364a001d51fbce44fb2de07c6d20b285936b3e2507ffe3531700c086d9` | `87a0bc364a001d51fbce44fb2de07c6d20b285936b3e2507ffe3531700c086d9` | True |

| Arm | Relinked binary SHA256 | Original full-build SHA256 | Matches original |
|---|---|---|---|
| H | `92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373` | `1bf08dc2b4cbad8ec2f7d77177cf4cd72942701b2891a150034525b782e22b2d` | False |
| G | `673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17` | `eaa921035c65a84ef7834e950140dfe5b9f5b8d7f1cb4da261b317fb891a30f8` | False |

| Arm | Link command | Full stdout + stderr | Process trace |
|---|---|---|---|
| H | `mpif90 -o /glade/derecho/scratch/fzhao/tmp/rrtmg-g2-relink.oyk954qv/H/wrf.exe -O2 -tp=skylake -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed -Minfo=accel -Mfree -byteswapio wrf.o ../main/module_wrf_top.o libwrflib.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/fftpack/fftpack5/libfftpack.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_grib1/libio_grib1.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_grib_share/libio_grib_share.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_int/libwrfio_int.a -L/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/esmf_time_f90 -lesmf_time /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/RSL_LITE/librsl_lite.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/frame/module_internal_header_util.o /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/frame/pack_utils.o -L/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_netcdf -lwrfio_nf -L/glade/u/apps/casper/25.10/spack/opt/spack/netcdf/4.9.3/nvhpc/25.9/ajfv/lib -L/glade/u/apps/casper/25.10/spack/opt/spack/netcdf/4.9.3/nvhpc/25.9/ajfv/lib64 -lnetcdff -lnetcdf` | `/glade/derecho/scratch/fzhao/tmp/rrtmg-g2-relink.oyk954qv/logs/H.link.log` | `/glade/derecho/scratch/fzhao/tmp/rrtmg-g2-relink.oyk954qv/logs/H.execve.log` |
| G | `mpif90 -o /glade/derecho/scratch/fzhao/tmp/rrtmg-g2-relink.oyk954qv/G/wrf.exe -O2 -tp=skylake -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed -Minfo=accel -Mfree -byteswapio wrf.o ../main/module_wrf_top.o libwrflib.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/fftpack/fftpack5/libfftpack.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_grib1/libio_grib1.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_grib_share/libio_grib_share.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_int/libwrfio_int.a -L/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/esmf_time_f90 -lesmf_time /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/RSL_LITE/librsl_lite.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/frame/module_internal_header_util.o /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/frame/pack_utils.o -L/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_netcdf -lwrfio_nf -L/glade/u/apps/casper/25.10/spack/opt/spack/netcdf/4.9.3/nvhpc/25.9/ajfv/lib -L/glade/u/apps/casper/25.10/spack/opt/spack/netcdf/4.9.3/nvhpc/25.9/ajfv/lib64 -lnetcdff -lnetcdf` | `/glade/derecho/scratch/fzhao/tmp/rrtmg-g2-relink.oyk954qv/logs/G.link.log` | `/glade/derecho/scratch/fzhao/tmp/rrtmg-g2-relink.oyk954qv/logs/G.execve.log` |

| Read-only input | SHA256 before | SHA256 after |
|---|---|---|
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/main/wrf.o` | `7e87feaf2cc563bcbc95d24926a300b740c07b0805fc03ef8026ee3ec286a414` | `7e87feaf2cc563bcbc95d24926a300b740c07b0805fc03ef8026ee3ec286a414` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/main/module_wrf_top.o` | `5cb3ea91fc6ae989f295a190e8c523927b1fd1b52c810bbfe0a091148102d575` | `5cb3ea91fc6ae989f295a190e8c523927b1fd1b52c810bbfe0a091148102d575` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/main/libwrflib.a` | `4de4f4ba287555cffb19422f321f7575914328dbf3e90eef190ca668d11270b7` | `4de4f4ba287555cffb19422f321f7575914328dbf3e90eef190ca668d11270b7` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/main/wrf.exe` | `1bf08dc2b4cbad8ec2f7d77177cf4cd72942701b2891a150034525b782e22b2d` | `1bf08dc2b4cbad8ec2f7d77177cf4cd72942701b2891a150034525b782e22b2d` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.G.5846346.casper-pbs.8UAP0z/tree/main/wrf.exe` | `eaa921035c65a84ef7834e950140dfe5b9f5b8d7f1cb4da261b317fb891a30f8` | `eaa921035c65a84ef7834e950140dfe5b9f5b8d7f1cb4da261b317fb891a30f8` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.G.5846346.casper-pbs.8UAP0z/tree/phys/module_ra_rrtmg_lw.o` | `aad10449f1180e5cb2c8c070b05c96fbde9f99f6e6168d3aabe60fa69e54ce67` | `aad10449f1180e5cb2c8c070b05c96fbde9f99f6e6168d3aabe60fa69e54ce67` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.G.5846346.casper-pbs.8UAP0z/tree/phys/module_ra_rrtmg_sw.o` | `e644a48cd89f155f54fcf5624f0547900dabce00dfcdf8c097101d94b2d6bbdf` | `e644a48cd89f155f54fcf5624f0547900dabce00dfcdf8c097101d94b2d6bbdf` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.G.5846346.casper-pbs.8UAP0z/tree/phys/module_radiation_driver.o` | `1fd848513ab88fe6fb77f03f2e6cb2c79aa5bf51c9ea9f7adb5ff1d4cf4f1127` | `1fd848513ab88fe6fb77f03f2e6cb2c79aa5bf51c9ea9f7adb5ff1d4cf4f1127` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/fftpack/fftpack5/libfftpack.a` | `42384612e51c4852385105554ab3e3950b47dd3bcb705ea80a8bbd31fbe3f815` | `42384612e51c4852385105554ab3e3950b47dd3bcb705ea80a8bbd31fbe3f815` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_grib1/libio_grib1.a` | `e56921d868388100f99eca9aaa0039f6eabb071d2b6493782fde06e9d988307a` | `e56921d868388100f99eca9aaa0039f6eabb071d2b6493782fde06e9d988307a` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_grib_share/libio_grib_share.a` | `320f0a04f539714b5ec612de2ebf1d4db89fd11816588432994b77c75bd076f3` | `320f0a04f539714b5ec612de2ebf1d4db89fd11816588432994b77c75bd076f3` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_int/libwrfio_int.a` | `d1705cc4d0e8554f90e1382a2dfa6d1dde2c8f127cd3f3ab48c6c1589d88284b` | `d1705cc4d0e8554f90e1382a2dfa6d1dde2c8f127cd3f3ab48c6c1589d88284b` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/RSL_LITE/librsl_lite.a` | `9f02dbafa39e09c7fa46fefc3f149edccec6b94957ce328a28bd398776e4ea37` | `9f02dbafa39e09c7fa46fefc3f149edccec6b94957ce328a28bd398776e4ea37` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/frame/module_internal_header_util.o` | `4cf885d07109bb4be962756e6a4fe93c799e22acd31569de326c86ba79b5ead7` | `4cf885d07109bb4be962756e6a4fe93c799e22acd31569de326c86ba79b5ead7` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/frame/pack_utils.o` | `94ed7f0a21439afa4d23e62e92e0fc58fe778d96d9550ebb150f52b3bdbf1230` | `94ed7f0a21439afa4d23e62e92e0fc58fe778d96d9550ebb150f52b3bdbf1230` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/esmf_time_f90/libesmf_time.a` | `4a5e40462ea7216dbc7dde260d5554caf896972e405cdc65657cbb0da5ee67d0` | `4a5e40462ea7216dbc7dde260d5554caf896972e405cdc65657cbb0da5ee67d0` |
| `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_netcdf/libwrfio_nf.a` | `1560ca73c2e5dacadc5a6886bd2efc9987b31765cdcdbb16f6e9ebbc8b8cff8b` | `1560ca73c2e5dacadc5a6886bd2efc9987b31765cdcdbb16f6e9ebbc8b8cff8b` |
