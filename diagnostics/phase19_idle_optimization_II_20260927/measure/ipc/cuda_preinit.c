/* LD_PRELOAD shim: create/bind the CUDA primary context on device 0 BEFORE main(),
   i.e. before WRF calls MPI_Init, so Open MPI can see an initialised CUDA context.
   Acts only inside wrf.exe (mpiexec and the bash binder are left alone).
   Uses dlopen so it needs no CUDA link-time dependency. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <unistd.h>

typedef int (*f_init)(unsigned);
typedef int (*f_devget)(int *, int);
typedef int (*f_retain)(void **, int);
typedef int (*f_setcur)(void *);

__attribute__((constructor)) static void cuda_preinit(void)
{
    char exe[4096]; ssize_t n = readlink("/proc/self/exe", exe, sizeof exe - 1);
    if (n <= 0) return;
    exe[n] = 0;
    const char *base = strrchr(exe, '/'); base = base ? base + 1 : exe;
    if (strcmp(base, "wrf.exe") != 0) return;
    void *h = dlopen("libcuda.so.1", RTLD_NOW | RTLD_GLOBAL);
    if (!h) { fprintf(stderr, "cuda_preinit: dlopen failed: %s\n", dlerror()); return; }
    f_init   cuInit  = (f_init)  dlsym(h, "cuInit");
    f_devget cuDevGet= (f_devget)dlsym(h, "cuDeviceGet");
    f_retain cuRet   = (f_retain)dlsym(h, "cuDevicePrimaryCtxRetain");
    f_setcur cuSet   = (f_setcur)dlsym(h, "cuCtxSetCurrent");
    int dev = 0, rc; void *ctx = 0;
    if ((rc = cuInit(0)) || (rc = cuDevGet(&dev, 0)) || (rc = cuRet(&ctx, dev)) || (rc = cuSet(ctx)))
        { fprintf(stderr, "cuda_preinit: CUDA call failed rc=%d\n", rc); return; }
    fprintf(stderr, "cuda_preinit: primary context current on device 0 (CUDA_VISIBLE_DEVICES=%s) pid %d\n",
            getenv("CUDA_VISIBLE_DEVICES") ? getenv("CUDA_VISIBLE_DEVICES") : "unset", (int)getpid());
}
