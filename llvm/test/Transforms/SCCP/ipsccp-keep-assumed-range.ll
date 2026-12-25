; RUN: opt -passes=ipsccp -S %s | FileCheck %s

; The comparison below folds to true from the body of @next, and a returned
; struct cannot carry a range attribute. The range has to survive as an assume.

declare void @llvm.assume(i1)
declare void @use(i8)
declare i1 @cond()

define internal { i1, i8 } @next(i8 %x) noinline {
  %i = and i8 %x, 63
  %r = insertvalue { i1, i8 } { i1 true, i8 poison }, i8 %i, 1
  ret { i1, i8 } %r
}

define void @direct(i8 %x) {
; CHECK-LABEL: @direct(
; CHECK:         [[I:%.*]] = extractvalue { i1, i8 } {{%.*}}, 1
; CHECK-NEXT:    call void @llvm.assume(i1 true) [ "range"(i8 [[I]], i8 0, i8 64), "noundef"(i8 [[I]]) ]
  %r = call { i1, i8 } @next(i8 %x)
  %i = extractvalue { i1, i8 } %r, 1
  %c = icmp ule i8 %i, 63
  call void @llvm.assume(i1 %c)
  call void @use(i8 %i)
  ret void
}

; The shape left behind by an inlined assert_unchecked: the condition travels
; through casts and a phi whose other edge is dead.
define void @through_phi(i8 %x) {
; CHECK-LABEL: @through_phi(
; CHECK:         call void @llvm.assume(i1 true) [ "range"(i8 {{%.*}}, i8 0, i8 64), "noundef"
  %r = call { i1, i8 } @next(i8 %x)
  %i = extractvalue { i1, i8 } %r, 1
  br i1 true, label %checked, label %unchecked

unchecked:
  br label %join

checked:
  %c = icmp ule i8 %i, 63
  %z = zext i1 %c to i8
  br label %join

join:
  %p = phi i8 [ %z, %checked ], [ 0, %unchecked ]
  %t = trunc nuw i8 %p to i1
  call void @llvm.assume(i1 %t)
  call void @use(i8 %i)
  ret void
}

; The assume is not reached on every path from the comparison, so nothing shows
; that the value is not poison.
define void @conditional_assume(i8 %x) {
; CHECK-LABEL: @conditional_assume(
; CHECK-NOT:     "range"
  %r = call { i1, i8 } @next(i8 %x)
  %i = extractvalue { i1, i8 } %r, 1
  %c = icmp ule i8 %i, 63
  %b = call i1 @cond()
  br i1 %b, label %yes, label %no

yes:
  call void @llvm.assume(i1 %c)
  br label %no

no:
  ret void
}

; Control may never come back from the call.
define void @call_between(i8 %x) {
; CHECK-LABEL: @call_between(
; CHECK-NOT:     "range"
  %r = call { i1, i8 } @next(i8 %x)
  %i = extractvalue { i1, i8 } %r, 1
  %c = icmp ule i8 %i, 63
  call void @use(i8 0)
  call void @llvm.assume(i1 %c)
  ret void
}

; freeze stops poison, so the assume says nothing about %i being poison.
define void @frozen(i8 %x) {
; CHECK-LABEL: @frozen(
; CHECK-NOT:     "range"
  %r = call { i1, i8 } @next(i8 %x)
  %i = extractvalue { i1, i8 } %r, 1
  %c = icmp ule i8 %i, 63
  %f = freeze i1 %c
  call void @llvm.assume(i1 %f)
  ret void
}

; A comparison that only feeds a branch adds no assumption.
define void @no_assume(i8 %x) {
; CHECK-LABEL: @no_assume(
; CHECK-NOT:     llvm.assume
  %r = call { i1, i8 } @next(i8 %x)
  %i = extractvalue { i1, i8 } %r, 1
  %c = icmp ule i8 %i, 63
  br i1 %c, label %yes, label %no

yes:
  call void @use(i8 %i)
  br label %no

no:
  ret void
}
