# Authoritative Managed-Memory Control Test

**Job**: 5836496  
**Status**: PASS

## Results

```
WITH gpu flags at compile     : MEMTYPE=MANAGED
WITHOUT gpu flags at compile  : MEMTYPE=UNREGISTERED_PAGEABLE
```

## Interpretation

Per-object compile flags govern allocation behavior **even when link-time flags are constant**. The compile-time `-acc=gpu -gpu=cuda12.9,cc70,mem:managed` flag makes allocations managed. Without it, allocations are regular pageable host memory (UNREGISTERED_PAGEABLE).

## Conclusion

**The experiment mechanism works.** The third-arm v2 design correctly isolates the managed-memory tax by using a per-file compiler wrapper. Proceed with timing campaign.

---

**Source code, compile lines, binaries and PBS output are in this directory.**
