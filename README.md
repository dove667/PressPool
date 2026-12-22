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
retains data between runs. See [setup and presentation walkthrough](README.txt).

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
