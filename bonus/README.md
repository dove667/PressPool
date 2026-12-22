# Web application

Start from the repository root with `bash scripts/Practice.sh` or
`bash scripts/Start_Demo.sh`. Python uses only its standard library.

- `app.py`: loopback HTTP server, rights searches and grant entry. Mutation
  requests require the local origin and JSON; arbitrary SQL is not accepted.
- `records.py`: allowlisted table/field definitions, validation and record writes.
  The schema metadata also drives the Data manager's forms and FK dropdowns.
  Keys and immutable columns cannot be changed through those forms.
- `database.py`: isolated MySQL lifecycle, SQL client execution and table-scoped
  SELECT/INSERT/UPDATE/DELETE privileges. It does not modify an existing MySQL service.
- [Browser interface](static/README.md): rights, library, manager and SQL views.
- `queries.py`: the predefined queries and table views.
- `test_records.py`: HTTP integration tests against a temporary MySQL instance;
  run `mamba run -n AI python bonus/test_records.py` from the root.

Writes rely on the existing MySQL foreign keys, CHECKs and triggers. Removing a
referenced record returns a conflict instead of deleting its dependents. No schema
migration is needed for Data manager. Restart the server to load Python and privilege
changes; refresh the browser to load the new interface.

The `.seed-v2-ready` marker in the application's data folder records successful
sample initialization. Later starts skip sample insertion so renamed events and
deleted reviews remain changed. Practice mode always starts in a new data folder.
