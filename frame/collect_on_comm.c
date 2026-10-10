#ifndef MS_SUA
# include <stdio.h>
# include <stdlib.h>
#endif
/* Phase 21 quilt64: bounds and byte copies for 64-bit receive offsets. */
#include <limits.h>
#include <string.h>
#if defined( DM_PARALLEL ) && ! defined( STUBMPI )
# include <mpi.h>
#endif

#ifndef CRAY
# ifdef NOUNDERSCORE
#      define COLLECT_ON_COMM  collect_on_comm
#      define COLLECT_ON_COMM0 collect_on_comm0
/* Phase 21 quilt64: export the 64-bit capacity entry with Fortran mangling. */
#      define COLLECT_ON_COMM_DEBUG8 collect_on_comm_debug8
/* Phase 32 quilt client64: entry with 64-bit send count and capacity. */
#      define COLLECT_ON_COMM8 collect_on_comm8
#      define DIST_ON_COMM  dist_on_comm
#      define DIST_ON_COMM0 dist_on_comm0
#      define INT_PACK_DATA  int_pack_data
#      define INT_GET_TI_HEADER_C  int_get_ti_header_c
#      define INT_GEN_TI_HEADER_C  int_gen_ti_header_c
# else
#   ifdef F2CSTYLE
#      define COLLECT_ON_COMM  collect_on_comm__
#      define COLLECT_ON_COMM0 collect_on_comm0__
/* Phase 21 quilt64: export the 64-bit capacity entry with Fortran mangling. */
#      define COLLECT_ON_COMM_DEBUG8 collect_on_comm_debug8__
/* Phase 32 quilt client64: entry with 64-bit send count and capacity. */
#      define COLLECT_ON_COMM8 collect_on_comm8__
#      define DIST_ON_COMM  dist_on_comm__
#      define DIST_ON_COMM0 dist_on_comm0__
#      define INT_PACK_DATA  int_pack_data__
#      define INT_GET_TI_HEADER_C  int_get_ti_header_c__
#      define INT_GEN_TI_HEADER_C  int_gen_ti_header_c__
#   else
#      define COLLECT_ON_COMM  collect_on_comm_
#      define COLLECT_ON_COMM0 collect_on_comm0_
/* Phase 21 quilt64: export the 64-bit capacity entry with Fortran mangling. */
#      define COLLECT_ON_COMM_DEBUG8 collect_on_comm_debug8_
/* Phase 32 quilt client64: entry with 64-bit send count and capacity. */
#      define COLLECT_ON_COMM8 collect_on_comm8_
#      define DIST_ON_COMM  dist_on_comm_
#      define DIST_ON_COMM0 dist_on_comm0_
#      define INT_PACK_DATA  int_pack_data_
#      define INT_GET_TI_HEADER_C  int_get_ti_header_c_
#      define INT_GEN_TI_HEADER_C  int_gen_ti_header_c_
#   endif
# endif
#endif


#if defined( DM_PARALLEL ) && ! defined( STUBMPI )
void
temp_errhandler( MPI_Comm *comm_ptr, int *errcode, ... )
{
  // do nothing...
}

MPI_Datatype
get_datatype_from_typesize( int *typesize )
{
  MPI_Errhandler errhandler;
  MPI_Errhandler previous;
  MPI_Datatype dtype;
  int ierr = -1;

  // MPI critically aborts on trivial errors caused by this call so replace error
  // handler temporarily
  ierr = MPI_Comm_create_errhandler( &temp_errhandler, &errhandler );
  ierr = MPI_Comm_get_errhandler( MPI_COMM_WORLD, &previous );
  ierr = MPI_Comm_set_errhandler( MPI_COMM_WORLD, errhandler );

  /* handle different sized data types appropriately. */
  ierr = MPI_Type_match_size (MPI_TYPECLASS_REAL, *typesize, &dtype);
  if (MPI_SUCCESS != ierr) {
    ierr = MPI_Type_match_size (MPI_TYPECLASS_INTEGER, *typesize, &dtype);
    if (MPI_SUCCESS != ierr) {
#ifndef MS_SUA
      fprintf(stderr,"%s %d FATAL ERROR: unhandled typesize = %d!!\n", __FILE__,__LINE__,*typesize) ;
#endif
      MPI_Abort(MPI_COMM_WORLD,1) ;
    }
  }

  // Reinstate the previous error handler and clear ours
  ierr = MPI_Comm_set_errhandler( MPI_COMM_WORLD, previous );
  ierr = MPI_Errhandler_free( &errhandler );

  return dtype;
}
#endif

int col_on_comm ( int *, int *, void *, int *, void *, int *, int);
int dst_on_comm ( int *, int *, void *, int *, void *, int *, int);
/* Phase 21 quilt64: all collection entries share the same 64-bit core. */
/* Phase 32 quilt client64: the send count is 64-bit as well. */
static int col_on_comm_core ( int *, int *, void *, long long, void *, long long, int);

void
COLLECT_ON_COMM ( int * comm, int * typesize ,
                  void * inbuf, int *ninbuf , void * outbuf, int * noutbuf )
{
  col_on_comm ( comm, typesize ,
                inbuf, ninbuf , outbuf, noutbuf, 1 ) ;
}

/* collect on node 0*/
void
COLLECT_ON_COMM0 ( int * comm, int * typesize ,
                 void * inbuf, int *ninbuf , void * outbuf, int * noutbuf )
{
  col_on_comm ( comm, typesize ,
                inbuf, ninbuf , outbuf, noutbuf, 0 ) ;
}

int
col_on_comm ( int * Fcomm, int * typesize ,
              void * inbuf, int *ninbuf , void * outbuf, int * noutbuf, int sw )
{
  /* Phase 21 quilt64: widen the legacy capacity without changing its ABI. */
  return col_on_comm_core ( Fcomm, typesize,
                           inbuf, (long long) *ninbuf, outbuf, (long long) *noutbuf, sw ) ;
}

/* Phase 21 quilt64: server entry accepts the INTEGER(KIND=8) capacity.
 * file and line match collect_on_comm_debug; the Fortran string length is unused. */
void
COLLECT_ON_COMM_DEBUG8 ( char * file, int * line, int * comm, int * typesize,
                       void * inbuf, int * ninbuf, void * outbuf, long long * noutbuf )
{
  col_on_comm_core ( comm, typesize,
                    inbuf, (long long) *ninbuf, outbuf, *noutbuf, 1 ) ;
}

/* Phase 32 quilt client64: INTEGER(KIND=8) send count and capacity (compute-task frames, I/O server groups). */
void
COLLECT_ON_COMM8 ( int * comm, int * typesize,
                      void * inbuf, long long * ninbuf, void * outbuf, long long * noutbuf )
{
  col_on_comm_core ( comm, typesize,
                    inbuf, *ninbuf, outbuf, *noutbuf, 1 ) ;
}

/* Phase 21 quilt64: totals and offsets 64-bit.
 * Phase 32 quilt client64: per-task counts are 64-bit too (gathered as MPI_LONG_LONG on every entry, so all
 * callers of one collection agree), and each transfer is split into messages of at most COLLECT_CHUNK_BYTES;
 * messages between one pair of tasks with one tag arrive in order, so the receive loop mirrors the send loop. */
#define COLLECT_CHUNK_BYTES (1LL << 30)
static int
col_on_comm_core ( int * Fcomm, int * typesize,
                  void * inbuf, long long ninbuf, void * outbuf, long long noutbuf, int sw )
{
#if defined( DM_PARALLEL ) && ! defined(STUBMPI)
  int mytask, ntasks, p ;
  long long *recvcounts ;
  long long *displace ;
  long long noutbuf_loc ;
  long long chunk, off, n ;
  int root_task ;
  const int collect_tag = 21064 ;  /* Phase 21 quilt64: private tag for collection data. */
  MPI_Datatype dtype;
  int ierr = -1;
  MPI_Comm *comm, dummy_comm ;

  comm = &dummy_comm ;
  *comm = MPI_Comm_f2c( *Fcomm ) ;
  MPI_Comm_size ( *comm, &ntasks ) ;
  MPI_Comm_rank ( *comm, &mytask ) ;
  recvcounts = (long long *) malloc( ntasks * sizeof(long long)) ;
  /* Phase 21 quilt64: displacements can exceed the range of an MPI int count. */
  displace   = (long long *) malloc( ntasks * sizeof(long long)) ;
  root_task = ( sw == 0 ) ? 0 : ntasks-1 ;

  if ( ninbuf < 0 || *typesize <= 0 || recvcounts == NULL || displace == NULL ) {
#ifndef MS_SUA
    fprintf(stderr,"FATAL ERROR: collect_on_comm: invalid count (%lld), typesize (%d), or allocation failure\n",
                   ninbuf, *typesize ) ;
#endif
    MPI_Abort(MPI_COMM_WORLD,1) ;
  }
  /* elements per message: at most COLLECT_CHUNK_BYTES, at least one element */
  chunk = COLLECT_CHUNK_BYTES / *typesize ;
  if ( chunk < 1 ) chunk = 1 ;

  /* collect up recvcounts */
  ierr = MPI_Gather( &ninbuf , 1 , MPI_LONG_LONG , recvcounts , 1 , MPI_LONG_LONG , root_task , *comm ) ;
#ifndef MS_SUA
  if ( ierr != 0 ) fprintf(stderr,"%s %d MPI_Gather returns %d\n",__FILE__,__LINE__,ierr ) ;
#endif

  if ( mytask == root_task ) {

    /* Phase 21 quilt64: sum element counts in 64 bits, preserving rank order. */
    for ( p = 0 , noutbuf_loc = 0 ; p < ntasks ; p++ ) {
      if ( recvcounts[p] < 0 || noutbuf_loc > LLONG_MAX - recvcounts[p] ) {
#ifndef MS_SUA
        fprintf(stderr,"FATAL ERROR: collect_on_comm: invalid count or 64-bit total overflow at rank %d\n", p ) ;
#endif
        MPI_Abort(MPI_COMM_WORLD,1) ;
      }
      displace[p] = noutbuf_loc ;
      noutbuf_loc = noutbuf_loc + recvcounts[p] ;
    }

    /* Phase 21 quilt64: compare full element totals against the widened capacity. */
    if ( noutbuf_loc > noutbuf )
    {
#ifndef MS_SUA
      fprintf(stderr,"FATAL ERROR: collect_on_comm: noutbuf_loc (%lld) > noutbuf (%lld)\n",
		      noutbuf_loc , noutbuf ) ;
      fprintf(stderr,"WILL NOT perform the collection operation\n") ;
#endif
      MPI_Abort(MPI_COMM_WORLD,1) ;
    }

    /* Phase 21 quilt64: converting element offsets to bytes must also fit. */
    if ( noutbuf_loc > LLONG_MAX / *typesize ) {
#ifndef MS_SUA
      fprintf(stderr,"FATAL ERROR: collect_on_comm: 64-bit byte offset overflow!!\n") ;
#endif
      MPI_Abort(MPI_COMM_WORLD,1) ;
    }
  }

  dtype = get_datatype_from_typesize( typesize );

  /* Phase 21 quilt64: point-to-point data transfers avoid int displacements.
   * Phase 32 quilt client64: each transfer in chunks of at most chunk elements. */
  if ( mytask == root_task ) {
    for ( p = 0 ; p < ntasks ; p++ ) {
      if ( recvcounts[p] > 0 ) {
        char *dest = (char *) outbuf + displace[p] * (long long) *typesize ;
        if ( p == root_task ) {
          memcpy( dest, inbuf, (size_t) recvcounts[p] * *typesize ) ;
        } else {
          for ( off = 0 ; off < recvcounts[p] ; off += n ) {
            n = recvcounts[p] - off ;
            if ( n > chunk ) n = chunk ;
            ierr = MPI_Recv( dest + off * (long long) *typesize, (int) n, dtype, p, collect_tag, *comm, MPI_STATUS_IGNORE ) ;
#ifndef MS_SUA
            if ( ierr != 0 ) fprintf(stderr,"%s %d MPI_Recv returns %d\n",__FILE__,__LINE__,ierr ) ;
#endif
          }
        }
      }
    }
  } else if ( ninbuf > 0 ) {
    for ( off = 0 ; off < ninbuf ; off += n ) {
      n = ninbuf - off ;
      if ( n > chunk ) n = chunk ;
      ierr = MPI_Send( (char *) inbuf + off * (long long) *typesize, (int) n, dtype, root_task, collect_tag, *comm ) ;
#ifndef MS_SUA
      if ( ierr != 0 ) fprintf(stderr,"%s %d MPI_Send returns %d\n",__FILE__,__LINE__,ierr ) ;
#endif
    }
  }

  free(recvcounts) ;
  free(displace) ;
#endif
  return(0) ;
}

int
dst_on_comm ( int * Fcomm, int * typesize ,
              void * inbuf, int *ninbuf , void * outbuf, int * noutbuf, int sw ) ;

void
DIST_ON_COMM ( int * comm, int * typesize ,
                 void * inbuf, int *ninbuf , void * outbuf, int * noutbuf )
{
  dst_on_comm ( comm, typesize ,
                inbuf, ninbuf , outbuf, noutbuf, 1 ) ;
}

void
DIST_ON_COMM0 ( int * comm, int * typesize ,
                 void * inbuf, int *ninbuf , void * outbuf, int * noutbuf )
{
  dst_on_comm ( comm, typesize ,
                inbuf, ninbuf , outbuf, noutbuf, 0 ) ;
}

int
dst_on_comm ( int * Fcomm, int * typesize ,
              void * inbuf, int *ninbuf , void * outbuf, int * noutbuf, int sw )
{
#if defined(DM_PARALLEL) && ! defined(STUBMPI)
  int mytask, ntasks, p ;
  int *sendcounts ;
  int *displace ;
  int noutbuf_loc ;
  int root_task ;
  MPI_Datatype dtype;
  int ierr = -1;
  MPI_Comm *comm, dummy_comm ;

  comm = &dummy_comm ;
  *comm = MPI_Comm_f2c( *Fcomm ) ;
  MPI_Comm_size ( *comm, &ntasks ) ;
  MPI_Comm_rank ( *comm, &mytask ) ;
  sendcounts = (int *) malloc( ntasks * sizeof(int)) ;
  displace   = (int *) malloc( ntasks * sizeof(int)) ;
  root_task = ( sw == 0 ) ? 0 : ntasks-1 ;

  /* collect up sendcounts */
  MPI_Gather( noutbuf , 1 , MPI_INT , sendcounts , 1 , MPI_INT , root_task , *comm ) ;

  if ( mytask == root_task ) {

    /* figure out displacements */
    for ( p = 1 , displace[0] = 0 , noutbuf_loc = sendcounts[0] ; p < ntasks ; p++ ) {
      displace[p] = displace[p-1]+sendcounts[p-1] ;
      noutbuf_loc = noutbuf_loc + sendcounts[p] ;

      /* check for overflow: displace is the partial sum of sendcounts, which can overflow for large problems. */
      if ( (displace[p] < 0) || (noutbuf_loc < 0) ) {
#ifndef MS_SUA
        fprintf(stderr,"%s %d buffer offset overflow!!\n",__FILE__,__LINE__) ;
        fprintf(stderr," ---> p = %d,\n ---> displace[%d] = %d,\n ---> noutbuf_loc = %d,\n ---> typesize = %d\n",
                p, p, displace[p], noutbuf_loc, *typesize);
#endif
        MPI_Abort(MPI_COMM_WORLD,1) ;
      }
    }
  }

  dtype = get_datatype_from_typesize( typesize );

  MPI_Scatterv( inbuf,     sendcounts,  displace, dtype,
                outbuf,    *noutbuf,              dtype,
                root_task, *comm ) ;

  free(sendcounts) ;
  free(displace) ;
#endif
  return(0) ;
}

#ifndef _WIN32
#ifndef MACOS
#  include <malloc.h>
#  include <sys/resource.h>
#endif

#if 0
  int getrusage(
          int who,
          struct rusage *r_usage);
#endif

#if 0
extern int outy ;
extern int maxstug, nouty, maxouty ;
#endif

#if 0
#include <unistd.h>
#include <sys/times.h>
/*  used internally for chasing memory leaks on ibm  */
rlim_ ()
{
#ifndef MACOS

   struct rusage r_usage ;
   struct mallinfo minf ;
   struct tms  tm ;
   long tick, tock ;

   tick = sysconf( _SC_CLK_TCK ) ;
   times( &tm ) ;
   tock = (tm.tms_utime + tm.tms_stime)*tick ;

   getrusage ( RUSAGE_SELF, &r_usage ) ;
   if ( tock != 0 ) {
#ifndef _WIN32
     fprintf(stderr,"sm %ld d %ld s %ld maxrss %ld %d %d %ld\n",r_usage.ru_ixrss/tock,r_usage.ru_idrss/tock,r_usage.ru_isrss/tock, r_usage.ru_maxrss,tick,tock,r_usage.ru_ixrss) ;
#endif
   }
   minf = mallinfo() ;
#ifndef _WIN32
   fprintf(stderr,"a %ld usm %ld fsm %ld uord %ld ford %ld hblkhd %d\n",minf.arena,minf.usmblks,minf.fsmblks,minf.uordblks,minf.fordblks,minf.hblkhd) ;
#endif
# if 0
   fprintf(stderr," outy %d  nouty %d  maxstug %d maxouty %d \n", outy, nouty, maxstug, maxouty ) ;
# endif
#endif
}
#endif
#endif
