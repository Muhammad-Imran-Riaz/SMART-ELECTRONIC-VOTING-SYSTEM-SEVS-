
; =====================================================
; SEVS - Political Party Management
; MASM32 + Irvine32
; =====================================================

.386
option casemap:none

INCLUDE Irvine32.inc
INCLUDE constants.inc
INCLUDE structures.inc
INCLUDE prototypes.inc

PUBLIC RegisterParty
PUBLIC partyRecords
PUBLIC partyCount

.data

partyRecords BYTE (SIZEOF Party * MAX_PARTIES) DUP(0)
partyCount DWORD 0

partyNameBuffer BYTE PARTY_SIZE DUP(0)
partyAbbrBuffer BYTE 10 DUP(0)
partySymbolBuffer BYTE 20 DUP(0)

partyTitle BYTE 13,10,
"===== POLITICAL PARTY REGISTRATION =====",13,10,0

namePrompt BYTE "Enter political party name: ",0
abbrPrompt BYTE "Enter party abbreviation: ",0
symbolPrompt BYTE "Enter party symbol: ",0

emptyError BYTE "Input cannot be empty.",13,10,0
capacityError BYTE "Maximum party capacity reached.",13,10,0

.code

RegisterParty PROC USES ecx edx esi edi

    ; Check party capacity

    mov eax, partyCount
    cmp eax, MAX_PARTIES
    jae PartyCapacityError

    mov edx, OFFSET partyTitle
    call WriteString

    ; Clear party name buffer

    mov edi, OFFSET partyNameBuffer
    mov ecx, PARTY_SIZE
    xor eax, eax
    cld
    rep stosb

    ; Read party name

    mov edx, OFFSET namePrompt
    call WriteString

    mov edx, OFFSET partyNameBuffer
    mov ecx, PARTY_SIZE - 1
    call ReadString

    cmp eax, 0
    je EmptyInputError

    ; Clear abbreviation buffer

    mov edi, OFFSET partyAbbrBuffer
    mov ecx, 10
    xor eax, eax
    cld
    rep stosb

    ; Read abbreviation

    mov edx, OFFSET abbrPrompt
    call WriteString

    mov edx, OFFSET partyAbbrBuffer
    mov ecx, 9
    call ReadString

    cmp eax, 0
    je EmptyInputError

    ; Clear symbol buffer

    mov edi, OFFSET partySymbolBuffer
    mov ecx, 20
    xor eax, eax
    cld
    rep stosb

    ; Read symbol

    mov edx, OFFSET symbolPrompt
    call WriteString

    mov edx, OFFSET partySymbolBuffer
    mov ecx, 19
    call ReadString

    cmp eax, 0
    je EmptyInputError

    ; Calculate party record address

    mov eax, partyCount
    imul eax, SIZEOF Party

    lea edi, [partyRecords + eax]

    ; Assign party ID

    mov eax, partyCount
    inc eax
    mov [edi + Party.partyID], eax

    ; Copy party name

    lea esi, partyNameBuffer
    lea edi, [edi + Party.partyName]

    mov ecx, PARTY_SIZE
    cld
    rep movsb

    ; Copy abbreviation

    mov eax, partyCount
    imul eax, SIZEOF Party

    lea edi, [partyRecords + eax]
    add edi, Party.abbreviation

    mov esi, OFFSET partyAbbrBuffer
    mov ecx, 10
    rep movsb

    ; Copy symbol

    mov eax, partyCount
    imul eax, SIZEOF Party

    lea edi, [partyRecords + eax]
    add edi, Party.partySymbol

    mov esi, OFFSET partySymbolBuffer
    mov ecx, 20
    rep movsb

    ; Increase party count

    inc partyCount

    mov eax, 1
    ret

EmptyInputError:

    mov edx, OFFSET emptyError
    call WriteString

    xor eax, eax
    ret

PartyCapacityError:

    mov edx, OFFSET capacityError
    call WriteString

    xor eax, eax
    ret

RegisterParty ENDP

END
