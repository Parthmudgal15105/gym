# Security policy

## Supported versions

Gym is no longer developed as a product. Fixes land on the `main` branch only; there are no maintained release branches.

## What counts as a security issue

Gym has no accounts, no server and no network code. Your journal stays on your device in the app's Application Support folder. Issues worth reporting privately include:

- A way for a crafted backup file to crash the app, corrupt the journal, or write outside the app's folder.
- Anything that sends journal data off the device.
- Build scripts or project settings that could run untrusted code.

Ordinary bugs (wrong totals, layout problems) belong in a normal issue.

## How to report

Use GitHub's private vulnerability reporting: open the **Security** tab of this repository and choose **Report a vulnerability**. Please include steps to reproduce and, if possible, a minimal sample file. Don't post your real journal.

You can expect an acknowledgement within a week. Because this is a volunteer-maintained project, a fix may take longer; you're welcome to propose one in the report.
