; ==========================================
; SEVS - Validation Module
; ==========================================

.386

option casemap:none
INCLUDE Irvine32.inc
INCLUDE constants.inc
INCLUDE structures.inc
INCLUDE prototypes.inc

PUBLIC ValidateAge

.code

ValidateAge PROC USES ebx,
    ageValue:DWORD,
    minimumAge:DWORD

    mov eax, ageValue
    cmp eax, minimumAge

    ; EAX = 1 if eligible, otherwise 0
   setge al
    movzx eax, al

    ret

ValidateAge ENDP

END