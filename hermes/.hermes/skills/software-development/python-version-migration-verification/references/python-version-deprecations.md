# Python Version Deprecations & Removals

Use this as a starting point, not a substitute for the official Python What's New and porting guide for every version in the migration range.

## Python 3.12

Notable removals include:
- `distutils` — use packaging tools such as `setuptools` or `build`
- `imp` — use `importlib`
- `asyncore` and `asynchat` — use `asyncio` or a maintained third-party library
- `smtpd` — use a maintained SMTP server/library such as `aiosmtpd`
- `lib2to3` — use a maintained parser/tool

## Python 3.13

Notable removals include several long-deprecated stdlib modules, including:
- `cgi` and `cgitb`
- `telnetlib`
- `crypt`
- `imghdr`
- `sunau`, `audioop`, and `sndhdr`
- `chunk`, `xdrlib`, and `pipes`

Check the official release notes for the complete list and behavioral changes.

## Common source-level warnings

- `is` with string or numeric literals: use `==` for value comparison.
- Invalid escape sequences: use a raw string or escape the backslash.
- Imports from deprecated locations, such as old `collections` aliases.
- C-extension and binary-wheel compatibility: verify that dependencies publish wheels for the target Python and platform.

## Safe scanning rules

Scan project-owned source only. Exclude `.venv`, `site-packages`, `.git`, caches, generated files, and vendored dependencies. A match is evidence for review, not automatically a failure: confirm the import is executed on the target version and whether a supported replacement exists.

## Recommended sources

- Python official What's New: https://docs.python.org/3/whatsnew/
- Python Porting to Python 3 guide: https://docs.python.org/3/howto/pyporting.html
- Each dependency's release notes and `Requires-Python` metadata
