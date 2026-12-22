# APEC Press Pool

A MySQL-backed course project for media credits, version lineage and publication rights.

## Run the website

Requires Python 3.10+ and MySQL Server 8.0.29+ with its command-line client.
Run from the project root:

```sh
bash scripts/Practice.sh
```

On Windows, open `scripts/Practice.bat`. Practice mode uses a fresh temporary
database and discards edits when stopped. `scripts/Start_Demo.sh` / `.bat`
retains data between runs. Keep the terminal open while using the website.
Open the local URL printed in the terminal if the browser does not open automatically.
Press Ctrl+C in that terminal to stop the application and its MySQL process.

## Setup and troubleshooting

Extract the complete project and keep the `scripts`, `bonus` and `sql` folders
in their existing locations. The application uses the Python standard library;
no additional Python packages are required.

The launcher starts a separate local MySQL instance on an available port. It uses
its own data directory and credentials. Persistent demo data is stored at:

- macOS: `~/Library/Application Support/APECPressPool/course-v2`
- Windows: `%LOCALAPPDATA%\APECPressPool\course-v2`

Practice mode uses temporary data. Restart Practice to return to the original
sample; refreshing the browser keeps changes made during the current session.
Stop a persistent demo before opening another copy with the same data directory.

If MySQL is not found, set `MYSQL_BIN` to the directory containing both `mysql`
and `mysqld` (`mysql.exe` and `mysqld.exe` on Windows). On macOS, the launcher also
checks standard Homebrew and MySQL installer locations. Startup errors appear in
the launch terminal.

## Use the website

- **Rights desk:** combine filters and create publication grants.
- **Asset library:** inspect works, credits, reviews, versions and source links.
- **Data manager:** create, search, edit and delete records using foreign-key dropdowns.
  Start with events and contributors, then assets, versions, credits and reviews.
  New versions become available in the grant form without restarting.
- **SQL explorer:** run the eight predefined business queries and inspect tables.

Record identifiers stay fixed during editing. Asset type, version creation time
and source-link endpoints follow the existing immutable database rules. Photo/video
metadata is created with its parent asset; edit it separately, remove it by deleting
the parent. Referenced records cannot be deleted: remove their dependent records
first. A deletion requires confirmation; there is no cascading removal of grants,
versions, reviews or credits. Grant edits still use the existing one-window model.

## Demonstrate the permission check

1. Start Practice. SQL explorer opens Q7 with the result `1, 1, 1, 0`.
   The original portrait has no television grant for Pacific News.
2. In Rights desk, search Pacific News / Television / Active at
   18 November 2026, 10:00 (UTC+08:00). Three grants match, including portrait V2.
3. Open New grant and keep portrait V1, Pacific News, Television and the preset
   period: 18 November 2026, 09:00 to 31 December 2026, 18:00. Save the grant.
   Four grants now match, including portrait V1.
4. Run Q7 again. The result is `1, 1, 1, 1`. Adding the same grant combination
   again is rejected by the primary key.

## Run the SQL independently

In MySQL Workbench or the MySQL command-line client, create an empty schema:

```sql
CREATE DATABASE apec_course_demo CHARACTER SET utf8mb4;
USE apec_course_demo;
```

Select that schema for every script and execute the complete scripts, including
`DELIMITER` directives, in this order:

1. `sql/01_schema.sql`: create the tables, constraints, indexes and triggers.
2. `sql/02_sample.sql`: load 124 sample records.
3. `sql/03_queries.sql`: run Q1–Q8; baseline row counts are `6, 5, 3, 5, 7, 4, 1, 6`.
4. `sql/04_checks.sql`: run in a fresh client session with the same schema selected.
   The result is `15 / 15 passed`, followed by the column dictionary. Temporary
   test records are rolled back.

The manually created schema is separate from the website's database.

## Source and verification

- [Web application](bonus/README.md): server, database launcher and browser UI.
- [Schema](sql/01_schema.sql), [sample data](sql/02_sample.sql),
  [queries](sql/03_queries.sql), [integrity assertions](sql/04_checks.sql).
- [Current report](report/Report.pdf) and [LaTeX source](report/Report.tex).
- [Launchers](scripts/); [editable ER diagram](APEC_Press_Pool.drawio).
  Historical documents in `legacy/` are not the current report.

```sh
bash scripts/Start_Demo.sh --check
mamba run -n AI python bonus/test_records.py
```

The second command tests record operations against an isolated real MySQL instance.
On a machine without mamba, use `python3 bonus/test_records.py`.
