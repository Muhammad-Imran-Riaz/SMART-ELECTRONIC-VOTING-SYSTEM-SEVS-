; =====================================================
; SMART ELECTRONIC VOTING SYSTEM
; SEVS - COAL Semester Project Fall 2026
; MASM32 + Irvine32
; Backend: 32-bit x86 Assembly
; =====================================================

.386
option casemap:none

INCLUDE Irvine32.inc
INCLUDE structures.inc
INCLUDE prototypes.inc
EXTERN voterRecords:BYTE
EXTERN voterCount:DWORD
EXTERN partyRecords:BYTE
EXTERN partyCount:DWORD
EXTERN candidateRecords:BYTE
EXTERN candidateCount:DWORD

EXTERN authenticatedVoterIndex:DWORD
EXTERN isAuthenticated:DWORD
EXTERN isAdminAuthenticated:DWORD

; Screen helper: applies a full-console background and prints a centered-style title.
; Irvine32 SetTextColor uses foreground + (background * 16).
SCREEN MACRO titleLabel, colorAttribute
    mov eax, colorAttribute
    call SetTextColor
    call Clrscr
    mov edx, OFFSET titleLabel
    call WriteString
    call Crlf
    call Crlf
ENDM

.data
    mainTitle BYTE 13,10,
    "                                          SMART ELECTRONIC VOTING SYSTEM",13,10,
    "                                     ==========================================",13,10,0

    voterRegTitle BYTE 13,10,
    "                                              VOTER REGISTRATION",13,10,
    "                                     ==========================================",13,10,0

    partyRegTitle BYTE 13,10,
    "                                          POLITICAL PARTY REGISTRATION",13,10,
    "                                     ==========================================",13,10,0

    candidateRegTitle BYTE 13,10,
    "                                            CANDIDATE REGISTRATION",13,10,
    "                                     ==========================================",13,10,0

    voterLoginTitle BYTE 13,10,
    "                                             VOTER AUTHENTICATION",13,10,
    "                                     ==========================================",13,10,0

    votingScreenTitle BYTE 13,10,
    "                                                   VOTING PANEL",13,10,
    "                                     ==========================================",13,10,0

    adminLoginTitle BYTE 13,10,
    "                                              ADMINISTRATOR LOGIN",13,10,
    "                                     ==========================================",13,10,0

    adminDashTitle BYTE 13,10,
    "                                           ADMINISTRATOR DASHBOARD",13,10,
    "                                     ==========================================",13,10,0

    resultsTitle BYTE 13,10,
    "                                       OFFICIAL ELECTION RESULTS",13,10,
    "                                    ==========================================",13,10,0


 menuMsg BYTE 13,10,
"                                     ==========================================",13,10,
"                                     *      SMART ELECTRONIC VOTING SYSTEM    *",13,10,
"                                     ==========================================",13,10,
"1. Register New Voter",13,10,
"2. Register Political Party",13,10,
"3. Register Candidate",13,10,
"4. Voter Authentication & Voting",13,10,
"5. Admin Login",13,10,
"0. Exit",13,10,
"Select option: ",0


adminMenuMsg BYTE 13,10,
"===== ADMIN DASHBOARD =====",13,10,
"1. View Election Results",13,10,
"0. Logout",13,10,
"Select option: ",0

adminLoginFailedMsg BYTE 13,10,
"Admin login failed. Access denied.",13,10,0

adminAccessDeniedMsg BYTE 13,10,
"Access denied. Admin authentication required.",13,10,0

adminInvalidOptionMsg BYTE 13,10,
"Invalid Admin Dashboard option!",13,10,0
agePrompt BYTE "Enter age: ",0

eligibleMsg BYTE 13,10,
"Eligibility confirmed!",13,10,0

rejectedMsg BYTE 13,10,
"Age requirement not satisfied!",13,10,0

invalidMsg BYTE "Invalid menu option!",13,10,0

exitMsg BYTE 13,10,
"SEVS Assembly Engine Closed.",13,10,0

saveVoterErrorMsg BYTE "ERROR: Voter registration was not saved; it has been rolled back.",13,10,0
savePartyErrorMsg BYTE "ERROR: Party registration was not saved; it has been rolled back.",13,10,0
saveCandidateErrorMsg BYTE "ERROR: Candidate registration was not saved; it has been rolled back.",13,10,0
voterSavedMsg BYTE 13,10,"Voter registered and saved successfully. Voter ID: ",0
partySavedMsg BYTE 13,10,"Party registered and saved successfully. Party ID: ",0
candidateSavedMsg BYTE 13,10,"Candidate registered and saved successfully. Candidate ID: ",0
voteSaveErrorMsg BYTE "ERROR: Could not save voting records!",0
voteTitle BYTE 13,10,
"===== VOTING PANEL =====",13,10,0

firstVotePrompt BYTE "Enter First Candidate ID: ",0
secondVotePrompt BYTE "Enter Second Candidate ID: ",0

invalidCandidateMsg BYTE "Invalid Candidate ID!",13,10,0

voteSuccessMsg BYTE 13,10,
"Both votes cast successfully!",13,10,0

voteFailureMsg BYTE "Voting failed. Please try again.",13,10,0

voteSaveFailureMsg BYTE "ERROR: Could not save voting records!",13,10,0

firstChoice DWORD 0
secondChoice DWORD 0
registrationOldCount DWORD 0

.code

main PROC

    INVOKE InitializeDatabase

    cmp eax, 1
    jne ExitProgram

MenuLoop:

    SCREEN mainTitle, (white + (blue * 16))

    mov edx, OFFSET menuMsg
    call WriteString

    call ReadInt

    cmp eax, 0
    je ExitProgram

    cmp eax, 1
    je RegisterNewVoter

    cmp eax, 2
    je RegisterNewParty

    cmp eax, 3
    je RegisterNewCandidate

    cmp eax, 4
    je VoterLogin

    cmp eax, 5
    je AdminLogin

    jmp InvalidOption
CheckVoter:

    mov edx, OFFSET agePrompt
    call WriteString

    call ReadInt

    INVOKE ValidateAge, eax, MIN_VOTER_AGE

    cmp eax, 1
    je Eligible

    jmp Rejected


CheckCandidate:

    mov edx, OFFSET agePrompt
    call WriteString

    call ReadInt

    INVOKE ValidateAge, eax, MIN_CANDIDATE_AGE

    cmp eax, 1
    je Eligible

    jmp Rejected


Eligible:

    mov edx, OFFSET eligibleMsg
    call WriteString

    call WaitMsg
    jmp MenuLoop


Rejected:

    mov edx, OFFSET rejectedMsg
    call WriteString

    call WaitMsg
    jmp MenuLoop


InvalidOption:

    mov edx, OFFSET invalidMsg
    call WriteString

    call WaitMsg
    jmp MenuLoop

   RegisterNewVoter:

    SCREEN voterRegTitle, (white + (green * 16))

    mov eax,voterCount
    mov registrationOldCount,eax
    INVOKE RegisterVoter

    cmp eax, 1
    jne VoterSaveComplete

    INVOKE SaveVoters
    cmp eax,1
    je VoterSaveSuccess

    ; Roll back only the exact newly appended record with its expected ID.
    mov eax,registrationOldCount
    inc eax
    cmp voterCount,eax
    jne VoterRollbackFailed
    mov eax,registrationOldCount
    imul eax,SIZEOF Voter
    lea edi,[voterRecords+eax]
    mov eax,registrationOldCount
    inc eax
    cmp [edi+Voter.voterID],eax
    jne VoterRollbackFailed
    mov ecx,SIZEOF Voter
    xor eax,eax
    cld
    rep stosb
    mov eax,registrationOldCount
    mov voterCount,eax
    mov edx,OFFSET saveVoterErrorMsg
    call WriteString
    jmp VoterSaveComplete

VoterRollbackFailed:
    jmp ExitProgram

VoterSaveSuccess:
    mov edx,OFFSET voterSavedMsg
    call WriteString
    mov eax,registrationOldCount
    inc eax
    call WriteDec
    call Crlf

VoterSaveComplete:

    call WaitMsg
    jmp MenuLoop

   RegisterNewParty:

    SCREEN partyRegTitle, (black + (lightCyan * 16))

    mov eax,partyCount
    mov registrationOldCount,eax
    INVOKE RegisterParty

    cmp eax,1
    jne PartySaveComplete

    INVOKE SaveParties

    cmp eax,1
    je PartySaveSuccess

    mov eax,registrationOldCount
    inc eax
    cmp partyCount,eax
    jne PartyRollbackFailed
    mov eax,registrationOldCount
    imul eax,SIZEOF Party
    lea edi,[partyRecords+eax]
    mov eax,registrationOldCount
    inc eax
    cmp [edi+Party.partyID],eax
    jne PartyRollbackFailed
    mov ecx,SIZEOF Party
    xor eax,eax
    cld
    rep stosb
    mov eax,registrationOldCount
    mov partyCount,eax

PartyRollbackFailed:
    jmp ExitProgram

PartySaveSuccess:
    mov edx,OFFSET partySavedMsg
    call WriteString
    mov eax,registrationOldCount
    inc eax
    call WriteDec
    call Crlf

PartySaveComplete:
    call WaitMsg
    jmp MenuLoop


RegisterNewCandidate:

    SCREEN candidateRegTitle, (yellow + (blue * 16))

    mov eax,candidateCount
    mov registrationOldCount,eax
    INVOKE RegisterCandidate

    cmp eax,1
    jne CandidateSaveComplete

    INVOKE SaveCandidates

    cmp eax,1
    je CandidateSaveSuccess

    mov eax,registrationOldCount
    inc eax
    cmp candidateCount,eax
    jne CandidateRollbackFailed
    mov eax,registrationOldCount
    imul eax,SIZEOF Candidate
    lea edi,[candidateRecords+eax]
    mov eax,registrationOldCount
    inc eax
    cmp [edi+Candidate.candidateID],eax
    jne CandidateRollbackFailed
    mov ecx,SIZEOF Candidate
    xor eax,eax
    cld
    rep stosb
    mov eax,registrationOldCount
    mov candidateCount,eax

CandidateRollbackFailed:
    jmp ExitProgram

CandidateSaveSuccess:
    mov edx,OFFSET candidateSavedMsg
    call WriteString
    mov eax,registrationOldCount
    inc eax
    call WriteDec
    call Crlf

CandidateSaveComplete:
    call WaitMsg
    jmp MenuLoop


    ; =====================================================
; ADMIN LOGIN
; =====================================================

AdminLogin:

    SCREEN adminLoginTitle, (white + (red * 16))

    ; Reset previous admin session
    mov isAdminAuthenticated, 0

    INVOKE AuthenticateAdmin

    cmp eax, 1
    jne AdminLoginFailed

    jmp AdminDashboard


AdminLoginFailed:

    mov isAdminAuthenticated, 0

    mov edx, OFFSET adminLoginFailedMsg
    call WriteString

    call WaitMsg
    jmp MenuLoop


; =====================================================
; ADMIN DASHBOARD
; =====================================================

AdminDashboard:

    SCREEN adminDashTitle, (white + (magenta * 16))

    ; Security check
    cmp isAdminAuthenticated, 1
    jne AdminAccessRejected

    mov edx, OFFSET adminMenuMsg
    call WriteString

    call ReadInt

    cmp eax, 0
    je AdminLogout

    cmp eax, 1
    je AdminViewResults

    mov edx, OFFSET adminInvalidOptionMsg
    call WriteString

    call WaitMsg
    jmp AdminDashboard


; =====================================================
; ADMIN ONLY - VIEW RESULTS
; =====================================================

AdminViewResults:

    SCREEN resultsTitle, (yellow + (blue * 16))

    ; Verify admin authentication again
    cmp isAdminAuthenticated, 1
    jne AdminAccessRejected

    call DisplayElectionResults

    call WaitMsg
    jmp AdminDashboard


; =====================================================
; ADMIN LOGOUT
; =====================================================

AdminLogout:

    mov isAdminAuthenticated, 0

    jmp MenuLoop


; =====================================================
; UNAUTHORIZED ACCESS
; =====================================================

AdminAccessRejected:

    mov isAdminAuthenticated, 0

    mov edx, OFFSET adminAccessDeniedMsg
    call WriteString

    call WaitMsg
    jmp MenuLoop


   VoterLogin:

    SCREEN voterLoginTitle, (black + (lightCyan * 16))

    INVOKE AuthenticateVoter

    cmp eax,1
    jne ReturnToMenu

    ; Authentication successful
    ; Continue to voting panel

    jmp VotingPanel


VotingPanel:

    SCREEN votingScreenTitle, (white + (green * 16))

    ; Check authentication state

    cmp isAuthenticated,1
    jne ReturnToMenu

    ; Check candidate availability

    cmp candidateCount,0
    je ReturnToMenu

    mov edx,OFFSET voteTitle
    call WriteString

    ; --------------------------------
    ; First Candidate ID
    ; --------------------------------

    mov edx,OFFSET firstVotePrompt
    call WriteString

    call ReadInt

    cmp eax,1
    jl InvalidCandidateSelection

    cmp eax,candidateCount
    ja InvalidCandidateSelection

    dec eax
    mov firstChoice,eax

    ; --------------------------------
    ; Second Candidate ID
    ; --------------------------------

    mov edx,OFFSET secondVotePrompt
    call WriteString

    call ReadInt

    cmp eax,1
    jl InvalidCandidateSelection

    cmp eax,candidateCount
    ja InvalidCandidateSelection

    dec eax
    mov secondChoice,eax

    ; --------------------------------
    ; Calculate authenticated voter address
    ; --------------------------------

    mov eax,authenticatedVoterIndex

    imul eax,SIZEOF Voter

    lea esi,[voterRecords+eax]

    ; --------------------------------
    ; Cast both votes
    ; --------------------------------

    INVOKE CastTwoVotes, esi, ADDR candidateRecords, candidateCount, firstChoice, secondChoice

    cmp eax,1
    jne VotingFailed

    ; The durable backups and PREPARED journal must exist before either
    ; voter/vote file is replaced.
    INVOKE BeginVoteTransaction
    cmp eax,1
    jne VoteBeginFailed

    ; --------------------------------
    ; Save vote transactions
    ; --------------------------------

    INVOKE SaveVotes

    cmp eax,1
    jne VoteTransactionFailed

    ; Save updated voter voting status

    INVOKE SaveVoters

    cmp eax,1
    jne VoteTransactionFailed

    INVOKE CommitVoteTransaction
    cmp eax,1
    jne VoteTransactionFailed

    ; --------------------------------
    ; Success
    ; --------------------------------

    mov edx,OFFSET voteSuccessMsg
    call WriteString

    ; Reset authentication

    mov isAuthenticated,0

    call WaitMsg
    jmp MenuLoop


InvalidCandidateSelection:

    mov edx,OFFSET invalidCandidateMsg
    call WriteString

    call WaitMsg
    jmp MenuLoop


VotingFailed:

    mov edx,OFFSET voteFailureMsg
    call WriteString

    call WaitMsg
    jmp MenuLoop


VoteTransactionFailed:

    INVOKE RollbackVoteTransaction
    cmp eax,1
    jne ExitProgram

VoteBeginFailed:

    ; CastTwoVotes already updated these in-memory fields. Undo them when
    ; persistence fails so the menu cannot show an uncommitted vote.
    mov eax,authenticatedVoterIndex
    imul eax,SIZEOF Voter
    lea edi,[voterRecords+eax]
    mov DWORD PTR [edi+Voter.hasVoted],0
    mov DWORD PTR [edi+Voter.firstChoice],0
    mov DWORD PTR [edi+Voter.secondChoice],0

    mov eax,firstChoice
    imul eax,SIZEOF Candidate
    lea edi,[candidateRecords+eax]
    dec DWORD PTR [edi+Candidate.voteCount]

    mov eax,secondChoice
    imul eax,SIZEOF Candidate
    lea edi,[candidateRecords+eax]
    dec DWORD PTR [edi+Candidate.voteCount]

    mov edx,OFFSET voteSaveFailureMsg
    call WriteString

    call WaitMsg
    jmp MenuLoop


ReturnToMenu:

    call WaitMsg
    jmp MenuLoop
ExitProgram:

    mov isAdminAuthenticated, 0
    mov isAuthenticated, 0

    mov edx, OFFSET exitMsg
    call WriteString

    exit

main ENDP

END main
