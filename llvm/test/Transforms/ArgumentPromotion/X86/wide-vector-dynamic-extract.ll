; RUN: opt -passes=argpromotion -mtriple=x86_64-unknown-linux-gnu -mattr=+avx2 -S %s | FileCheck %s

; Promoting %vec would move the load into the caller, away from the extract that
; picks one element of it, so the whole vector would have to be kept around.

define internal i32 @dynamic_index(ptr noalias dereferenceable(256) align 256 %vec, i64 %idx) {
; CHECK-LABEL: define internal i32 @dynamic_index(
; CHECK-SAME:    ptr
; CHECK:         load <64 x i32>
  %v = load <64 x i32>, ptr %vec, align 256
  %e = extractelement <64 x i32> %v, i64 %idx
  ret i32 %e
}

define internal i32 @constant_index(ptr noalias dereferenceable(256) align 256 %vec) {
; CHECK-LABEL: define internal i32 @constant_index(
; CHECK-SAME:    <64 x i32>
  %v = load <64 x i32>, ptr %vec, align 256
  %e = extractelement <64 x i32> %v, i64 3
  ret i32 %e
}

define i32 @caller(ptr %p, i64 %idx) #0 {
  %a = call i32 @dynamic_index(ptr %p, i64 %idx)
  %b = call i32 @constant_index(ptr %p)
  %r = add i32 %a, %b
  ret i32 %r
}

attributes #0 = { "min-legal-vector-width"="0" }
