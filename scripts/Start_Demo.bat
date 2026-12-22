@echo off
setlocal DisableDelayedExpansion
title APEC Press Pool - MySQL
pushd "%~dp0.." || (
    echo Cannot open the project folder. Extract the entire ZIP to a local folder.
    pause
    exit /b 1
)
for %%F in (
    bonus\app.py bonus\database.py bonus\queries.py bonus\records.py
    bonus\static\index.html bonus\static\app.css bonus\static\app.js bonus\static\manage.js
    bonus\static\press.png bonus\static\results.css bonus\static\results.js
    sql\01_schema.sql sql\02_sample.sql sql\03_queries.sql sql\04_checks.sql
) do (
    if not exist "%%F" (
        echo Missing project file: %%F
        echo Extract the ENTIRE project ZIP before launching the demo.
        echo Keep this launcher beside the bonus and sql folders.
        goto failed
    )
)

echo Starting APEC Press Pool with a separate local MySQL instance.
echo Setup can take a minute. Keep this window open until the session ends.
echo.
rem Probe interpreters first. A stale py launcher or Store alias can exist
rem on PATH even when no usable Python is installed behind it.
py.exe -3 -B -S -c "import sys; sys.exit(sys.version_info < (3,10))" >nul 2>&1
if not errorlevel 1 goto launch_py
for /d %%D in ("%LOCALAPPDATA%\Programs\Python\Python3*" "%ProgramFiles%\Python3*") do (
    if exist "%%D\python.exe" (
        "%%D\python.exe" -B -S -c "import sys; sys.exit(sys.version_info < (3,10))" >nul 2>&1
        if not errorlevel 1 (
            set "demoPython=%%D\python.exe"
            goto launch_python
        )
    )
)
python.exe -B -S -c "import sys; sys.exit(sys.version_info < (3,10))" >nul 2>&1
if errorlevel 1 (
    echo Python 3.10 or later is required. Install Python with the Windows launcher.
    goto failed
)
set "demoPython=python.exe"

:launch_python
"%demoPython%" -B -S -u "bonus\app.py" %*
goto done

:launch_py
py.exe -3 -B -S -u "bonus\app.py" %*

:done
if errorlevel 1 (
    echo.
    echo Check the error above and confirm MySQL Server 8.0.29 or later is installed.
    echo If needed, point MYSQL_BIN to the folder containing mysql.exe and mysqld.exe.
    echo See README.txt for setup and troubleshooting.
    goto failed
)
popd
exit /b 0

:failed
echo.
pause
popd
exit /b 1
