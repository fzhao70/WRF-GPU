/* ------------------------------------------------------------------------------------------
   RSL_SKEW_PROBE -- opt-in diagnostic, OFF unless built with -DRSL_SKEW_PROBE.
                     Build with:  export RSL_SKEW_PROBE=1   (see external/RSL_LITE/makefile)

   QUESTION IT ANSWERS.  In the 400^3 4xV100 physics-off profile, halo MPI is the largest single
   dycore bucket (41.9% after B1) and it is essentially ALL MPI_Wait:

       MPI_Wait    188.57 ms/step over 460 calls   (409.9 us/call)
       MPI_Irecv     1.74 ms/step over 230 calls
       MPI_Isend     0.69 ms/step over 230 calls

   Two very different things produce that, and they call for opposite fixes:
     (a) genuine transfer latency         -> overlap comm with interior compute (task #15b)
     (b) rank skew: the peer has not yet reached its Isend because it is still executing
         host-side pack code               -> shorten the host critical path instead

   Indirect evidence already favours (b): from 100^3 to 400^3 the per-rank halo face grows 4x
   but MPI_Wait per call grows only 1.63x (207.9 -> 338.7 us), implying ~48% of it is
   size-independent; and the whole halo volume is ~55 MB/step, which is 1-11 ms of transfer even
   on a slow link, not 160 ms.

   HOW IT MEASURES.  An MPI_Barrier immediately before the Irecv/Isend posts absorbs whatever
   skew exists.  Whatever MPI_Wait still costs AFTER that barrier is transfer plus post-barrier
   jitter.  So one instrumented run decomposes the bucket:

       barrier time  ~= rank skew
       wait time     ~= transfer

   The barrier obviously perturbs the run (it serialises what was pipelined), so the totals here
   are NOT a performance measurement and must never be quoted as s/step.  It is a decomposition.
   ------------------------------------------------------------------------------------------ */
#ifndef RSL_SKEW_PROBE_H
#define RSL_SKEW_PROBE_H

#ifdef RSL_SKEW_PROBE

extern double rsl_probe_skew_s, rsl_probe_wait_s, rsl_probe_pack_s, rsl_probe_topo_s ;
extern long   rsl_probe_skew_n, rsl_probe_wait_n, rsl_probe_pack_n, rsl_probe_topo_n ;
extern int    rsl_probe_rank ;

#define RSL_PROBE_BARRIER(c) do {                                     \
    double _rslb0 = MPI_Wtime() ;                                     \
    MPI_Barrier( (c) ) ;                                              \
    rsl_probe_skew_s += MPI_Wtime() - _rslb0 ;                        \
    rsl_probe_skew_n++ ;                                              \
    if ( rsl_probe_rank < 0 ) MPI_Comm_rank( (c), &rsl_probe_rank ) ; \
  } while (0)

/* Host-side cost of RSL_LITE_PACK itself.  After B1 the pack kernel is async(1), so the
   entry-to-exit time of this routine is essentially pure HOST work plus a non-blocking launch.
   TOPO times just the MPI_Comm_f2c + MPI_Cart_shift calls, which RSL_LITE_PACK redoes on every
   one of its ~996 invocations per step -- the suspected bulk of that host cost. */
#define RSL_PROBE_PACK_BEG   double _rslp0 = MPI_Wtime()
#define RSL_PROBE_PACK_END   do {                                     \
    rsl_probe_pack_s += MPI_Wtime() - _rslp0 ;                        \
    rsl_probe_pack_n++ ;                                              \
  } while (0)
#define RSL_PROBE_TOPO_BEG   { double _rslt0 = MPI_Wtime()
#define RSL_PROBE_TOPO_END     rsl_probe_topo_s += MPI_Wtime() - _rslt0 ; rsl_probe_topo_n++ ; }

#define RSL_PROBE_WAIT_BEG   double _rslw0 = MPI_Wtime()
#define RSL_PROBE_WAIT_END   do {                                     \
    rsl_probe_wait_s += MPI_Wtime() - _rslw0 ;                        \
    rsl_probe_wait_n++ ;                                              \
  } while (0)

#else   /* production: compiles to nothing */

#define RSL_PROBE_BARRIER(c) do {} while (0)
#define RSL_PROBE_WAIT_BEG   do {} while (0)
#define RSL_PROBE_WAIT_END   do {} while (0)
#define RSL_PROBE_PACK_BEG   do {} while (0)
#define RSL_PROBE_PACK_END   do {} while (0)
#define RSL_PROBE_TOPO_BEG   {
#define RSL_PROBE_TOPO_END   }

#endif
#endif
