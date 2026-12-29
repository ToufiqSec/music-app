# Fix Listen Together Auth Guard, Supabase Session Refresh & Track Artwork Binding

## Summary
- **Task A (Listen Together auth & session refresh)**:
  - Added signed-out / expired-session guard with a **Sign In** dialog and action in `ListenTogetherEntryScreen` for both **Create Room** and **Join Room with Code**, plus `nameController.dispose()`.
  - Added safe boolean auth-state logging (never logging tokens) via `AppLogger` in `ListenTogetherEntryScreen`, `RoomProvider`, and `RoomService`.
  - Fixed `SupabaseService.syncFirebaseSession` / `syncEmailSession` so expired Supabase sessions trigger `refreshSession()` (or ID-token re-bridging) instead of falsely returning `true`.
  - Added `RoomService._requireAuthenticatedUser` (`isExpired` → `refreshSession()`) and passed the validated `user` into `_createRoomFallback`.
  - Added new migration `supabase/migrations/20261229000000_listen_together_insert_rls.sql` adding missing `INSERT` RLS policies for `rooms`, `room_members`, and `room_playback_state` scoped to `auth.uid()`.
- **Task B (Song artwork mismatches, missing banners & letter tiles)**:
  - Replaced letter-tile fallbacks and letter shimmer in `CascadingArtwork` with a neutral `Icons.music_note_rounded` placeholder.
  - Completed the YouTube thumbnail fallback chain (`hqdefault.jpg` → `mqdefault.jpg` → `default.jpg`) and raised cache limits (`960px` memory / `800px` disk).
  - Resolved `MediaItem.artUri` to HTTPS high-res and forwarded `album` in `YoutubeTrack.toMediaItem()`.
  - Preserved `album` and `composer` in `SearchCacheStore` using `fromJson` / `toJson`.
  - Removed unused `cached_network_image` import in `ArtworkResolver`, normalized URLs in `AppArtworkImage.build`, and bound `CascadingArtwork` `ValueKey`s to `trackId` + `thumbnailUrl` across `HomeScreen`, `NowPlayingScreen`, `SearchScreen`, `DownloadsScreen`, `LibraryScreen`, `MoodHubScreen`, `MiniPlayer`, `RoomScreen`, and `AppArtworkImage`.

## How It Was Tested
- **Baseline `flutter analyze --no-pub`**: `errors=0, warnings=40, infos=60` (`reports/baseline-analyze.txt`)
- **Post-fix `flutter analyze --no-pub`**: `errors=0, warnings=38, infos=60` (`reports/post-fix-analyze.txt`) — **0 new issues, 2 warnings eliminated**
- **`flutter analyze --no-pub test/listen_together_and_artwork_test.dart`**: `No issues found!`
- **Added unit tests**: `test/listen_together_and_artwork_test.dart` (per-track artwork uniqueness, `toMediaItem()` normalization, `deduplicateArtwork`, neutral placeholder widget test, distinct URL-bound `ValueKey` test, signed-out room-guard message).

## Not Tested Locally (Blockers)
- `flutter test --no-pub`: blocked locally by Windows Application Control (WDAC) blocking `flutter_tester.exe` (verified in GitHub Actions `ubuntu-latest` CI upon push).
- `flutter build apk --debug` & `android\gradlew signingReport`: no Android SDK or Java JDK installed locally (build via GitHub Actions `workflow_dispatch` on this branch).
- Emulator/phone screenshots & two-device sync test: no Android device/emulator connected.

## HUMAN-ONLY Steps
1. **Google Cloud Console**: Web OAuth client `286608319896-p37flo65r2q85lvl63rr2p3f18qa42cs.apps.googleusercontent.com` → add Authorized redirect URI `https://pxyyzwxvqrbedvlbtltq.supabase.co/auth/v1/callback`. Verify Android OAuth client package `com.toufiqsec.music_app` matches signing SHA-1.
2. **Supabase Dashboard**: Redirect URLs must include `myapp://auth-callback` (no trailing slash), `musicapp://auth-callback`, and `io.supabase.musicapp://login-callback`. Confirm Google provider uses the same Web Client ID & secret.
3. **Migration**: Apply `supabase/migrations/20261229000000_listen_together_insert_rls.sql`.
4. **Manual two-device test**: Run `docs/manual-test-listen-together.md`.
