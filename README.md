# Tieche Messaging App

A Flutter application featuring community messaging, announcements, events, Islamic Finder (Masjids & Halal Food discovery), Prayer Timings, Qibla Compass, and push notifications via Firebase Cloud Messaging (FCM).

---

## 🛠️ Prerequisites & Setup

Before running or setting up the application, ensure you have:
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.9.2 or higher)
- Android Studio / VS Code with Flutter extensions
- Android Device/Emulator or iOS Simulator

---

## 🔑 Fetching Existing Location API Keys (Geoapify & TomTom)

The **Islamic Finder** feature uses **Geoapify** and **TomTom** Places REST APIs for address geocoding and discovering nearby mosques and halal food establishments.

An existing project/application is already set up on both developer platforms under the following Google account. When setting up a new machine or workspace, log in to these consoles and fetch the existing API keys:

**Account Email:** `could.tieche@gmail.com`

### 1. Geoapify API Key
1. Go to the [Geoapify MyProjects Console](https://myprojects.geoapify.com/).
2. Log in using `could.tieche@gmail.com`.
3. Open the existing **Tieche Messaging App** project dashboard.
4. Copy the existing **Geoapify API Key**.

### 2. TomTom Developer API Key
1. Go to the [TomTom Developer Portal](https://developer.tomtom.com/).
2. Log in using `could.tieche@gmail.com`.
3. Navigate to **My Apps** and select the existing project/application.
4. Copy the existing **TomTom API Key**.

---

## ⚙️ Configuring API Keys in the App

You can configure the API keys using either of the following two methods:

### Method 1: Local Properties (Recommended for Android Dev)
Add your API keys to `android/local.properties` (this file is excluded from Git):

```properties
GEOAPIFY_API_KEY=e0a77673e3b144f1be9c94a9fe2d264e
TOMTOM_API_KEY=esUAEEEuOstCHl8Z7LUOrz3braPzywdN
```

### Method 2: Command Line `--dart-define`
Pass keys when running or building the app:

```bash
flutter run --dart-define=GEOAPIFY_API_KEY=e0a77673e3b144f1be9c94a9fe2d264e --dart-define=TOMTOM_API_KEY=esUAEEEuOstCHl8Z7LUOrz3braPzywdN
```

Or configure them in `.vscode/launch.json`:
```json
{
  "configurations": [
    {
      "name": "Tieche Messaging App",
      "request": "launch",
      "type": "dart",
      "args": [
        "--dart-define=GEOAPIFY_API_KEY=e0a77673e3b144f1be9c94a9fe2d264e",
        "--dart-define=TOMTOM_API_KEY=esUAEEEuOstCHl8Z7LUOrz3braPzywdN"
      ]
    }
  ]
}
```

---

## 🚀 Key Features

- **Community Messaging:** Real-time messages, notices, and events feed.
- **Islamic Finder:** Search for nearby mosques and halal food options with navigation directions.
- **Prayer Timings:** Daily prayer schedule calculation with Madhab customization (Shafi / Hanafi).
- **Qibla Compass:** Real-time Qibla bearing toward Mecca.
- **Push Notifications (FCM):** Single-prompt opt-in topic subscription for instant community updates.

---

## 📱 Running the App

```bash
# Get dependencies
flutter pub get

# Run on connected device
flutter run
```
