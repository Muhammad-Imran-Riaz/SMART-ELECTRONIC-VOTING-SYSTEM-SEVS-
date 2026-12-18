; =====================================================
; SEVS - Voter Registration Module
; MASM32 + Irvine32
; =====================================================

.386
option casemap:none

INCLUDE Irvine32.inc
INCLUDE constants.inc
INCLUDE structures.inc
INCLUDE prototypes.inc

PUBLIC RegisterVoter
PUBLIC voterRecords
PUBLIC voterCount

.data

; Voter database in memory

voterRecords BYTE (SIZEOF Voter * MAX_VOTERS) DUP(0)
voterCount DWORD 0

; Temporary input buffers

nameBuffer BYTE NAME_SIZE DUP(0)
cnicBuffer BYTE CNIC_SIZE DUP(0)

ageValue DWORD 0
inputLength DWORD 0

registrationTitle BYTE 13,10,
"===== VOTER REGISTRATION =====",13,10,0

namePrompt BYTE "Enter full name: ",0
agePrompt BYTE "Enter age: ",0
cnicPrompt BYTE "Enter 13-digit CNIC: ",0

ageError BYTE "Registration rejected: Minimum age is 18.",13,10,0
nameError BYTE "Name cannot be empty.",13,10,0
cnicError BYTE "CNIC must contain exactly 13 digits.",13,10,0
duplicateError BYTE "This CNIC is already registered.",13,10,0
capacityError BYTE "Maximum voter capacity reached.",13,10,0

.code

RegisterVoter PROC USES ebx ecx edx esi edi

    ; Check database capacity

    mov eax, voterCount
    cmp eax, MAX_VOTERS
    jae CapacityFull

    mov edx, OFFSET registrationTitle
    call WriteString
; --------------------------------
; Clear name buffer
; --------------------------------

mov edi, OFFSET nameBuffer
mov ecx, NAME_SIZE
xor eax, eax
cld
rep stosb

; --------------------------------
; Read voter name
; --------------------------------

mov edx, OFFSET namePrompt
call WriteString

mov edx, OFFSET nameBuffer
mov ecx, NAME_SIZE - 1
call ReadString

    cmp eax, 0
    je InvalidName

    ; --------------------------------
    ; Read voter age
    ; --------------------------------

    mov edx, OFFSET agePrompt
    call WriteString

    call ReadInt
    mov ageValue, eax

    INVOKE ValidateAge, ageValue, MIN_VOTER_AGE

    cmp eax, 1
    jne InvalidAge

   ; --------------------------------
; Clear CNIC buffer
; --------------------------------

mov edi, OFFSET cnicBuffer
mov ecx, CNIC_SIZE
xor eax, eax
cld
rep stosb

; --------------------------------
; Read CNIC
; --------------------------------

mov edx, OFFSET cnicPrompt
call WriteString

mov edx, OFFSET cnicBuffer
mov ecx, CNIC_SIZE - 1
call ReadString

mov inputLength, eax

    mov inputLength, eax

    ; Must be exactly 13 digits

    cmp eax, 13
    jne InvalidCNIC

    ; --------------------------------
    ; Check that all characters are digits
    ; --------------------------------

    mov esi, OFFSET cnicBuffer
    mov ecx, 13

CheckDigits:

    mov al, [esi]

    cmp al, '0'
    jb InvalidCNIC

    cmp al, '9'
    ja InvalidCNIC

    inc esi
    loop CheckDigits

    ; --------------------------------
    ; Check duplicate CNIC
    ; --------------------------------

    mov ebx, 0

CheckDuplicate:

    cmp ebx, voterCount
    jae SaveVoter

    mov eax, ebx
    imul eax, SIZEOF Voter

    lea esi, [voterRecords + eax]
    lea esi, [esi + Voter.cnic]

    mov edi, OFFSET cnicBuffer
    mov ecx, 13

    cld
    repe cmpsb

    je DuplicateCNIC

    inc ebx
    jmp CheckDuplicate

    ; --------------------------------
    ; Save new voter
    ; --------------------------------

SaveVoter:

    mov eax, voterCount
    imul eax, SIZEOF Voter

    lea edi, [voterRecords + eax]

    ; Generate ID

    mov eax, voterCount
    inc eax

    mov [edi + Voter.voterID], eax

    ; Save age

    mov eax, ageValue
    mov [edi + Voter.age], eax

    ; Voting status = not voted

    mov DWORD PTR [edi + Voter.hasVoted], 0

    mov DWORD PTR [edi + Voter.firstChoice], 0
    mov DWORD PTR [edi + Voter.secondChoice], 0

    ; Copy voter name

    lea esi, nameBuffer
    lea edi, [edi + Voter.voterName]

    mov ecx, NAME_SIZE
    rep movsb

    ; Copy CNIC

    mov eax, voterCount
    imul eax, SIZEOF Voter

    lea edi, [voterRecords + eax]
    lea edi, [edi + Voter.cnic]

    mov esi, OFFSET cnicBuffer
    mov ecx, CNIC_SIZE
    rep movsb

    ; Increase voter count

    inc voterCount

    mov eax, 1
    ret


; =====================================
; Error handling
; =====================================

InvalidName:

    mov edx, OFFSET nameError
    call WriteString

    xor eax, eax
    ret


InvalidAge:

    mov edx, OFFSET ageError
    call WriteString

    xor eax, eax
    ret


InvalidCNIC:

    mov edx, OFFSET cnicError
    call WriteString

    xor eax, eax
    ret


DuplicateCNIC:

    mov edx, OFFSET duplicateError
    call WriteString

    xor eax, eax
    ret


CapacityFull:

    mov edx, OFFSET capacityError
    call WriteString

    xor eax, eax
    ret


RegisterVoter ENDP

END
