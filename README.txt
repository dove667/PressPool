APEC PRESS POOL    |    AI205 Database Systems

Run the website
---------------
Extract the entire folder before starting. Keep the sql and bonus folders
beside the launchers. The computer needs Python 3.10+ and MySQL Server
8.0.29+ with the mysql command-line client. The tested versions are Python
3.10 and MySQL 8.0.46 on Windows, and Python 3.12 and 3.15 with the Homebrew
MySQL 8.0.46 on macOS. No Python packages or external web services are needed.

Windows   Practice.bat      Start here. Fresh data, Q7 and Chinese rehearsal tips.
          Start_Demo.bat    Keeps the data across runs on this Windows account.

macOS     Practice.sh       Start here. Fresh data, Q7 and Chinese rehearsal tips.
          Start_Demo.sh     Keeps the data across runs on this macOS account.

On Windows, double-click one launcher. On macOS, run one launcher in a terminal
opened in this folder: ./scripts/Practice.sh or ./scripts/Start_Demo.sh. Wait for the browser
to open, keeping the console open. If the browser does not appear, open the
local URL printed there. Press Ctrl+C in the console to stop the web app and
its MySQL process. If Windows asks whether to terminate the batch job, type Y
and press Enter. Close a previous persistent run before starting it again.
Practice runs are isolated from the persistent database. Allow time for the
first MySQL startup.

The launcher uses a separate loopback-only MySQL instance on a free port.
It never needs the password to an existing MySQL service. The persistent
data directory is %LOCALAPPDATA%\APECPressPool\course-v2 on Windows and
~/Library/Application Support/APECPressPool/course-v2 on macOS. To use
another MySQL installation, set MYSQL_BIN to the folder holding mysqld and
mysql. A manual installation check is available in this project folder with
Start_Demo.bat --check on Windows or ./scripts/Start_Demo.sh --check on macOS.
On macOS the launcher also looks for Python and MySQL in the standard
Homebrew and installer folders.

Live demo on slide 9 (2 min 10 s)
---------------------------------
Launch scripts/Practice.bat or scripts/Practice.sh BEFORE the talk. Q7 runs automatically. Follow the blue
strip while rehearsing. Collapse it at the top for an English presentation.
The Guide button brings it back. The local site needs its running console.

1. Q7 checks whether Pacific News may televise the original portrait at
   10:00 UTC+8 on 18 Nov 2026. Read 1, 1, 1, 0. Each pair occurs, but
   no active grant covers this exact combination.
2. Open Rights desk. Click Search once. The filters show three active television
   grants for Pacific News. Only V2 of the portrait appears.
3. Click New grant. Keep the prefilled portrait, V1, Pacific News,
   Television and dates. Click Save grant once. Four grants now appear.
4. Return to SQL explorer. Q7 runs again and now reads 1, 1, 1, 1.
   Return to slide 10. If another query is open, select Q7 explicitly.

To repeat from scratch, stop the practice console with Ctrl+C, then open
Practice.bat or Practice.sh again. Refresh and Reset filters do not remove
saved grants. scripts/Start_Demo.bat opens Rights desk without the guide and retains
edits.

For questions after the talk, View SQL and View INSERT show the queries.
Open the portrait in Asset library. Under Credits and reviews, Daniel Cho
has two separate decisions for one byline. The table credit_review in SQL
explorer lists all six sample reviews. Q5 traces seven source versions.
Time-based reports use fixed times. Rights desk uses an adjustable clock with an
exclusive end instant. A duplicate save is rejected by the primary key.

Reproduce the SQL independently in MySQL Workbench
---------------------------------------------------
Use an empty schema and an account allowed to create tables, indexes,
triggers and procedures there. One possible setup is

    CREATE DATABASE apec_course_demo CHARACTER SET utf8mb4;
    USE apec_course_demo;

Select that schema for every script tab. Execute the entire files in order,
including their DELIMITER directives. The manual schema and the website's
isolated instance can be demonstrated independently.

sql/01_schema.sql    Twelve InnoDB relations, indexes, checks and triggers.
sql/02_sample.sql    Transactional sample. Re-running keeps existing entries.
sql/03_queries.sql   Eight business questions. Baseline row counts in order
                     are 6, 5, 3, 5, 7, 4, 1, 6.
sql/04_checks.sql    Run in a fresh session with that same schema selected.
                     Expect 15 / 15 passed, then the column dictionary.
                     The integrity checks roll back the temporary rows.

Project contents
----------------
Final_Report.pdf            Requirements, EER, normalization, dictionary,
                            MySQL results, interface and contribution form.
APEC_Press_Pool.pptx         Presentation with English speaker notes.
APEC_Press_Pool.drawio       Editable EER diagram.
Demo_Guide_CN.pdf            Illustrated rehearsal guide and 9:30 timeline.
bonus/                      Python server, MySQL launcher and local web UI.
sql/                        Independently runnable MySQL scripts.

The records, illustrative thumbnails and pool:// file references are course
examples. Photo and video cards preview an asset with simulated still images.
The database stores metadata and publication permissions. The one-window
model allows one grant per asset version, outlet and use category.

Reading the diagram alongside the SQL
-------------------------------------
Nine entity tables, the associative entity credit and two relationship
tables make up the twelve-table schema.

Receives and Is for  ->  credit
Each credit identifies one contributor and one asset. The same contributor
can take a different role on another work. Q1 shows Mei Lin as the first
person on A1 (photographer) and the second on A2 (photo editor).

Checks  ->  credit_review
Each review checks one credit through its (asset_id, contributor_id) key.
A credit can have no reviews or several. Each review keeps its own decision.
These decisions concern attribution. Publication rights are checked separately.

Has version  ->  asset_version
A file is one version of a work. Version numbers are local to the work, so
the version key is the pair (asset_id, version_no). No separate file path or
file format is stored.

Derives from  ->  version_source
The original portrait A1 V1 has no earlier file. A1 V2 has one source.
The edited video A12 V2 has two direct sources. Q5 follows all earlier files.

Permits use  ->  publication_grant
Q7 checks the version, outlet and use category together at the demo time.
Its final column changes only when the complete active grant exists. A grant
cannot start before its file version was created; the insert is rejected.

Before submission, enter each team member's real name, student ID and work
on the final page of the PDF, then save the completed copy.
