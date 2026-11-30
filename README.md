# PodcastThis

PodcastThis is a free, open-source iOS app that turns YouTube channels and single videos into offline, audio-only podcasts. It downloads audio directly to your device with album art and tags, skips ads via SponsorBlock, checks for new episodes in the background without draining your battery, and lets you skip specific speakers using local AI diarization.

---

## Screenshots

| Player | Library | Show Detail |
|---|---|---|
| <img src="assets/screenshots/player-2.jpg" width="250" alt="Full player with speaker skip banner"> | <img src="assets/screenshots/library-2.jpg" width="250" alt="Library grid of subscribed shows"> | <img src="assets/screenshots/show-detail-2.jpg" width="250" alt="Show detail and episode list"> |

| Speaker Skips | Skip Tuning | Subscriptions |
|---|---|---|
| <img src="assets/screenshots/speaker-skips.png" width="250" alt="Detected speakers with skip toggles"> | <img src="assets/screenshots/skip-tuning.png" width="250" alt="Trim silence and skip timing controls"> | <img src="assets/screenshots/subscriptions.jpg" width="250" alt="Channel subscriptions and background sync"> |

| Add Episode | Settings | SponsorBlock |
|---|---|---|
| <img src="assets/screenshots/add.png" width="250" alt="Add show or single video"> | <img src="assets/screenshots/settings.png" width="250" alt="Playback and battery settings"> | <img src="assets/screenshots/settings-sponsorblock.png" width="250" alt="SponsorBlock category toggles"> |

---

## Features

### Subscriptions and Background Downloads
* **Channel Subscriptions**: Follow YouTube channels to automatically download new episodes as audio files.
* **Single Video Downloads**: Paste a link directly in the app, or send it from Safari or the YouTube app via the native iOS Share Sheet, which adds the episode in the background without leaving the app you are in.
* **Battery-Aware Background Daemon**: Runs every 2 hours via launchd (`com.saihgupr.podcastthis`). Downloads pause automatically if your battery is below 25% and unplugged.

### Speaker-Specific Skipping (WhisperX)
* **Skip Individual Speakers**: Connect the companion desktop server to identify distinct voices in an episode.
* **Speaking Breakdown**: View talk time percentages, rename speakers, and toggle individual voices to skip automatically during playback.
* **Skip Tuning**: Adjust pre-roll and post-roll padding, silence trimming, and preview edits in real time.

### SponsorBlock and Custom Skips
* **SponsorBlock**: Strips sponsor segments, intros, outros, and self-promotions using crowdsourced timestamps.
* **Waveform Snipper**: Manually mark and save custom skip regions directly on an episode's audio waveform.

### Native iOS Audio Playback
* **Lock Screen and Control Center**: Integrates with `AVPlayer`, `MPNowPlayingInfoCenter`, and `MPRemoteCommandCenter` for Lock Screen, Control Center, CarPlay, and Bluetooth controls.
* **Playback Controls**: Variable speed from 0.75x to 2.0x, customizable skip intervals, and progress memory per episode.
* **Stereo Balance Slider**: Optional real-time left/right balance slider in Settings using `MTAudioProcessingTap`.

### Apple Watch and Lock Screen Actions
The Now Playing session carries two extra actions, reachable from the Apple Watch "..." (More) menu and the Lock Screen remote menu:

| Watch Menu Label | Action |
|:---|:---|
| Play More Like This | Skip Speaker — marks the speaker talking right now as skipped and jumps past their turn, same as the purple Skip button in the player. |
| Bookmark | Analyze Speakers — starts WhisperX speaker analysis for the playing episode, same as Analyze Speakers in the episode long-press menu. |

Apple decides the labels for these slots, so custom names cannot be guaranteed on watchOS.

---

## Optional: WhisperX Speaker Diarization

<details>
<summary><b>Computer setup instructions (macOS, Linux, Windows)</b></summary>

<br>

To enable AI speaker diarization and per-speaker skipping, run the companion FastAPI service on your computer or home server:

1. **Hugging Face Token**:
   Create a free account on [Hugging Face](https://huggingface.co), generate an access token, and accept the model conditions for:
   * [pyannote/speaker-diarization-community-1](https://huggingface.co/pyannote/speaker-diarization-community-1)
   * [pyannote/speaker-diarization-3.1](https://huggingface.co/pyannote/speaker-diarization-3.1)
   * [pyannote/segmentation-3.0](https://huggingface.co/pyannote/segmentation-3.0)

2. **Run Setup**:
   ```bash
   cd services/whisperx-service
   chmod +x setup.sh
   ./setup.sh
   ```
   Paste your Hugging Face token when prompted. The script sets up the Python virtual environment, installs dependencies, and prints your local IP.

3. **Start the Service**:
   ```bash
   ./start.sh
   ```

4. **Connect from the App**:
   In **Settings -> Computer WhisperX Server**, enter your computer's IP (e.g. `http://192.168.1.100:8000`) and tap **Test**. You can also enter SSH credentials to start and stop the service directly from the iOS app.

<img src="assets/screenshots/whisperx-setup.png" width="300" alt="WhisperX server configuration in Settings">

</details>

---

## Installation

### Requirements
* Jailbroken device running iOS 15.0 or newer (tested on iOS 15 and 16, rootless jailbreaks supported)
* Dependencies: `python3` and `ffmpeg` (installed automatically by your package manager)

### Install via Sileo / Zebra (recommended)

Add the PodcastThis Repo to your package manager of choice:

- **Repository URL:** `https://saihgupr.github.io/podcast-this/`

- **Sileo:** `sileo://source/https://saihgupr.github.io/podcast-this/`
- **Zebra:** `zbra://sources/add/https://saihgupr.github.io/podcast-this/`

Once added, search for **PodcastThis** and tap Install.

### Install via .deb
1. Download the latest `com.saihgupr.podcastthis_*.deb` from [GitHub Releases](https://github.com/saihgupr/podcast-this/releases).
2. Open the file in **Sileo** or **Zebra** to install, or copy it to your device and run `dpkg -i <file>.deb` as root over SSH.
3. Respring and open PodcastThis from the Home Screen.

---

## Command Line (SSH)

Two helper commands ship with the package in `/var/jb/usr/local/bin` (or `/usr/local/bin` on rootful jailbreaks).

### `podcastthis-add <url>`

Queues a YouTube video or channel for download without opening the app. It fetches metadata, downloads the audio, embeds square artwork and tags, applies SponsorBlock segments, and writes the episode into the library.

```bash
podcastthis-add "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
podcastthis-add "https://www.youtube.com/@SomeChannel" --subscribe
```

| Flag | Description |
|---|---|
| `--subscribe` | Subscribe to the channel instead of downloading one video. |
| `--channel <title>` | Attribute the video to a specific show title. |
| `--channel-url <url>` | Attribute the video to a specific channel URL. |

A channel URL passed without `--subscribe` is treated as a subscription, since a bare channel link has no single video to download.

On rootless jailbreaks a plain SSH login does not include `/var/jb/usr/local/bin` in `PATH`, so call the full path or add it first:

```bash
/var/jb/usr/local/bin/podcastthis-add "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
export PATH="/var/jb/usr/local/bin:$PATH"
```

### `podcastthis-daemon`

Runs the same subscription scanner the background launchd job uses. Useful for checking for new episodes on demand.

```bash
podcastthis-daemon --manual        # Scan all subscribed channels (respects battery rules)
podcastthis-daemon --force         # Scan now, ignoring the 25% battery floor
podcastthis-daemon --channel "Some Channel"
podcastthis-daemon -u "https://www.youtube.com/@SomeChannel"
```

| Flag | Description |
|---|---|
| `-c`, `--channel <target>` | Scan one show by title, channel ID, or channel URL. |
| `-u`, `--url <url>` | Scan one channel by URL. |
| `-t`, `--title <title>` | Show title to use when resolving the channel. |
| `-m`, `--manual` | Trigger a full subscriptions sync. |
| `--check-all` | Same as `--manual`. |
| `-f`, `--force` | Run even when the battery is below 25% and unplugged. |

With no target and no `--manual` / `--check-all` flag the daemon exits without scanning, to avoid battery drain.

Logs and status live next to the library data at `/var/mobile/Library/Application Support/PodcastThis/` (`state.json`, `daemon.log`, `sync_status.json`).

---

## Building from Source

Requires macOS or Linux with [Theos](https://theos.dev):

```bash
git clone https://github.com/saihgupr/podcast-this.git
cd podcast-this
make package
```

The compiled package will be in `packages/`.

---

## Support & Feedback

If you encounter any issues, bugs, or have feature requests, please [open an issue on GitHub](https://github.com/saihgupr/podcast-this/issues).

PodcastThis is open-source and free. If you find it useful, consider giving it a star on GitHub or making a donation to support development!

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/saihgupr)
