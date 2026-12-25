; RUN: opt -passes=gvn -mtriple=x86_64-unknown-linux-gnu -mattr=+avx2 -S %s | FileCheck %s

; Load PRE must not move a vector wider than a register out of the loop, away
; from an extract whose index changes on every iteration.

define void @variant_index(ptr noalias nofree readonly dereferenceable(256) align 256 %vec, i64 %n) {
; CHECK-LABEL: @variant_index(
; CHECK:       loop:
; CHECK:         [[V:%.*]] = load <64 x i32>, ptr %vec
; CHECK-NEXT:    extractelement <64 x i32> [[V]], i64 %i
entry:
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %i.next, %latch ]
  %v = load <64 x i32>, ptr %vec, align 256
  %e = extractelement <64 x i32> %v, i64 %i
  %rare = icmp eq i32 %e, 0
  br i1 %rare, label %cold, label %latch

cold:
  call void @may_write()
  br label %latch

latch:
  %i.next = add i64 %i, 1
  %c = icmp ult i64 %i.next, %n
  br i1 %c, label %loop, label %exit

exit:
  ret void
}

declare void @may_write()
