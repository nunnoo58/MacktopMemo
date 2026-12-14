# MacktopMemo

[한국어](README.md) | **English**

> This app was built with Claude, Anthropic's AI assistant. The code, build, and documentation were done together with Claude.

A macOS memo app that sticks notes to your desktop. Notes stay below other app windows and above desktop icons and widgets, and appear on every desktop (Space). You change settings by right-clicking a note.

- Requires macOS 15 or later.
- Tested on: MacBook Pro 14 (M5, macOS 27.2)
- This app is not registered with the Apple Developer Program and is not notarized by Apple. On other Macs, macOS may block it and show a warning the first time it is opened. See [First launch](#2-first-launch).
- The app's interface is in Korean only.

## Latest version: v1.1.0

- Added a trash that keeps deleted notes for 7 days. Restore or empty it from the 휴지통 (Trash) item in the right-click menu
- Changed deleting a note to move it to the trash without asking
- Added a bottom alignment option that puts text at the bottom or top of the note
- Changed notes so desktop widgets no longer cover them
- Made the margin between the text and the note edges 12 pt on all sides

For earlier changes see [CHANGELOG.en.md](CHANGELOG.en.md). The app is available from the [latest release](https://github.com/nunnoo58/MacktopMemo/releases/latest).

## Features

- Notes pinned to the desktop, below other app windows and shown on every desktop (Space)
- Rounded notes with a border that gets darker with background opacity
- 14 preset colors for background and text (12 colors at OKLCH lightness 0.8, chroma 0.1, plus white and black). Hover a swatch to preview
- Separate background and text opacity, 0\~100%
- Font selection and ⌘+ / ⌘- text size
- Text shadow that looks like desktop file names
- Lock position (no moving or resizing) and Prevent editing (no text changes)
- Open at login, with automatic saving and restoring of each note's position, size, text, and style
- A trash that keeps deleted notes for 7 days
- No Dock icon and no menu bar icon

## Installation

### 1. Download the app

1. Download `MacktopMemo-v<version>.zip` from [Releases](../../releases) and unzip it.
2. Move `MacktopMemo.app` to your Applications folder.

### 2. First launch

This app is not registered with the Apple Developer Program, so it is not signed with a paid Apple developer certificate or notarized by Apple. It is signed with a certificate the author created. Because of this, macOS blocks the app the first time you open it after downloading it from the internet and shows a warning like the one below. This does not mean the app is harmful. It means the app comes from a developer Apple has not verified.

```
"MacktopMemo" Not Opened
Apple could not verify "MacktopMemo" is free of malware that may harm your Mac or compromise your privacy.
```

Since macOS 15, right-click → Open no longer bypasses this warning. Allow it once as below, and it will open without a warning afterward.

1. Double-click the app, and click **Done** in the warning. Do not click **Move to Trash**.
2. Open System Settings → Privacy & Security and scroll down to the Security section.
3. Click **Open Anyway** next to the message that "MacktopMemo" was blocked, and confirm with your password or Touch ID.
4. Click **Open** in the dialog that appears.

If you do not see **Open Anyway**, open the app once more and check again. The button only appears within an hour of trying to open the app.

If you are comfortable with Terminal, you can remove the download flag (quarantine attribute) instead.

```
xattr -dr com.apple.quarantine /Applications/MacktopMemo.app
```

Please download the app only from this repository's [Releases](../../releases). A file from elsewhere may have been tampered with even if it has the same name.

### 3. Open at login

The app adds itself to Login Items the first time it runs. You can turn this off and on in right-click → 설정… (Settings). If System Settings needs your approval, the settings window shows a note and an **로그인 항목 열기** (Open Login Items) button.

### Notes

- **Updating**: Replace `MacktopMemo.app` in your Applications folder with the new version. Your notes are kept.
- **Uninstalling**: Turn off open at login in right-click → 설정… (Settings), quit the app, and move it to the Trash. Also delete the notes folder `~/Library/Application Support/MacktopMemo/`.

## Usage

| Action | How |
| --- | --- |
| New note | Right-click a note → 새 메모 (New Note). If there are no notes, open the app |
| Background color, text color | Right-click a note → 배경 색 (Background Color) or 글자 색 (Text Color) → pick a swatch |
| Opacity | Right-click a note → background opacity and text opacity sliders |
| Font | Right-click a note → 글꼴… (Font) |
| Text size | Click a note, then ⌘+ (⌘=) or ⌘- |
| Move | Drag the margin around the text of a note |
| Resize | Drag any edge or corner of a note |
| Bottom alignment | Right-click a note → 하단 정렬 (Bottom Alignment). On: text sits at the bottom. Off: at the top. On by default |
| Lock position, Prevent editing | Right-click a note → 위치 고정 (Lock Position), 편집 방지 (Prevent Editing). A ✓ shows when on |
| Delete note | Right-click a note → 메모 삭제 (Delete Note). Moves it to the trash without asking |
| Restore note | Right-click a note → 휴지통 (Trash) → pick a note. It returns to where it was |
| Empty trash | Right-click a note → 휴지통 (Trash) → 휴지통 비우기 (Empty Trash) |
| Settings | Right-click a note → 설정… (Settings), or open the app again while notes exist |
| Quit | Right-click a note → 종료 (Quit) |

- Lock position blocks moving and resizing. Prevent editing blocks text changes and the text size shortcuts. A note can still be deleted with either one on.
- Colors and opacity are saved per note. New notes start with a yellow (hue 90°) background at 92% opacity.
- Deleted notes stay in the trash for 7 days, then are deleted for good. The trash menu shows the days left under each note.
- Notes are saved in `~/Library/Application Support/MacktopMemo/memos.json`, and the trash in `trash.json` in the same folder.

## Known limitations

- Notes sit below other app windows, so you need to reveal the desktop to see a note that a window covers.
- If background and text opacity are both 0%, the note is invisible. Right-click where the note was to open its menu.
- One text style applies to the whole note (plain text).
- With no Dock or menu bar icon, the ⌘N, ⌘, and ⌘Q shortcuts only work while the app is in front after clicking a note.

## Testing

Results checked with v1.0.0 on a MacBook Pro 14 (M5, macOS 27.2). The right-click menu and color swatches were checked by actually clicking them.

### Done

- [x] Notes appear below other app windows, above the desktop icons and widgets
- [x] Reopening the app restores each note's position, size, text, and style
- [x] On first run, the app in the Applications folder is added to Login Items
- [x] The AutoFill item macOS adds to menus does not appear in the right-click menu
- [x] Hovering a background or text color swatch previews it, and moving away or closing the menu restores the original color
- [x] Clicking a swatch applies and saves the color and closes all menus. Opacity is kept
- [x] Clicking Lock position closes the menu and toggles it, and a ✓ shows on items that are on
- [x] The font panel closes automatically when focus moves elsewhere

## License and disclaimer

This project is distributed under [CC BY-ND 4.0](LICENSE). You may copy and redistribute it unchanged, including for commercial purposes, as long as you credit the author (NUNNOO58) and this repository. You may not distribute modified versions.

This is an unofficial personal project with no affiliation with Apple. macOS is a trademark of Apple Inc. and is used in this repository only to describe the compatible environment and features.

This software is provided "as is", without warranty of any kind. The author is not responsible for any problems arising from the use of this app, including loss of notes. Please decide whether to use it at your own discretion. The English text of the [LICENSE](LICENSE) file is the legally binding version.

## Contributing

This repository does not accept pull requests. Please report bugs or suggestions in [Issues](../../issues).
