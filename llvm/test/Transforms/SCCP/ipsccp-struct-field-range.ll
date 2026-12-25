; NOTE: A range proven for a field of a returned struct is stated with assumes.
; RUN: opt -passes=ipsccp -S %s | FileCheck %s

define internal { i1, i8 } @defined_field(i8 noundef %a) noinline {
  %idx = and i8 %a, 63
  %c = icmp ne i8 %a, 0
  %r0 = insertvalue { i1, i8 } poison, i1 %c, 0
  %r1 = insertvalue { i1, i8 } %r0, i8 %idx, 1
  ret { i1, i8 } %r1
}

; The field is undef on one path, so nothing may be asserted about it.
define internal { i1, i8 } @maybe_undef_field(i8 noundef %a) noinline {
entry:
  %c = icmp ne i8 %a, 0
  br i1 %c, label %some, label %done

some:
  %m = and i8 %a, 63
  br label %done

done:
  %idx = phi i8 [ %m, %some ], [ undef, %entry ]
  %r0 = insertvalue { i1, i8 } poison, i1 %c, 0
  %r1 = insertvalue { i1, i8 } %r0, i8 %idx, 1
  ret { i1, i8 } %r1
}

define i8 @use_defined(i8 noundef %a) {
; CHECK-LABEL: @use_defined(
; CHECK:         [[I:%.*]] = extractvalue { i1, i8 } {{%.*}}, 1
; CHECK-NEXT:    call void @llvm.assume(i1 true) [ "range"(i8 [[I]], i8 0, i8 64) ]
; CHECK-NEXT:    call void @llvm.assume(i1 true) [ "noundef"(i8 [[I]]) ]
  %r = call { i1, i8 } @defined_field(i8 noundef %a)
  %i = extractvalue { i1, i8 } %r, 1
  ret i8 %i
}

define i8 @use_maybe_undef(i8 noundef %a) {
; CHECK-LABEL: @use_maybe_undef(
; CHECK-NOT:     @llvm.assume
; CHECK:         ret i8
  %r = call { i1, i8 } @maybe_undef_field(i8 noundef %a)
  %i = extractvalue { i1, i8 } %r, 1
  ret i8 %i
}
