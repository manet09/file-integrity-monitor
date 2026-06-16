@echo off
:: baseline.bat - File Integrity Monitor Baseline4
:: Skips node_modules and .next since they are auto-generated dependencies that change constantly.

setlocal EnableDelayedExpansion

:: Setup the target and baseline paths
set "TARGET_DIR=C:\Users\Manet\Code\target-app"
set "BASELINE_FILE=C:\Users\Manet\Code\file-integrity-checker\baseline.txt"

:: Make sure the target directory actually exists before starting
if not exist "%TARGET_DIR%\" (
    echo [ERROR] Target directory "%TARGET_DIR%" does not exist.
    goto :EOF
)

:: Clear out any old baseline file and set up the new file header
echo Initialising baseline database...
del "%BASELINE_FILE%" 2>nul

echo # FIM Baseline Database>> "%BASELINE_FILE%"
echo # Generated : %DATE% %TIME%>> "%BASELINE_FILE%"
echo # Target    : %TARGET_DIR%>> "%BASELINE_FILE%"
echo # Excluded  : node_modules and .next>> "%BASELINE_FILE%"
echo # Format    : SHA-256 hash followed by filepath>> "%BASELINE_FILE%"
echo # ---------------------------------------------------------------->> "%BASELINE_FILE%"

set /a FILE_COUNT=0
set /a SKIP_COUNT=0

echo.
echo Scanning "%TARGET_DIR%" recursively ...
echo Excluding: node_modules\  and  .next\
echo ---------------------------------------------------------------

:: Loop through all files in the directory recursively
for /r "%TARGET_DIR%" %%V in (*) do (

    set "CURRENT_FILE=%%~V"
    set "IS_EXCLUDED=0"

    :: Check if the file is inside node_modules, .next, or .git by seeing if stripping the folder name changes the path string
    if "!CURRENT_FILE:\node_modules\=!" NEQ "!CURRENT_FILE!" set "IS_EXCLUDED=1"
    if "!CURRENT_FILE:\.next\=!" NEQ "!CURRENT_FILE!" set "IS_EXCLUDED=1"
    if "!CURRENT_FILE:\.git\=!" NEQ "!CURRENT_FILE!" set "IS_EXCLUDED=1"

    if "!IS_EXCLUDED!"=="1" (
        set /a SKIP_COUNT+=1
    ) else (
        :: File is safe to process, let's run the hash
        echo Hashing: !CURRENT_FILE!

        certutil -hashfile "!CURRENT_FILE!" SHA256 > "%TEMP%\fim_hash_tmp.txt" 2>&1

        if !ERRORLEVEL! NEQ 0 (
            echo    [WARNING] Could not hash "!CURRENT_FILE!" - skipping.
        ) else (

            :: Extract the actual 64-character SHA-256 hash from the certutil output file
            set "RAW_HASH="
            set "CAPTURE_NEXT=0"

            for /f "usebackq tokens=1-9 delims= " %%T in ("%TEMP%\fim_hash_tmp.txt") do (
                if !CAPTURE_NEXT! EQU 1 (
                    set "RAW_HASH=%%T%%U%%V%%W%%X%%Y%%Z"
                    set "CAPTURE_NEXT=0"
                )
                if /i "%%T"=="SHA256" set "CAPTURE_NEXT=1"
            )

            :: Ensure we successfully grabbed exactly 64 characters before saving
            if defined RAW_HASH (
                if "!RAW_HASH:~63,1!" NEQ "" if "!RAW_HASH:~64,1!" EQU "" (
                    echo !RAW_HASH!  !CURRENT_FILE!>> "%BASELINE_FILE%"
                    set /a FILE_COUNT+=1
                ) else (
                    echo    [WARNING] Hash parse failed for "!CURRENT_FILE!" - skipping.
                )
            ) else (
                echo    [WARNING] No hash extracted for "!CURRENT_FILE!" - skipping.
            )
        )
    )
)

:: Clean up the temporary hash file
del "%TEMP%\fim_hash_tmp.txt" 2>nul

echo.
echo ===============================================================
echo  BASELINE COMPLETE
echo  Files indexed : %FILE_COUNT%
echo  Files skipped : %SKIP_COUNT%  (node_modules + .next)
echo  Saved to      : %BASELINE_FILE%
echo  Timestamp     : %DATE% %TIME%
echo ===============================================================
echo.

endlocal