#!/bin/bash
# Double-click to start webcam hand tracking for Mind the Hue.
# The first run sets up Python packages (a minute or two), later runs start straight away.
cd "$(dirname "$0")/hand_tracker" || exit 1
if [ ! -x .venv/bin/python ]; then
  echo "Setting up the hand tracker (first run only)..."
  python3 -m venv .venv && ./.venv/bin/pip install --upgrade pip && ./.venv/bin/pip install -r requirements.txt || { echo "Setup failed. Send Claude a screenshot of this window."; read -r; exit 1; }
fi
./.venv/bin/python hand_tracker.py "$@"
echo "Hand tracker stopped. Press Enter to close."; read -r
