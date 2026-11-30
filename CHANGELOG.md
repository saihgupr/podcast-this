# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Radio tab with live streaming (ABC Jazz + Classical NEPM presets, custom station add/edit/delete, background + lock screen playback).
- Dedicated live-radio player (live ICY track titles, visualizer, Jump to Live, station cycling, sleep timer, AirPlay) with live mini-player and active row indicators.
- Apple Watch and Lock Screen remote actions: Skip Speaker (same as the player's purple Skip button) and Analyze Speakers (same as the episode long-press action).

### Changed
- Share and Action extensions now add the link in the background instead of launching the app: they queue `podcastthis-add` as a detached downloader and dismiss the share sheet.

### Fixed
- Radio full-player polish to match podcast player: breathing artwork with LIVE badge, blurred gradient background, LIVE/Buffering pill, centered play with balanced stop button.
- Radio pause now holds the stream in place instead of quitting it, so play resumes where it left off.
- Stale "Downloading (100%)" rows no longer stick forever when iOS kills a download mid-run: downloader entries carry their PID and the app drops entries whose process is gone.

## [1.0.1] - 2026-10-29

### Fixed
- Package icon in Sileo/Zebra (Icon field now baked into control).

## [1.0.0] - 2026-10-29

### Added
- Native iOS application for iOS 14.0+ built with Swift & Theos.
- YouTube video and channel conversion into offline audio-only podcasts with background download queue.
- Channel Subscriptions with automatic new episode checking and notifications.
- Audio Player with playback speed control, lock screen / Control Center Now Playing integration, custom seek intervals, and L/R stereo audio balance slider.
- SponsorBlock integration for automated segment skipping (Sponsor, Intermission/Intro, Endcards, Outro, Self-promotion, Preview/Recap).
- User Snipper for custom manual skip regions per episode.
- WhisperX Speaker Diarization companion microservice for desktop/server (macOS, Linux, Windows) with FastAPI, PyTorch, and PyAnnote.
- Speaker-specific skips with interactive timeline segment tuning and live playback preview.
- Remote SSH management for starting, stopping, and checking WhisperX server status directly within iOS settings.
- Power-aware background sync daemon (`com.saihgupr.podcastthis`) with 2-hour interval, battery-state checks, and WiFi awareness.
- Action & Share extensions for one-tap episode queueing from Safari, YouTube, and other iOS apps.

