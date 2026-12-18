; ==========================================
; SEVS - Data Structures
; ==========================================

INCLUDE constants.inc

Voter STRUCT
    voterID         DWORD ?
    age             DWORD ?
    hasVoted        DWORD ?
    firstChoice     DWORD ?
    secondChoice    DWORD ?
    voterName       BYTE NAME_SIZE DUP(?)
    cnic            BYTE CNIC_SIZE DUP(?)
Voter ENDS


Candidate STRUCT
    candidateID DWORD ?
    age DWORD ?
    voteCount DWORD ?
    partyID DWORD ?
    candidateName BYTE NAME_SIZE DUP(?)
    partyName BYTE PARTY_SIZE DUP(?)
    cnic BYTE CNIC_SIZE DUP(?)
Candidate ENDS


Party STRUCT
    partyID         DWORD ?
    partyName       BYTE PARTY_SIZE DUP(?)
    abbreviation    BYTE 10 DUP(?)
    partySymbol     BYTE 20 DUP(?)
Party ENDS