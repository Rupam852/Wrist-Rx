<div align="center">

<img src="app/assets/images/app_logo.png" alt="Wrist Rx Logo" width="100" height="100" style="border-radius: 20px"/>

# Wrist Rx

### Next-Gen Smartwatch Health, OpenRouter AI & SOS Emergency Guardian

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Node.js](https://img.shields.io/badge/Node.js-Express-339933?logo=node.js&logoColor=white)](https://nodejs.org)
[![MongoDB](https://img.shields.io/badge/MongoDB-Atlas-47A248?logo=mongodb&logoColor=white)](https://mongodb.com)
[![Firebase](https://img.shields.io/badge/Firebase-Auth%20%26%20Storage-FFCA28?logo=firebase&logoColor=black)](https://firebase.google.com)
[![Vercel](https://img.shields.io/badge/Website-Live%20on%20Vercel-000000?logo=vercel&logoColor=white)](https://wrist-rx.vercel.app)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**2-second live BLE smartwatch telemetry (BPM, SpO2, 100% watch-native Steps) · OpenRouter AI Health Chat & Watch Auto-Config · 1-Tap SOS + 112 Helpline**

[🌐 Live Website](https://wrist-rx.vercel.app) · [📥 Download APK](https://neo-files-transfer.pages.dev/download/ad3a54a49ab4) · [🐛 Report Bug](https://github.com/Rupam852/Wrist-Rx/issues) · [✨ Request Feature](https://github.com/Rupam852/Wrist-Rx/issues)

</div>

---

## 📸 Overview

| Home & Vitals | Watch Auto-Detect & BLE | OpenRouter AI Coach | SOS & 112 Guardian |
|:---:|:---:|:---:|:---:|
| Real-time BPM, SpO2 & Steps | Auto BLE + AI Auto-Config | Clean Tables & INR Guidance | GPS SMS/WhatsApp + 112 Dialer |

> 🌐 **Live Landing Page:** [wrist-rx.vercel.app](https://wrist-rx.vercel.app)

---

## ✨ Features

### 🏃 Health & Smartwatch Telemetry
- **100% Smartwatch BLE Steps** — Tracks steps directly from your smartwatch over Bluetooth Low Energy (phone accelerometer inflation removed)
- **2-Second Live SpO2 & Heart Rate Sync** — Fast BLE polling with clinical range badges (`health_rules.dart`) and physiological noise filtering
- **Auto-Detect Watch Protocols** — Automatically identifies **Noise**, **Qube 2 (`MOYOUNG-V2`)**, **Fire-Boltt / Moyoung**, **boAt**, and **Standard GATT** without manual brand selection or Watch Token prompts
- **Background AI Watch Auto-Config** — When an unrecognized watch reports `0` on a sensor and an OpenRouter API key is saved, AI automatically decodes raw BLE hex bytes into JSON parsing rules (`POST /api/ai/watch-autoconfig`)
- **Clean Background Lifecycle** — Configured with `stopWithTask="true"` so closing the app cleanly stops BLE foreground notifications
- **Offline-first with Hive** — Local health cache with cloud sync and full **Cloud + Local Data Wipe**

### 🩺 Hardware Diagnostics, Watch Log Report & OTA Updates
- **Live Hardware Diagnostics** — Real BLE RSSI signal strength and MTU negotiation tests
- **Watch Log Report** — View raw TX/RX BLE hex logs and export/email them directly to the developer (`rupambairagya08@gmail.com`) or share via Android Share Sheet
- **In-App OTA Updater** — Auto-checks for new APK releases on launch with release notes, update badge, notifications, and 1-tap browser download

### 💊 Smart Medicine Reminders
- **5-Second Precision Ticker** — High-frequency schedule checker for exact minute accuracy
- **High-Priority Android Alerts** — Uses `IMPORTANCE_HIGH` notifications plus triple-pulse smartwatch vibration bursts
- **1-Tap Test Vibration & Tap-to-Edit** — Test watch motor haptics and edit medicine schedules anytime

### 🆘 SOS Emergency Guardian & 112 Helpline
- **Play Protect Safe SOS Dispatch** — Sends live Google Maps GPS coordinates via your Default Messages App (`ACTION_SENDTO`, zero background `SEND_SMS` permission) or WhatsApp
- **National Helpline 112 Dialer** — Direct 1-tap emergency dialer inside SOS Emergency Settings

### 🤖 OpenRouter AI Health Assistant
- **Bring Your Own OpenRouter Key & Model** — Pick from free or custom OpenRouter models directly in Settings
- **Clean Structured Replies** — Renders clean Markdown tables and routines without raw `**` or `###` clutter, with auto-scroll and keyboard auto-dismiss
- **Localized INR Guidance** — Practical health & checkup suggestions in Indian Rupees (`INR`)
- **1-Tap Cloud + Local Chat Wipe** — Clean button in AI Chat clears both local and cloud conversation history

### 🔐 Authentication & Profile
- **Google Sign-In & Email/Password** via Firebase Auth
- **Firebase Storage** — Profile photo upload & management
- **Secure Local Storage** — Tokens stored via `flutter_secure_storage`

---

## 🏗️ Architecture

```
Wrist Rx/
├── 📱 app/                          # Flutter Mobile App (Material 3 + Adaptive Icons)
│   ├── lib/
│   │   ├── core/
│   │   │   ├── constants/           # App colors, strings, clinical health rules
│   │   │   ├── router/              # GoRouter navigation
│   │   │   ├── services/            # WebSocket, API, BLE & AI Auto-Config services
│   │   │   └── theme/               # AppTheme, AppColors, UI components
│   │   ├── features/
│   │   │   ├── auth/                # Login, Register screens
│   │   │   ├── home/                # Dashboard, health cards, medicine reminders
│   │   │   ├── watch/               # BLE scan, auto-detect watch telemetry
│   │   │   ├── ai/                  # OpenRouter AI chat screen
│   │   │   ├── sos/                 # SOS contacts & 112 Helpline settings
│   │   │   └── settings/            # OpenRouter config, Watch Log Report, Diagnostics, Updater
│   │   └── shared/
│   │       └── widgets/             # MainShell, reusable components
│   └── android/
│       ├── app/
│       │   ├── build.gradle.kts     # Signing config + ABI splits
│       │   ├── proguard-rules.pro   # R8 minification rules
│       │   └── wrist_rx_release.keystore  # (gitignored)
│       └── key.properties           # (gitignored)
│
├── 🖥️ backend/                      # Node.js + Express REST API (Render)
│   └── src/
│       ├── config/database.js       # MongoDB Atlas connection
│       ├── models/                  # Mongoose schemas
│       ├── routes/
│       │   ├── auth.js              # Auth & profile endpoints
│       │   ├── health.js            # Health data CRUD
│       │   ├── watch.js             # Watch device management
│       │   ├── sos.js               # SOS alert endpoints
│       │   └── ai.js                # OpenRouter AI chat & watch-autoconfig proxy
│       ├── middleware/              # Auth middleware
│       ├── jobs/                    # Scheduled tasks
│       └── index.js                 # Express + WebSocket server entry
│
└── 🌐 website/                      # Landing Page & Legal Pages (Vercel)
    ├── index.html                   # Main landing page
    ├── privacy.html                 # Dedicated Privacy Policy page
    ├── terms.html                   # Dedicated Terms & Conditions page
    ├── style.css                    # Eye-Comfort Light (default) & Obsidian Dark theme
    └── script.js                    # Theme toggle, scroll reveal, modals, clean URLs
```

---

## 🛠️ Tech Stack

### Mobile App (Flutter)
| Category | Package | Purpose |
|---|---|---|
| **State** | `flutter_riverpod` | Reactive state management |
| **Navigation** | `go_router` | Declarative routing |
| **Bluetooth** | `flutter_blue_plus` | BLE smartwatch connection & diagnostics |
| **Auth** | `firebase_auth` + `google_sign_in` | Authentication |
| **Storage** | `firebase_storage` | Profile photo cloud storage |
| **Local DB** | `hive_flutter` | Offline health data cache |
| **Secure** | `flutter_secure_storage` | Token & API key encryption |
| **Charts** | `fl_chart` | Health analytics graphs |
| **Location** | `geolocator` | GPS for SOS |
| **Notifications** | `flutter_local_notifications` | Medicine & app update alerts |
| **Background** | `flutter_foreground_task` | Foreground BLE sync |
| **SOS & Share** | `url_launcher` + `share_plus` | Default Messages/WhatsApp SOS & Log sharing |

### Backend (Node.js)
| Category | Tech | Purpose |
|---|---|---|
| **Framework** | Express.js | REST API server |
| **Database** | MongoDB Atlas + Mongoose | Health, SOS & AI chat persistence |
| **Auth** | Firebase Admin + JWT | Authentication & verification |
| **AI Proxy** | OpenRouter API | AI health chat & BLE watch auto-config |
| **Real-time** | WebSocket (`ws`) | Live watch data streaming |
| **Hosting** | Render | Backend API deployment |

---

## 🚀 Getting Started

### 1. Clone the Repository
```bash
git clone https://github.com/Rupam852/Wrist-Rx.git
cd Wrist-Rx
```

### 2. Backend Setup
```bash
cd backend
npm install
cp .env.example .env
npm start
```

### 3. Flutter App Setup
```bash
cd app
flutter pub get
# Place google-services.json in android/app/
flutter run
# Or build release split APKs:
flutter build apk --release --split-per-abi
```

### 4. Website (Local Preview)
Open `website/index.html` in any browser or VS Code Live Server. Auto-deploys to Vercel on every push to `master`.

---

## 🌐 Website

Hosted at **[wrist-rx.vercel.app](https://wrist-rx.vercel.app)**:
- Pure HTML + Vanilla CSS + JavaScript (zero frameworks)
- **Eye-Comfort Light Mode** (default) + **Obsidian Dark Mode** switcher in the top navbar
- Dedicated [privacy.html](website/privacy.html) and [terms.html](website/terms.html) pages
- Staggered `IntersectionObserver` scroll-reveal animations & responsive layout across all screen sizes
- Developer Email popup & APK Download modal with QR code

---

## 📄 License

```
MIT License — Copyright (c) 2026 Rupam Bairagya
```

---

<div align="center">

**Made with ❤️ by [Rupam Bairagya](https://github.com/Rupam852)**

*If you found this project helpful, please consider giving it a ⭐ star!*

</div>
