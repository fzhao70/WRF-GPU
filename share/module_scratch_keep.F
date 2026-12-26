!WRF:MEDIATION_LAYER:UTIL
! PHASE 62 S1E: one parked copy per "resize on bounds change" scratch array. When a site finds its module array allocated
! with another tile's bounds (another domain in a nested run), scratch_keep_swap parks that array in the site's keep slot
! and takes back the parked one. If the parked one does not have the requested bounds either (or there is none), it is
! released exactly as the site did before (exit data delete, DEALLOCATE) and the site allocates as before.
! With two domains nothing is allocated or freed after the first parent step; single-domain runs never call it.
MODULE module_scratch_keep
   IMPLICIT NONE
   PRIVATE
   PUBLIC :: scratch_keep_swap
   PUBLIC :: scratch_keep_fit
   INTERFACE scratch_keep_swap
      MODULE PROCEDURE scratch_keep_swap_r2, scratch_keep_swap_r3, scratch_keep_swap_r4, scratch_keep_swap_i3
      MODULE PROCEDURE scratch_keep_swap_l2
   END INTERFACE
   INTERFACE scratch_keep_fit
      MODULE PROCEDURE scratch_keep_fit_r2, scratch_keep_fit_r3, scratch_keep_fit_r4, scratch_keep_fit_l2
   END INTERFACE
CONTAINS
   SUBROUTINE scratch_keep_swap_r2(a, keep, lb, ub, entered)
      REAL, ALLOCATABLE, DIMENSION(:,:), INTENT(INOUT) :: a, keep
      INTEGER, DIMENSION(2), INTENT(IN) :: lb, ub
      LOGICAL, OPTIONAL, INTENT(IN) :: entered
      REAL, ALLOCATABLE, DIMENSION(:,:) :: t
      LOGICAL :: ent
      ent = .TRUE.
      IF (PRESENT(entered)) ent = entered
      CALL MOVE_ALLOC(a, t)
      CALL MOVE_ALLOC(keep, a)
      CALL MOVE_ALLOC(t, keep)
      IF (ALLOCATED(a)) THEN
         IF (ANY(LBOUND(a) /= lb) .OR. ANY(UBOUND(a) /= ub)) THEN
            !$acc exit data delete(a) if(ent)
            DEALLOCATE(a)
         END IF
      END IF
   END SUBROUTINE scratch_keep_swap_r2
   SUBROUTINE scratch_keep_swap_r3(a, keep, lb, ub, entered)
      REAL, ALLOCATABLE, DIMENSION(:,:,:), INTENT(INOUT) :: a, keep
      INTEGER, DIMENSION(3), INTENT(IN) :: lb, ub
      LOGICAL, OPTIONAL, INTENT(IN) :: entered
      REAL, ALLOCATABLE, DIMENSION(:,:,:) :: t
      LOGICAL :: ent
      ent = .TRUE.
      IF (PRESENT(entered)) ent = entered
      CALL MOVE_ALLOC(a, t)
      CALL MOVE_ALLOC(keep, a)
      CALL MOVE_ALLOC(t, keep)
      IF (ALLOCATED(a)) THEN
         IF (ANY(LBOUND(a) /= lb) .OR. ANY(UBOUND(a) /= ub)) THEN
            !$acc exit data delete(a) if(ent)
            DEALLOCATE(a)
         END IF
      END IF
   END SUBROUTINE scratch_keep_swap_r3
   SUBROUTINE scratch_keep_swap_r4(a, keep, lb, ub, entered)
      REAL, ALLOCATABLE, DIMENSION(:,:,:,:), INTENT(INOUT) :: a, keep
      INTEGER, DIMENSION(4), INTENT(IN) :: lb, ub
      LOGICAL, OPTIONAL, INTENT(IN) :: entered
      REAL, ALLOCATABLE, DIMENSION(:,:,:,:) :: t
      LOGICAL :: ent
      ent = .TRUE.
      IF (PRESENT(entered)) ent = entered
      CALL MOVE_ALLOC(a, t)
      CALL MOVE_ALLOC(keep, a)
      CALL MOVE_ALLOC(t, keep)
      IF (ALLOCATED(a)) THEN
         IF (ANY(LBOUND(a) /= lb) .OR. ANY(UBOUND(a) /= ub)) THEN
            !$acc exit data delete(a) if(ent)
            DEALLOCATE(a)
         END IF
      END IF
   END SUBROUTINE scratch_keep_swap_r4
   SUBROUTINE scratch_keep_swap_i3(a, keep, lb, ub, entered)
      INTEGER, ALLOCATABLE, DIMENSION(:,:,:), INTENT(INOUT) :: a, keep
      INTEGER, DIMENSION(3), INTENT(IN) :: lb, ub
      LOGICAL, OPTIONAL, INTENT(IN) :: entered
      INTEGER, ALLOCATABLE, DIMENSION(:,:,:) :: t
      LOGICAL :: ent
      ent = .TRUE.
      IF (PRESENT(entered)) ent = entered
      CALL MOVE_ALLOC(a, t)
      CALL MOVE_ALLOC(keep, a)
      CALL MOVE_ALLOC(t, keep)
      IF (ALLOCATED(a)) THEN
         IF (ANY(LBOUND(a) /= lb) .OR. ANY(UBOUND(a) /= ub)) THEN
            !$acc exit data delete(a) if(ent)
            DEALLOCATE(a)
         END IF
      END IF
   END SUBROUTINE scratch_keep_swap_i3
   SUBROUTINE scratch_keep_swap_l2(a, keep, lb, ub, entered)
      LOGICAL, ALLOCATABLE, DIMENSION(:,:), INTENT(INOUT) :: a, keep
      INTEGER, DIMENSION(2), INTENT(IN) :: lb, ub
      LOGICAL, OPTIONAL, INTENT(IN) :: entered
      LOGICAL, ALLOCATABLE, DIMENSION(:,:) :: t
      LOGICAL :: ent
      ent = .TRUE.
      IF (PRESENT(entered)) ent = entered
      CALL MOVE_ALLOC(a, t)
      CALL MOVE_ALLOC(keep, a)
      CALL MOVE_ALLOC(t, keep)
      IF (ALLOCATED(a)) THEN
         IF (ANY(LBOUND(a) /= lb) .OR. ANY(UBOUND(a) /= ub)) THEN
            !$acc exit data delete(a) if(ent)
            DEALLOCATE(a)
         END IF
      END IF
   END SUBROUTINE scratch_keep_swap_l2
! PHASE 62 S1E opt2: ensure a is allocated with lb:ub; a domain switch parks the other domain's copy
! PHASE 62 S1E opt2: (no data copy); used for solve_em's per-call arrays, which have
! PHASE 62 S1E opt2: no device mapping (managed memory).
   SUBROUTINE scratch_keep_fit_r2(a, keep, lb, ub)
      REAL, ALLOCATABLE, DIMENSION(:,:), INTENT(INOUT) :: a, keep
      INTEGER, DIMENSION(2), INTENT(IN) :: lb, ub
      IF (ALLOCATED(a)) THEN
         IF (ANY(LBOUND(a) /= lb) .OR. ANY(UBOUND(a) /= ub)) CALL scratch_keep_swap(a, keep, lb, ub, .FALSE.)
      END IF
      IF (.NOT. ALLOCATED(a)) ALLOCATE(a(lb(1):ub(1), lb(2):ub(2)))
   END SUBROUTINE scratch_keep_fit_r2
   SUBROUTINE scratch_keep_fit_r3(a, keep, lb, ub)
      REAL, ALLOCATABLE, DIMENSION(:,:,:), INTENT(INOUT) :: a, keep
      INTEGER, DIMENSION(3), INTENT(IN) :: lb, ub
      IF (ALLOCATED(a)) THEN
         IF (ANY(LBOUND(a) /= lb) .OR. ANY(UBOUND(a) /= ub)) CALL scratch_keep_swap(a, keep, lb, ub, .FALSE.)
      END IF
      IF (.NOT. ALLOCATED(a)) ALLOCATE(a(lb(1):ub(1), lb(2):ub(2), lb(3):ub(3)))
   END SUBROUTINE scratch_keep_fit_r3
   SUBROUTINE scratch_keep_fit_r4(a, keep, lb, ub)
      REAL, ALLOCATABLE, DIMENSION(:,:,:,:), INTENT(INOUT) :: a, keep
      INTEGER, DIMENSION(4), INTENT(IN) :: lb, ub
      IF (ALLOCATED(a)) THEN
         IF (ANY(LBOUND(a) /= lb) .OR. ANY(UBOUND(a) /= ub)) CALL scratch_keep_swap(a, keep, lb, ub, .FALSE.)
      END IF
      IF (.NOT. ALLOCATED(a)) ALLOCATE(a(lb(1):ub(1), lb(2):ub(2), lb(3):ub(3), lb(4):ub(4)))
   END SUBROUTINE scratch_keep_fit_r4
   SUBROUTINE scratch_keep_fit_l2(a, keep, lb, ub)
      LOGICAL, ALLOCATABLE, DIMENSION(:,:), INTENT(INOUT) :: a, keep
      INTEGER, DIMENSION(2), INTENT(IN) :: lb, ub
      IF (ALLOCATED(a)) THEN
         IF (ANY(LBOUND(a) /= lb) .OR. ANY(UBOUND(a) /= ub)) CALL scratch_keep_swap(a, keep, lb, ub, .FALSE.)
      END IF
      IF (.NOT. ALLOCATED(a)) ALLOCATE(a(lb(1):ub(1), lb(2):ub(2)))
   END SUBROUTINE scratch_keep_fit_l2
END MODULE module_scratch_keep
