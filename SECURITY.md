# Security

If you find a security problem, please do not open a public issue.
Write to **ebgdev@proton.me** instead; you will get an answer within a few days.

AppGrid runs locally. Its only network request is a daily read of the public
"latest release" page of this repository on GitHub, to tell you about updates (turn it off in
Settings → General → Check for updates). If you turn on automatic updates, it also downloads
the new release's DMG from this repository and installs it only if the app inside has the same
bundle ID, the announced version and a valid signature. It sends nothing about you and stores only its layout and
settings in `~/Library/Preferences/dev.appgrid.AppGrid.plist`.
