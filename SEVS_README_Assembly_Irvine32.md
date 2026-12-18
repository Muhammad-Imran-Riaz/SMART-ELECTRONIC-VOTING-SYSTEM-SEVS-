# Smart Electronic Voting System (SEVS)

**COAL Semester Project --- Fall 2026**\
**Language:** MASM32 / 32-bit x86 Assembly\
**I/O Library:** Irvine32\
**Application Type:** Console-based Assembly application

------------------------------------------------------------------------

## Project Overview

The **Smart Electronic Voting System (SEVS)** is a university semester
project developed in 32-bit Assembly using MASM32 and the Irvine32
library. It demonstrates the core workflow of an electronic voting
system through a console-based interface.

The project includes voter registration and authentication, political
party and candidate management, two-choice voting, text-file data
persistence, and election-result processing.

**Technology clarification:** This version uses Assembly with Irvine32
for its console interface. It does not use Raylib, a C++ graphical
interface, or a separate external GUI library.

## Features

-   **Voter registration:** Register voters and validate the minimum
    voting age of 18.
-   **Candidate registration:** Register candidates and enforce the
    minimum candidate age of 25.
-   **Political party management:** Store party names, abbreviations,
    and election symbols.
-   **Voter authentication:** Verify voter ID and registered 13-digit
    CNIC.
-   **Two-choice voting:** Each eligible voter can cast exactly two
    votes. Both choices may be for the same candidate or different
    candidates.
-   **Duplicate-vote prevention:** Prevent a voter who has already voted
    from voting again.
-   **File-based persistence:** Store and reload voter, party,
    candidate, and vote records.
-   **Transaction and recovery workflow:** Use backups and a journal for
    the paired voter/vote update process.
-   **Admin access:** Provide a separate Admin Login and an Admin
    Dashboard intended to restrict access to election results.
-   **Election results:** The results module is being integrated to
    display candidate totals, identify a unique winner, calculate the
    winning margin, and handle ties.

## Technology Stack

  Component                 Technology
  ------------------------- ------------------------------
  Programming language      MASM32 / 32-bit x86 Assembly
  Console input/output      Irvine32
  Development environment   Visual Studio
  Data storage              Pipe-delimited text files
  Application interface     Console-based

No Raylib or C++ GUI is used in this version.

## Project Structure

The project is divided into Assembly source modules and shared include
files. The exact folder arrangement may differ in the Visual Studio
solution.

``` text
Project5/
├── main.asm
├── authentication.asm
├── validation.asm
├── voter.asm
├── party.asm
├── candidate.asm
├── voting.asm
├── filehandling.asm
├── votetransaction.asm
├── results.asm
├── constants.inc
├── structures.inc
├── prototypes.inc
└── Database/
    ├── voters.txt
    ├── parties.txt
    ├── candidates.txt
    ├── votes.txt
    └── admin.txt
```

`results.asm` should be included in the project only after its current
implementation has been added and verified.

## Database File Formats

The application stores records in pipe-delimited text files.

  --------------------------------------------------------------------------------
  File                                Record format
  ----------------------------------- --------------------------------------------
  `voters.txt`                        `VoterID\|Name\|Age\|CNIC\|HasVoted`

  `parties.txt`                       `PartyID\|PartyName\|Abbreviation\|Symbol`

  `candidates.txt`                    `CandidateID\|Name\|Age\|PartyID`

  `votes.txt`                         `VoterID\|FirstChoice\|SecondChoice`

  `admin.txt`                         Admin credentials in the format expected by
                                      the authentication module
  --------------------------------------------------------------------------------

Example fictional records:

``` text
VoterID|Name|Age|CNIC|HasVoted
1|Example Voter|20|1234567890123|0
```

``` text
PartyID|PartyName|Abbreviation|Symbol
1|Example Party|EP|Star
```

``` text
CandidateID|Name|Age|PartyID
1|Example Candidate|30|1
```

``` text
VoterID|FirstChoice|SecondChoice
1|1|2
```

Use fictional records for demonstrations. Do not commit real CNICs or
personal voter information to a public repository.

## Voting Rules

1.  A voter must be at least 18 years old.
2.  A candidate must be at least 25 years old.
3.  A voter must authenticate with a registered voter ID and CNIC.
4.  A voter can cast only one voting transaction.
5.  Each eligible voter casts exactly two choices.
6.  Both choices may refer to the same candidate.
7.  Candidate and party references must match registered records.

## Authentication and Admin Access

Voter authentication checks the voter ID and the registered 13-digit
CNIC, and rejects voters whose records indicate that they have already
voted.

The Admin Login is separate from voter authentication. The Admin
Dashboard is intended to provide access to election results only after
successful admin authentication.

If the current demonstration stores admin credentials as plaintext in
`admin.txt`, those credentials must be treated as demo-only. Plaintext
passwords are not suitable for a real election or production system.

## Data Persistence and Recovery

The application stores records in text files and loads them during
initialization. The backend includes validation of loaded records and a
transaction workflow for updating vote records together with voter
voting status.

The transaction workflow uses backups and a journal to support recovery
from selected interrupted-update scenarios. This should not be described
as fully crash-proof: every possible storage, operating-system, and
power-loss failure has not been exhaustively tested.

## Build Instructions

### Requirements

-   Windows
-   Visual Studio
-   MASM build customization enabled
-   Irvine32 include and library files configured
-   A 32-bit **Win32** build configuration

### Steps

1.  Open `Project5.slnx` in Visual Studio.
2.  Select **Debug** configuration.
3.  Select **Win32** platform.
4.  Ensure each `.asm` file is configured to use Microsoft Macro
    Assembler.
5.  Confirm the Irvine32 include and library paths are configured.
6.  Select **Build → Rebuild Solution**.

Build requirements and library paths may need to be configured
separately on another computer.

## Development Status

  -----------------------------------------------------------------------
  Module / Feature                    Status
  ----------------------------------- -----------------------------------
  Voter age validation                Implemented

  Candidate age validation            Implemented

  Voter registration                  Implemented

  Political party registration        Implemented

  Candidate registration              Implemented

  Voter authentication                Implemented

  Two-choice voting                   Implemented

  Text-file persistence               Implemented

  Startup loading and validation      Implemented

  Vote transaction and recovery       Implemented; selected scenarios
  workflow                            tested

  Admin authentication                Added; end-to-end verification
                                      required

  Admin Dashboard                     Added; end-to-end verification
                                      required

  Election results module             Under integration and testing

  Raylib / C++ GUI                    Not used
  -----------------------------------------------------------------------

## Recommended Tests

Before treating the project as complete, verify:

-   Successful and unsuccessful voter authentication.
-   Rejection of voters who have already voted.
-   Voter and candidate age restrictions.
-   Party and candidate registration and persistence after restart.
-   Two votes for different candidates.
-   Two votes for the same candidate.
-   Rejection of invalid candidate IDs.
-   Admin login success and failure.
-   Admin logout and session reset.
-   Results access denied without admin authentication.
-   Unique winner and winning-margin calculation.
-   Tied highest vote totals.
-   Zero votes and no registered candidates.
-   Database consistency after application restart.

## Future Improvements

-   Complete and verify the election-results module.
-   Perform end-to-end testing of Admin Login and Admin Dashboard.
-   Expand automated tests for invalid and interrupted file operations.
-   Improve credential handling beyond plaintext demo storage.
-   Improve input validation and error reporting.
-   Document test cases and results for the final project demonstration.

## Academic Disclaimer

SEVS is an educational university project intended to demonstrate
Assembly programming, modular program design, validation,
authentication, file handling, and basic transaction concepts.

It is not certified or intended for conducting real public elections. A
real election system requires substantially stronger security, privacy,
auditability, accessibility, and regulatory controls.

## Contributors

Add project contributors and their roles here.

------------------------------------------------------------------------

**Smart Electronic Voting System (SEVS) --- COAL Semester Project, Fall
2026**
