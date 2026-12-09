// RUN: %COMPILE_IR %s | %CHECK_IR %s

// The compiler provides EXCEPTION, so its debug info points to no line of the user's file

PROGRAM prog
VAR
    ex : EXCEPTION;
END_VAR
    ex.nCode := 1;
END_PROGRAM

// CHECK: !DICompositeType(tag: DW_TAG_structure_type, name: "EXCEPTION", scope: !{{[0-9]+}}, file: !{{[0-9]+}}, size: {{[0-9]+}}, align: {{[0-9]+}}, flags: DIFlagPublic, elements: ![[MEMBERS:[0-9]+]], identifier: "EXCEPTION")
// CHECK: ![[MEMBERS]] = !{![[CODE:[0-9]+]], ![[MESSAGE:[0-9]+]], ![[POU:[0-9]+]], ![[LINE:[0-9]+]]}
// CHECK: ![[CODE]] = !DIDerivedType(tag: DW_TAG_member, name: "nCode", scope: !{{[0-9]+}}, file: !{{[0-9]+}}, baseType:
// CHECK: ![[MESSAGE]] = !DIDerivedType(tag: DW_TAG_member, name: "sMessage", scope: !{{[0-9]+}}, file: !{{[0-9]+}}, baseType:
// CHECK: ![[POU]] = !DIDerivedType(tag: DW_TAG_member, name: "sPouName", scope: !{{[0-9]+}}, file: !{{[0-9]+}}, baseType:
// CHECK: ![[LINE]] = !DIDerivedType(tag: DW_TAG_member, name: "nLine", scope: !{{[0-9]+}}, file: !{{[0-9]+}}, baseType:
