# J.A.R.V.I.S. Mobile

An on-device AI agent for mobile built with Flutter, featuring persistent SQLite memory & learning, local file/note RAG, **"Hey Jarvis"** wake-word detection, voice I/O, device actions, and a futuristic HUD interface.

## Direct APK Download (Android)

> **Note:** Wait ~2 minutes after the latest push for GitHub Actions to finish building the APK.

- **Direct APK Download:** [Download app-debug.apk](https://github.com/Achira621/jarvis-mobile/releases/latest/download/app-debug.apk)
- **All Builds (GitHub Actions):** [View Workflow Runs](https://github.com/Achira621/jarvis-mobile/actions)

## Features
- **On-Device Memory & Learning** (`MemoryService`): Automatically learns your name, preferences, and facts into SQLite and reinforces them on recall.
- **Local Files & Notes RAG** (`RagService`): Index `.txt`, `.md`, `.json`, `.csv`, `.log` files or quick notes for on-device search.
- **"Hey Jarvis" Wake-Word Detection** (`VoiceService`): Hands-free voice activation + Speech-to-Text & Text-to-Speech.
- **Device Actions** (`DeviceActionService`): Open settings, launch apps, and schedule reminders.
- **Jarvis HUD** (`JarvisOrb`, `JarvisHomeScreen`): Animated state-reactive orb and dark sci-fi interface.
