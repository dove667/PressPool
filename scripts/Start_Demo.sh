#!/bin/bash
# macOS launcher for the APEC Press Pool demo. Mirrors Start_Demo.bat.
fail() {
  echo
  read -r -p "Press Return to close." _
  exit 1
}

cd "$(dirname "$0")/.." || {
  echo "Cannot open the project folder. Extract the entire ZIP to a local folder."
  fail
}
for file in \
  bonus/app.py bonus/database.py bonus/queries.py bonus/records.py \
  bonus/static/index.html bonus/static/app.css bonus/static/app.js bonus/static/manage.js \
  bonus/static/press.png bonus/static/results.css bonus/static/results.js \
  sql/01_schema.sql sql/02_sample.sql sql/03_queries.sql sql/04_checks.sql; do
  if [ ! -f "$file" ]; then
    echo "Missing project file: $file"
    echo "Extract the ENTIRE project ZIP before launching the demo."
    echo "Keep this launcher beside the bonus and sql folders."
    fail
  fi
done

echo "Starting APEC Press Pool with a separate local MySQL instance."
echo "Setup can take a minute. Keep this terminal open until the session ends."
echo

# Probe interpreters first. The PATH can be short in a non-login shell,
# so also look in the Homebrew folders.
python=""
for candidate in python3 python /opt/homebrew/bin/python3 /usr/local/bin/python3; do
  if command -v "$candidate" >/dev/null 2>&1 &&
     "$candidate" -B -S -c 'import sys; sys.exit(sys.version_info < (3,10))' 2>/dev/null; then
    python="$candidate"
    break
  fi
done
if [ -z "$python" ]; then
  echo "Python 3.10 or later is required. Install Python 3, then start again."
  fail
fi

"$python" -B -S -u bonus/app.py "$@"
status=$?
if [ "$status" -ne 0 ]; then
  echo
  echo "Check the error above and confirm MySQL Server 8.0.29 or later is installed."
  echo "If needed, point MYSQL_BIN to the folder containing mysql and mysqld."
  echo "See README.txt for setup and troubleshooting."
  fail
fi
exit "$status"
