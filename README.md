# Music App

A mobile music streaming app that plays music through a YouTube Music backend. The interface is clean and premium, with no YouTube Music branding on the front end.

## Features

- **Streaming:** songs, albums, playlists and podcasts
- **Fresh Picks:** a home feed of curated picks
- **Search** and **listening history**
- **Now Playing screen:** artwork-based colours, synced lyrics with translation (Hindi and Urdu), an artist section with follow, credits, and a "More from the artist" carousel
- **Listen Together:** create a room or join with a code. Everyone in the room hears the same audio at the same moment, and a host and promoted controllers can add and reorder songs in a shared queue
- **Private by default:** your personal playlists, favourites and history are never changed by a Listen Together session
- **Google sign-in**
- **In-app updates** delivered through GitHub releases

## Screenshots

Add screenshots to `docs/screenshots/` and link them here.

| Home | Now Playing | Listen Together |
|------|-------------|-----------------|
| _add image_ | _add image_ | _add image_ |

## Architecture

```
┌──────────────────────┐        ┌──────────────────────┐        ┌────────────────────┐
│   Mobile app         │  HTTPS │   Backend            │  API   │   YouTube Music    │
│                      │ ─────► │                      │ ─────► │                    │
│  UI and navigation   │        │  Catalogue proxy     │        │  Songs, albums,    │
│  Audio player        │        │  Authentication      │        │  playlists, lyrics │
│  Local state & cache │ ◄───── │  Listen Together     │        └────────────────────┘
└──────────────────────┘  sync  │  room and sync       │        ┌────────────────────┐
          │                     └──────────────────────┘ ◄──────│  Google OAuth      │
          └─────────────── sign-in redirect ───────────────────►└────────────────────┘
```

- **Mobile app:** renders the UI, controls playback, and caches artwork and recently used data.
- **Backend:** proxies catalogue requests to YouTube Music, handles authentication, and runs the room and sync service for Listen Together.
- **Listen Together:** the host's playback state is sent to the backend, which broadcasts it to every device in the room so they stay in sync.

## Tech stack

- Framework: `[add]`
- State management: `[add]`
- Audio playback: `[add]`
- Backend: `[add]`
- Auth: Google OAuth

## Getting started

### Prerequisites

- Node.js `[version]` (or the runtime your project uses)
- A Google Cloud project with an OAuth client
- Access to the backend API

### Setup

```bash
git clone https://github.com/<your-username>/<repo-name>.git
cd <repo-name>
cp .env.example .env   # fill in your own values
npm install
npm start
```

### Google OAuth

1. Create an OAuth client in Google Cloud Console.
2. Add your app's redirect URI under **Authorized redirect URIs**.
3. For Android, add your package name and SHA-1 fingerprint.
4. Put the client ID in `.env`. Never commit secrets to the repository.

## Environment variables

| Name | Description |
|------|-------------|
| `API_BASE_URL` | Backend base URL |
| `GOOGLE_CLIENT_ID` | OAuth client ID |
| `GOOGLE_REDIRECT_URI` | Must match the value registered in Google Cloud Console |

## Roadmap

- Podcast audio playback in-app
- Faster startup and smoother scrolling
- Offline downloads

## Contributing

Open an issue first to discuss larger changes. Keep pull requests focused, and describe how you tested them.

## License

`[Choose a license]`
