# ps-record-ffmpeg

The small ffmpeg bundled with PS Record (legacy), a Photoshop timelapse plugin for Photoshop CC 2017
and later. It is ffmpeg with libx264, built statically with only what the plugin needs: reading
JPEG frames, scaling, padding and fading them, and writing H.264 video in MP4.

| Download | Platform |
|---|---|
| `ffmpeg-win64.zip` | Windows 10 or later, 64-bit |
| `ffmpeg-mac-universal.zip` | macOS 10.13 or later (Intel) and 11 or later (Apple Silicon), in one file |

Each release also carries the exact source code it was built from (`ffmpeg-<version>.tar.xz` and
`x264-<commit>.tar.bz2`), and `build-info.txt` lists their SHA-256 sums and the configure options.

## Licence

The ffmpeg binaries are built with libx264 and `--enable-gpl`, so they are licensed under the GNU
General Public License, version 2 or later. See `ffmpeg-LICENSE.txt` in each download. The source
code for every binary is attached to the same release, and the scripts in this repository rebuild it.

The build scripts themselves are under the MIT licence (`LICENSE`).

## Building

```
bash build.sh win64        # on Linux, with mingw-w64, nasm and pkg-config
bash build.sh mac-arm64    # on macOS, with nasm (brew install nasm)
bash build.sh mac-x86_64   # on macOS
bash smoke.sh out/<target>/ffmpeg
```

The GitHub workflow builds all three, joins the two Mac builds with `lipo`, runs the smoke test,
and publishes a release for each `v*` tag.
