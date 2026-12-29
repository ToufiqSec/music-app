# Manual Two-Device Sync Test — Listen Together

Run this test with two physical Android devices (or two emulators) and a live Supabase project with `supabase_listen_together.sql` and `supabase/migrations/20261229000000_listen_together_insert_rls.sql` applied.

## Prerequisites
- Both devices have the latest debug/release APK installed.
- Two separate accounts are ready (Account A and Account B).
- Google Cloud Console and Supabase Redirect URLs match the values in `reports/final-report.md`.

## Steps

1. **Signed-out guard check (Device A)**
   - Make sure Device A is signed out.
   - Open **Listen Together** and tap **Create Room**.
   - **Expected:** A "Sign in required" dialog appears with a **Sign In** button (no raw `"You must be logged in"` SnackBar error).
   - Tap **Join Room with Code** while signed out.
   - **Expected:** Same "Sign in required" dialog with a **Sign In** button.

2. **Create Room (Device A)**
   - Sign in on Device A (test Google Sign-In and Email Sign-In).
   - Verify log output shows `firebaseSignedIn=true supabaseSignedIn=true` (no tokens printed).
   - Open **Listen Together** → tap **Create Room** → tap **Start Room**.
   - **Expected:** Room opens with a 6-character room code. Note the code.

3. **Join Room (Device B)**
   - Sign in on Device B with Account B.
   - Open **Listen Together** → tap **Join Room with Code** → enter Device A's 6-character code.
   - **Expected:** Device B joins the room and appears in the **Members** tab on both devices.

4. **Synchronized playback**
   - On Device A, play any song from **Add Songs**.
   - **Expected:** Device B loads and starts playing the same song at the same moment with matching artwork.

5. **Controller queue management**
   - On Device A, promote Device B to **Controller** in the **Members** tab.
   - On Device B, add a song to the queue from **Add Songs**.
   - **Expected:** Device A immediately shows the added song in the **Queue** tab with its correct thumbnail.

6. **Isolation check**
   - Leave or end the room.
   - **Expected:** Device A's personal playlists, liked songs, and listening history are unchanged.

7. **Sign-out & sign-in again check**
   - Sign out on Device A → confirm Create Room prompts to sign in again.
   - Sign back in → confirm Create Room succeeds and returns a fresh 6-character room code.
