
; ==========================================
; SEVS - Procedure Prototypes
; ==========================================

INCLUDE structures.inc

ValidateAge PROTO,
    ageValue:DWORD,
    minimumAge:DWORD

CastTwoVotes PROTO,
    pVoter:PTR Voter,
    pCandidates:PTR Candidate,
    candidateCount:DWORD,
    firstIndex:DWORD,
    secondIndex:DWORD

RegisterVoter PROTO
RegisterParty PROTO
RegisterCandidate PROTO

AuthenticateVoter PROTO
AuthenticateAdmin PROTO

InitializeDatabase PROTO
SaveVoters PROTO
SaveParties PROTO
SaveCandidates PROTO
SaveVotes PROTO

LoadVoters PROTO
LoadParties PROTO
LoadCandidates PROTO
LoadVotes PROTO

BeginVoteTransaction PROTO STDCALL
CreateVoteBackups PROTO STDCALL

WriteTransactionJournal PROTO STDCALL,
    pJournalText:PTR BYTE,
    journalLength:DWORD

CommitVoteTransaction PROTO STDCALL
RollbackVoteTransaction PROTO STDCALL
RecoverVoteTransaction PROTO STDCALL
CleanupVoteTransaction PROTO STDCALL

CalculateElectionResults PROTO
DetermineWinner PROTO
CalculateWinningMargin PROTO
DisplayElectionResults PROTO
