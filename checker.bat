@echo off
:: checker.bat - Live File Integrity Checker
:: Compares the current project state against the generated baseline file.
:: Ignores node_modules, .next, and .git to avoid noise.

setlocal EnableDelayedExpansion

:: Setup paths for the target app and baseline database
set "TARGET_DIR=C:\Users\Manet\Code\target-app"
set "BASELINE_FILE=C:\Users\Manet\Code\file-integrity-checker\baseline.txt"

:: Make sure both the baseline and target folder actually exist before starting
if not exist "%BASELINE_FILE%" (
    echo [ERROR] Baseline file not found: "%BASELINE_FILE%"
    echo         Run baseline.bat first to create it.
    goto :EOF
)

if not exist "%TARGET_DIR%\" (
    echo [ERROR] Target directory "%TARGET_DIR%" does not exist.
    goto :EOF
)

:: Initialize counters for the summary report
set /a COUNT_DELETED=0
set /a COUNT_MODIFIED=0
set /a COUNT_ADDED=0
set /a COUNT_OK=0

echo.
echo ================================================================
echo  FILE INTEGRITY MONITOR LIVE CHECK
echo  Started : %DATE% %TIME%
echo  Baseline: %BASELINE_FILE%
echo  Target  : %TARGET_DIR%
echo  Skipping: node_modules\, .next\, and .git\
echo ================================================================
echo.

:: PHASE 1 & 2: Check for deleted or modified files
echo [PHASE 1,2/3] Checking for DELETIONS and MODIFICATIONS...
echo ----------------------------------------------------------------

:: Read the baseline line-by-line. %%L is the hash, %%M is the file path.
for /f "usebackq eol=# tokens=1* delims= " %%L in ("%BASELINE_FILE%") do (

    set "STORED_HASH=%%L"
    set "STORED_PATH=%%M"

    :: Phase 1: Check if the file was deleted entirely
    if not exist "!STORED_PATH!" (
        echo [DELETED]   !STORED_PATH!
        set /a COUNT_DELETED+=1
    ) else (

        :: Phase 2: Check if the file contents have changed
        certutil -hashfile "!STORED_PATH!" SHA256 > "%TEMP%\fim_live_hash.txt" 2>&1

        if !ERRORLEVEL! NEQ 0 (
            echo [ERROR]     Could not hash "!STORED_PATH!" — file may be locked.
        ) else (

            :: Extract the SHA-256 hash from the certutil output
            set "LIVE_HASH="
            set "CAPTURE_NEXT=0"

            for /f "usebackq tokens=1-9 delims= " %%T in ("%TEMP%\fim_live_hash.txt") do (
                if !CAPTURE_NEXT! EQU 1 (
                    set "LIVE_HASH=%%T%%U%%V%%W%%X%%Y%%Z"
                    set "CAPTURE_NEXT=0"
                )
                if /i "%%T"=="SHA256" set "CAPTURE_NEXT=1"
            )

            :: Compare the new hash with the baseline hash (case-insensitive)
            if /i "!LIVE_HASH!"=="!STORED_HASH!" (
                set /a COUNT_OK+=1
            ) else (
                echo [MODIFIED]  !STORED_PATH!
                echo             Baseline : !STORED_HASH!
                echo             Live     : !LIVE_HASH!
                set /a COUNT_MODIFIED+=1
            )
        )
    )
)

del "%TEMP%\fim_live_hash.txt" 2>nul
echo.

:: PHASE 3: Scan live folder for untracked new files
echo [PHASE 3/3] Checking for ADDITIONS (untrusted new files)...
echo ----------------------------------------------------------------

for /r "%TARGET_DIR%" %%V in (*) do (

    set "LIVE_FILE=%%~V"
    set "IS_EXCLUDED=0"

    :: Skip ignored directories
    if "!LIVE_FILE:\node_modules\=!" NEQ "!LIVE_FILE!" set "IS_EXCLUDED=1"
    if "!LIVE_FILE:\.next\=!" NEQ "!LIVE_FILE!" set "IS_EXCLUDED=1"
    if "!LIVE_FILE:\.git\=!" NEQ "!LIVE_FILE!" set "IS_EXCLUDED=1"

    :: If the file isn't ignored, look for it inside the baseline file
    if "!IS_EXCLUDED!"=="0" (
        set "FOUND_IN_BASELINE=0"
        
        for /f "usebackq eol=# tokens=1* delims= " %%X in ("%BASELINE_FILE%") do (
            if /i "%%Y"=="!LIVE_FILE!" set "FOUND_IN_BASELINE=1"
        )

        :: If it's not in the baseline, it's a newly added file
        if "!FOUND_IN_BASELINE!"=="0" (
            echo [ADDED - UNTRUSTED PAYLOAD] !LIVE_FILE!
            set /a COUNT_ADDED+=1
        )
    )
)

:: --- FINAL REPORT OUTPUT SUMMARY ---
echo.
echo ================================================================
echo  INTEGRITY CHECK COMPLETE %DATE% %TIME%
echo ================================================================
echo   Files OK (unchanged)   : %COUNT_OK%
echo   [DELETED]              : %COUNT_DELETED%
echo   [MODIFIED]             : %COUNT_MODIFIED%
echo   [ADDED - UNTRUSTED]    : %COUNT_ADDED%
echo ================================================================

if %COUNT_DELETED%==0 if %COUNT_MODIFIED%==0 if %COUNT_ADDED%==0 (
    echo.
    echo   [OK] No changes detected. All files match the baseline.
)

echo.
endlocal