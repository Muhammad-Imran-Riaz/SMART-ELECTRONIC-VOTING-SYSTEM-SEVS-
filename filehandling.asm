
; =====================================================
; SEVS - TEXT FILE HANDLING
; Phase 5.2 - Database Initialization
; MASM32 + Irvine32 + Win32 API
; =====================================================

.386
option casemap:none

INCLUDE Irvine32.inc
INCLUDE constants.inc
INCLUDE structures.inc
INCLUDE prototypes.inc

; Not declared by Irvine32.inc / SmallWin.inc.
FlushFileBuffers PROTO STDCALL,
    hFile:DWORD
MoveFileExA PROTO STDCALL,
    lpExistingFileName:PTR BYTE,
    lpNewFileName:PTR BYTE,
    dwFlags:DWORD
DeleteFileA PROTO STDCALL,
    lpFileName:PTR BYTE
EXTERN voterRecords:BYTE
EXTERN voterCount:DWORD

PUBLIC SaveVoters
PUBLIC LoadVoters

EXTERN partyRecords:BYTE
EXTERN partyCount:DWORD

PUBLIC SaveParties
PUBLIC LoadParties

EXTERN candidateRecords:BYTE
EXTERN candidateCount:DWORD

PUBLIC SaveCandidates
PUBLIC LoadCandidates

EXTERN voterRecords:BYTE
EXTERN voterCount:DWORD

EXTERN candidateRecords:BYTE
EXTERN candidateCount:DWORD

PUBLIC SaveVotes
PUBLIC LoadVotes

; Win32 API declarations
; File API prototypes are provided by Irvine32.inc / SmallWin.inc.

PUBLIC InitializeDatabase

.data

votersFile BYTE "voters.txt",0
partiesFile BYTE "parties.txt",0
candidatesFile BYTE "candidates.txt",0
votesFile BYTE "votes.txt",0

fileHandle DWORD 0

successMsg BYTE 13,10,
"Database initialized and all records loaded successfully.",13,10,0

errorMsg BYTE 13,10,
"ERROR: Database initialization failed; startup aborted.",13,10,0

; Startup-wide rollback storage: individual loaders commit one table
; at a time, so preserve all live tables until the full sequence passes.
databaseVoterBackup BYTE (SIZEOF Voter * MAX_VOTERS) DUP(0)
databasePartyBackup BYTE (SIZEOF Party * MAX_PARTIES) DUP(0)
databaseCandidateBackup BYTE (SIZEOF Candidate * MAX_CANDIDATES) DUP(0)
databaseVoterCountBackup DWORD 0
databasePartyCountBackup DWORD 0
databaseCandidateCountBackup DWORD 0

; ==========================================
; VOTER FILE STORAGE VARIABLES
; ==========================================

voterHeader BYTE "VoterID|Name|Age|CNIC|HasVoted",13,10
voterHeaderLength EQU ($ - voterHeader)

saveFileName BYTE "voters.txt",0
votersTempFile BYTE "voters.tmp",0

;******************PARTY FILE STORAGE***********************
partyHeader BYTE "PartyID|PartyName|Abbreviation|Symbol",13,10
partyHeaderLength EQU ($ - partyHeader)

partyFileName BYTE "parties.txt",0
loadPartyFile BYTE "parties.txt",0
partiesTempFile BYTE "parties.tmp",0

MAX_PARTY_FILE_SIZE EQU 4096
MAX_PARTY_LINE_SIZE EQU 128

partyReadBuffer BYTE (MAX_PARTY_FILE_SIZE + 1) DUP(0)
partyLineBuffer BYTE (MAX_PARTY_LINE_SIZE + 1) DUP(0)
partyTempRecords BYTE (SIZEOF Party * MAX_PARTIES) DUP(0)
partyTempRecord BYTE SIZEOF Party DUP(0)
partyFieldStarts DWORD 4 DUP(0)
partyFieldLengths DWORD 4 DUP(0)

partyBytesRead DWORD 0
partyParsePosition DWORD 0
partyLineStart DWORD 0
partyLineLength DWORD 0
partyTempCount DWORD 0
partyReadRemaining DWORD 0
partyFirstLine DWORD 0
partyFieldIndex DWORD 0
partyScanIndex DWORD 0

;**************CANDIDATE*******
candidateHeader BYTE "CandidateID|Name|Age|PartyID",13,10
candidateHeaderLength EQU ($ - candidateHeader)

candidateFileName BYTE "candidates.txt",0
loadCandidateFile BYTE "candidates.txt",0
candidateTempFile BYTE "candidates.tmp",0

MAX_CANDIDATE_FILE_SIZE EQU 4096
MAX_CANDIDATE_LINE_SIZE EQU 128

candidateReadBuffer BYTE (MAX_CANDIDATE_FILE_SIZE + 1) DUP(0)
candidateLineBuffer BYTE (MAX_CANDIDATE_LINE_SIZE + 1) DUP(0)
candidateTempRecords BYTE (SIZEOF Candidate * MAX_CANDIDATES) DUP(0)
candidateTempRecord BYTE SIZEOF Candidate DUP(0)
candidateFieldStarts DWORD 4 DUP(0)
candidateFieldLengths DWORD 4 DUP(0)

candidateBytesRead DWORD 0
candidateParsePosition DWORD 0
candidateLineStart DWORD 0
candidateLineLength DWORD 0
candidateTempCount DWORD 0
candidateReadRemaining DWORD 0
candidateFirstLine DWORD 0
candidateFieldIndex DWORD 0
candidateScanIndex DWORD 0
candidateParsedID DWORD 0
candidateParsedAge DWORD 0
candidateParsedPartyID DWORD 0
candidatePartyMatchIndex DWORD 0

;**************VOTING*********
votesHeader BYTE "VoterID|FirstChoice|SecondChoice",13,10
votesHeaderLength EQU ($ - votesHeader)

votesFileName BYTE "votes.txt",0
loadVotesFile BYTE "votes.txt",0
votesTempFile BYTE "votes.tmp",0

MOVEFILE_REPLACE_EXISTING EQU 1
MOVEFILE_WRITE_THROUGH EQU 8
SAVE_MOVE_FLAGS EQU MOVEFILE_REPLACE_EXISTING OR MOVEFILE_WRITE_THROUGH

MAX_VOTES_FILE_SIZE EQU 8192
MAX_VOTE_LINE_SIZE EQU 128

votesReadBuffer BYTE (MAX_VOTES_FILE_SIZE + 1) DUP(0)
voteLineBuffer BYTE (MAX_VOTE_LINE_SIZE + 1) DUP(0)
voteTempVoters BYTE (SIZEOF Voter * MAX_VOTERS) DUP(0)
voteTempCandidates BYTE (SIZEOF Candidate * MAX_CANDIDATES) DUP(0)
voteFieldStarts DWORD 3 DUP(0)
voteFieldLengths DWORD 3 DUP(0)

votesBytesRead DWORD 0
votesParsePosition DWORD 0
votesLineStart DWORD 0
votesLineLength DWORD 0
votesReadRemaining DWORD 0
votesFirstLine DWORD 0
voteFieldIndex DWORD 0
voteScanIndex DWORD 0
voteParsedVoterID DWORD 0
voteParsedFirstCandidateID DWORD 0
voteParsedSecondCandidateID DWORD 0
voteVoterMatchIndex DWORD 0
voteVoterMatchCount DWORD 0
voteMatchedVoterIndex DWORD 0
voteFirstCandidateIndex DWORD 0
voteSecondCandidateIndex DWORD 0
voteTempVoterOffset DWORD 0
voteTempCandidateOffset DWORD 0

writeBuffer BYTE 256 DUP(0)
numberBuffer BYTE 12 DUP(0)

bytesTransferred DWORD 0

; ==========================================
; VOTER LOADING VARIABLES
; ==========================================

loadVoterFile BYTE "voters.txt",0

MAX_VOTER_FILE_SIZE EQU 16384
MAX_VOTER_LINE_SIZE EQU 128

voterReadBuffer BYTE (MAX_VOTER_FILE_SIZE + 1) DUP(0)
voterLineBuffer BYTE (MAX_VOTER_LINE_SIZE + 1) DUP(0)
voterTempRecords BYTE (SIZEOF Voter * MAX_VOTERS) DUP(0)
voterTempRecord BYTE SIZEOF Voter DUP(0)
voterFieldStarts DWORD 5 DUP(0)
voterFieldLengths DWORD 5 DUP(0)

voterBytesRead DWORD 0
voterParsePosition DWORD 0
voterLineStart DWORD 0
voterLineLength DWORD 0
voterTempCount DWORD 0
voterReadRemaining DWORD 0
voterFirstLine DWORD 0
voterFieldIndex DWORD 0
voterScanIndex DWORD 0
voterParsedNumber DWORD 0
voterLoadResult DWORD 0

.code

; =====================================================
; OpenOrCreateFile
; Input: EDX = address of filename
; Output: EAX = 1 success, 0 failure
; =====================================================

OpenOrCreateFile PROC USES ebx

    INVOKE CreateFile,
        edx,
        40000000h,       ; GENERIC_WRITE
        1,               ; FILE_SHARE_READ
        0,
        4,               ; OPEN_ALWAYS
        80h,             ; FILE_ATTRIBUTE_NORMAL
        0

    cmp eax, 0FFFFFFFFh
    je OpenFailed

    mov fileHandle, eax

    INVOKE CloseHandle, fileHandle

    mov eax, 1
    ret

OpenFailed:

    xor eax, eax
    ret

OpenOrCreateFile ENDP


; =====================================================
; InitializeDatabase
; Creates or opens all four text files.
; Existing file contents are preserved.
; =====================================================

InitializeDatabase PROC USES ebx esi edi

    ; Resolve any interrupted vote pair before touching or loading the files.
    INVOKE RecoverVoteTransaction
    cmp eax,1
    jne DatabaseError

    ; Voters

    mov edx, OFFSET votersFile
    call OpenOrCreateFile

    cmp eax, 1
    jne DatabaseError

    ; Parties

    mov edx, OFFSET partiesFile
    call OpenOrCreateFile

    cmp eax, 1
    jne DatabaseError

    ; Candidates

    mov edx, OFFSET candidatesFile
    call OpenOrCreateFile

    cmp eax, 1
    jne DatabaseError

    ; Votes

    mov edx, OFFSET votesFile
    call OpenOrCreateFile

    cmp eax, 1
    jne DatabaseError

    ; Snapshot the complete in-memory tables before loaders commit.
    mov eax,voterCount
    mov databaseVoterCountBackup,eax
    mov eax,partyCount
    mov databasePartyCountBackup,eax
    mov eax,candidateCount
    mov databaseCandidateCountBackup,eax

    cld
    mov esi,OFFSET voterRecords
    mov edi,OFFSET databaseVoterBackup
    mov ecx,SIZEOF Voter * MAX_VOTERS
    rep movsb

    mov esi,OFFSET partyRecords
    mov edi,OFFSET databasePartyBackup
    mov ecx,SIZEOF Party * MAX_PARTIES
    rep movsb

    mov esi,OFFSET candidateRecords
    mov edi,OFFSET databaseCandidateBackup
    mov ecx,SIZEOF Candidate * MAX_CANDIDATES
    rep movsb

    ; Dependency order: candidates need parties; votes need both voters
    ; and candidates. Stop at the first failed loader.
    INVOKE LoadParties
    cmp eax,1
    jne DatabaseLoadError

    INVOKE LoadVoters
    cmp eax,1
    jne DatabaseLoadError

    INVOKE LoadCandidates
    cmp eax,1
    jne DatabaseLoadError

    INVOKE LoadVotes
    cmp eax,1
    jne DatabaseLoadError

    mov edx, OFFSET successMsg
    call WriteString

    mov eax, 1
    ret

DatabaseLoadError:

    ; Restore all tables and counters so startup cannot leave a partial
    ; database in memory if a later loader rejects its file.
    cld
    mov esi,OFFSET databaseVoterBackup
    mov edi,OFFSET voterRecords
    mov ecx,SIZEOF Voter * MAX_VOTERS
    rep movsb

    mov esi,OFFSET databasePartyBackup
    mov edi,OFFSET partyRecords
    mov ecx,SIZEOF Party * MAX_PARTIES
    rep movsb

    mov esi,OFFSET databaseCandidateBackup
    mov edi,OFFSET candidateRecords
    mov ecx,SIZEOF Candidate * MAX_CANDIDATES
    rep movsb

    mov eax,databaseVoterCountBackup
    mov voterCount,eax
    mov eax,databasePartyCountBackup
    mov partyCount,eax
    mov eax,databaseCandidateCountBackup
    mov candidateCount,eax

DatabaseError:

    mov edx, OFFSET errorMsg
    call WriteString

    xor eax, eax
    ret

InitializeDatabase ENDP

; =====================================================
; ParseUnsigned
; Converts a nonempty decimal string to an unsigned DWORD.
; EAX = 1 on success, 0 on invalid or overflowing input.
; =====================================================

ParseUnsigned PROC USES ebx ecx edx esi edi,
    pText:PTR BYTE,
    textLength:DWORD,
    pValue:PTR DWORD

    mov esi,pText
    mov ecx,textLength
    test ecx,ecx
    jz ParseUnsignedFailed

    xor eax,eax
    mov ebx,10

ParseUnsignedLoop:
    movzx edx,BYTE PTR [esi]
    cmp edx,'0'
    jb ParseUnsignedFailed
    cmp edx,'9'
    ja ParseUnsignedFailed
    sub edx,'0'

    mul ebx
    test edx,edx
    jnz ParseUnsignedFailed

    movzx edx,BYTE PTR [esi]
    sub edx,'0'
    add eax,edx
    jc ParseUnsignedFailed

    inc esi
    dec ecx
    jnz ParseUnsignedLoop

    mov edi,pValue
    mov [edi],eax
    mov eax,1
    ret

ParseUnsignedFailed:
    xor eax,eax
    ret

ParseUnsigned ENDP

; =====================================================
; ParseVoterLine
; Parses one pipe-delimited voter record into pVoter.
; EAX = 1 for a valid record, 0 for a malformed line.
; =====================================================

ParseVoterLine PROC USES ebx ecx edx esi edi,
    pLine:PTR BYTE,
    lineLength:DWORD,
    pVoter:PTR Voter

    mov DWORD PTR [voterFieldStarts],0
    mov DWORD PTR [voterFieldLengths],0
    mov DWORD PTR [voterFieldLengths+4],0
    mov DWORD PTR [voterFieldLengths+8],0
    mov DWORD PTR [voterFieldLengths+12],0
    mov DWORD PTR [voterFieldLengths+16],0
    mov voterFieldIndex,0
    mov voterScanIndex,0
    mov esi,pLine

ParseVoterScan:
    mov eax,voterScanIndex
    cmp eax,lineLength
    jae ParseVoterScanDone

    mov al,[esi+eax]
    cmp al,'|'
    jne ParseVoterNextCharacter

    mov ecx,voterFieldIndex
    cmp ecx,4
    jae ParseVoterInvalid
    mov edx,voterScanIndex
    sub edx,voterFieldStarts[ecx*4]
    mov voterFieldLengths[ecx*4],edx
    inc ecx
    mov voterFieldIndex,ecx
    mov edx,voterScanIndex
    inc edx
    mov voterFieldStarts[ecx*4],edx
    jmp ParseVoterAdvance

ParseVoterNextCharacter:
    cmp al,0
    je ParseVoterInvalid

ParseVoterAdvance:
    inc voterScanIndex
    jmp ParseVoterScan

ParseVoterScanDone:
    cmp voterFieldIndex,4
    jne ParseVoterInvalid

    mov ecx,voterFieldIndex
    mov edx,lineLength
    sub edx,voterFieldStarts[ecx*4]
    mov voterFieldLengths[ecx*4],edx

    ; Voter ID: nonzero decimal DWORD, up to ten digits.
    cmp DWORD PTR [voterFieldLengths],1
    jb ParseVoterInvalid
    cmp DWORD PTR [voterFieldLengths],10
    ja ParseVoterInvalid
    mov eax,pLine
    mov edx,voterFieldStarts[0]
    add eax,edx
    INVOKE ParseUnsigned,eax,voterFieldLengths[0],ADDR voterParsedNumber
    cmp eax,1
    jne ParseVoterInvalid
    cmp voterParsedNumber,0
    je ParseVoterInvalid

    ; Name must be nonempty and fit with its null terminator.
    cmp DWORD PTR [voterFieldLengths+4],1
    jb ParseVoterInvalid
    cmp DWORD PTR [voterFieldLengths+4],NAME_SIZE-1
    ja ParseVoterInvalid

    ; Age is a decimal DWORD, up to ten digits.
    cmp DWORD PTR [voterFieldLengths+8],1
    jb ParseVoterInvalid
    cmp DWORD PTR [voterFieldLengths+8],10
    ja ParseVoterInvalid
    mov eax,pLine
    mov edx,voterFieldStarts[8]
    add eax,edx
    INVOKE ParseUnsigned,eax,voterFieldLengths[8],ADDR voterParsedNumber
    cmp eax,1
    jne ParseVoterInvalid
    cmp voterParsedNumber,MIN_VOTER_AGE
    jb ParseVoterInvalid

    ; CNIC must contain exactly thirteen decimal digits.
    cmp DWORD PTR [voterFieldLengths+12],13
    jne ParseVoterInvalid
    mov esi,pLine
    mov edx,voterFieldStarts[12]
    add esi,edx
    mov ecx,13
ParseVoterCNICLoop:
    mov al,[esi]
    cmp al,'0'
    jb ParseVoterInvalid
    cmp al,'9'
    ja ParseVoterInvalid
    inc esi
    loop ParseVoterCNICLoop

    ; HasVoted is the single digit written by SaveVoters.
    cmp DWORD PTR [voterFieldLengths+16],1
    jne ParseVoterInvalid
    mov esi,pLine
    mov edx,voterFieldStarts[16]
    add esi,edx
    mov al,[esi]
    cmp al,'0'
    je ParseVoterStatusValid
    cmp al,'1'
    jne ParseVoterInvalid

ParseVoterStatusValid:
    ; Clear the destination, then restore fields represented in voters.txt.
    mov edi,pVoter
    mov ecx,SIZEOF Voter
    xor eax,eax
    cld
    rep stosb

    mov eax,pLine
    mov edx,voterFieldStarts[0]
    add eax,edx
    INVOKE ParseUnsigned,eax,voterFieldLengths[0],ADDR voterParsedNumber
    mov edi,pVoter
    mov eax,voterParsedNumber
    mov [edi+Voter.voterID],eax

    mov eax,pLine
    mov edx,voterFieldStarts[8]
    add eax,edx
    INVOKE ParseUnsigned,eax,voterFieldLengths[8],ADDR voterParsedNumber
    mov edi,pVoter
    mov eax,voterParsedNumber
    mov [edi+Voter.age],eax

    mov esi,pLine
    mov edx,voterFieldStarts[4]
    add esi,edx
    mov edi,pVoter
    add edi,Voter.voterName
    mov ecx,voterFieldLengths[4]
    rep movsb

    mov esi,pLine
    mov edx,voterFieldStarts[12]
    add esi,edx
    mov edi,pVoter
    add edi,Voter.cnic
    mov ecx,13
    rep movsb

    mov esi,pLine
    mov edx,voterFieldStarts[16]
    add esi,edx
    movzx eax,BYTE PTR [esi]
    sub eax,'0'
    mov edi,pVoter
    mov [edi+Voter.hasVoted],eax

    mov eax,1
    ret

ParseVoterInvalid:
    xor eax,eax
    ret

ParseVoterLine ENDP

; =====================================================
; ParsePartyLine
; Parses one PartyID|PartyName|Abbreviation|Symbol record.
; EAX = 1 for a valid record, 0 for a malformed line.
; =====================================================

ParsePartyLine PROC USES ebx ecx edx esi edi,
    pLine:PTR BYTE,
    lineLength:DWORD,
    pParty:PTR Party

    mov DWORD PTR [partyFieldStarts],0
    mov DWORD PTR [partyFieldLengths],0
    mov DWORD PTR [partyFieldLengths+4],0
    mov DWORD PTR [partyFieldLengths+8],0
    mov DWORD PTR [partyFieldLengths+12],0
    mov partyFieldIndex,0
    mov partyScanIndex,0
    mov esi,pLine

ParsePartyScan:
    mov eax,partyScanIndex
    cmp eax,lineLength
    jae ParsePartyScanDone

    mov al,[esi+eax]
    cmp al,'|'
    jne ParsePartyNextCharacter

    mov ecx,partyFieldIndex
    cmp ecx,3
    jae ParsePartyInvalid
    mov edx,partyScanIndex
    sub edx,partyFieldStarts[ecx*4]
    mov partyFieldLengths[ecx*4],edx
    inc ecx
    mov partyFieldIndex,ecx
    mov edx,partyScanIndex
    inc edx
    mov partyFieldStarts[ecx*4],edx
    jmp ParsePartyAdvance

ParsePartyNextCharacter:
    cmp al,0
    je ParsePartyInvalid

ParsePartyAdvance:
    inc partyScanIndex
    jmp ParsePartyScan

ParsePartyScanDone:
    cmp partyFieldIndex,3
    jne ParsePartyInvalid

    mov ecx,partyFieldIndex
    mov edx,lineLength
    sub edx,partyFieldStarts[ecx*4]
    mov partyFieldLengths[ecx*4],edx

    ; Party ID is a nonzero decimal DWORD.
    cmp DWORD PTR [partyFieldLengths],1
    jb ParsePartyInvalid
    cmp DWORD PTR [partyFieldLengths],10
    ja ParsePartyInvalid
    mov eax,pLine
    mov edx,partyFieldStarts[0]
    add eax,edx
    INVOKE ParseUnsigned,eax,partyFieldLengths[0],ADDR voterParsedNumber
    cmp eax,1
    jne ParsePartyInvalid
    cmp voterParsedNumber,0
    je ParsePartyInvalid

    ; Persisted strings must be nonempty and fit their structure fields.
    cmp DWORD PTR [partyFieldLengths+4],1
    jb ParsePartyInvalid
    cmp DWORD PTR [partyFieldLengths+4],PARTY_SIZE-1
    ja ParsePartyInvalid
    cmp DWORD PTR [partyFieldLengths+8],1
    jb ParsePartyInvalid
    cmp DWORD PTR [partyFieldLengths+8],9
    ja ParsePartyInvalid
    cmp DWORD PTR [partyFieldLengths+12],1
    jb ParsePartyInvalid
    cmp DWORD PTR [partyFieldLengths+12],19
    ja ParsePartyInvalid

    ; Clear the destination and restore each persisted field.
    mov edi,pParty
    mov ecx,SIZEOF Party
    xor eax,eax
    cld
    rep stosb

    mov eax,pLine
    mov edx,partyFieldStarts[0]
    add eax,edx
    INVOKE ParseUnsigned,eax,partyFieldLengths[0],ADDR voterParsedNumber
    mov edi,pParty
    mov eax,voterParsedNumber
    mov [edi+Party.partyID],eax

    mov esi,pLine
    mov edx,partyFieldStarts[4]
    add esi,edx
    mov edi,pParty
    add edi,Party.partyName
    mov ecx,partyFieldLengths[4]
    rep movsb

    mov esi,pLine
    mov edx,partyFieldStarts[8]
    add esi,edx
    mov edi,pParty
    add edi,Party.abbreviation
    mov ecx,partyFieldLengths[8]
    rep movsb

    mov esi,pLine
    mov edx,partyFieldStarts[12]
    add esi,edx
    mov edi,pParty
    add edi,Party.partySymbol
    mov ecx,partyFieldLengths[12]
    rep movsb

    mov eax,1
    ret

ParsePartyInvalid:
    xor eax,eax
    ret

ParsePartyLine ENDP

; Compare a file's first line to its expected header (without CRLF).
; EAX = 1 for a match, 0 for mismatch.
HeaderMatches PROC USES ecx esi edi,
    pLine:PTR BYTE,
    lineLength:DWORD,
    pHeader:PTR BYTE,
    headerLength:DWORD

    mov ecx,lineLength
    cmp ecx,headerLength
    jne HeaderDoesNotMatch
    mov esi,pLine
    mov edi,pHeader
    cld
    repe cmpsb
    jne HeaderDoesNotMatch
    mov eax,1
    ret

HeaderDoesNotMatch:
    xor eax,eax
    ret

HeaderMatches ENDP

; =====================================================
; LoadParties
; Reads parties.txt without modifying it. Malformed data lines,
; oversized files, or read/capacity errors preserve
; the existing partyRecords and partyCount.
; EAX = 1 on success, 0 on file/capacity error.
; =====================================================

LoadParties PROC USES ebx ecx edx esi edi

    INVOKE CreateFile,
        ADDR loadPartyFile,
        80000000h,       ; GENERIC_READ
        1,               ; FILE_SHARE_READ
        0,
        3,               ; OPEN_EXISTING
        80h,             ; FILE_ATTRIBUTE_NORMAL
        0

    cmp eax,0FFFFFFFFh
    je LoadPartiesFailed
    mov fileHandle,eax
    mov partyBytesRead,0

LoadPartiesReadLoop:
    mov eax,MAX_PARTY_FILE_SIZE+1
    sub eax,partyBytesRead
    mov partyReadRemaining,eax
    mov edx,partyBytesRead
    lea esi,partyReadBuffer
    add esi,edx
    INVOKE ReadFile,fileHandle,esi,partyReadRemaining,ADDR bytesTransferred,0
    cmp eax,0
    je LoadPartiesReadError
    cmp bytesTransferred,0
    je LoadPartiesReadComplete

    mov eax,partyBytesRead
    add eax,bytesTransferred
    mov partyBytesRead,eax
    cmp eax,MAX_PARTY_FILE_SIZE+1
    jae LoadPartiesTooLarge
    jmp LoadPartiesReadLoop

LoadPartiesReadComplete:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0
    mov partyTempCount,0
    mov partyParsePosition,0
    mov partyFirstLine,1

LoadPartiesLineLoop:
    mov eax,partyParsePosition
    cmp eax,partyBytesRead
    jae LoadPartiesCommit

    mov partyLineStart,eax

LoadPartiesFindLineEnd:
    mov eax,partyParsePosition
    cmp eax,partyBytesRead
    jae LoadPartiesLineFound
    mov esi,OFFSET partyReadBuffer
    mov al,[esi+eax]
    cmp al,13
    je LoadPartiesLineFound
    cmp al,10
    je LoadPartiesLineFound
    inc partyParsePosition
    jmp LoadPartiesFindLineEnd

LoadPartiesLineFound:
    mov eax,partyParsePosition
    sub eax,partyLineStart
    mov partyLineLength,eax

    ; Consume CR, LF, or CRLF.
    mov eax,partyParsePosition
    cmp eax,partyBytesRead
    jae LoadPartiesAfterLineEnding
    mov esi,OFFSET partyReadBuffer
    mov eax,partyParsePosition
    mov dl,[esi+eax]
    cmp dl,13
    je LoadPartiesConsumeCR
    inc partyParsePosition
    jmp LoadPartiesAfterLineEnding

LoadPartiesConsumeCR:
    inc partyParsePosition
    mov eax,partyParsePosition
    cmp eax,partyBytesRead
    jae LoadPartiesAfterLineEnding
    cmp BYTE PTR [esi+eax],10
    jne LoadPartiesAfterLineEnding
    inc partyParsePosition

LoadPartiesAfterLineEnding:
    cmp partyFirstLine,1
    jne LoadPartiesDataLine
    mov eax,OFFSET partyReadBuffer
    add eax,partyLineStart
    INVOKE HeaderMatches,eax,partyLineLength,ADDR partyHeader,partyHeaderLength-2
    cmp eax,1
    jne LoadPartiesFailed
    mov partyFirstLine,0
    jmp LoadPartiesLineLoop

LoadPartiesDataLine:
    cmp partyLineLength,0
    je LoadPartiesLineLoop
    cmp partyLineLength,MAX_PARTY_LINE_SIZE
    ja LoadPartiesFailed

    mov ecx,partyLineLength
    mov esi,OFFSET partyReadBuffer
    add esi,partyLineStart
    mov edi,OFFSET partyLineBuffer
    cld
    rep movsb
    mov BYTE PTR [edi],0

    INVOKE ParsePartyLine,ADDR partyLineBuffer,partyLineLength,ADDR partyTempRecord
    cmp eax,1
    jne LoadPartiesFailed

    ; Registration assigns dense IDs from 1 through partyCount.
    ; Enforce that invariant so party-ID lookup and registration agree.
    mov eax,partyTempCount
    inc eax
    cmp eax,DWORD PTR [partyTempRecord+Party.partyID]
    jne LoadPartiesFailed

    mov eax,partyTempCount
    cmp eax,MAX_PARTIES
    jae LoadPartiesTooMany
    imul eax,SIZEOF Party
    lea edi,[partyTempRecords+eax]
    mov esi,OFFSET partyTempRecord
    mov ecx,SIZEOF Party
    rep movsb
    inc partyTempCount
    jmp LoadPartiesLineLoop

LoadPartiesCommit:
    mov eax,partyTempCount
    mov partyCount,eax
    imul eax,SIZEOF Party
    test eax,eax
    jz LoadPartiesSuccess
    mov ecx,eax
    mov esi,OFFSET partyTempRecords
    mov edi,OFFSET partyRecords
    rep movsb

LoadPartiesSuccess:
    mov eax,1
    ret

LoadPartiesTooLarge:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0
    jmp LoadPartiesFailed

LoadPartiesTooMany:
    jmp LoadPartiesFailed

LoadPartiesReadError:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0

LoadPartiesFailed:
    xor eax,eax
    ret

LoadParties ENDP

; =====================================================
; ParseCandidateLine
; Parses CandidateID|Name|Age|PartyID into pCandidate.
; Invalid numeric values, ages, and unregistered PartyIDs
; return EAX = 0. Valid records return EAX = 1.
; =====================================================

ParseCandidateLine PROC USES ebx ecx edx esi edi,
    pLine:PTR BYTE,
    lineLength:DWORD,
    pCandidate:PTR Candidate

    mov DWORD PTR [candidateFieldStarts],0
    mov DWORD PTR [candidateFieldLengths],0
    mov DWORD PTR [candidateFieldLengths+4],0
    mov DWORD PTR [candidateFieldLengths+8],0
    mov DWORD PTR [candidateFieldLengths+12],0
    mov candidateFieldIndex,0
    mov candidateScanIndex,0
    mov esi,pLine

ParseCandidateScan:
    mov eax,candidateScanIndex
    cmp eax,lineLength
    jae ParseCandidateScanDone

    mov al,[esi+eax]
    cmp al,'|'
    jne ParseCandidateNextCharacter

    mov ecx,candidateFieldIndex
    cmp ecx,3
    jae ParseCandidateInvalid
    mov edx,candidateScanIndex
    sub edx,candidateFieldStarts[ecx*4]
    mov candidateFieldLengths[ecx*4],edx
    inc ecx
    mov candidateFieldIndex,ecx
    mov edx,candidateScanIndex
    inc edx
    mov candidateFieldStarts[ecx*4],edx
    jmp ParseCandidateAdvance

ParseCandidateNextCharacter:
    cmp al,0
    je ParseCandidateInvalid

ParseCandidateAdvance:
    inc candidateScanIndex
    jmp ParseCandidateScan

ParseCandidateScanDone:
    cmp candidateFieldIndex,3
    jne ParseCandidateInvalid

    mov ecx,candidateFieldIndex
    mov edx,lineLength
    sub edx,candidateFieldStarts[ecx*4]
    mov candidateFieldLengths[ecx*4],edx

    ; Candidate ID must be a nonzero decimal DWORD.
    cmp DWORD PTR [candidateFieldLengths],1
    jb ParseCandidateInvalid
    cmp DWORD PTR [candidateFieldLengths],10
    ja ParseCandidateInvalid
    mov eax,pLine
    mov edx,candidateFieldStarts[0]
    add eax,edx
    INVOKE ParseUnsigned,eax,candidateFieldLengths[0],ADDR candidateParsedID
    cmp eax,1
    jne ParseCandidateInvalid
    cmp candidateParsedID,0
    je ParseCandidateInvalid

    ; Candidate name must fit its fixed-width structure field.
    cmp DWORD PTR [candidateFieldLengths+4],1
    jb ParseCandidateInvalid
    cmp DWORD PTR [candidateFieldLengths+4],NAME_SIZE-1
    ja ParseCandidateInvalid

    ; Age must be numeric and meet the minimum candidate age.
    cmp DWORD PTR [candidateFieldLengths+8],1
    jb ParseCandidateInvalid
    cmp DWORD PTR [candidateFieldLengths+8],10
    ja ParseCandidateInvalid
    mov eax,pLine
    mov edx,candidateFieldStarts[8]
    add eax,edx
    INVOKE ParseUnsigned,eax,candidateFieldLengths[8],ADDR candidateParsedAge
    cmp eax,1
    jne ParseCandidateInvalid
    cmp candidateParsedAge,MIN_CANDIDATE_AGE
    jb ParseCandidateInvalid

    ; PartyID must be numeric and match a currently loaded Party record.
    cmp DWORD PTR [candidateFieldLengths+12],1
    jb ParseCandidateInvalid
    cmp DWORD PTR [candidateFieldLengths+12],10
    ja ParseCandidateInvalid
    mov eax,pLine
    mov edx,candidateFieldStarts[12]
    add eax,edx
    INVOKE ParseUnsigned,eax,candidateFieldLengths[12],ADDR candidateParsedPartyID
    cmp eax,1
    jne ParseCandidateInvalid
    cmp candidateParsedPartyID,0
    je ParseCandidateInvalid
    cmp partyCount,MAX_PARTIES
    ja ParseCandidateInvalid

    mov candidatePartyMatchIndex,0
    mov ebx,0
ParseCandidateFindParty:
    cmp ebx,partyCount
    jae ParseCandidatePartyMissing
    mov eax,ebx
    imul eax,SIZEOF Party
    lea edi,[partyRecords+eax]
    mov eax,[edi+Party.partyID]
    cmp eax,candidateParsedPartyID
    je ParseCandidatePartyFound
    inc ebx
    jmp ParseCandidateFindParty

ParseCandidatePartyFound:
    mov candidatePartyMatchIndex,ebx
    jmp ParseCandidateCheckDuplicate

ParseCandidatePartyMissing:
    jmp ParseCandidateInvalid

; Duplicate candidate IDs are malformed.
ParseCandidateCheckDuplicate:
    mov ebx,0
ParseCandidateDuplicateLoop:
    cmp ebx,candidateTempCount
    jae ParseCandidateBuildRecord
    mov eax,ebx
    imul eax,SIZEOF Candidate
    lea edi,[candidateTempRecords+eax]
    mov eax,[edi+Candidate.candidateID]
    cmp eax,candidateParsedID
    je ParseCandidateInvalid
    inc ebx
    jmp ParseCandidateDuplicateLoop

ParseCandidateBuildRecord:
    ; Clear the staging record and restore persisted fields.
    mov edi,pCandidate
    mov ecx,SIZEOF Candidate
    xor eax,eax
    cld
    rep stosb

    mov edi,pCandidate
    mov eax,candidateParsedID
    mov [edi+Candidate.candidateID],eax
    mov eax,candidateParsedAge
    mov [edi+Candidate.age],eax
    mov DWORD PTR [edi+Candidate.voteCount],0
    mov eax,candidateParsedPartyID
    mov [edi+Candidate.partyID],eax

    mov esi,pLine
    mov edx,candidateFieldStarts[4]
    add esi,edx
    mov edi,pCandidate
    add edi,Candidate.candidateName
    mov ecx,candidateFieldLengths[4]
    rep movsb

    ; Party name is not in candidates.txt; restore it from the
    ; matching party record, consistent with candidate registration.
    mov eax,candidatePartyMatchIndex
    imul eax,SIZEOF Party
    lea esi,[partyRecords+eax+Party.partyName]
    mov edi,pCandidate
    add edi,Candidate.partyName
    mov ecx,PARTY_SIZE
    rep movsb

    mov eax,1
    ret

ParseCandidateInvalid:
    xor eax,eax
    ret

ParseCandidateLine ENDP

; =====================================================
; LoadCandidates
; Reads candidates.txt without modifying it. Invalid rows, read,
; file-size, and capacity failures leave the
; existing candidateRecords and candidateCount unchanged.
; EAX = 1 on success, 0 on file/capacity error.
; =====================================================

LoadCandidates PROC USES ebx ecx edx esi edi

    ; partyRecords is a fixed-size table; reject an invalid count
    ; before scanning it.
    cmp partyCount,MAX_PARTIES
    ja LoadCandidatesFailed

    INVOKE CreateFile,
        ADDR loadCandidateFile,
        80000000h,       ; GENERIC_READ
        1,               ; FILE_SHARE_READ
        0,
        3,               ; OPEN_EXISTING
        80h,             ; FILE_ATTRIBUTE_NORMAL
        0

    cmp eax,0FFFFFFFFh
    je LoadCandidatesFailed
    mov fileHandle,eax
    mov candidateBytesRead,0

LoadCandidatesReadLoop:
    mov eax,MAX_CANDIDATE_FILE_SIZE+1
    sub eax,candidateBytesRead
    mov candidateReadRemaining,eax
    mov edx,candidateBytesRead
    lea esi,candidateReadBuffer
    add esi,edx
    INVOKE ReadFile,fileHandle,esi,candidateReadRemaining,ADDR bytesTransferred,0
    cmp eax,0
    je LoadCandidatesReadError
    cmp bytesTransferred,0
    je LoadCandidatesReadComplete

    mov eax,candidateBytesRead
    add eax,bytesTransferred
    mov candidateBytesRead,eax
    cmp eax,MAX_CANDIDATE_FILE_SIZE+1
    jae LoadCandidatesTooLarge
    jmp LoadCandidatesReadLoop

LoadCandidatesReadComplete:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0
    mov candidateTempCount,0
    mov candidateParsePosition,0
    mov candidateFirstLine,1

LoadCandidatesLineLoop:
    mov eax,candidateParsePosition
    cmp eax,candidateBytesRead
    jae LoadCandidatesCommit

    mov candidateLineStart,eax

LoadCandidatesFindLineEnd:
    mov eax,candidateParsePosition
    cmp eax,candidateBytesRead
    jae LoadCandidatesLineFound
    mov esi,OFFSET candidateReadBuffer
    mov al,[esi+eax]
    cmp al,13
    je LoadCandidatesLineFound
    cmp al,10
    je LoadCandidatesLineFound
    inc candidateParsePosition
    jmp LoadCandidatesFindLineEnd

LoadCandidatesLineFound:
    mov eax,candidateParsePosition
    sub eax,candidateLineStart
    mov candidateLineLength,eax

    ; Consume CR, LF, or CRLF.
    mov eax,candidateParsePosition
    cmp eax,candidateBytesRead
    jae LoadCandidatesAfterLineEnding
    mov esi,OFFSET candidateReadBuffer
    mov eax,candidateParsePosition
    mov dl,[esi+eax]
    cmp dl,13
    je LoadCandidatesConsumeCR
    inc candidateParsePosition
    jmp LoadCandidatesAfterLineEnding

LoadCandidatesConsumeCR:
    inc candidateParsePosition
    mov eax,candidateParsePosition
    cmp eax,candidateBytesRead
    jae LoadCandidatesAfterLineEnding
    cmp BYTE PTR [esi+eax],10
    jne LoadCandidatesAfterLineEnding
    inc candidateParsePosition

LoadCandidatesAfterLineEnding:
    cmp candidateFirstLine,1
    jne LoadCandidatesDataLine
    mov eax,OFFSET candidateReadBuffer
    add eax,candidateLineStart
    INVOKE HeaderMatches,eax,candidateLineLength,ADDR candidateHeader,candidateHeaderLength-2
    cmp eax,1
    jne LoadCandidatesFailed
    mov candidateFirstLine,0
    jmp LoadCandidatesLineLoop

LoadCandidatesDataLine:
    cmp candidateLineLength,0
    je LoadCandidatesLineLoop
    cmp candidateLineLength,MAX_CANDIDATE_LINE_SIZE
    ja LoadCandidatesFailed

    mov ecx,candidateLineLength
    mov esi,OFFSET candidateReadBuffer
    add esi,candidateLineStart
    mov edi,OFFSET candidateLineBuffer
    cld
    rep movsb
    mov BYTE PTR [edi],0

    INVOKE ParseCandidateLine,ADDR candidateLineBuffer,candidateLineLength,ADDR candidateTempRecord
    cmp eax,1
    jne LoadCandidatesFailed

    ; Registration assigns dense IDs from 1 through candidateCount.
    mov eax,candidateTempCount
    inc eax
    cmp eax,DWORD PTR [candidateTempRecord+Candidate.candidateID]
    jne LoadCandidatesFailed

    mov eax,candidateTempCount
    cmp eax,MAX_CANDIDATES
    jae LoadCandidatesTooMany
    imul eax,SIZEOF Candidate
    lea edi,[candidateTempRecords+eax]
    mov esi,OFFSET candidateTempRecord
    mov ecx,SIZEOF Candidate
    rep movsb
    inc candidateTempCount
    jmp LoadCandidatesLineLoop

LoadCandidatesCommit:
    mov eax,candidateTempCount
    mov candidateCount,eax
    imul eax,SIZEOF Candidate
    test eax,eax
    jz LoadCandidatesSuccess
    mov ecx,eax
    mov esi,OFFSET candidateTempRecords
    mov edi,OFFSET candidateRecords
    rep movsb

LoadCandidatesSuccess:
    mov eax,1
    ret

LoadCandidatesTooLarge:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0
    jmp LoadCandidatesFailed

LoadCandidatesTooMany:
    jmp LoadCandidatesFailed

LoadCandidatesReadError:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0

LoadCandidatesFailed:
    xor eax,eax
    ret

LoadCandidates ENDP

; =====================================================
; FindVoterIndex / FindCandidateIndex
; Return success only when the requested ID occurs exactly once.
; =====================================================

FindVoterIndex PROC USES ebx edx esi edi,
    requestedID:DWORD,
    pIndex:PTR DWORD

    mov voteVoterMatchCount,0
    mov voteVoterMatchIndex,0FFFFFFFFh
    mov ebx,0

FindVoterIndexLoop:
    cmp ebx,voterCount
    jae FindVoterIndexDone
    mov eax,ebx
    imul eax,SIZEOF Voter
    lea esi,[voterRecords+eax]
    mov edx,[esi+Voter.voterID]
    cmp edx,requestedID
    jne FindVoterIndexNext
    inc voteVoterMatchCount
    mov voteVoterMatchIndex,ebx

FindVoterIndexNext:
    inc ebx
    jmp FindVoterIndexLoop

FindVoterIndexDone:
    cmp voteVoterMatchCount,1
    jne FindVoterIndexFailed
    mov edi,pIndex
    mov eax,voteVoterMatchIndex
    mov [edi],eax
    mov eax,1
    ret

FindVoterIndexFailed:
    xor eax,eax
    ret

FindVoterIndex ENDP

FindCandidateIndex PROC USES ebx edx esi edi,
    requestedID:DWORD,
    pIndex:PTR DWORD

    mov voteVoterMatchCount,0
    mov voteVoterMatchIndex,0FFFFFFFFh
    mov ebx,0

FindCandidateIndexLoop:
    cmp ebx,candidateCount
    jae FindCandidateIndexDone
    mov eax,ebx
    imul eax,SIZEOF Candidate
    lea esi,[candidateRecords+eax]
    mov edx,[esi+Candidate.candidateID]
    cmp edx,requestedID
    jne FindCandidateIndexNext
    inc voteVoterMatchCount
    mov voteVoterMatchIndex,ebx

FindCandidateIndexNext:
    inc ebx
    jmp FindCandidateIndexLoop

FindCandidateIndexDone:
    cmp voteVoterMatchCount,1
    jne FindCandidateIndexFailed
    mov edi,pIndex
    mov eax,voteVoterMatchIndex
    mov [edi],eax
    mov eax,1
    ret

FindCandidateIndexFailed:
    xor eax,eax
    ret

FindCandidateIndex ENDP

; =====================================================
; ParseVoteLine
; Parses VoterID|FirstCandidateID|SecondCandidateID.
; The file stores candidate IDs; Voter choices are restored as
; zero-based candidate indexes, matching CastTwoVotes.
; =====================================================

ParseVoteLine PROC USES ebx ecx edx esi edi,
    pLine:PTR BYTE,
    lineLength:DWORD

    mov DWORD PTR [voteFieldStarts],0
    mov DWORD PTR [voteFieldLengths],0
    mov DWORD PTR [voteFieldLengths+4],0
    mov DWORD PTR [voteFieldLengths+8],0
    mov voteFieldIndex,0
    mov voteScanIndex,0
    mov esi,pLine

ParseVoteScan:
    mov eax,voteScanIndex
    cmp eax,lineLength
    jae ParseVoteScanDone

    mov al,[esi+eax]
    cmp al,'|'
    jne ParseVoteNextCharacter

    mov ecx,voteFieldIndex
    cmp ecx,2
    jae ParseVoteInvalid
    mov edx,voteScanIndex
    sub edx,voteFieldStarts[ecx*4]
    mov voteFieldLengths[ecx*4],edx
    inc ecx
    mov voteFieldIndex,ecx
    mov edx,voteScanIndex
    inc edx
    mov voteFieldStarts[ecx*4],edx
    jmp ParseVoteAdvance

ParseVoteNextCharacter:
    cmp al,0
    je ParseVoteInvalid

ParseVoteAdvance:
    inc voteScanIndex
    jmp ParseVoteScan

ParseVoteScanDone:
    cmp voteFieldIndex,2
    jne ParseVoteInvalid
    mov ecx,voteFieldIndex
    mov edx,lineLength
    sub edx,voteFieldStarts[ecx*4]
    mov voteFieldLengths[ecx*4],edx

    ; All three fields must be nonempty decimal DWORD values.
    cmp DWORD PTR [voteFieldLengths],1
    jb ParseVoteInvalid
    cmp DWORD PTR [voteFieldLengths],10
    ja ParseVoteInvalid
    cmp DWORD PTR [voteFieldLengths+4],1
    jb ParseVoteInvalid
    cmp DWORD PTR [voteFieldLengths+4],10
    ja ParseVoteInvalid
    cmp DWORD PTR [voteFieldLengths+8],1
    jb ParseVoteInvalid
    cmp DWORD PTR [voteFieldLengths+8],10
    ja ParseVoteInvalid

    mov eax,pLine
    mov edx,voteFieldStarts[0]
    add eax,edx
    INVOKE ParseUnsigned,eax,voteFieldLengths[0],ADDR voteParsedVoterID
    cmp eax,1
    jne ParseVoteInvalid
    cmp voteParsedVoterID,0
    je ParseVoteInvalid

    mov eax,pLine
    mov edx,voteFieldStarts[4]
    add eax,edx
    INVOKE ParseUnsigned,eax,voteFieldLengths[4],ADDR voteParsedFirstCandidateID
    cmp eax,1
    jne ParseVoteInvalid
    cmp voteParsedFirstCandidateID,0
    je ParseVoteInvalid

    mov eax,pLine
    mov edx,voteFieldStarts[8]
    add eax,edx
    INVOKE ParseUnsigned,eax,voteFieldLengths[8],ADDR voteParsedSecondCandidateID
    cmp eax,1
    jne ParseVoteInvalid
    cmp voteParsedSecondCandidateID,0
    je ParseVoteInvalid

    INVOKE FindVoterIndex,voteParsedVoterID,ADDR voteMatchedVoterIndex
    cmp eax,1
    jne ParseVoteInvalid

    INVOKE FindCandidateIndex,voteParsedFirstCandidateID,ADDR voteFirstCandidateIndex
    cmp eax,1
    jne ParseVoteInvalid

    INVOKE FindCandidateIndex,voteParsedSecondCandidateID,ADDR voteSecondCandidateIndex
    cmp eax,1
    jne ParseVoteInvalid

    ; A second vote record for a voter is inconsistent.
    mov eax,voteMatchedVoterIndex
    imul eax,SIZEOF Voter
    mov voteTempVoterOffset,eax
    lea edi,[voteTempVoters+eax]
    cmp DWORD PTR [edi+Voter.hasVoted],0
    jne ParseVoteInvalid

    ; Restore zero-based choices and mark this voter as participating.
    mov DWORD PTR [edi+Voter.hasVoted],1
    mov eax,voteFirstCandidateIndex
    mov [edi+Voter.firstChoice],eax
    mov eax,voteSecondCandidateIndex
    mov [edi+Voter.secondChoice],eax

    ; Count each individual choice. If both match, increment twice.
    mov eax,voteFirstCandidateIndex
    imul eax,SIZEOF Candidate
    lea edi,[voteTempCandidates+eax]
    inc DWORD PTR [edi+Candidate.voteCount]

    mov eax,voteSecondCandidateIndex
    imul eax,SIZEOF Candidate
    lea edi,[voteTempCandidates+eax]
    inc DWORD PTR [edi+Candidate.voteCount]

    mov eax,1
    ret

ParseVoteInvalid:
    xor eax,eax
    ret

ParseVoteLine ENDP

; =====================================================
; LoadVotes
; Reads votes.txt without modifying it. Any malformed or
; inconsistent row fails the entire load without changing live
; voter or candidate data. EAX = 1 on success, 0 on failure.
; =====================================================

LoadVotes PROC USES ebx ecx edx esi edi

    ; Validate table bounds before copying or searching fixed arrays.
    cmp voterCount,MAX_VOTERS
    ja LoadVotesFailed
    cmp candidateCount,MAX_CANDIDATES
    ja LoadVotesFailed

    INVOKE CreateFile,
        ADDR loadVotesFile,
        80000000h,       ; GENERIC_READ
        1,               ; FILE_SHARE_READ
        0,
        3,               ; OPEN_EXISTING
        80h,             ; FILE_ATTRIBUTE_NORMAL
        0

    cmp eax,0FFFFFFFFh
    je LoadVotesFailed
    mov fileHandle,eax
    mov votesBytesRead,0

LoadVotesReadLoop:
    mov eax,MAX_VOTES_FILE_SIZE+1
    sub eax,votesBytesRead
    mov votesReadRemaining,eax
    mov edx,votesBytesRead
    lea esi,votesReadBuffer
    add esi,edx
    INVOKE ReadFile,fileHandle,esi,votesReadRemaining,ADDR bytesTransferred,0
    cmp eax,0
    je LoadVotesReadError
    cmp bytesTransferred,0
    je LoadVotesReadComplete

    mov eax,votesBytesRead
    add eax,bytesTransferred
    mov votesBytesRead,eax
    cmp eax,MAX_VOTES_FILE_SIZE+1
    jae LoadVotesTooLarge
    jmp LoadVotesReadLoop

LoadVotesReadComplete:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0

    ; Stage copies of both tables, then reset only vote-related fields.
    mov eax,voterCount
    imul eax,SIZEOF Voter
    test eax,eax
    jz LoadVotesSkipVoterCopy
    mov ecx,eax
    mov esi,OFFSET voterRecords
    mov edi,OFFSET voteTempVoters
    cld
    rep movsb

LoadVotesSkipVoterCopy:
    mov ebx,0
LoadVotesResetVoterLoop:
    cmp ebx,voterCount
    jae LoadVotesCopyCandidates
    mov eax,ebx
    imul eax,SIZEOF Voter
    lea edi,[voteTempVoters+eax]
    mov DWORD PTR [edi+Voter.hasVoted],0
    mov DWORD PTR [edi+Voter.firstChoice],0
    mov DWORD PTR [edi+Voter.secondChoice],0
    inc ebx
    jmp LoadVotesResetVoterLoop

LoadVotesCopyCandidates:
    mov eax,candidateCount
    imul eax,SIZEOF Candidate
    test eax,eax
    jz LoadVotesSkipCandidateCopy
    mov ecx,eax
    mov esi,OFFSET candidateRecords
    mov edi,OFFSET voteTempCandidates
    rep movsb

LoadVotesSkipCandidateCopy:
    mov ebx,0
LoadVotesResetCandidateLoop:
    cmp ebx,candidateCount
    jae LoadVotesStartParsing
    mov eax,ebx
    imul eax,SIZEOF Candidate
    lea edi,[voteTempCandidates+eax]
    mov DWORD PTR [edi+Candidate.voteCount],0
    inc ebx
    jmp LoadVotesResetCandidateLoop

LoadVotesStartParsing:
    mov votesParsePosition,0
    mov votesFirstLine,1

LoadVotesLineLoop:
    mov eax,votesParsePosition
    cmp eax,votesBytesRead
    jae LoadVotesCommit

    mov votesLineStart,eax

LoadVotesFindLineEnd:
    mov eax,votesParsePosition
    cmp eax,votesBytesRead
    jae LoadVotesLineFound
    mov esi,OFFSET votesReadBuffer
    mov al,[esi+eax]
    cmp al,13
    je LoadVotesLineFound
    cmp al,10
    je LoadVotesLineFound
    inc votesParsePosition
    jmp LoadVotesFindLineEnd

LoadVotesLineFound:
    mov eax,votesParsePosition
    sub eax,votesLineStart
    mov votesLineLength,eax

    ; Consume CR, LF, or CRLF.
    mov eax,votesParsePosition
    cmp eax,votesBytesRead
    jae LoadVotesAfterLineEnding
    mov esi,OFFSET votesReadBuffer
    mov eax,votesParsePosition
    mov dl,[esi+eax]
    cmp dl,13
    je LoadVotesConsumeCR
    inc votesParsePosition
    jmp LoadVotesAfterLineEnding

LoadVotesConsumeCR:
    inc votesParsePosition
    mov eax,votesParsePosition
    cmp eax,votesBytesRead
    jae LoadVotesAfterLineEnding
    cmp BYTE PTR [esi+eax],10
    jne LoadVotesAfterLineEnding
    inc votesParsePosition

LoadVotesAfterLineEnding:
    cmp votesFirstLine,1
    jne LoadVotesDataLine
    mov eax,OFFSET votesReadBuffer
    add eax,votesLineStart
    INVOKE HeaderMatches,eax,votesLineLength,ADDR votesHeader,votesHeaderLength-2
    cmp eax,1
    jne LoadVotesInvalidData
    mov votesFirstLine,0
    jmp LoadVotesLineLoop

LoadVotesDataLine:
    ; Unlike registration loaders, vote files are transactional:
    ; blank, malformed, or inconsistent rows reject the whole file.
    cmp votesLineLength,0
    je LoadVotesInvalidData
    cmp votesLineLength,MAX_VOTE_LINE_SIZE
    ja LoadVotesInvalidData

    mov ecx,votesLineLength
    mov esi,OFFSET votesReadBuffer
    add esi,votesLineStart
    mov edi,OFFSET voteLineBuffer
    cld
    rep movsb
    mov BYTE PTR [edi],0

    INVOKE ParseVoteLine,ADDR voteLineBuffer,votesLineLength
    cmp eax,1
    jne LoadVotesInvalidData
    jmp LoadVotesLineLoop

LoadVotesCommit:
    ; The voter status saved in voters.txt must agree with the vote
    ; records. Reject mismatches instead of silently rewriting status.
    mov ebx,0
LoadVotesCheckSavedStatus:
    cmp ebx,voterCount
    jae LoadVotesCommitTables
    mov eax,ebx
    imul eax,SIZEOF Voter
    lea esi,[voterRecords+eax]
    lea edi,[voteTempVoters+eax]
    mov edx,[esi+Voter.hasVoted]
    cmp edx,[edi+Voter.hasVoted]
    jne LoadVotesInvalidData
    inc ebx
    jmp LoadVotesCheckSavedStatus

LoadVotesCommitTables:
    mov eax,voterCount
    imul eax,SIZEOF Voter
    test eax,eax
    jz LoadVotesCommitCandidates
    mov ecx,eax
    mov esi,OFFSET voteTempVoters
    mov edi,OFFSET voterRecords
    rep movsb

LoadVotesCommitCandidates:
    mov eax,candidateCount
    imul eax,SIZEOF Candidate
    test eax,eax
    jz LoadVotesSuccess
    mov ecx,eax
    mov esi,OFFSET voteTempCandidates
    mov edi,OFFSET candidateRecords
    rep movsb

LoadVotesSuccess:
    mov eax,1
    ret

LoadVotesTooLarge:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0
    jmp LoadVotesFailed

LoadVotesReadError:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0
    jmp LoadVotesFailed

LoadVotesInvalidData:
    jmp LoadVotesFailed

LoadVotesFailed:
    xor eax,eax
    ret

LoadVotes ENDP

; =====================================================
; LoadVoters
; Reads voters.txt without modifying it. Malformed data lines
; are skipped; oversized files or read errors leave memory intact.
; EAX = 1 on success, 0 on file/capacity error.
; =====================================================

LoadVoters PROC USES ebx ecx edx esi edi

    INVOKE CreateFile,
        ADDR loadVoterFile,
        80000000h,       ; GENERIC_READ
        1,               ; FILE_SHARE_READ
        0,
        3,               ; OPEN_EXISTING
        80h,             ; FILE_ATTRIBUTE_NORMAL
        0

    cmp eax,0FFFFFFFFh
    je LoadVotersFailed
    mov fileHandle,eax
    mov voterBytesRead,0

LoadVotersReadLoop:
    mov eax,MAX_VOTER_FILE_SIZE+1
    sub eax,voterBytesRead
    mov voterReadRemaining,eax
    mov edx,voterBytesRead
    lea esi,voterReadBuffer
    add esi,edx
    INVOKE ReadFile,fileHandle,esi,voterReadRemaining,ADDR bytesTransferred,0
    cmp eax,0
    je LoadVotersReadError
    cmp bytesTransferred,0
    je LoadVotersReadComplete

    mov eax,voterBytesRead
    add eax,bytesTransferred
    mov voterBytesRead,eax
    cmp eax,MAX_VOTER_FILE_SIZE+1
    jae LoadVotersTooLarge
    jmp LoadVotersReadLoop

LoadVotersReadComplete:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0
    mov voterTempCount,0
    mov voterParsePosition,0
    mov voterFirstLine,1

LoadVotersLineLoop:
    mov eax,voterParsePosition
    cmp eax,voterBytesRead
    jae LoadVotersCommit

    mov voterLineStart,eax

LoadVotersFindLineEnd:
    mov eax,voterParsePosition
    cmp eax,voterBytesRead
    jae LoadVotersLineFound
    mov esi,OFFSET voterReadBuffer
    mov al,[esi+eax]
    cmp al,13
    je LoadVotersLineFound
    cmp al,10
    je LoadVotersLineFound
    inc voterParsePosition
    jmp LoadVotersFindLineEnd

LoadVotersLineFound:
    mov eax,voterParsePosition
    sub eax,voterLineStart
    mov voterLineLength,eax

    ; Consume CR, LF, or CRLF.
    mov eax,voterParsePosition
    cmp eax,voterBytesRead
    jae LoadVotersAfterLineEnding
    mov esi,OFFSET voterReadBuffer
    mov eax,voterParsePosition
    mov dl,[esi+eax]
    cmp dl,13
    je LoadVotersConsumeCR
    inc voterParsePosition
    jmp LoadVotersAfterLineEnding

LoadVotersConsumeCR:
    inc voterParsePosition
    mov eax,voterParsePosition
    cmp eax,voterBytesRead
    jae LoadVotersAfterLineEnding
    cmp BYTE PTR [esi+eax],10
    jne LoadVotersAfterLineEnding
    inc voterParsePosition

LoadVotersAfterLineEnding:
    cmp voterFirstLine,1
    jne LoadVotersDataLine
    mov eax,OFFSET voterReadBuffer
    add eax,voterLineStart
    INVOKE HeaderMatches,eax,voterLineLength,ADDR voterHeader,voterHeaderLength-2
    cmp eax,1
    jne LoadVotersFailed
    mov voterFirstLine,0
    jmp LoadVotersLineLoop

LoadVotersDataLine:
    cmp voterLineLength,0
    je LoadVotersLineLoop
    cmp voterLineLength,MAX_VOTER_LINE_SIZE
    ja LoadVotersFailed

    mov ecx,voterLineLength
    mov esi,OFFSET voterReadBuffer
    add esi,voterLineStart
    mov edi,OFFSET voterLineBuffer
    cld
    rep movsb
    mov BYTE PTR [edi],0

    INVOKE ParseVoterLine,ADDR voterLineBuffer,voterLineLength,ADDR voterTempRecord
    cmp eax,1
    jne LoadVotersFailed

    ; IDs are allocated consecutively by registration. Reject duplicate
    ; or missing IDs so generated IDs and menu indexing remain consistent.
    mov eax,voterTempCount
    inc eax
    cmp eax,DWORD PTR [voterTempRecord+Voter.voterID]
    jne LoadVotersFailed

    mov eax,voterTempCount
    cmp eax,MAX_VOTERS
    jae LoadVotersTooMany
    imul eax,SIZEOF Voter
    lea edi,[voterTempRecords+eax]
    mov esi,OFFSET voterTempRecord
    mov ecx,SIZEOF Voter
    rep movsb
    inc voterTempCount
    jmp LoadVotersLineLoop

LoadVotersCommit:
    mov eax,voterTempCount
    mov voterCount,eax
    imul eax,SIZEOF Voter
    test eax,eax
    jz LoadVotersSuccess
    mov ecx,eax
    mov esi,OFFSET voterTempRecords
    mov edi,OFFSET voterRecords
    rep movsb

LoadVotersSuccess:
    mov eax,1
    ret

LoadVotersTooLarge:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0
    jmp LoadVotersFailed

LoadVotersTooMany:
    jmp LoadVotersFailed

LoadVotersReadError:
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0

LoadVotersFailed:
    xor eax,eax
    ret

LoadVoters ENDP

; =====================================================
; WriteText
; Writes a buffer to the currently opened file.
; =====================================================

WriteText PROC USES ebx,
    pBuffer:DWORD,
    textLength:DWORD

    INVOKE WriteFile,
        fileHandle,
        pBuffer,
        textLength,
        ADDR bytesTransferred,
        0

    cmp eax, 1
    jne WriteTextFailed

    mov eax,textLength
    cmp bytesTransferred,eax
    jne WriteTextFailed

    mov eax, 1
    ret

WriteTextFailed:
    xor eax, eax
    ret

WriteText ENDP

; Close and discard an incomplete temporary save. The destination file
; has not been touched at this point.
AbortTempSave PROC USES ebx,
    pTempFile:PTR BYTE

    cmp fileHandle,0
    je AbortTempDelete
    INVOKE CloseHandle,fileHandle
    mov fileHandle,0

AbortTempDelete:
    INVOKE DeleteFileA,pTempFile
    xor eax,eax
    ret

AbortTempSave ENDP

; Flush and close the fully serialized temporary file, then atomically
; replace its destination on the same volume.
FinishTempSave PROC USES ebx,
    pTempFile:PTR BYTE,
    pDestination:PTR BYTE

    INVOKE FlushFileBuffers,fileHandle
    cmp eax,1
    jne FinishTempSaveFailed

    INVOKE CloseHandle,fileHandle
    cmp eax,1
    jne FinishTempSaveCloseFailed
    mov fileHandle,0

    INVOKE MoveFileExA,pTempFile,pDestination,SAVE_MOVE_FLAGS
    cmp eax,1
    jne FinishTempSaveFailed

FinishTempSaveSuccess:
    mov eax,1
    ret

FinishTempSaveCloseFailed:
    ; Try closing again during cleanup; the original remains untouched.
    INVOKE AbortTempSave,pTempFile
    xor eax,eax
    ret

FinishTempSaveFailed:
    INVOKE AbortTempSave,pTempFile
    xor eax,eax
    ret

FinishTempSave ENDP


; =====================================================
; WriteNumber
; Converts an unsigned integer to ASCII and writes it.
; =====================================================

WriteNumber PROC USES ebx ecx edx edi,
    numberValue:DWORD

    mov eax, numberValue
    lea edi, numberBuffer + 11
    xor ecx, ecx

    cmp eax, 0
    jne ConvertNumber

    dec edi
    mov BYTE PTR [edi], '0'
    mov ecx, 1
    jmp NumberReady

ConvertNumber:

    mov ebx, 10

NumberLoop:

    xor edx, edx
    div ebx

    add dl, '0'
    dec edi
    mov [edi], dl

    inc ecx

    test eax, eax
    jnz NumberLoop

NumberReady:

    INVOKE WriteText, edi, ecx

    ret

WriteNumber ENDP


; =====================================================
; SaveVoters
; Saves all registered voters into voters.txt
; =====================================================

SaveVoters PROC USES ebx ecx esi edi

    ; Build a complete temporary file before replacing voters.txt.
    mov fileHandle,0

    INVOKE CreateFile,
        ADDR votersTempFile,
        40000000h,
        1,
        0,
        2,
        80h,
        0

    cmp eax, 0FFFFFFFFh
    je SaveVotersFailed

    mov fileHandle, eax

    ; Write header

    INVOKE WriteText,
        ADDR voterHeader,
        voterHeaderLength

    cmp eax, 1
    jne SaveVotersCloseFailed

    ; Start voter array traversal

    mov ebx, 0

VoterSaveLoop:

    cmp ebx, voterCount
    jae SaveVotersComplete

    ; Calculate voter address

    mov eax, ebx
    imul eax, SIZEOF Voter

    lea esi, [voterRecords + eax]

    ; Voter ID

    INVOKE WriteNumber, [esi + Voter.voterID]

    cmp eax, 1
    jne SaveVotersCloseFailed

    ; Separator

    mov BYTE PTR writeBuffer, '|'

    INVOKE WriteText, ADDR writeBuffer, 1

    cmp eax, 1
    jne SaveVotersCloseFailed

    ; Voter name length

    lea edi, [esi + Voter.voterName]
    xor ecx, ecx

NameLengthLoop:

    cmp BYTE PTR [edi + ecx], 0
    je NameLengthReady

    inc ecx
    cmp ecx, NAME_SIZE
    jb NameLengthLoop

NameLengthReady:

    INVOKE WriteText, edi, ecx

    cmp eax, 1
    jne SaveVotersCloseFailed

    ; Separator

    mov BYTE PTR writeBuffer, '|'

    INVOKE WriteText, ADDR writeBuffer, 1

    cmp eax, 1
    jne SaveVotersCloseFailed

    ; Age

    INVOKE WriteNumber, [esi + Voter.age]

    cmp eax, 1
    jne SaveVotersCloseFailed

    ; Separator

    mov BYTE PTR writeBuffer, '|'

    INVOKE WriteText, ADDR writeBuffer, 1

    cmp eax, 1
    jne SaveVotersCloseFailed

    ; CNIC (13 characters)

    INVOKE WriteText,
        ADDR [esi + Voter.cnic],
        13

    cmp eax, 1
    jne SaveVotersCloseFailed

    ; Separator

    mov BYTE PTR writeBuffer, '|'

    INVOKE WriteText, ADDR writeBuffer, 1

    cmp eax, 1
    jne SaveVotersCloseFailed

    ; HasVoted

    INVOKE WriteNumber, [esi + Voter.hasVoted]

    cmp eax, 1
    jne SaveVotersCloseFailed

    ; New line

    mov BYTE PTR writeBuffer, 13
    mov BYTE PTR writeBuffer+1, 10

    INVOKE WriteText, ADDR writeBuffer, 2

    cmp eax, 1
    jne SaveVotersCloseFailed

    inc ebx
    jmp VoterSaveLoop


SaveVotersComplete:

    INVOKE FinishTempSave,ADDR votersTempFile,ADDR saveFileName
    ret


SaveVotersCloseFailed:

    INVOKE AbortTempSave,ADDR votersTempFile
    ret

SaveVotersFailed:

    xor eax, eax
    ret

SaveVoters ENDP

WriteField PROC USES ecx edi,
    pField:DWORD,
    maxLength:DWORD

    mov edi,pField
    xor ecx,ecx

FieldLengthLoop:
    cmp ecx,maxLength
    jae FieldLengthReady

    cmp BYTE PTR [edi+ecx],0
    je FieldLengthReady

    inc ecx
    jmp FieldLengthLoop

FieldLengthReady:
    INVOKE WriteText,pField,ecx
    ret

WriteField ENDP

SaveParties PROC USES ebx esi

    ; Build a complete temporary file before replacing parties.txt.
    mov fileHandle,0
    INVOKE CreateFile,ADDR partiesTempFile,40000000h,1,0,2,80h,0

    cmp eax,0FFFFFFFFh
    je SavePartiesFailed

    mov fileHandle,eax

    ; Write header
    INVOKE WriteText,ADDR partyHeader,partyHeaderLength

    cmp eax,1
    jne SavePartiesCloseFailed

    mov ebx,0

PartySaveLoop:

    cmp ebx,partyCount
    jae SavePartiesComplete

    ; Calculate current Party record address
    mov eax,ebx
    imul eax,SIZEOF Party
    lea esi,[partyRecords+eax]

    ; Party ID
    INVOKE WriteNumber,[esi+Party.partyID]
    cmp eax,1
    jne SavePartiesCloseFailed

    ; Separator
    mov BYTE PTR writeBuffer,'|'
    INVOKE WriteText,ADDR writeBuffer,1
    cmp eax,1
    jne SavePartiesCloseFailed

    ; Party Name
    lea eax,[esi+Party.partyName]
    INVOKE WriteField,eax,PARTY_SIZE
    cmp eax,1
    jne SavePartiesCloseFailed

    ; Separator
    mov BYTE PTR writeBuffer,'|'
    INVOKE WriteText,ADDR writeBuffer,1
    cmp eax,1
    jne SavePartiesCloseFailed

    ; Abbreviation
    lea eax,[esi+Party.abbreviation]
    INVOKE WriteField,eax,10
    cmp eax,1
    jne SavePartiesCloseFailed

    ; Separator
    mov BYTE PTR writeBuffer,'|'
    INVOKE WriteText,ADDR writeBuffer,1
    cmp eax,1
    jne SavePartiesCloseFailed

    ; Party Symbol
    lea eax,[esi+Party.partySymbol]
    INVOKE WriteField,eax,20
    cmp eax,1
    jne SavePartiesCloseFailed

    ; New line
    mov BYTE PTR writeBuffer,13
    mov BYTE PTR writeBuffer+1,10

    INVOKE WriteText,ADDR writeBuffer,2
    cmp eax,1
    jne SavePartiesCloseFailed

    inc ebx
    jmp PartySaveLoop

SavePartiesComplete:

    INVOKE FinishTempSave,ADDR partiesTempFile,ADDR partyFileName
    ret

SavePartiesCloseFailed:

    INVOKE AbortTempSave,ADDR partiesTempFile
    ret

SavePartiesFailed:

    xor eax,eax
    ret

SaveParties ENDP

SaveCandidates PROC USES ebx esi

    ; Build a complete temporary file before replacing candidates.txt.
    mov fileHandle,0
    INVOKE CreateFile,ADDR candidateTempFile,40000000h,1,0,2,80h,0

    cmp eax,0FFFFFFFFh
    je SaveCandidatesFailed

    mov fileHandle,eax

    ; Write header
    INVOKE WriteText,ADDR candidateHeader,candidateHeaderLength

    cmp eax,1
    jne SaveCandidatesCloseFailed

    mov ebx,0

CandidateSaveLoop:

    cmp ebx,candidateCount
    jae SaveCandidatesComplete

    ; Calculate candidate record address
    mov eax,ebx
    imul eax,SIZEOF Candidate
    lea esi,[candidateRecords+eax]

    ; Candidate ID
    INVOKE WriteNumber,[esi+Candidate.candidateID]
    cmp eax,1
    jne SaveCandidatesCloseFailed

    ; Separator
    mov BYTE PTR writeBuffer,'|'
    INVOKE WriteText,ADDR writeBuffer,1
    cmp eax,1
    jne SaveCandidatesCloseFailed

    ; Candidate Name
    lea eax,[esi+Candidate.candidateName]
    INVOKE WriteField,eax,NAME_SIZE
    cmp eax,1
    jne SaveCandidatesCloseFailed

    ; Separator
    mov BYTE PTR writeBuffer,'|'
    INVOKE WriteText,ADDR writeBuffer,1
    cmp eax,1
    jne SaveCandidatesCloseFailed

    ; Candidate Age
    INVOKE WriteNumber,[esi+Candidate.age]
    cmp eax,1
    jne SaveCandidatesCloseFailed

    ; Separator
    mov BYTE PTR writeBuffer,'|'
    INVOKE WriteText,ADDR writeBuffer,1
    cmp eax,1
    jne SaveCandidatesCloseFailed

    ; Party ID
    INVOKE WriteNumber,[esi+Candidate.partyID]
    cmp eax,1
    jne SaveCandidatesCloseFailed

    ; New line
    mov BYTE PTR writeBuffer,13
    mov BYTE PTR writeBuffer+1,10

    INVOKE WriteText,ADDR writeBuffer,2
    cmp eax,1
    jne SaveCandidatesCloseFailed

    inc ebx
    jmp CandidateSaveLoop

SaveCandidatesComplete:

    INVOKE FinishTempSave,ADDR candidateTempFile,ADDR candidateFileName
    ret

SaveCandidatesCloseFailed:

    INVOKE AbortTempSave,ADDR candidateTempFile
    ret

SaveCandidatesFailed:

    xor eax,eax
    ret

SaveCandidates ENDP

SaveVotes PROC USES ebx esi edi

    ; Build a complete temporary file before replacing votes.txt.
    mov fileHandle,0
    INVOKE CreateFile,ADDR votesTempFile,40000000h,1,0,2,80h,0

    cmp eax,0FFFFFFFFh
    je SaveVotesFailed

    mov fileHandle,eax

    ; Write header

    INVOKE WriteText,ADDR votesHeader,votesHeaderLength

    cmp eax,1
    jne SaveVotesCloseFailed

    mov ebx,0

VoteSaveLoop:

    cmp ebx,voterCount
    jae SaveVotesComplete

    ; Calculate voter record address

    mov eax,ebx
    imul eax,SIZEOF Voter
    lea esi,[voterRecords+eax]

    ; Save only voters who have voted

    cmp DWORD PTR [esi+Voter.hasVoted],1
    jne NextVoter

    ; Write Voter ID

    INVOKE WriteNumber,[esi+Voter.voterID]
    cmp eax,1
    jne SaveVotesCloseFailed

    ; Separator

    mov BYTE PTR writeBuffer,'|'
    INVOKE WriteText,ADDR writeBuffer,1
    cmp eax,1
    jne SaveVotesCloseFailed

    ; First choice index

    mov eax,[esi+Voter.firstChoice]

    cmp eax,candidateCount
    jae SaveVotesCloseFailed

    imul eax,SIZEOF Candidate
    lea edi,[candidateRecords+eax]

    ; Save actual Candidate ID

    INVOKE WriteNumber,[edi+Candidate.candidateID]
    cmp eax,1
    jne SaveVotesCloseFailed

    ; Separator

    mov BYTE PTR writeBuffer,'|'
    INVOKE WriteText,ADDR writeBuffer,1
    cmp eax,1
    jne SaveVotesCloseFailed

    ; Second choice index

    mov eax,[esi+Voter.secondChoice]

    cmp eax,candidateCount
    jae SaveVotesCloseFailed

    imul eax,SIZEOF Candidate
    lea edi,[candidateRecords+eax]

    ; Save actual Candidate ID

    INVOKE WriteNumber,[edi+Candidate.candidateID]
    cmp eax,1
    jne SaveVotesCloseFailed

    ; New line

    mov BYTE PTR writeBuffer,13
    mov BYTE PTR writeBuffer+1,10

    INVOKE WriteText,ADDR writeBuffer,2
    cmp eax,1
    jne SaveVotesCloseFailed

NextVoter:

    inc ebx
    jmp VoteSaveLoop

SaveVotesComplete:

    INVOKE FinishTempSave,ADDR votesTempFile,ADDR votesFileName
    ret

SaveVotesCloseFailed:

    INVOKE AbortTempSave,ADDR votesTempFile
    ret

SaveVotesFailed:

    xor eax,eax
    ret

SaveVotes ENDP

END
