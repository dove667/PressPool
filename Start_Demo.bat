@echo off
setlocal
cd /d "%~dp0"
title APEC Press Pool - MySQL
echo Starting APEC Press Pool. The first launch initializes a separate copy of MySQL.
echo Keep this window open while using the website.
where py.exe >nul 2>&1
if not errorlevel 1 (
  py -3 -B -u "bonus\app.py" %*
  goto done
)
for /d %%D in ("%LOCALAPPDATA%\Programs\Python\Python3*") do (
  if exist "%%D\python.exe" (
    "%%D\python.exe" -B -u "bonus\app.py" %*
    goto done
  )
)
python -B -u "bonus\app.py" %*
:done
if errorlevel 1 (
  echo.
  echo Check that Python 3.10 or later and MySQL Server 8.0.29 or later are installed.
  echo If necessary set MYSQL_BIN to your MySQL bin directory. See README.txt.
  pause
)
endlocal
