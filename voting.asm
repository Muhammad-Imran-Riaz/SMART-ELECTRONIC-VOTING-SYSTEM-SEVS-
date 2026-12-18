; ==========================================
; SEVS - Voting Module
; ==========================================

.386

option casemap:none

INCLUDE Irvine32.inc
INCLUDE constants.inc
INCLUDE structures.inc
INCLUDE prototypes.inc
PUBLIC CastTwoVotes

.code

CastTwoVotes PROC USES esi edi ebx edx,
    pVoter:PTR Voter,
    pCandidates:PTR Candidate,
    candidateCount:DWORD,
    firstIndex:DWORD,
    secondIndex:DWORD

    mov edi, pVoter
    mov esi, pCandidates

    ; Check if voter has already voted

    cmp DWORD PTR [edi + Voter.hasVoted], 0
    jne VoteRejected

    ; Validate first candidate index

    mov eax, firstIndex
    cmp eax, candidateCount
    jae VoteRejected

    ; Validate second candidate index

    mov eax, secondIndex
    cmp eax, candidateCount
    jae VoteRejected

    ; First vote

    mov eax, firstIndex
    imul eax, SIZEOF Candidate

    add eax, Candidate.voteCount
    inc DWORD PTR [esi + eax]

    ; Second vote
    ; Same candidate is allowed.

    mov eax, secondIndex
    imul eax, SIZEOF Candidate

    add eax, Candidate.voteCount
    inc DWORD PTR [esi + eax]

    ; Store both choices

    mov eax, firstIndex
    mov DWORD PTR [edi + Voter.firstChoice], eax

    mov eax, secondIndex
    mov DWORD PTR [edi + Voter.secondChoice], eax

    ; Mark voter as completed

    mov DWORD PTR [edi + Voter.hasVoted], 1

    mov eax, 1
    ret

VoteRejected:

    mov eax, 0
    ret

CastTwoVotes ENDP

END