# Security policy

## Reporting a vulnerability

Please do not open a public issue for security-sensitive reports.

Email Gijs Verheijke via the contact details on https://gijsverheijke.com with:

- A short description of the issue
- Steps to reproduce
- The affected markjason version or commit
- Any proof-of-concept files needed to validate the report

## Scope

Security reports are most useful when they involve:

- Unsafe file handling
- Markdown or JSON parsing crashes that could be triggered by opening a file
- Update-channel or code-signing issues
- Sandbox, permission, or local-file privacy concerns

markjason is a local Mac app. It should not send user files or document contents to external services.
