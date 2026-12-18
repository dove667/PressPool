#!/bin/bash
# macOS launcher for a clean rehearsal database. Mirrors Practice.bat.
echo "PRACTICE MODE"
echo "Each launch uses a fresh copy of the sample records in a temporary database."
echo "Closing this session discards your practice entries."
echo
if [ ! -f "$(dirname "$0")/Start_Demo.sh" ]; then
  echo "Missing Start_Demo.sh. This file cannot run on its own."
  echo "Extract the ENTIRE project ZIP, then open Practice.sh in that folder."
  echo "Keep both launchers and the bonus and sql folders together."
  echo
  read -r -p "Press Return to close." _
  exit 1
fi
# Hand off to the main launcher, including its exit status and error handling.
bash "$(dirname "$0")/Start_Demo.sh" --practice "$@"
