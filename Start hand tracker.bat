@echo off
rem Double-click to start webcam hand tracking for Mind the Hue.
rem The first run sets up Python packages, later runs start straight away.
cd /d "%~dp0hand_tracker"
if exist .venv\Scripts\python.exe goto run
echo Setting up the hand tracker, first run only...
py -m venv .venv || python -m venv .venv
.venv\Scripts\python -m pip install --upgrade pip
.venv\Scripts\python -m pip install -r requirements.txt
if errorlevel 1 goto failed
:run
.venv\Scripts\python hand_tracker.py %*
pause
exit /b
:failed
echo Setup failed. Send Claude a screenshot of this window.
pause
