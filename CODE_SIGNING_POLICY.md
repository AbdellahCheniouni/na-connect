# Code signing policy

Status: **not signed yet.** This page is the policy the project will follow once a signing
certificate is available (for example from the SignPath Foundation, if the project is accepted).
Until then the Windows exe is unsigned and Windows SmartScreen may show a warning.

## What is signed

Only the Windows exe built by the GitHub Actions workflow `.github/workflows/na-connect-windows.yml`
from this public repository, product name **NA Connect**. Nothing built on a personal computer is
signed. Third-party parts bundled in the package (RustDesk core, Flutter engine and plugins) are
built from their open-source code by the same workflow and are listed in the repository.

## Roles

| Role | Who | What they do |
|---|---|---|
| Author, reviewer and approver | Abdellah Cheniouni (repository owner) | Writes and reviews the code, and approves every signing request by hand |

The project currently has one maintainer. Contributions from other people are reviewed by the
maintainer before they are merged. Multi-factor authentication is required on the GitHub account and
on any signing-service account.

## Rules

1. Every release is built from a tagged public commit by GitHub Actions; the log is public.
2. Every release gets a SHA-256 list and a GitHub build attestation
   (`gh attestation verify <file> --repo AbdellahCheniouni/na-connect`).
3. Each signing request is approved manually after the build and the automated smoke test pass.
4. The product name stays "NA Connect" and the version number is the same inside every file.
5. If a signed release is found to be abused or wrongly signed, signing is stopped and the
   certificate provider is told at once.

## Attribution

When signing through the SignPath Foundation is approved, the line to show is:
"Free code signing provided by SignPath.io, certificate by SignPath Foundation".

## Privacy

This project adds no analytics or tracking to the upstream RustDesk code. To set up a connection the program contacts the rendezvous/relay
server that is configured in Settings (by default the public RustDesk server `rs-ny.rustdesk.com`;
you can run your own and enter it). That server sees the device ID, the public key, the IP address
and the ID of the device you connect to. Screen, keyboard and file data are end-to-end encrypted and
only pass through a relay server in encrypted form. The setup screen links to the privacy policy that
applies to the default server. The project has not added any other data transfer; behaviour that
comes from upstream RustDesk is described in its documentation. The program can be removed from
Windows "Apps and features" (or with the Uninstall shortcut in the Start menu).

## Contact

Open an issue on this repository, or use *Security → Report a vulnerability* for security reports.
