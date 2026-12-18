APEC PRESS POOL    |    AI205 Database Systems

Run the website
---------------
Extract the entire folder before starting. Keep the sql and bonus folders
beside the launchers. The computer needs Python 3.10+ and MySQL Server
8.0.29+ with the mysql command-line client. The tested versions are Python
3.10 and MySQL 8.0.46 on Windows, and Python 3.12 and 3.15 with the Homebrew
MySQL 8.0.46 on macOS. No Python packages or external web services are needed.

Windows   Practice.bat        A clean database for each rehearsal or presentation.
          Start_Demo.bat      Keeps the data across runs on this Windows account.

macOS     Practice.sh         A clean database for each rehearsal or presentation.
          Start_Demo.sh       Keeps the data across runs on this macOS account.

Double-click one launcher on Windows. On macOS, run one launcher in a terminal
opened in this folder: ./Practice.sh or ./Start_Demo.sh. Wait for the browser
to open, keeping the terminal open. If the browser does not appear, open the
local URL printed there. Press Ctrl+C in the terminal to stop the web app and
its MySQL process. Close a previous persistent run before starting it again.
Practice runs are isolated from the persistent database. Allow time for the
first MySQL startup.

The launcher uses a separate loopback-only MySQL instance on a free port.
It never needs the password to an existing MySQL service. The persistent
data directory is %LOCALAPPDATA%\APECPressPool\course-v1 on Windows and
~/Library/Application Support/APECPressPool/course-v1 on macOS. To use
another MySQL installation, set MYSQL_BIN to the folder holding mysqld and
mysql. A manual installation check is available in this project folder with
Start_Demo.bat --check on Windows or ./Start_Demo.sh --check on macOS.
On macOS the launcher also looks for Python and MySQL in the standard
Homebrew and installer folders. If a copied launcher is no longer executable,
start it with bash Start_Demo.sh.

Demo walkthrough
----------------
1. Launch Practice.bat or Practice.sh. The search clock is 18 Nov 2026,
   10:00 UTC+8.
   Search Pacific News / Television / Active. The result contains three
   grants. Only V2 of the portrait appears. View SQL shows the exact SELECT.
2. Switch the use to Website and search. The same outlet has V1 online.
   Return to Television and search again. In SQL explorer, Q7 returns
   1, 1, 1, 0. All three pairs exist, but the requested triple is absent.
3. Go back to Rights desk. Choose New grant. The example is prefilled with
   Leaders’ group portrait, V1, Pacific News, Television. Set the end equal
   to the start and press Save grant to demonstrate input validation.
   Restore the end to 31 Dec 2026 at 18:00. Keep 18 Nov 2026 at 09:00 as
   the start. Save and open View INSERT. The search now returns four grants.
4. Try that entry again. The primary key prevents a duplicate. Cancel, then
   run Q7 again. The exact_grant column is now 1. Q3 also returns four rows.
5. In Asset library, open Summit highlights V2. Follow the earlier versions
   back to the original clips. In SQL explorer, Q5 traces seven ancestors.
   The eight reports use the fixed example times in 03_queries.sql. The
   rights desk has its own adjustable time, with an exclusive end instant.

Reproduce the SQL independently in MySQL Workbench
---------------------------------------------------
Use an empty schema and an account allowed to create tables, indexes,
triggers and procedures there. One possible setup is

    CREATE DATABASE apec_course_demo CHARACTER SET utf8mb4;
    USE apec_course_demo;

Select that schema for every script tab. Execute the entire files in order,
including their DELIMITER directives. The manual schema and the website's
isolated instance can be demonstrated independently.

sql/01_schema.sql    Eleven InnoDB relations, indexes, checks and triggers.
sql/02_sample.sql    Transactional sample. Re-running keeps existing entries.
sql/03_queries.sql   Eight business questions. Baseline row counts in order
                     are 6, 5, 3, 5, 7, 4, 1, 6.
sql/04_checks.sql    Run in a fresh session with that same schema selected.
                     Expect 12 / 12 passed, then the column dictionary.
                     The integrity checks roll back the temporary rows.

Project contents
----------------
Final_Report.pdf            Requirements, EER, normalization, dictionary,
                            MySQL results, interface and contribution form.
APEC_Press_Pool.pptx         Presentation with English speaker notes.
APEC_Press_Pool.drawio       Editable EER diagram.
bonus/                      Python server, MySQL launcher and local web UI.
sql/                        Independently runnable MySQL scripts.

The records, illustrative thumbnails and pool:// file references are course
examples. Photo and video cards preview an asset with simulated still images.
The database stores metadata and publication permissions. The one-window
model allows one grant per asset version, outlet and use category.

Before submission, enter each team member's real name, student ID and work
on the final page of the PDF, then save the completed copy.
