# Browser interface

`index.html` defines the four workspace views and modal forms. `app.js` handles
rights searches, the asset library, grant entry, SQL explorer and shared helpers.
`manage.js` handles Data manager lists, schema-driven forms, edit/delete confirmation
and catalog refresh after writes. Newly created versions appear in grant dropdowns.

`app.css` styles the interface. `results.js` / `results.css` render read-only query
results. `press.png` supplies simulated previews for the original sample assets;
new assets show a placeholder because the database stores metadata, not uploads.

Serve these files through `bonus/app.py`; opening the HTML directly will not connect
to the database. Test record creation, editing, FK deletion errors and dropdown
refresh in both desktop and narrow layouts.
