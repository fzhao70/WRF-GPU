/* PBS-only probe of the limits selected by NVHPC's OpenACC runtime. */
#include <openacc.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>

int main(void)
{
    if (!getenv("PBS_JOBID")) return 1;
    acc_init(acc_device_nvidia);
    void *cuda = dlopen("libcuda.so.1", RTLD_NOW);
    if (!cuda) { fprintf(stderr, "%s\n", dlerror()); return 1; }
    int (*get_limit)(size_t *, int) = dlsym(cuda, "cuCtxGetLimit");
    int (*get_attribute)(int *, int, int) = dlsym(cuda, "cuDeviceGetAttribute");
    if (!get_limit || !get_attribute) return 1;
    size_t stack, heap;
    int sms, threads;
    /* Enum values from CUDA 12.9 cuda.h: STACK_SIZE, MALLOC_HEAP_SIZE,
       MULTIPROCESSOR_COUNT, MAX_THREADS_PER_MULTIPROCESSOR. */
    if (get_limit(&stack, 0) || get_limit(&heap, 2) ||
        get_attribute(&sms, 16, 0) || get_attribute(&threads, 39, 0)) return 1;
    printf("{\"stack_bytes\": %zu, \"heap_bytes\": %zu, \"multiprocessors\": %d, "
           "\"max_threads_per_sm\": %d, \"full_residency_stack_bytes\": %zu}\n",
           stack, heap, sms, threads, stack * sms * threads);
    acc_shutdown(acc_device_nvidia);
    return 0;
}
