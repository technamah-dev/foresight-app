# Fonts

The app uses **Inter**, weights 400 to 800 (design tokens in
`docs/Foresight_Project_Context.md`). The theme already sets
`fontFamily: 'Inter'` (`lib/app/theme/app_typography.dart`); until the files
below are added, Flutter falls back to the platform font without an error.

## Files expected in this folder

Static (non-variable) TrueType files, one per weight the type scale uses:

| File | Weight |
| --- | --- |
| `Inter-Regular.ttf` | 400 |
| `Inter-Medium.ttf` | 500 |
| `Inter-SemiBold.ttf` | 600 |
| `Inter-Bold.ttf` | 700 |
| `Inter-ExtraBold.ttf` | 800 |

Take them from the official Inter release (SIL Open Font License 1.1) and
commit the licence text next to them as `OFL.txt`.

## pubspec.yaml block to add with the files

```yaml
flutter:
  uses-material-design: true
  fonts:
    - family: Inter
      fonts:
        - asset: assets/fonts/Inter-Regular.ttf
          weight: 400
        - asset: assets/fonts/Inter-Medium.ttf
          weight: 500
        - asset: assets/fonts/Inter-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/Inter-Bold.ttf
          weight: 700
        - asset: assets/fonts/Inter-ExtraBold.ttf
          weight: 800
```

Do not add the `fonts:` block before the files exist: the build fails on a
missing asset.
