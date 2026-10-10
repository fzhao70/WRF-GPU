/* Phase 32 unit test of the 64-bit quilt paths (frame/collect_on_comm.c, frame/pack_utils.c), linked against the
 * track objects. 2 MPI ranks; rank 1 is the collection root (sw = 1, root = ntasks-1), as for the I/O server.
 *  T1 INT_PACK_DATA: pack NBIG bytes (> 2^31) at a cursor beyond 2^31.
 *  T2 COLLECT_ON_COMM8: rank 0 sends NBIG bytes to rank 1 (chunked), rank 1 adds its own 16 bytes; check every byte.
 *  T3 ADD/STORE/RETRIEVE_PIECES_OF_FIELD_C8: one field of NBIG bytes stored in 3 pieces, retrieved whole.
 * Usage: mpiexec -n 2 ./test_quilt64 [GiB]   (default 2.5 GiB) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <mpi.h>

void collect_on_comm8_ ( int *comm, int *typesize, void *inbuf, long long *ninbuf, void *outbuf, long long *noutbuf ) ;
void int_pack_data_ ( unsigned char *buf, long long *ninbytes, unsigned char *obuf, long long *cursor ) ;
int init_store_piece_of_field_ ( void ) ;
int init_retrieve_pieces_of_field_ ( void ) ;
int add_to_bufsize_for_field_c8_ ( int varname[], long long *chunksize ) ;
int store_piece_of_field_c8_ ( char *buf, int varname[], long long *chunksize, int *retval ) ;
int retrieve_pieces_of_field_c8_ ( char *buf, int varname[], long long *insize, long long *outsize, int *retval ) ;

static unsigned char pat ( long long i ) { return (unsigned char) ( (i * 2654435761LL) >> 13 ) ; }

int main ( int argc, char **argv )
{
  int rank, ntasks, fcomm, one = 1, fail = 0 ;
  double gib = ( argc > 1 ) ? atof( argv[1] ) : 2.5 ;
  long long NBIG = (long long) ( gib * 1073741824.0 ), i ;
  MPI_Init( &argc, &argv ) ;
  MPI_Comm_rank( MPI_COMM_WORLD, &rank ) ; MPI_Comm_size( MPI_COMM_WORLD, &ntasks ) ;
  fcomm = MPI_Comm_c2f( MPI_COMM_WORLD ) ;
  if ( rank == 0 ) printf( "NBIG = %lld bytes (2^31 = %lld)\n", NBIG, 1LL << 31 ) ;

  /* T1: pack into a buffer at cursor 2^31+1 (1-based), NBIG-2^31 bytes */
  if ( rank == 0 ) {
    long long pre = ( 1LL << 31 ), n = NBIG - pre, cur = pre + 1 ;
    unsigned char *src = malloc( n ), *dst = malloc( NBIG ) ;
    for ( i = 0 ; i < n ; i++ ) src[i] = pat( i ) ;
    int_pack_data_( src, &n, dst, &cur ) ;
    long long bad = 0 ;
    for ( i = 0 ; i < n ; i++ ) if ( dst[pre + i] != pat( i ) ) bad++ ;
    printf( "T1 int_pack_data: cursor %lld (expect %lld), bad bytes %lld -> %s\n", cur, NBIG + 1, bad,
            ( cur == NBIG + 1 && bad == 0 ) ? "PASS" : "FAIL" ) ;
    fail |= !( cur == NBIG + 1 && bad == 0 ) ;
    free( src ) ; free( dst ) ;
  }

  /* T2: chunked 64-bit collection */
  {
    long long nin = ( rank == 0 ) ? NBIG : 16, cap = ( rank == ntasks - 1 ) ? NBIG + 16 : 0 ;
    unsigned char *in = malloc( nin ), *out = ( rank == ntasks - 1 ) ? malloc( cap ) : NULL ;
    for ( i = 0 ; i < nin ; i++ ) in[i] = ( rank == 0 ) ? pat( i ) : (unsigned char) ( 200 + i ) ;
    double t0 = MPI_Wtime() ;
    collect_on_comm8_( &fcomm, &one, in, &nin, out, &cap ) ;
    double t1 = MPI_Wtime() ;
    if ( rank == ntasks - 1 ) {
      long long bad = 0 ;
      for ( i = 0 ; i < NBIG ; i++ ) if ( out[i] != pat( i ) ) bad++ ;
      for ( i = 0 ; i < 16 ; i++ ) if ( out[NBIG + i] != (unsigned char) ( 200 + i ) ) bad++ ;
      printf( "T2 collect_on_comm8: %lld + 16 bytes in %.2f s, bad bytes %lld -> %s\n", NBIG, t1 - t0, bad, bad == 0 ? "PASS" : "FAIL" ) ;
      fail |= ( bad != 0 ) ;
      free( out ) ;
    }
    free( in ) ;
  }

  /* T3: one field of NBIG bytes in the per-field store */
  if ( rank == 0 ) {
    int vname[8] = { 3, 'U', 'U', 'U' }, rv = 0 ;
    long long p1 = NBIG / 3, p2 = NBIG / 3, p3 = NBIG - p1 - p2, outsz = 0, cap = NBIG ;
    unsigned char *src = malloc( NBIG ), *dst = malloc( NBIG ) ;
    for ( i = 0 ; i < NBIG ; i++ ) src[i] = pat( i ) ;
    init_store_piece_of_field_() ;
    add_to_bufsize_for_field_c8_( vname, &p1 ) ; add_to_bufsize_for_field_c8_( vname, &p2 ) ; add_to_bufsize_for_field_c8_( vname, &p3 ) ;
    store_piece_of_field_c8_( (char *) src, vname, &p1, &rv ) ; fail |= rv ;
    store_piece_of_field_c8_( (char *) src + p1, vname, &p2, &rv ) ; fail |= rv ;
    store_piece_of_field_c8_( (char *) src + p1 + p2, vname, &p3, &rv ) ; fail |= rv ;
    init_retrieve_pieces_of_field_() ;
    retrieve_pieces_of_field_c8_( (char *) dst, vname, &cap, &outsz, &rv ) ;
    long long bad = ( outsz == NBIG ) ? 0 : 1 ;
    for ( i = 0 ; i < outsz ; i++ ) if ( dst[i] != pat( i ) ) bad++ ;
    printf( "T3 store/retrieve c8: retrieved %lld of %lld bytes, rv %d, bad %lld -> %s\n", outsz, NBIG, rv, bad,
            ( bad == 0 && rv == 0 ) ? "PASS" : "FAIL" ) ;
    fail |= !( bad == 0 && rv == 0 ) ;
    free( src ) ; free( dst ) ;
  }

  int anyfail = 0 ;
  MPI_Allreduce( &fail, &anyfail, 1, MPI_INT, MPI_MAX, MPI_COMM_WORLD ) ;
  if ( rank == 0 ) printf( "UNIT TEST %s\n", anyfail ? "FAIL" : "PASS" ) ;
  MPI_Finalize() ;
  return anyfail ;
}
