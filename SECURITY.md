# Security

## Supported versions

| Version | Supported |
|---|---|
| 1.0.x | yes |

## Reporting a problem

Please send security problems to iamtherealcat@web.de and do not open a public issue for them. German or English is fine.

Helpful details:

- version of ONIDEV Shield and of Windows
- with or without administrator rights
- what happens and how to repeat it

Reports created by the app contain paths, your user name and the computer name. Remove them before you send a report.
Please do not send malware samples by mail.

## Known limits of version 1.0

- **No antivirus.** ONIDEV Shield has no virus signatures and no real-time protection. It does not replace antivirus
  software.
- **Files are not fully locked during quarantine.** Between the backup of a file and its deletion there is a short time in
  which another program could still replace the file. Close programs you do not trust before you move a file to quarantine,
  and scan again afterwards.
- **Restored files lose their download mark.** Windows marks files from the internet (`Zone.Identifier`). The quarantine
  does not keep this mark, so Windows no longer warns about a restored file. Only restore files you trust.
- **Registry values with a NUL character in the name.** The app shows this character as `<U+0000>`. Do not move such values
  to quarantine, because Windows does not handle these names the same way everywhere. Have them checked by someone who
  knows the registry.
- **Administrator mode needs a protected folder.** Start the app as administrator only from a folder that normal programs
  cannot write to. The recommended folder is `C:\Program Files\ONIDEV\Shield`. From other folders the app does not offer the
  restart as administrator, and it shows a warning if it was started there with administrator rights anyway.
- **The quarantine is not encrypted.** Files in it are obfuscated so that they cannot be started by accident. Their content
  is not secret.
