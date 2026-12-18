
; =====================================================
; SEVS - Candidate Registration
; MASM32 + Irvine32
; =====================================================

.386
option casemap:none

INCLUDE Irvine32.inc
INCLUDE constants.inc
INCLUDE structures.inc
INCLUDE prototypes.inc

EXTERN partyRecords:BYTE
EXTERN partyCount:DWORD

PUBLIC RegisterCandidate
PUBLIC candidateRecords
PUBLIC candidateCount

.data

candidateRecords BYTE (SIZEOF Candidate * MAX_CANDIDATES) DUP(0)
candidateCount DWORD 0

candidateNameBuffer BYTE NAME_SIZE DUP(0)

candidateAge DWORD 0
selectedPartyID DWORD 0

candidateTitle BYTE 13,10,
"===== CANDIDATE REGISTRATION =====",13,10,0

namePrompt BYTE "Enter candidate full name: ",0
agePrompt BYTE "Enter candidate age: ",0
partyPrompt BYTE "Enter Party ID: ",0

ageError BYTE "Registration rejected: Candidate must be 25 or older.",13,10,0
partyError BYTE "Invalid Party ID. Register/select an existing party.",13,10,0
noPartyError BYTE "No political parties registered. Register a party first.",13,10,0
emptyError BYTE "Candidate name cannot be empty.",13,10,0
capacityError BYTE "Maximum candidate capacity reached.",13,10,0

.code

RegisterCandidate PROC USES ebx ecx edx esi edi

    ; Check candidate capacity

    mov eax, candidateCount
    cmp eax, MAX_CANDIDATES
    jae CandidateCapacityError

    ; Check if any party exists

    cmp partyCount, 0
    je NoPartyAvailable

    mov edx, OFFSET candidateTitle
    call WriteString

    ; Clear candidate name buffer

    mov edi, OFFSET candidateNameBuffer
    mov ecx, NAME_SIZE
    xor eax, eax
    cld
    rep stosb

    ; Read candidate name

    mov edx, OFFSET namePrompt
    call WriteString

    mov edx, OFFSET candidateNameBuffer
    mov ecx, NAME_SIZE - 1
    call ReadString

    cmp eax, 0
    je EmptyCandidateName

    ; Read candidate age

    mov edx, OFFSET agePrompt
    call WriteString

    call ReadInt
    mov candidateAge, eax

    ; Validate minimum age 25

    INVOKE ValidateAge, candidateAge, MIN_CANDIDATE_AGE

    cmp eax, 1
    jne InvalidCandidateAge

    ; Read political party ID

    mov edx, OFFSET partyPrompt
    call WriteString

    call ReadInt

    ; Validate party ID

    cmp eax, 1
    jl InvalidParty

    cmp eax, partyCount
    ja InvalidParty

    mov selectedPartyID, eax

    ; Calculate candidate record address

    mov eax, candidateCount
    imul eax, SIZEOF Candidate

    lea edi, [candidateRecords + eax]

    ; Generate candidate ID

    mov eax, candidateCount
    inc eax

    mov [edi + Candidate.candidateID], eax

    ; Store age

    mov eax, candidateAge
    mov [edi + Candidate.age], eax

    ; Initialize vote count

    mov DWORD PTR [edi + Candidate.voteCount], 0

    ; Store party ID

    mov eax, selectedPartyID
    mov [edi + Candidate.partyID], eax

    ; Copy candidate name

    mov eax, candidateCount
    imul eax, SIZEOF Candidate

    lea edi, [candidateRecords + eax]
    add edi, Candidate.candidateName

    mov esi, OFFSET candidateNameBuffer
    mov ecx, NAME_SIZE
    cld
    rep movsb

    ; Find selected party record
    ; Party IDs start at 1, array indexes at 0

    mov eax, selectedPartyID
    dec eax
    imul eax, SIZEOF Party

    lea esi, [partyRecords + eax]

    ; Copy party name into candidate record

    mov eax, candidateCount
    imul eax, SIZEOF Candidate

    lea edi, [candidateRecords + eax]
    add edi, Candidate.partyName

    add esi, Party.partyName

    mov ecx, PARTY_SIZE
    rep movsb

    ; Increase candidate count

    inc candidateCount

    mov eax, 1
    ret


InvalidCandidateAge:

    mov edx, OFFSET ageError
    call WriteString

    xor eax, eax
    ret


InvalidParty:

    mov edx, OFFSET partyError
    call WriteString

    xor eax, eax
    ret


NoPartyAvailable:

    mov edx, OFFSET noPartyError
    call WriteString

    xor eax, eax
    ret


EmptyCandidateName:

    mov edx, OFFSET emptyError
    call WriteString

    xor eax, eax
    ret


CandidateCapacityError:

    mov edx, OFFSET capacityError
    call WriteString

    xor eax, eax
    ret


RegisterCandidate ENDP

END
