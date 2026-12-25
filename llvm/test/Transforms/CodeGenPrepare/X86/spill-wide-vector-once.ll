; RUN: opt -S -passes='require<profile-summary>,function(codegenprepare)' -mtriple=x86_64-unknown-linux-gnu -mattr=+avx2 < %s | FileCheck %s

declare void @use(i32)

; The vector is stored once, in the preheader, instead of on every iteration.
define void @extract_in_loop(ptr %p, i64 %mask) {
; CHECK-LABEL: @extract_in_loop(
; CHECK:       entry:
; CHECK:         %vec.spill = alloca <64 x i32>, align 32
; CHECK:         %v = load <64 x i32>, ptr %p
; CHECK:         store <64 x i32> %v, ptr %vec.spill
; CHECK:       loop:
; CHECK-NOT:     extractelement
; CHECK:         [[F:%.*]] = freeze i64 %i
; CHECK:         [[IDX:%.*]] = and i64 [[F]], 63
; CHECK:         [[PTR:%.*]] = getelementptr inbounds [4 x i8], ptr %vec.spill, i64 [[IDX]]
; CHECK:         %x = load i32, ptr [[PTR]]
entry:
  %v = load <64 x i32>, ptr %p, align 256
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %next, %loop ]
  %x = extractelement <64 x i32> %v, i64 %i
  call void @use(i32 %x)
  %next = add i64 %i, 1
  %c = icmp ult i64 %next, %mask
  br i1 %c, label %loop, label %exit

exit:
  ret void
}

; An index already known to be in range is not masked again.
define i32 @index_in_range(<64 x i32> %v, i64 noundef %i, i1 %c) {
; CHECK-LABEL: @index_in_range(
; CHECK:       use:
; CHECK-NOT:     freeze
; CHECK:         getelementptr inbounds [4 x i8], ptr %vec.spill, i64 %idx
entry:
  %idx = and i64 %i, 63
  br i1 %c, label %use, label %other

use:
  %x = extractelement <64 x i32> %v, i64 %idx
  ret i32 %x

other:
  ret i32 0
}

; The store is not done on paths that never extract.
define i32 @cold_extract(<64 x i32> %v, i64 %i, i1 %c) {
; CHECK-LABEL: @cold_extract(
; CHECK:       entry:
; CHECK-NOT:     store
; CHECK:       rare:
; CHECK:         store <64 x i32> %v, ptr %vec.spill
; CHECK-NEXT:    freeze
entry:
  br i1 %c, label %rare, label %common

rare:
  %x = extractelement <64 x i32> %v, i64 %i
  ret i32 %x

common:
  ret i32 0
}

; Vectors that fit in a register, single extracts next to the definition, and
; constant indices are left alone.
define i32 @unchanged(<8 x i32> %small, <64 x i32> %wide, i64 %i) {
; CHECK-LABEL: @unchanged(
; CHECK-NOT:     alloca
; CHECK:         ret i32
  %a = extractelement <8 x i32> %small, i64 %i
  %b = extractelement <64 x i32> %wide, i64 %i
  %c = extractelement <64 x i32> %wide, i64 3
  %s = add i32 %a, %b
  %t = add i32 %s, %c
  ret i32 %t
}
