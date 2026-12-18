
; =====================================================
; SEVS - ELECTION RESULTS MODULE
; MASM32 + Irvine32
; Backend: 32-bit Assembly
; =====================================================

.386
option casemap:none

INCLUDE Irvine32.inc
INCLUDE constants.inc
INCLUDE structures.inc
INCLUDE prototypes.inc

EXTERN candidateRecords:BYTE
EXTERN candidateCount:DWORD
EXTERN partyRecords:BYTE
EXTERN partyCount:DWORD

PUBLIC CalculateElectionResults
PUBLIC DetermineWinner
PUBLIC CalculateWinningMargin
PUBLIC DisplayElectionResults

.data

highestVoteCount DWORD 0
secondHighestVoteCount DWORD 0
winnerIndex DWORD 0FFFFFFFFh
winnerCount DWORD 0
winningMargin DWORD 0

resultsIndex DWORD 0
partySearchIndex DWORD 0
symbolFound DWORD 0

resultsTitle BYTE 13,10,
"========================================",13,10,
"          ELECTION RESULTS",13,10,
"========================================",13,10,0

noCandidatesMsg BYTE "No candidates registered.",13,10,0
noVotesMsg BYTE "No votes have been cast yet.",13,10,0

candidateLabel BYTE 13,10,"Candidate: ",0
partyLabel BYTE " | Party: ",0
symbolLabel BYTE " | Symbol: ",0
votesLabel BYTE " | Votes: ",0

winnerMsg BYTE 13,10,13,10,
"===== ELECTION WINNER =====",13,10,0

winnerNameLabel BYTE "Winner: ",0
winnerPartyLabel BYTE "Party: ",0
winnerSymbolLabel BYTE "Symbol: ",0
winnerVotesLabel BYTE "Total Votes: ",0
marginLabel BYTE "Winning Margin: ",0

tieMsg BYTE 13,10,
"RESULT: ELECTION TIED. No single winner.",13,10,0

noWinnerMsg BYTE 13,10,
"RESULT: No winner because no votes were cast.",13,10,0

unknownSymbolMsg BYTE "Not available",0

.code

; =====================================================
; DETERMINE WINNER
; Finds highest votes, second highest and tie count.
; EAX = 1 if unique winner exists, otherwise 0.
; =====================================================

DetermineWinner PROC USES ebx ecx esi

    mov highestVoteCount, 0
    mov secondHighestVoteCount, 0
    mov winnerIndex, 0FFFFFFFFh
    mov winnerCount, 0

    mov ebx, 0

WinnerScanLoop:

    cmp ebx, candidateCount
    jae WinnerScanComplete

    mov eax, ebx
    imul eax, SIZEOF Candidate
    lea esi, [candidateRecords + eax]

    mov eax, [esi + Candidate.voteCount]

    cmp eax, highestVoteCount
    ja NewHighest

    je EqualHighest

    cmp eax, secondHighestVoteCount
    ja NewSecondHighest

    jmp WinnerNextCandidate

NewHighest:

    mov edx, highestVoteCount
    mov secondHighestVoteCount, edx

    mov highestVoteCount, eax
    mov winnerIndex, ebx
    mov winnerCount, 1

    jmp WinnerNextCandidate

EqualHighest:

    mov edx, highestVoteCount
    mov secondHighestVoteCount, edx

    inc winnerCount
    jmp WinnerNextCandidate

NewSecondHighest:

    mov secondHighestVoteCount, eax

WinnerNextCandidate:

    inc ebx
    jmp WinnerScanLoop

WinnerScanComplete:

    cmp highestVoteCount, 0
    je NoUniqueWinner

    cmp winnerCount, 1
    jne NoUniqueWinner

    mov eax, 1
    ret

NoUniqueWinner:

    xor eax, eax
    ret

DetermineWinner ENDP


; =====================================================
; CALCULATE WINNING MARGIN
; Margin = Highest votes - Second highest votes.
; =====================================================

CalculateWinningMargin PROC

    mov winningMargin, 0

    mov eax, highestVoteCount
    cmp eax, secondHighestVoteCount
    jb MarginComplete

    sub eax, secondHighestVoteCount
    mov winningMargin, eax

MarginComplete:

    mov eax, winningMargin
    ret

CalculateWinningMargin ENDP


; =====================================================
; CALCULATE ELECTION RESULTS
; =====================================================

CalculateElectionResults PROC

    call DetermineWinner
    call CalculateWinningMargin

    mov eax, 1
    ret

CalculateElectionResults ENDP


; =====================================================
; DISPLAY ELECTION RESULTS
; Intended to be called through Admin Dashboard only.
; =====================================================

DisplayElectionResults PROC USES ebx ecx edx esi edi

    mov edx, OFFSET resultsTitle
    call WriteString

    cmp candidateCount, 0
    je DisplayNoCandidates

    call CalculateElectionResults

    ; Display every candidate's results.

    mov resultsIndex, 0

DisplayCandidateLoop:

    mov eax, resultsIndex
    cmp eax, candidateCount
    jae DisplayElectionOutcome

    mov eax, resultsIndex
    imul eax, SIZEOF Candidate
    lea esi, [candidateRecords + eax]

    mov edx, OFFSET candidateLabel
    call WriteString

    lea edx, [esi + Candidate.candidateName]
    call WriteString

    mov edx, OFFSET partyLabel
    call WriteString

    lea edx, [esi + Candidate.partyName]
    call WriteString

    mov edx, OFFSET symbolLabel
    call WriteString

    ; Find party symbol using Candidate.partyID.

    mov eax, [esi + Candidate.partyID]
    mov partySearchIndex, 0
    mov symbolFound, 0

FindPartySymbol:

    mov eax, partySearchIndex
    cmp eax, partyCount
    jae PartySymbolNotFound

    mov eax, partySearchIndex
    imul eax, SIZEOF Party
    lea edi, [partyRecords + eax]

    mov eax, [esi + Candidate.partyID]
    cmp eax, [edi + Party.partyID]
    je PartySymbolFound

    inc partySearchIndex
    jmp FindPartySymbol

PartySymbolFound:

    lea edx, [edi + Party.partySymbol]
    call WriteString

    mov symbolFound, 1
    jmp DisplayCandidateVotes

PartySymbolNotFound:

    mov edx, OFFSET unknownSymbolMsg
    call WriteString

DisplayCandidateVotes:

    mov edx, OFFSET votesLabel
    call WriteString

    ; Recalculate candidate address after calls.

    mov eax, resultsIndex
    imul eax, SIZEOF Candidate
    lea esi, [candidateRecords + eax]

    mov eax, [esi + Candidate.voteCount]
    call WriteDec
    call Crlf

    inc resultsIndex
    jmp DisplayCandidateLoop


DisplayElectionOutcome:

    ; No votes: no winner or tie.

    cmp highestVoteCount, 0
    je DisplayNoVotes

    ; More than one candidate has highest votes.

    cmp winnerCount, 1
    ja DisplayTie

    ; Unique winner.

    mov edx, OFFSET winnerMsg
    call WriteString

    mov edx, OFFSET winnerNameLabel
    call WriteString

    mov eax, winnerIndex
    imul eax, SIZEOF Candidate
    lea esi, [candidateRecords + eax]

    lea edx, [esi + Candidate.candidateName]
    call WriteString
    call Crlf

    mov edx, OFFSET winnerPartyLabel
    call WriteString

    lea edx, [esi + Candidate.partyName]
    call WriteString
    call Crlf

    mov edx, OFFSET winnerSymbolLabel
    call WriteString

    ; Find winner's party symbol.

    mov eax, [esi + Candidate.partyID]
    mov partySearchIndex, 0

FindWinnerParty:

    mov eax, partySearchIndex
    cmp eax, partyCount
    jae WinnerSymbolMissing

    mov eax, partySearchIndex
    imul eax, SIZEOF Party
    lea edi, [partyRecords + eax]

    mov eax, [esi + Candidate.partyID]
    cmp eax, [edi + Party.partyID]
    je WinnerSymbolFound

    inc partySearchIndex
    jmp FindWinnerParty

WinnerSymbolFound:

    lea edx, [edi + Party.partySymbol]
    call WriteString
    jmp DisplayWinnerVoteDetails

WinnerSymbolMissing:

    mov edx, OFFSET unknownSymbolMsg
    call WriteString

DisplayWinnerVoteDetails:

    call Crlf

    mov edx, OFFSET winnerVotesLabel
    call WriteString

    mov eax, highestVoteCount
    call WriteDec
    call Crlf

    mov edx, OFFSET marginLabel
    call WriteString

    mov eax, winningMargin
    call WriteDec
    call Crlf

    ret


DisplayTie:

    mov edx, OFFSET tieMsg
    call WriteString

    ret


DisplayNoVotes:

    mov edx, OFFSET noWinnerMsg
    call WriteString

    ret


DisplayNoCandidates:

    mov edx, OFFSET noCandidatesMsg
    call WriteString

    ret

DisplayElectionResults ENDP

END
