# Swarva Architecture Guide

## Layer Overview

```text
lib/
├── main.dart                     # Bootstrap, global error boundaries, Provider root
├── core/
│   ├── constants/                # Static UI strings and tokens
│   ├── crypto/                   # Media URL decryption helpers
│   ├── errors/                   # Typed AppError & sealed AppResult<T>
│   ├── network/                  # Shared AppHttpClient with retry/backoff/timeouts
│   ├── services/                 # Stateless/singleton domain services (audio, cache, auth, sync, lyrics)
│   └── utils/                    # AppLogger (sanitized via LogSanitizer), numeric helpers
├── features/
│   ├── audiobooks/               # Audiobook models and static catalog
│   ├── listen_together/          # Real-time synchronized rooms (models, services, provider, UI)
│   └── music/                    # Core music models (YoutubeTrack, etc.)
├── providers/                    # App-wide ChangeNotifier state (AudioProvider, AuthProvider)
├── services/                     # Background platform daemon (MyAudioHandler)
├── screens/                      # Top-level tabs & routes
├── widgets/                      # Reusable UI components (CascadingArtwork, FeaturedBanner, MiniPlayer)
└── theme/                        # Twilight Calm design tokens (colors, typography, radii, shadows, motion)
```

## Key Architectural Guarantees

1. **Global Error Boundaries (`main.dart`)**:
   - `FlutterError.onError` captures framework/build errors.
   - `PlatformDispatcher.instance.onError` captures uncaught platform/async errors.
   - `runZonedGuarded` guards bootstrap and uncaught Dart zone exceptions.
   - `ErrorWidget.builder` renders a styled recovery screen instead of a blank frame.

2. **Safe Provider Lifecycle**:
   - `_MusicAppBootstrapState` tracks its `AuthProvider` listener reference and removes it on `dispose()`.
   - All top-level providers (`AudioProvider`, `AuthProvider`, `RoomProvider`) are disposed cleanly when the bootstrap widget unmounts.

3. **Shared Networking (`AppHttpClient`) & Typed Results (`AppResult<T>`)**:
   - Centralizes keep-alive `http.Client`, timeouts, headers, retry with exponential backoff (for `network`, `timeout`, `429`, `5xx`), and JSON decoding.
   - All URL logging passes through `AppLogger` → `LogSanitizer` so tokens and query parameters are stripped.

4. **Reliable Artwork Binding (`ArtworkResolver` + `CascadingArtwork`)**:
   - Forces HTTPS, upgrades Saavn thumbnails to `500x500`, normalizes YouTube URLs.
   - Binds cache keys to `trackId`, a 32-bit URL hash, fallback tier, and target size (`track:{id}_{urlHash}_{tier}:{WxH}`) to prevent stale/mismatched covers across recycled lists and filter switches.

5. **Auth & Cloud Sync Boundary**:
   - **Identity**: Firebase Auth (`FirebaseAuthService`) is the primary user identity provider.
   - **Cloud Sync & Listen Together**: Supabase (`SupabaseService`, `RoomService`) requires an active Supabase session bridged from Firebase (`syncFirebaseSession` / `syncEmailSession`).
   - `AuthProvider.isCloudSyncReady` and `cloudSyncWarning` expose bridge health so UI layers never fail silently.
