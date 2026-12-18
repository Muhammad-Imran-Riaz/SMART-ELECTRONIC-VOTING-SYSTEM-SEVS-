
; =====================================================
; SEVS - Voter Authentication Module
; MASM32 + Irvine32
; =====================================================

.386
option casemap:none

INCLUDE Irvine32.inc
INCLUDE constants.inc
INCLUDE structures.inc
INCLUDE prototypes.inc

EXTERN voterRecords:BYTE
EXTERN voterCount:DWORD

PUBLIC AuthenticateVoter
PUBLIC authenticatedVoterIndex
PUBLIC isAuthenticated
PUBLIC AuthenticateAdmin
PUBLIC isAdminAuthenticated

.data
isAdminAuthenticated DWORD 0

enteredAdminUsername BYTE 40 DUP(0)
enteredAdminPassword BYTE 40 DUP(0)

authenticatedVoterIndex DWORD 0FFFFFFFFh
isAuthenticated DWORD 0

enteredVoterID DWORD 0
enteredCNIC BYTE CNIC_SIZE DUP(0)

authTitle BYTE 13,10,
"===== VOTER AUTHENTICATION =====",13,10,0

idPrompt BYTE "Enter Voter ID: ",0
cnicPrompt BYTE "Enter registered 13-digit CNIC: ",0

successMsg BYTE 13,10,
"Authentication successful! Access granted.",13,10,0

invalidIDMsg BYTE "Invalid Voter ID.",13,10,0
invalidCNICMsg BYTE "Incorrect CNIC.",13,10,0
alreadyVotedMsg BYTE "This voter has already voted.",13,10,0
notFoundMsg BYTE "Voter record not found.",13,10,0






adminFileName BYTE "admin.txt",0
adminFileBuffer BYTE 256 DUP(0)

storedAdminUsername BYTE 40 DUP(0)
storedAdminPassword BYTE 40 DUP(0)

adminTitle BYTE 13,10,"===== ADMIN AUTHENTICATION =====",13,10,0
adminUsernamePrompt BYTE "Enter Admin Username: ",0
adminPasswordPrompt BYTE "Enter Admin Password: ",0
adminSuccessMsg BYTE 13,10,"Admin authentication successful!",13,10,0
adminFailedMsg BYTE 13,10,"Invalid admin credentials or admin.txt unavailable.",13,10,0

.code

AuthenticateVoter PROC USES ebx ecx edx esi edi

    ; Reset authentication state

    mov isAuthenticated, 0
    mov authenticatedVoterIndex, 0FFFFFFFFh

    mov edx, OFFSET authTitle
    call WriteString

    ; Enter voter ID

    mov edx, OFFSET idPrompt
    call WriteString

    call ReadInt
    mov enteredVoterID, eax

    ; Search voter records

    mov ebx, 0

SearchVoter:

    cmp ebx, voterCount
    jae VoterNotFound

    mov eax, ebx
    imul eax, SIZEOF Voter

    lea esi, [voterRecords + eax]

    mov eax, [esi + Voter.voterID]

    cmp eax, enteredVoterID
    je VoterFound

    inc ebx
    jmp SearchVoter


VoterFound:

    ; Check if already voted

    cmp DWORD PTR [esi + Voter.hasVoted], 0
    jne AlreadyVoted

    ; Clear CNIC buffer

    mov edi, OFFSET enteredCNIC
    mov ecx, CNIC_SIZE
    xor eax, eax
    cld
    rep stosb

    ; Read CNIC

    mov edx, OFFSET cnicPrompt
    call WriteString

    mov edx, OFFSET enteredCNIC
    mov ecx, CNIC_SIZE - 1
    call ReadString

    ; Check CNIC length

    cmp eax, 13
    jne IncorrectCNIC

    ; Compare entered CNIC with stored CNIC

; Recalculate voter record address

mov eax, ebx
imul eax, SIZEOF Voter

lea esi, [voterRecords + eax]
add esi, Voter.cnic

mov edi, OFFSET enteredCNIC

mov ecx, 13
cld
repe cmpsb

jne IncorrectCNIC

    ; Authentication successful

    mov authenticatedVoterIndex, ebx
    mov isAuthenticated, 1

    mov edx, OFFSET successMsg
    call WriteString

    mov eax, 1
    ret


VoterNotFound:

    mov edx, OFFSET notFoundMsg
    call WriteString

    xor eax, eax
    ret


AlreadyVoted:

    mov edx, OFFSET alreadyVotedMsg
    call WriteString

    xor eax, eax
    ret


IncorrectCNIC:

    mov edx, OFFSET invalidCNICMsg
    call WriteString

    xor eax, eax
    ret

AuthenticateVoter ENDP

AuthenticateAdmin PROC USES ebx ecx edx esi edi

    LOCAL hFile:DWORD
    LOCAL bytesRead:DWORD
    LOCAL usernameLength:DWORD
    LOCAL passwordLength:DWORD

    mov isAdminAuthenticated, 0

    mov edx, OFFSET adminTitle
    call WriteString

    ; Open admin.txt
    INVOKE CreateFileA,
        ADDR adminFileName,
        80000000h,          ; GENERIC_READ
        1,                  ; FILE_SHARE_READ
        0,
        3,                  ; OPEN_EXISTING
        80h,                ; FILE_ATTRIBUTE_NORMAL
        0

    mov hFile, eax

    cmp eax, -1
    je AdminAuthFailed

    ; Read admin file
    INVOKE ReadFile,
        hFile,
        ADDR adminFileBuffer,
        255,
        ADDR bytesRead,
        0

    push eax

    INVOKE CloseHandle, hFile

    pop eax
    test eax, eax
    jz AdminAuthFailed

    cmp bytesRead, 0
    je AdminAuthFailed

    mov eax, bytesRead
    mov BYTE PTR [adminFileBuffer + eax], 0

    ; Expected file format: username|password
    ; Find separator
    mov esi, OFFSET adminFileBuffer

FindAdminSeparator:
    cmp BYTE PTR [esi], 0
    je AdminAuthFailed

    cmp BYTE PTR [esi], '|'
    je AdminSeparatorFound

    inc esi
    jmp FindAdminSeparator

AdminSeparatorFound:

    ; Copy username
    mov edi, OFFSET storedAdminUsername
    mov ecx, 39

CopyAdminUsername:
    cmp esi, OFFSET adminFileBuffer
    je AdminAuthFailed

    ; Find beginning of username
    ; ESI currently points at separator.
    ; Copy from file start instead.
    jmp ParseAdminFields

ParseAdminFields:

    mov esi, OFFSET adminFileBuffer
    mov edi, OFFSET storedAdminUsername
    xor ecx, ecx

CopyUsernameLoop:
    mov al, [esi]

    cmp al, '|'
    je UsernameFinished

    cmp al, 0
    je AdminAuthFailed

    cmp ecx, 39
    jae AdminAuthFailed

    mov [edi], al
    inc esi
    inc edi
    inc ecx
    jmp CopyUsernameLoop

UsernameFinished:
    mov BYTE PTR [edi], 0
    mov usernameLength, ecx

    ; Move to password
    inc esi

    mov edi, OFFSET storedAdminPassword
    xor ecx, ecx

CopyPasswordLoop:
    mov al, [esi]

    cmp al, 0
    je PasswordFinished

    cmp al, 13
    je PasswordFinished

    cmp al, 10
    je PasswordFinished

    cmp ecx, 39
    jae AdminAuthFailed

    mov [edi], al
    inc esi
    inc edi
    inc ecx
    jmp CopyPasswordLoop

PasswordFinished:
    mov BYTE PTR [edi], 0
    mov passwordLength, ecx

    cmp usernameLength, 0
    je AdminAuthFailed

    cmp passwordLength, 0
    je AdminAuthFailed

    ; Get username
    mov edx, OFFSET adminUsernamePrompt
    call WriteString

    mov edx, OFFSET enteredAdminUsername
    mov ecx, 39
    call ReadString

    ; Compare username
   mov esi, OFFSET enteredAdminUsername
mov edi, OFFSET storedAdminUsername
call CompareAdminStrings

cmp eax, 1
jne AdminAuthFailed

    ; Get password
    mov edx, OFFSET adminPasswordPrompt
    call WriteString

    mov edx, OFFSET enteredAdminPassword
    mov ecx, 39
    call ReadString

    ; Compare password
    mov esi, OFFSET enteredAdminPassword
mov edi, OFFSET storedAdminPassword
call CompareAdminStrings

cmp eax, 1
jne AdminAuthFailed

    ; Success
    mov isAdminAuthenticated, 1

    mov edx, OFFSET adminSuccessMsg
    call WriteString

    mov eax, 1
    ret

AdminAuthFailed:

    mov isAdminAuthenticated, 0

    mov edx, OFFSET adminFailedMsg
    call WriteString

    xor eax, eax
    ret

AuthenticateAdmin ENDP

; =====================================================
; COMPARE TWO NULL-TERMINATED STRINGS
; Input: ESI = First string
;        EDI = Second string
; Output: EAX = 1 if equal, 0 otherwise
; =====================================================

CompareAdminStrings PROC USES esi edi ebx

CompareAdminLoop:

    mov al, BYTE PTR [esi]
    mov bl, BYTE PTR [edi]

    cmp al, bl
    jne CompareAdminNotEqual

    cmp al, 0
    je CompareAdminEqual

    inc esi
    inc edi

    jmp CompareAdminLoop

CompareAdminEqual:

    mov eax, 1
    ret

CompareAdminNotEqual:

    xor eax, eax
    ret

CompareAdminStrings ENDP

END
