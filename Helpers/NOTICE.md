# Helper binaries

Official, unmodified binaries used by LHFinder (decision 7). They are run as separate processes; LHFinder does not link them.

| file | what | version | source | archive SHA-256 | binary SHA-256 |
| --- | --- | --- | --- | --- | --- |
| `7zz` | 7-Zip, creates and extracts 7z | 26.00 (2026-02-12), macOS universal (arm64 + x86_64) | https://www.7-zip.org/a/7z2600-mac.tar.xz | `8a2ea734b52b2cb7d568f5f13e0a137bea3004b221bdbee53197728a9051c849` | `a00f6d085a82a95f6dfc69ea150e05234a12b6d5d134325dddb964cae6817488` |
| `cwebp`, `dwebp` | libwebp command line tools, WebP encode and decode | 1.6.0, macOS arm64 only | https://storage.googleapis.com/downloads.webmproject.org/releases/webp/libwebp-1.6.0-mac-arm64.tar.gz | `bc6bf84cc70f3f8574fba797d1e4a7dea4feebe9fa4be919f202413ea2b3b8f2` | cwebp `07ba910950253f18ca227d085848ff39be530f6ef22005e778cd48d4850734f2`, dwebp `7b341872a316596df8e517b6d5b1bcb9e2ca6b6489521d328f2db38d22881ca6` |

The checksums are the ones computed when the files were downloaded; the vendors do not publish SHA-256 values to compare with. Verify with `shasum -a 256`.

## Licenses (copies in `licenses/`)
- 7-Zip: GNU LGPL, with the unRAR license restriction for some code, and BSD licenses for some code. The restriction means the code must not be used to re-create the RAR compression algorithm; LHFinder only uses the `7z` format. Binary redistribution must reproduce `licenses/7-Zip-License.txt`.
- libwebp: BSD 3-clause plus a patent grant (`licenses/libwebp-COPYING.txt`, `licenses/libwebp-PATENTS.txt`).

## Limits
- `cwebp` and `dwebp` are arm64 only. An Intel Mac would need the x86_64 build; Intel support is an open owner question (PRD).
- LAME (MP3) from decision 7 is not included yet; nothing uses it.
