# Contributing

Thanks for wanting to make AppGrid better! 💙

## Quick start

```sh
git clone https://github.com/ebgdev/AppGrid.git
cd AppGrid
./build.sh && open build/AppGrid.app
```

Look for 💡 comments in the code: they mark the values most worth tweaking.

## Before you open a pull request

- Keep the change focused: one fix or feature per pull request.
- Build with `./build.sh` and try it: open the grid, search, drag an icon, open a folder.
- User-facing text goes through `L("Türkçe", "English")`, so both languages stay in step.
- If you change the version, change it in both `Info.plist` and `Sources/AppGrid/AppInfo.swift`
  and add an entry to `CHANGELOG.md`.

## Reporting bugs

Open an issue with your macOS version, Mac model (Apple silicon or Intel), what you did,
what you expected and what happened. A screenshot helps.

## Katkı (Türkçe)

Katkın için teşekkürler! Hata bildirimi ve özellik isteği için issue açabilir, değişiklik
için pull request gönderebilirsin. Kullanıcıya görünen her metin `L("Türkçe", "English")`
ile iki dilde yazılır.

By contributing you agree that your contributions are licensed under the MIT License.
