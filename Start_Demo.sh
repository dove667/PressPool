#!/bin/bash
# macOS launcher for the APEC Press Pool demo. Mirrors Start_Demo.bat.
cd "$(dirname "$0")" || exit 1
echo "Starting APEC Press Pool. The first launch initializes a separate copy of MySQL."
echo "Keep this terminal open while using the website."

# The PATH can be short in a non-login shell, so also look in the Homebrew folders.
python=""
for candidate in python3 python /opt/homebrew/bin/python3 /usr/local/bin/python3; do
  if command -v "$candidate" >/dev/null 2>&1 &&
     "$candidate" -c 'import sys; raise SystemExit(sys.version_info < (3, 10))' 2>/dev/null; then
    python="$candidate"
    break
  fi
done
if [ -z "$python" ]; then
  echo "Python 3.10 or later was not found. Install it or add it to PATH, then start again."
  read -r -p "Press Return to close." _
  exit 1
fi

"$python" -B -u bonus/app.py "$@"
status=$?
if [ "$status" -ne 0 ]; then
  echo
  echo "Check that Python 3.10 or later and MySQL Server 8.0.29 or later are installed."
  echo "If necessary set MYSQL_BIN to your MySQL bin directory. See README.txt."
  read -r -p "Press Return to close." _
fi
exit "$status"
