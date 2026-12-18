@echo off
setlocal DisableDelayedExpansion
title APEC Press Pool - Practice
echo PRACTICE MODE
echo Each launch uses a fresh copy of the sample records in a temporary database.
echo Closing this session discards your practice entries.
echo.
if not exist "%~dp0Start_Demo.bat" (
    echo Missing Start_Demo.bat. This file cannot run on its own.
    echo Extract the ENTIRE project ZIP, then open Practice.bat in that folder.
    echo Keep both launchers and the bonus and sql folders together.
    echo.
    pause
    exit /b 1
)
rem Hand off to the main launcher, including its exit status and error handling.
"%~dp0Start_Demo.bat" --practice %*
