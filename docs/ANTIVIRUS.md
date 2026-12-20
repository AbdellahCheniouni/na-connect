# NA Connect and antivirus programs

## Why a security program may warn about it (honest answer)

NA Connect lets another person see and control a computer. Security products treat every program of
that kind (AnyDesk, TeamViewer, RustDesk and any program built from RustDesk) as *remote
administration software* and sometimes warn about it, because scammers misuse such tools.
Two more things make a warning likelier for this build:

- It is **not digitally signed** yet (a certificate normally costs money), so Windows SmartScreen and
  antivirus programs have no publisher reputation to rely on.
- It is a **new file** that few people have downloaded yet.

Nothing in the code tries to hide from security software, and nothing will be added to do that.
The program shows a window when someone connects, asks for your approval, and runs a normal
Windows service that you can see and remove in *Apps and features*.

## What gives you real assurance

1. **Download only from this repository's Releases page.**
2. **Check the file is the one GitHub built from this source:**
   - SHA-256: compare with `SHA256SUMS.txt` in the same release
     (`certutil -hashfile NA-Connect-1.5.5-x86_64-Setup.exe SHA256`).
   - Build attestation (needs the GitHub CLI):
     `gh attestation verify NA-Connect-1.5.5-x86_64-Setup.exe --repo AbdellahCheniouni/na-connect`
3. Upload it to <https://www.virustotal.com> and read the result for yourself. One or two engines
   flagging a remote-control program as "riskware / RemoteAdmin" is common; many engines flagging it
   as a trojan is not, and then you should not install it.
4. Only if 1–3 are fine and your product still blocks it, add an exception for
   `C:\Program Files\NA-Connect`. Never add an exception for a file whose source you cannot verify.

## If the window appears and then closes by itself

That is the typical sign of a security program that moved program files to quarantine after the
installation, or that stops the program while it runs. Run `NA-Connect-Check.bat` (in the program
folder): it compares every file with `files-sha256.txt`, starts the program for 20 seconds and records
the exit code, and reads the Windows crash events and Microsoft Defender detections. Kaspersky's own
detections are only visible in Kaspersky (Quarantine / Reports).

## If Kaspersky (or another product) blocks it

Ask the vendor to re-check the file. This is the legitimate way to get a program allowed:

- **Kaspersky**: open <https://opentip.kaspersky.com>, upload the exe, and if you disagree with the
  verdict use *Submit to reanalyze* (enter your email so the analysts can answer). The vendor's own
  guide is "False detections by Kaspersky products. What to do?" on support.kaspersky.com.
- **Microsoft Defender**: submit the file at <https://www.microsoft.com/wdsi/filesubmission>.
- **Others**: VirusTotal lists a false-positive contact for every engine
  (docs.virustotal.com, "False Positive Contacts"). Send them the VirusTotal link and this page.

### Text you can send to a vendor

> NA Connect is an open-source remote desktop program (a rebuild of RustDesk 1.5.5, AGPL-3.0). Source:
> https://github.com/AbdellahCheniouni/na-connect . The file is built by GitHub Actions from that
> source, the SHA-256 is published in the release and the build has a GitHub build attestation.
> It asks the computer's owner for approval for every incoming connection and shows a visible window
> while a session is active. It does not hide itself, does not persist beyond a normal Windows service
> that is listed in Apps and features, and contains no code that avoids security software.
> Please re-check the attached file and, if appropriate, classify it as clean/allowed.

## The permanent fix: code signing

A signed program carries a publisher name and builds reputation with SmartScreen and with security
vendors. Options, from the cheapest, and what to expect honestly:

- **SignPath Foundation (free for open source).** Its published conditions include: an OSI-approved
  license, the project actively maintained and already released, binaries built from the team's *own*
  source in a verifiable build (forks have extra conditions), multi-factor authentication, a published
  "Code signing policy" page, manual approval of every release, and, for executable programs, "a
  certain verifiable reputation". This project is a fresh rebrand of RustDesk with a single maintainer,
  so acceptance is **uncertain and may need months of public history first**. The policy page is
  already prepared in [CODE_SIGNING_POLICY.md](../CODE_SIGNING_POLICY.md) and an inactive example of
  the workflow steps is in `docs/signpath-workflow.example.yml`. Apply at <https://signpath.org>.
- **Certum "Open Source Code Signing"**: issued only to natural persons after document verification;
  listed from about 69 EUR (check the current price and shipping/verification terms in their shop). The
  certificate shows "Open Source Developer" as the publisher.
- **SSL.com "IV" code signing**: for individuals, no company needed, paid.
- **Microsoft Artifact Signing (formerly Trusted Signing)**: paid monthly; I could not confirm whether
  Algeria is an eligible country, so check before relying on it.

A new certificate does not give instant reputation: SmartScreen and vendors still learn from downloads,
but a signed file is treated far better than an unsigned one.

Once you hold a signing service, tell the maintainer (or an assistant) and add the signing step to the
release workflow (see the example file).
