; RUN: opt -passes='loop-mssa(licm)' -mtriple=x86_64-unknown-linux-gnu -mattr=+avx2 -S %s | FileCheck %s

; A vector wider than a register stays next to an extract whose index changes
; on every iteration, so that the pair can later become a scalar load.

define void @variant_index(ptr noalias dereferenceable(256) align 256 %vec, ptr %out, i64 %n) {
; CHECK-LABEL: @variant_index(
; CHECK:       loop:
; CHECK:         [[V:%.*]] = load <64 x i32>, ptr %vec
; CHECK-NEXT:    extractelement <64 x i32> [[V]], i64 %i
entry:
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %i.next, %loop ]
  %v = load <64 x i32>, ptr %vec, align 256
  %e = extractelement <64 x i32> %v, i64 %i
  call void @use(i32 %e) memory(none)
  %i.next = add i64 %i, 1
  %c = icmp ult i64 %i.next, %n
  br i1 %c, label %loop, label %exit

exit:
  ret void
}

define void @invariant_index(ptr noalias dereferenceable(256) align 256 %vec, i64 %idx, i64 %n) {
; CHECK-LABEL: @invariant_index(
; CHECK:       entry:
; CHECK:         load <64 x i32>, ptr %vec
; CHECK:       loop:
; CHECK-NOT:     load
entry:
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %i.next, %loop ]
  %v = load <64 x i32>, ptr %vec, align 256
  %e = extractelement <64 x i32> %v, i64 %idx
  call void @use(i32 %e) memory(none)
  %i.next = add i64 %i, 1
  %c = icmp ult i64 %i.next, %n
  br i1 %c, label %loop, label %exit

exit:
  ret void
}

define void @fits_in_register(ptr noalias dereferenceable(32) align 32 %vec, i64 %n) {
; CHECK-LABEL: @fits_in_register(
; CHECK:       entry:
; CHECK:         load <8 x i32>, ptr %vec
; CHECK:       loop:
entry:
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %i.next, %loop ]
  %v = load <8 x i32>, ptr %vec, align 32
  %e = extractelement <8 x i32> %v, i64 %i
  call void @use(i32 %e) memory(none)
  %i.next = add i64 %i, 1
  %c = icmp ult i64 %i.next, %n
  br i1 %c, label %loop, label %exit

exit:
  ret void
}

declare void @use(i32)
