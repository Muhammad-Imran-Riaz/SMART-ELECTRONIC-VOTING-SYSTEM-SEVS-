; =====================================================
; SEVS durable voter/vote transaction and recovery
; Pure MASM32 / Win32 implementation.
; =====================================================

.386
option casemap:none

INCLUDE Irvine32.inc
INCLUDE prototypes.inc

; These APIs are not declared by Irvine32.inc / SmallWin.inc.
CopyFileA PROTO STDCALL,
    lpExistingFileName:PTR BYTE,
    lpNewFileName:PTR BYTE,
    bFailIfExists:DWORD
FlushFileBuffers PROTO STDCALL,
    hFile:DWORD
MoveFileExA PROTO STDCALL,
    lpExistingFileName:PTR BYTE,
    lpNewFileName:PTR BYTE,
    dwFlags:DWORD
DeleteFileA PROTO STDCALL,
    lpFileName:PTR BYTE
SetFileAttributesA PROTO STDCALL,
    lpFileName:PTR BYTE,
    dwFileAttributes:DWORD

PUBLIC BeginVoteTransaction
PUBLIC CreateVoteBackups
PUBLIC WriteTransactionJournal
PUBLIC CommitVoteTransaction
PUBLIC RollbackVoteTransaction
PUBLIC RecoverVoteTransaction
PUBLIC CleanupVoteTransaction

.const
GENERIC_READ_TXN          EQU 80000000h
GENERIC_WRITE_TXN         EQU 40000000h
GENERIC_READWRITE_TXN     EQU 0C0000000h
FILE_SHARE_READ_TXN       EQU 1
OPEN_EXISTING_TXN         EQU 3
OPEN_ALWAYS_TXN           EQU 4
CREATE_ALWAYS_TXN         EQU 2
FILE_ATTRIBUTE_NORMAL_TXN EQU 80h
ERROR_FILE_NOT_FOUND_TXN  EQU 2
ERROR_PATH_NOT_FOUND_TXN  EQU 3
MOVEFILE_REPLACE_TXN      EQU 1
MOVEFILE_WRITETHROUGH_TXN EQU 8
MOVEFILE_FLAGS_TXN        EQU MOVEFILE_REPLACE_TXN OR MOVEFILE_WRITETHROUGH_TXN
TXN_NONE                  EQU 0
TXN_PREPARED              EQU 1
TXN_COMMITTED             EQU 2
TXN_RECOVERED             EQU 3
TXN_INVALID               EQU 4
IO_CHUNK_SIZE             EQU 512
PREPARED_LENGTH           EQU 22
COMMITTED_LENGTH          EQU 23
RECOVERED_LENGTH          EQU 23

.data
votersPath BYTE "voters.txt",0
votesPath BYTE "votes.txt",0
votersBackupPath BYTE "voters.txn.bak",0
votesBackupPath BYTE "votes.txn.bak",0
votersRestorePath BYTE "voters.txn.restore",0
votesRestorePath BYTE "votes.txn.restore",0
journalPath BYTE "vote-pair.journal",0
journalTempPath BYTE "vote-pair.journal.tmp",0
lockPath BYTE "vote-pair.lock",0

preparedText BYTE "SEVS_TXN_V1|PREPARED",13,10
committedText BYTE "SEVS_TXN_V1|COMMITTED",13,10
recoveredText BYTE "SEVS_TXN_V1|RECOVERED",13,10

txnLockHandle DWORD 0FFFFFFFFh
txnFileHandle DWORD 0FFFFFFFFh
txnHandleA DWORD 0FFFFFFFFh
txnHandleB DWORD 0FFFFFFFFh
txnState DWORD TXN_NONE
txnBytesWritten DWORD 0
txnBytesA DWORD 0
txnBytesB DWORD 0
txnOffset DWORD 0
txnRemaining DWORD 0
txnApiResult DWORD 0
txnPathPointer DWORD 0
txnBufferA BYTE IO_CHUNK_SIZE DUP(0)
txnBufferB BYTE IO_CHUNK_SIZE DUP(0)
journalReadBuffer BYTE 64 DUP(0)

.code

; EAX=1 if the exclusive lock is held or acquired; otherwise 0.
AcquireVoteLock PROC USES ebx
    cmp txnLockHandle,0FFFFFFFFh
    jne AcquireVoteLockSuccess
    INVOKE CreateFile,ADDR lockPath,GENERIC_READWRITE_TXN,0,0,
        OPEN_ALWAYS_TXN,FILE_ATTRIBUTE_NORMAL_TXN,0
    cmp eax,0FFFFFFFFh
    je AcquireVoteLockFailed
    mov txnLockHandle,eax
AcquireVoteLockSuccess:
    mov eax,1
    ret
AcquireVoteLockFailed:
    xor eax,eax
    ret
AcquireVoteLock ENDP

; EAX=1 if closed successfully (or no lock was held), otherwise 0.
ReleaseVoteLock PROC USES ebx
    cmp txnLockHandle,0FFFFFFFFh
    je ReleaseVoteLockSuccess
    mov ebx,txnLockHandle
    mov txnLockHandle,0FFFFFFFFh
    INVOKE CloseHandle,ebx
    cmp eax,1
    jne ReleaseVoteLockFailed
ReleaseVoteLockSuccess:
    mov eax,1
    ret
ReleaseVoteLockFailed:
    xor eax,eax
    ret
ReleaseVoteLock ENDP

; EAX=1 if SetFileAttributes/DeleteFile succeeded or the path was absent.
DeleteTransactionPath PROC USES ebx,
    pPath:PTR BYTE

    INVOKE SetFileAttributesA,pPath,FILE_ATTRIBUTE_NORMAL_TXN
    cmp eax,1
    je DeleteTransactionTryDelete
    call GetLastError
    cmp eax,ERROR_FILE_NOT_FOUND_TXN
    je DeleteTransactionSuccess
    cmp eax,ERROR_PATH_NOT_FOUND_TXN
    je DeleteTransactionSuccess
    jmp DeleteTransactionFailed

DeleteTransactionTryDelete:
    INVOKE DeleteFileA,pPath
    cmp eax,1
    je DeleteTransactionSuccess
    call GetLastError
    cmp eax,ERROR_FILE_NOT_FOUND_TXN
    je DeleteTransactionSuccess
    cmp eax,ERROR_PATH_NOT_FOUND_TXN
    je DeleteTransactionSuccess
    jmp DeleteTransactionFailed

DeleteTransactionSuccess:
    mov eax,1
    ret
DeleteTransactionFailed:
    xor eax,eax
    ret
DeleteTransactionPath ENDP

; Flush an existing path after opening it for write. EAX=1 on full success.
FlushTransactionPath PROC USES ebx,
    pPath:PTR BYTE

    INVOKE CreateFile,pPath,GENERIC_WRITE_TXN,FILE_SHARE_READ_TXN,0,
        OPEN_EXISTING_TXN,FILE_ATTRIBUTE_NORMAL_TXN,0
    cmp eax,0FFFFFFFFh
    je FlushTransactionFailed
    mov txnFileHandle,eax

    INVOKE FlushFileBuffers,txnFileHandle
    mov txnApiResult,eax
    INVOKE CloseHandle,txnFileHandle
    mov txnFileHandle,0FFFFFFFFh
    cmp eax,1
    jne FlushTransactionFailed
    cmp txnApiResult,1
    jne FlushTransactionFailed
    mov eax,1
    ret

FlushTransactionFailed:
    xor eax,eax
    ret
FlushTransactionPath ENDP

; Compare two files byte-for-byte. EAX=1 for equal files; 0 otherwise.
TransactionFilesEqual PROC USES ebx ecx edx esi edi,
    pFirst:PTR BYTE,
    pSecond:PTR BYTE

    INVOKE CreateFile,pFirst,GENERIC_READ_TXN,FILE_SHARE_READ_TXN,0,
        OPEN_EXISTING_TXN,FILE_ATTRIBUTE_NORMAL_TXN,0
    cmp eax,0FFFFFFFFh
    je TransactionFilesNotEqual
    mov txnHandleA,eax

    INVOKE CreateFile,pSecond,GENERIC_READ_TXN,FILE_SHARE_READ_TXN,0,
        OPEN_EXISTING_TXN,FILE_ATTRIBUTE_NORMAL_TXN,0
    cmp eax,0FFFFFFFFh
    je TransactionFilesCloseAUnequal
    mov txnHandleB,eax

TransactionCompareLoop:
    INVOKE ReadFile,txnHandleA,ADDR txnBufferA,IO_CHUNK_SIZE,ADDR txnBytesA,0
    cmp eax,1
    jne TransactionFilesCloseBothUnequal
    INVOKE ReadFile,txnHandleB,ADDR txnBufferB,IO_CHUNK_SIZE,ADDR txnBytesB,0
    cmp eax,1
    jne TransactionFilesCloseBothUnequal
    mov eax,txnBytesA
    cmp eax,txnBytesB
    jne TransactionFilesCloseBothUnequal
    test eax,eax
    jz TransactionFilesCloseBothEqual

    mov txnOffset,0
TransactionCompareBytes:
    mov ebx,txnOffset
    cmp ebx,txnBytesA
    jae TransactionCompareLoop
    mov esi,OFFSET txnBufferA
    mov edi,OFFSET txnBufferB
    mov al,[esi+ebx]
    cmp al,[edi+ebx]
    jne TransactionFilesCloseBothUnequal
    inc txnOffset
    jmp TransactionCompareBytes

TransactionFilesCloseBothEqual:
    INVOKE CloseHandle,txnHandleB
    mov txnHandleB,0FFFFFFFFh
    cmp eax,1
    jne TransactionFilesCloseAUnequal
    INVOKE CloseHandle,txnHandleA
    mov txnHandleA,0FFFFFFFFh
    cmp eax,1
    jne TransactionFilesNotEqual
    mov eax,1
    ret

TransactionFilesCloseBothUnequal:
    INVOKE CloseHandle,txnHandleB
    mov txnHandleB,0FFFFFFFFh
TransactionFilesCloseAUnequal:
    INVOKE CloseHandle,txnHandleA
    mov txnHandleA,0FFFFFFFFh
TransactionFilesNotEqual:
    xor eax,eax
    ret
TransactionFilesEqual ENDP

; Copy source to backup, flush the copy, then verify byte-for-byte.
CreateOneVoteBackup PROC USES ebx,
    pSource:PTR BYTE,
    pBackup:PTR BYTE

    INVOKE CopyFileA,pSource,pBackup,0
    cmp eax,1
    jne CreateOneVoteBackupFailed
    INVOKE FlushTransactionPath,pBackup
    cmp eax,1
    jne CreateOneVoteBackupFailed
    INVOKE TransactionFilesEqual,pSource,pBackup
    cmp eax,1
    jne CreateOneVoteBackupFailed
    mov eax,1
    ret
CreateOneVoteBackupFailed:
    xor eax,eax
    ret
CreateOneVoteBackup ENDP

CreateVoteBackups PROC STDCALL USES ebx
    cmp txnLockHandle,0FFFFFFFFh
    je CreateVoteBackupsFailed
    INVOKE CreateOneVoteBackup,ADDR votersPath,ADDR votersBackupPath
    cmp eax,1
    jne CreateVoteBackupsFailed
    INVOKE CreateOneVoteBackup,ADDR votesPath,ADDR votesBackupPath
    cmp eax,1
    jne CreateVoteBackupsFailed
    mov eax,1
    ret
CreateVoteBackupsFailed:
    xor eax,eax
    ret
CreateVoteBackups ENDP

; Write a journal state and atomically replace the prior marker.
; EAX=1 on success, 0 on any failed operation.
WriteTransactionJournal PROC STDCALL USES ebx,
    pJournalText:PTR BYTE,
    journalLength:DWORD

    INVOKE CreateFile,ADDR journalTempPath,GENERIC_WRITE_TXN,0,0,
        CREATE_ALWAYS_TXN,FILE_ATTRIBUTE_NORMAL_TXN,0
    cmp eax,0FFFFFFFFh
    je WriteTransactionJournalFailed
    mov txnFileHandle,eax

    INVOKE WriteFile,txnFileHandle,pJournalText,journalLength,
        ADDR txnBytesWritten,0
    cmp eax,1
    jne WriteTransactionJournalCloseFailed
    mov eax,journalLength
    cmp txnBytesWritten,eax
    jne WriteTransactionJournalCloseFailed

    INVOKE FlushFileBuffers,txnFileHandle
    cmp eax,1
    jne WriteTransactionJournalCloseFailed
    INVOKE CloseHandle,txnFileHandle
    mov txnFileHandle,0FFFFFFFFh
    cmp eax,1
    jne WriteTransactionJournalFailed

    INVOKE MoveFileExA,ADDR journalTempPath,ADDR journalPath,MOVEFILE_FLAGS_TXN
    cmp eax,1
    jne WriteTransactionJournalFailed
    mov eax,1
    ret

WriteTransactionJournalCloseFailed:
    INVOKE CloseHandle,txnFileHandle
    mov txnFileHandle,0FFFFFFFFh
WriteTransactionJournalFailed:
    INVOKE DeleteTransactionPath,ADDR journalTempPath
    xor eax,eax
    ret
WriteTransactionJournal ENDP

; Parse journal. txnState receives NONE/PREPARED/COMMITTED/RECOVERED/INVALID.
; EAX=1 for valid state or missing journal; 0 for read/close errors.
ReadVoteTransactionJournal PROC USES ebx ecx edx esi edi
    mov txnState,TXN_INVALID
    INVOKE CreateFile,ADDR journalPath,GENERIC_READ_TXN,FILE_SHARE_READ_TXN,
        0,OPEN_EXISTING_TXN,FILE_ATTRIBUTE_NORMAL_TXN,0
    cmp eax,0FFFFFFFFh
    jne ReadVoteJournalOpened
    call GetLastError
    cmp eax,ERROR_FILE_NOT_FOUND_TXN
    je ReadVoteJournalMissing
    cmp eax,ERROR_PATH_NOT_FOUND_TXN
    je ReadVoteJournalMissing
    xor eax,eax
    ret

ReadVoteJournalMissing:
    mov txnState,TXN_NONE
    mov eax,1
    ret

ReadVoteJournalOpened:
    mov txnFileHandle,eax
    INVOKE ReadFile,txnFileHandle,ADDR journalReadBuffer,64,ADDR txnBytesWritten,0
    cmp eax,1
    jne ReadVoteJournalReadFailed
    INVOKE CloseHandle,txnFileHandle
    mov txnFileHandle,0FFFFFFFFh
    cmp eax,1
    jne ReadVoteJournalFailed

    mov eax,txnBytesWritten
    cmp eax,PREPARED_LENGTH
    je ReadVoteJournalCheckPrepared
    cmp eax,COMMITTED_LENGTH
    je ReadVoteJournalCheckCommitted
    cmp eax,RECOVERED_LENGTH
    je ReadVoteJournalCheckRecovered
    jmp ReadVoteJournalValidRead

ReadVoteJournalCheckPrepared:
    mov esi,OFFSET journalReadBuffer
    mov edi,OFFSET preparedText
    mov ecx,PREPARED_LENGTH
    cld
    repe cmpsb
    jne ReadVoteJournalValidRead
    mov txnState,TXN_PREPARED
    jmp ReadVoteJournalValidRead

ReadVoteJournalCheckCommitted:
    mov esi,OFFSET journalReadBuffer
    mov edi,OFFSET committedText
    mov ecx,COMMITTED_LENGTH
    cld
    repe cmpsb
    jne ReadVoteJournalCheckRecovered
    mov txnState,TXN_COMMITTED
    jmp ReadVoteJournalValidRead

ReadVoteJournalCheckRecovered:
    mov esi,OFFSET journalReadBuffer
    mov edi,OFFSET recoveredText
    mov ecx,RECOVERED_LENGTH
    cld
    repe cmpsb
    jne ReadVoteJournalValidRead
    mov txnState,TXN_RECOVERED

ReadVoteJournalValidRead:
    mov eax,1
    ret

ReadVoteJournalReadFailed:
    INVOKE CloseHandle,txnFileHandle
    mov txnFileHandle,0FFFFFFFFh
ReadVoteJournalFailed:
    xor eax,eax
    ret
ReadVoteTransactionJournal ENDP

; Safely restore one backup through a temporary sibling then replacement.
RestoreVoteFile PROC USES ebx,
    pBackup:PTR BYTE,
    pRestore:PTR BYTE,
    pTarget:PTR BYTE

    INVOKE DeleteTransactionPath,pRestore
    cmp eax,1
    jne RestoreVoteFileFailed
    INVOKE CopyFileA,pBackup,pRestore,0
    cmp eax,1
    jne RestoreVoteFileFailed
    INVOKE FlushTransactionPath,pRestore
    cmp eax,1
    jne RestoreVoteFileDeleteFailed
    INVOKE TransactionFilesEqual,pBackup,pRestore
    cmp eax,1
    jne RestoreVoteFileDeleteFailed
    INVOKE MoveFileExA,pRestore,pTarget,MOVEFILE_FLAGS_TXN
    cmp eax,1
    jne RestoreVoteFileDeleteFailed
    mov eax,1
    ret

RestoreVoteFileDeleteFailed:
    INVOKE DeleteTransactionPath,pRestore
RestoreVoteFileFailed:
    xor eax,eax
    ret
RestoreVoteFile ENDP

; Delete temps/backups first; retain the journal until cleanup is complete.
CleanupVoteTransaction PROC STDCALL USES ebx
    INVOKE DeleteTransactionPath,ADDR journalTempPath
    cmp eax,1
    jne CleanupVoteTransactionFailed
    INVOKE DeleteTransactionPath,ADDR votersBackupPath
    cmp eax,1
    jne CleanupVoteTransactionFailed
    INVOKE DeleteTransactionPath,ADDR votesBackupPath
    cmp eax,1
    jne CleanupVoteTransactionFailed
    INVOKE DeleteTransactionPath,ADDR votersRestorePath
    cmp eax,1
    jne CleanupVoteTransactionFailed
    INVOKE DeleteTransactionPath,ADDR votesRestorePath
    cmp eax,1
    jne CleanupVoteTransactionFailed
    INVOKE DeleteTransactionPath,ADDR journalPath
    cmp eax,1
    jne CleanupVoteTransactionFailed
    mov eax,1
    ret
CleanupVoteTransactionFailed:
    xor eax,eax
    ret
CleanupVoteTransaction ENDP

; Internal state machine. The transaction lock must already be held.
RecoverVoteTransactionLocked PROC USES ebx
    INVOKE ReadVoteTransactionJournal
    cmp eax,1
    jne RecoverVoteLockedFailed
    cmp txnState,TXN_NONE
    je RecoverVoteLockedSuccess
    cmp txnState,TXN_INVALID
    je RecoverVoteLockedFailed

    cmp txnState,TXN_PREPARED
    jne RecoverVoteLockedCleanup
    INVOKE RestoreVoteFile,ADDR votersBackupPath,ADDR votersRestorePath,ADDR votersPath
    cmp eax,1
    jne RecoverVoteLockedFailed
    INVOKE RestoreVoteFile,ADDR votesBackupPath,ADDR votesRestorePath,ADDR votesPath
    cmp eax,1
    jne RecoverVoteLockedFailed
    INVOKE WriteTransactionJournal,ADDR recoveredText,RECOVERED_LENGTH
    cmp eax,1
    jne RecoverVoteLockedFailed

RecoverVoteLockedCleanup:
    INVOKE CleanupVoteTransaction
    cmp eax,1
    jne RecoverVoteLockedFailed
RecoverVoteLockedSuccess:
    mov eax,1
    ret
RecoverVoteLockedFailed:
    xor eax,eax
    ret
RecoverVoteTransactionLocked ENDP

BeginVoteTransaction PROC STDCALL USES ebx
    INVOKE AcquireVoteLock
    cmp eax,1
    jne BeginVoteTransactionFailed
    INVOKE ReadVoteTransactionJournal
    cmp eax,1
    jne BeginVoteTransactionReleaseFailed
    cmp txnState,TXN_NONE
    jne BeginVoteTransactionReleaseFailed

    INVOKE DeleteTransactionPath,ADDR votersBackupPath
    cmp eax,1
    jne BeginVoteTransactionReleaseFailed
    INVOKE DeleteTransactionPath,ADDR votesBackupPath
    cmp eax,1
    jne BeginVoteTransactionReleaseFailed
    INVOKE CreateVoteBackups
    cmp eax,1
    jne BeginVoteTransactionCleanupFailed
    INVOKE WriteTransactionJournal,ADDR preparedText,PREPARED_LENGTH
    cmp eax,1
    jne BeginVoteTransactionCleanupFailed
    mov eax,1
    ret

BeginVoteTransactionCleanupFailed:
    INVOKE DeleteTransactionPath,ADDR votersBackupPath
    INVOKE DeleteTransactionPath,ADDR votesBackupPath
BeginVoteTransactionReleaseFailed:
    INVOKE ReleaseVoteLock
BeginVoteTransactionFailed:
    xor eax,eax
    ret
BeginVoteTransaction ENDP

CommitVoteTransaction PROC STDCALL USES ebx
    cmp txnLockHandle,0FFFFFFFFh
    je CommitVoteTransactionFailed
    INVOKE ReadVoteTransactionJournal
    cmp eax,1
    jne CommitVoteTransactionFailed
    cmp txnState,TXN_PREPARED
    jne CommitVoteTransactionFailed
    INVOKE WriteTransactionJournal,ADDR committedText,COMMITTED_LENGTH
    cmp eax,1
    jne CommitVoteTransactionFailed
    INVOKE CleanupVoteTransaction
    ; If cleanup fails, COMMITTED remains for a later startup retry.
    INVOKE ReleaseVoteLock
    cmp eax,1
    jne CommitVoteTransactionFailed
    mov eax,1
    ret
CommitVoteTransactionFailed:
    xor eax,eax
    ret
CommitVoteTransaction ENDP

RollbackVoteTransaction PROC STDCALL USES ebx
    INVOKE AcquireVoteLock
    cmp eax,1
    jne RollbackVoteTransactionFailed
    INVOKE ReadVoteTransactionJournal
    cmp eax,1
    jne RollbackVoteTransactionReleaseFailed
    cmp txnState,TXN_NONE
    je RollbackVoteTransactionReleaseSuccess
    cmp txnState,TXN_PREPARED
    jne RollbackVoteTransactionReleaseFailed
    INVOKE RecoverVoteTransactionLocked
    cmp eax,1
    jne RollbackVoteTransactionReleaseFailed
RollbackVoteTransactionReleaseSuccess:
    INVOKE ReleaseVoteLock
    cmp eax,1
    jne RollbackVoteTransactionFailed
    mov eax,1
    ret
RollbackVoteTransactionReleaseFailed:
    INVOKE ReleaseVoteLock
RollbackVoteTransactionFailed:
    xor eax,eax
    ret
RollbackVoteTransaction ENDP

RecoverVoteTransaction PROC STDCALL USES ebx
    INVOKE AcquireVoteLock
    cmp eax,1
    jne RecoverVoteTransactionFailed
    INVOKE RecoverVoteTransactionLocked
    mov txnApiResult,eax
    INVOKE ReleaseVoteLock
    cmp eax,1
    jne RecoverVoteTransactionFailed
    cmp txnApiResult,1
    jne RecoverVoteTransactionFailed
    mov eax,txnApiResult
    ret
RecoverVoteTransactionFailed:
    xor eax,eax
    ret
RecoverVoteTransaction ENDP

END
