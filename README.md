# Favourites

A local-first desktop app for saving notes and links into chats, organised with tags.

## Status

The local core foundation is in place:

- Chats, items (notes and URLs) and tags persisted in an encrypted SQLite
  database (sqlite3mc via Drift); the file never has a plaintext
  `SQLite format 3` header.
- Database key and device ID stored in the OS keyring
  (`flutter_secure_storage`); no secrets on disk.
- In-chat full-text search over item text, URL titles and tags (FTS5).
- Responsive chat list / chat view with light and dark themes.

Not yet implemented: attachments (encrypted blob store and composer
attach/open), settings (storage limits, theme persistence, usage display),
link metadata fetching, and sync.

## Development

```bash
flutter pub get
flutter test
flutter test integration_test -d linux
flutter run -d linux
```
