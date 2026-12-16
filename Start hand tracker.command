#!/bin/bash
# Double-click to start webcam hand tracking for Mind the Hue.
# The first run sets up Python packages (a minute or two), later runs start straight away.
cd "$(dirname "$0")/hand_tracker" || exit 1

# MediaPipe needs Python 3.9 to 3.12. Find one already on this Mac.
pick_python() {
  for c in python3.12 python3.11 python3.10 python3.9 \
           /opt/homebrew/bin/python3.12 /opt/homebrew/bin/python3.11 /opt/homebrew/bin/python3.10 \
           /usr/local/bin/python3.12 /usr/local/bin/python3.11 /usr/local/bin/python3.10 \
           /Library/Frameworks/Python.framework/Versions/3.12/bin/python3 \
           /Library/Frameworks/Python.framework/Versions/3.11/bin/python3 \
           /Library/Frameworks/Python.framework/Versions/3.10/bin/python3 \
           /Library/Frameworks/Python.framework/Versions/3.9/bin/python3 \
           python3 /usr/bin/python3; do
    p=$(command -v "$c" 2>/dev/null) || continue
    v=$("$p" -c 'import sys; print("%d.%d" % sys.version_info[:2])' 2>/dev/null) || continue
    case "$v" in 3.9|3.10|3.11|3.12) echo "$p"; return 0 ;; esac
  done
  return 1
}

# set aside an earlier setup that never got MediaPipe installed
if [ -d .venv ] && ! .venv/bin/python -c 'import mediapipe' >/dev/null 2>&1; then mv .venv ".venv-failed-$(date +%s)"; fi

if [ ! -x .venv/bin/python ]; then
  echo "Setting up the hand tracker (first run only)..."
  PY=$(pick_python)
  if [ -z "$PY" ]; then
    echo "MediaPipe needs Python 3.9 to 3.12 and none is installed."
    echo "Install Python 3.12 from https://www.python.org/downloads/macos/ then double-click this again."
    read -r; exit 1
  fi
  echo "Using $PY ($("$PY" --version 2>&1))"
  "$PY" -m venv .venv && ./.venv/bin/python -m pip install --upgrade pip && ./.venv/bin/python -m pip install -r requirements.txt
  if ! .venv/bin/python -c 'import mediapipe' >/dev/null 2>&1; then
    echo "Setup failed. Send Claude a screenshot of this window."; read -r; exit 1
  fi
fi
./.venv/bin/python hand_tracker.py "$@"
echo "Hand tracker stopped. Press Enter to close."; read -r
