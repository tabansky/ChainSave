# Favourites

A local-first desktop app for saving notes and links into chats, organised with tags.

## Status

The local core foundation is in place:

- Chats, items (notes and URLs) and tags persisted in an encrypted SQLite
  database (sqlite3mc via Drift); the file never has a plaintext
  `SQLite format 3` header.
- Database key and device ID stored in the OS keyring
  (`flutter_secure_storage`); no secrets on disk.
- In-chat full-text search over item text, URL, tags and file names (FTS5);
  the title/description columns are ready for link metadata.
- Responsive chat list / chat view (resizable sidebar on wide windows) with
  light and dark themes; the GTK title bar follows the app theme.
- Encrypted file attachments: each file is encrypted with its own
  secretstream key inside a `FAV1` container, attached from the composer and
  opened from the chat view. Opening writes a temporary plaintext copy that
  is deleted after 5 minutes and swept at startup. Blobs are collected when
  their item or chat is deleted, with an orphan sweep at startup. Defaults
  are 500 MB per file and 10 GB total.

Not yet implemented: pin/LRU eviction and peer fetch, drag & drop and
clipboard file paste, a settings UI for storage limits and usage, persisted
theme choice, inline image/video previews, link metadata fetching, and sync.

## Development

```bash
flutter pub get
flutter test
flutter test integration_test -d linux
flutter run -d linux
```
