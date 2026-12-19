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
     (`certutil -hashfile NA-Connect-1.5.5-x86_64-install.exe SHA256`).
   - Build attestation (needs the GitHub CLI):
     `gh attestation verify NA-Connect-1.5.5-x86_64-install.exe --repo AbdellahCheniouni/na-connect`
3. Upload it to <https://www.virustotal.com> and read the result for yourself. One or two engines
   flagging a remote-control program as "riskware / RemoteAdmin" is common; many engines flagging it
   as a trojan is not, and then you should not install it.
4. Only if 1–3 are fine and your product still blocks it, add an exception for
   `C:\Program Files\NA-Connect`. Never add an exception for a file whose source you cannot verify.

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

A signed program carries a publisher name and builds reputation with SmartScreen and security
vendors. For open-source projects there is a free route:

- **SignPath Foundation** gives free code-signing certificates to open-source projects. Its
  conditions include an OSI-approved license (AGPL-3.0 qualifies), a fully automated build, multi-factor
  authentication on GitHub and SignPath, and at least one previous release. The foundation reviews
  each application and decides; acceptance is not guaranteed. Apply at <https://signpath.org>.
- Paid alternatives: a code-signing certificate from a certificate authority, or a managed signing
  service. These are tied to the person or company that buys them.

Once a signing service is approved, the release workflow in `.github/workflows/na-connect-windows.yml`
is the place to add the signing step (the build already produces the final exe in `SignOutput/`).
