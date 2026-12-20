# Security

## Reporting a problem

Please report security problems privately through GitHub: **Security → Report a vulnerability** on
this repository, instead of a public issue. Include the version, what you did and what happened.

## What NA Connect does to protect you

See the "الحماية" section of the README: approval is always required for an incoming connection,
dangerous features (remote terminal, port tunnel, blocking your input) are off by default, no server
can be chosen through the file name, a session lasts until the person at the computer closes it (an idle limit can be switched on in Settings), and every release
comes with a SHA-256 list and a GitHub build attestation.

## Verifying a download

```
certutil -hashfile NA-Connect-1.5.5-x86_64-Setup.exe SHA256
gh attestation verify NA-Connect-1.5.5-x86_64-Setup.exe --repo AbdellahCheniouni/na-connect
```

More about antivirus warnings: [docs/ANTIVIRUS.md](docs/ANTIVIRUS.md).
