# WeChat Multi

WeChat Multi is a small native macOS utility for managing cloned WeChat apps.

It wraps the common macOS multi-instance approach:

- copy `/Applications/WeChat.app`
- assign each clone a unique bundle identifier, such as `com.tencent.xinWeChat.m2`
- update the app display name and localized `InfoPlist.strings`
- ad-hoc sign the cloned app so macOS can launch it

## Features

- Create multiple WeChat clones
- Launch a selected clone
- Rebuild a clone from the current official WeChat app
- Lock and unlock a clone with `uchg`
- Rename clones with custom display names
- Delete clone apps and clean their container data
- Open the Full Disk Access settings page when macOS requires extra permission

## Requirements

- macOS 14 or newer
- Xcode command line tools or Xcode
- Official WeChat installed at `/Applications/WeChat.app`

## Build

```bash
./build.sh
```

By default the app is generated at:

```text
~/Desktop/WeChatMulti.app
```

You can override the output path:

```bash
APP_PATH=/Applications/WeChatMulti.app ./build.sh
```

## Notes

Operations that modify `/Applications` require administrator authorization.

Deleting container data under `~/Library/Containers` may require granting `WeChatMulti.app` Full Disk Access in macOS System Settings.
