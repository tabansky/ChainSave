# ChainSave

**A local-first, encrypted home for the links, notes, and files you want to keep.**

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Platforms](https://img.shields.io/badge/platforms-Linux%20%7C%20macOS%20%7C%20Windows%20%7C%20Android%20%7C%20iOS-4B5563)](#platforms)

ChainSave looks like a messenger, but there is nobody on the other side. Every
chat is a private collection, and every item you save is a message to yourself.
No feed, no followers, no public bookmarks — just a fast, searchable place for
the things you do not want to lose.

![ChainSave showing a private chat list and a saved link preview](screenshots/chainsave.png)

*Screenshot uses sample data.*

## Why ChainSave?

This project started with a very ordinary problem. Links, notes, snippets, and
the occasional password were saved into Telegram's **Saved Messages** because it
was always one tap away. Finding any of it later was another story: scrolling,
guessing the right keyword, and sometimes never finding the thing at all.

Chat apps are built for conversations, not for retrieval. Bookmark managers are
built for links, not for mixed content. Cloud note apps want an account and a
server before they let you save a single line.

ChainSave is the missing middle:

- **Share to it from your phone**, like sharing to a chat, and pick the right
  collection in a couple of taps.
- **Keep mixed content together** — text, links, tags, and encrypted files in
  the same item.
- **Find it later** with full-text search inside a chat and quick search across
  chats.
- **Own the data.** Everything works offline and is encrypted on your device.
  Sync is optional and the relay never sees plaintext.

> Chat = collection. Saved Messages, but actually organised.

## Features

Implemented today:

- **Chats as collections.** A built-in `Saved` inbox plus any chats you create,
  rename, or delete.
- **Notes and links** in one composer, with tags per chat.
- **Full-text search** over item text, URLs, tags, and file names (SQLite FTS5),
  plus search across chat names.
- **Encrypted at rest.** The local database is encrypted with SQLite3 Multiple
  Ciphers; the key lives in the OS keyring. The database file never exposes a
  plaintext SQLite header.
- **Encrypted attachments.** Files are encrypted with per-file keys, attached to
  items, opened through the OS, and cleaned up when items or chats are deleted.
- **Link previews.** Title, description, domain, and thumbnail fetched
  client-side from Open Graph / Twitter metadata. Opt-out in Settings.
- **Settings that persist.** Theme (system/light/dark), language (English,
  Russian, Romanian), link-preview toggle, and storage usage.
- **Experimental sync.** Encrypted, signed change sets; a relay client with
  push/pull/ACK; sync status in Settings and the sidebar. A self-hosted server
  and a manually entered URL are required today. Devices pair with a one-time
  code and a short SAS.
- **Desktop-shaped UI.** Responsive chat list and chat view, resizable sidebar
  on wide windows, light and dark themes.

## Status

ChainSave is in early development and is **not ready for daily use**. The local
core is usable; sync and mobile integrations are still being built.

- [x] Encrypted local database, chats, items, tags, search
- [x] Encrypted file attachments and storage limits
- [x] Link previews, settings, English/Russian/Romanian UI
- [x] Sync primitives, encrypted change sets, relay client, sync status
- [x] Device pairing, roster, snapshot bootstrap
- [ ] System share sheet on Android and iOS
- [ ] Drag & drop and clipboard file paste on desktop
- [ ] Blob sync, pin/LRU eviction, peer fetch
- [ ] Backup and restore
- [ ] Packaging and signed releases

See [the roadmap discussion](https://github.com/tabansky/ChainSave/issues) if you
want to help with a specific slice.

## Platforms

| Platform | Status                                  |
| -------- | --------------------------------------- |
| Linux    | Primary development target              |
| macOS    | Build target, early                     |
| Windows  | Build target, early                     |
| Android  | Build target, share integration pending |
| iOS      | Build target, share integration pending |
| Web      | Out of scope                            |

## Security and privacy

- **Local-first.** Opening chats, viewing items, editing, searching, and saving
  files all work without a network connection.
- **Encrypted by default.** Database and attachment blobs are encrypted at rest.
  Keys are kept in the operating system keyring, never in the repository or a
  plain config file.
- **Content-blind sync.** The relay stores encrypted changes and delivery
  state. It does not receive item text, chat names, tags, or file contents.
- **Code + SAS pairing.** A new device joins with a one-time code, and both
  devices show the same short code (SAS) for confirmation. The server relays an
  encrypted snapshot; a passive server never sees plaintext or keys. SAS is the
  active-MITM check: if the codes differ, cancel. If a mismatched SAS is
  confirmed anyway, a server that substituted the ephemeral keys can decrypt.
- **Sync is optional.** You can use ChainSave without an account or a server.
- **Sync is not backup.** A separate encrypted backup/restore flow is planned.
- **Link previews are a direct request.** When enabled, your device fetches the
  page and image itself, so the website sees your IP address. Turn previews off
  in Settings to stop new requests.

If you find a security issue, please do not open a public issue. Contact the
maintainer privately first.

## Getting started

Requirements:

- Flutter stable with Dart 3.13 or newer
- Linux: GTK 3, CMake, Ninja, clang, pkg-config, libsecret/keyring, libmpv
- An unlocked OS keyring (Secret Service on Linux)

```bash
flutter pub get
flutter run -d linux
```

Run the test suites:

```bash
flutter analyze
flutter test
flutter test integration_test -d linux
```

Build for a platform with the usual Flutter command, for example:

```bash
flutter build linux --release
flutter build apk --release
```

The encrypted SQLite build hook downloads a verified SQLite3 Multiple Ciphers
binary through `sqlite3`'s native hook; no system SQLite build is required.

### Sync server and pairing

Sync is optional, but a self-hosted server is required to use it. The Rust
server lives in `backend/` and needs Rust `1.100.1` and PostgreSQL 17:

```bash
cd backend
docker compose up -d db
export DATABASE_URL=postgres://chainsave:chainsave@localhost:5432/chainsave
RUSTUP_TOOLCHAIN=1.100.1 cargo run
```

In ChainSave, open Settings → Sync, set the **Server URL** (for example
`http://127.0.0.1:8080`; plain `http` is accepted only for loopback addresses),
and enable sync. The first device registers itself with the server.

To add a second device:

1. On the new device, open Settings → Sync → **Join a space**, enter the
   server URL, and start pairing. Note the one-time code it shows.
2. On the existing device, open Settings → Sync → **Add device**, enter that
   code, and connect.
3. Compare the short SAS shown on both devices and confirm it on each. If the
   codes differ, cancel: that is the active-MITM check. The new device downloads
   the encrypted snapshot and replaces its local sync state.

Joining replaces local data, so the join screen warns before starting. The
snapshot carries chat, item, tag, and attachment **metadata**, but not
attachment bytes. Files attached to existing items are listed on the new device
and become available only after blob sync (not implemented yet). Newly added
items after pairing sync normally.

## Repository layout

```text
lib/
  app/        App shell, router, theme, title bar integration
  core/       Database, crypto, sync, storage, search, settings, i18n
  features/   Chat list, chat view, composer, settings
  shared/     Shared widgets and utilities
test/         Unit and widget tests
integration_test/
backend/      Rust relay, control plane, and pairing service
```

## Contributing

Contributions are welcome. A few ground rules:

- Keep the repository in **English**: source, comments, commit messages, issues,
  pull requests, and documentation. Personal notes may live in `docs/`, which is
  gitignored and intentionally not part of the repository.
- Run `flutter analyze` and `flutter test` before opening a pull request.
- Keep the product focused: private collections, fast capture, reliable search,
  local ownership. No social features, public bookmarking, or cloud accounts.
- For larger changes, open an issue first so we can agree on the scope.

## License

[MIT](LICENSE) © 2026 tabansky
