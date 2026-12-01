# Quran App UI Design Specification

**Project:** Holy Quran Application with Sheikh Mohamed Siddiq Al-Minshawi Recitation
**Platform:** Mobile (390x844)
**Style:** Clean Minimalist Islamic Modernism

---

## Color Palette

### Light Mode
- **Background:** #FAF7F2 (Warm Parchment/Cream)
- **Primary Accent:** #1B5E20 (Deep Emerald Green)
- **Secondary Accent:** #C5A059 (Muted Gold)
- **Text:** #1E2421 (Dark Charcoal)
- **Card Background:** #FFFFFF (White)
- **Divider:** #E0E0E0

### Dark Mode
- **Background:** #121614 (Deep Slate/Charcoal)
- **Primary Accent:** #2E7D32 (Soft Emerald)
- **Secondary Accent:** #E8DFD1 (Warm Sand/Gold)
- **Text:** #F5F0E8 (Off-White)
- **Card Background:** #1A222A (Dark Card)
- **Divider:** #37474F

---

## Typography

- **Quranic Text:** Uthmanic Hafs script (traditional Quranic font)
- **UI Navigation:** Cairo or Tajawal (Arabic sans-serif)
- **English Text:** System default sans-serif

---

## Key Screens

### 1. Home / Surah Index Screen

**Layout (Mobile 390x844):**

```
┌─────────────────────────────────────────────────────┐
│  Greeting   |  Search Bar   |  User Profile       │
│  "صباح الخير"   │  [magnifier]    │  [avatar]           │
├─────────────────────────────────────────────────────┤
│  C Continue Reading Card                              │
│  Last Read: Surah Al-Fatiha, Page 1                   │
│  [Quick Resume Button]                                │
├─────────────────────────────────────────────────────┤
│  Segmented Tabs:                                      │
│  [Surahs] [Juz]  [Bookmarks]                          │
├─────────────────────────────────────────────────────┤
│  List Items:                                          │
│  • 1  فاتحة  |  7 verses  |  ✕ audio icon         │
│  • 2  البقرة  |  286 verses |  ▶️ audio icon        │
│  • 3  آل عمران |  200 verses|  ▶️ audio icon        │
│  ...                                                  │
└─────────────────────────────────────────────────────┘
```

**Components:**
- **Header:** Greeting text (RTL aligned), offline search bar, user profile icon
- **Continue Reading Card:** Prominent card showing last read Surah, page number, quick-resume button
- **Segmented Tabs:** Three tabs - Surahs, Juz, Bookmarks (active tab highlighted)
- **List Items:** Each shows:
  - Surah number inside Islamic geometric star/octagon badge
  - Arabic Surah name
  - Revelation type (Makkai/Madani)
  - Verse count
  - Subtle play/download icon for Al-Minshawi's audio

**Styling:**
- Background: #FAF7F2 (light) / #121614 (dark)
- Tab text: #1E2421 (light) / #F5F0E8 (dark)
- Active tab: Emerald accent #1B5E20 (light) / #2E7D32 (dark)
- Badge background: Gold accent #C5A059 (light) / #E8DFD1 (dark)
- Text: #1E2421 (light) / #F5F0E8 (dark)
- Audio icon: Emerald tinted

---

### 2. Mushaf Reading Screen

**Layout (Mobile 390x844):**

```
┌─────────────────────────────────────────────────────┐
│ Surah Name  |  Juz #  |  Page #  |  Bookmark✓  │
│  Al-Baqarah │   1/30    |   صفحة 1   │  ☐          │
│                                         ▶ Play    │
├─────────────────────────────────────────────────────┤
│  [Golden ornamental border]                         │
│  ﴿بِسْمِ اللَّهِ الرَّحْمَـٰنِ الرَّحِيمِ﴾           │
│  [Uthmanic text, verse end marker: ١]               │
│  ﴿الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ﴾            │
│  [Uthmanic text, verse end marker: ٢]               │
│  ...                                                  │
│  [Golden ornamental border]                         │
├─────────────────────────────────────────────────────┤
│  [Bottom Floating Bar]                                │
│  ▶◀  Speed: 1.0x  |  Repeat: Off  |  ⚙️ Settings   │
│  [Mini-player: ▶▭□]                                   │
└─────────────────────────────────────────────────────┘
```

**Components:**
- **Top Bar:**
  - Surah name (Arabic)
  - Juz number (e.g., "1/30")
  - Page number (e.g., "صفحة 1")
  - Bookmark toggle (icon - filled when bookmarked)
  - Quick audio play button

- **Reading Area:**
  - Full-screen distraction-free view
  - Traditional Madinah Mushaf page style
  - Delicate golden/emerald ornamental borders
  - High-legibility Uthmanic Quranic text
  - Ornate verse-end markers containing Arabic numerals (١, ٢, ٣, etc.)

- **Bottom Floating Bar:**
  - Compact mini-player for Sheikh Al-Minshawi
  - Play/Pause button (Emerald & Gold)
  - Verse repeat toggle (Off / Repeat Verse / Repeat Surah)
  - Quick settings button (opens font size slider & theme switcher)
  - Theme switcher: Light / Dark / Sepia

**Styling:**
- Borders: Golden #C5A059 / Emerald #1B5E20 gradients
- Verse end markers: Islamic geometric patterns with Arabic numerals
- Text color: #1E2421 (light) / #F5F0E8 (dark)
- Background: Subtle parchment texture

---

### 3. Audio Player Screen (Sheikh Al-Minshawi)

**Layout (Mobile 390x844):**

```
┌─────────────────────────────────────────────────────┐
│  ◯ Islamic Calligraphy Emblem / Geometric Art        │
│  "Sheikh Mohamed Siddiq Al-Minshawi"                 │
│  "المصحف المرتل - بدون إنترنت"                       │
├─────────────────────────────────────────────────────┤
│  ███████───  12:45 ─────  2:30 remaining              │
│  [Progress Slider]                                    │
├─────────────────────────────────────────────────────┤
│  ◀◀  Previous Surah   Play/Pause  Next Surah ▶▶       │
│  ⏱️ Skip ±10s                                        │
├─────────────────────────────────────────────────────┤
│  Repeat: Off  |  1.0x  |  Sleep Timer 🌙               │
└─────────────────────────────────────────────────────┘
```

**Components:**
- **Header/Emblem:**
  - Circular calligraphy emblem or serene geometric Islamic artwork
  - Center: "Sheikh Mohamed Siddiq Al-Minshawi"
  - Below: "المصحف المرتل - بدون إنترنت" (Recited Mushaf - Offline)

- **Progress Display:**
  - Islamic artwork/background
  - Waveform visualization (subtle)
  - Elapsed timestamp (e.g., "12:45")
  - Remaining timestamp (e.g., "2:30")
  - Interactive progress slider

- **Playback Controls:**
  - Previous Surah button
  - Play/Pause button (primary: Emerald #1B5E20 / Gold #C5A059)
  - Next Surah button

- **Skip Controls:**
  - Skip +/- 10 seconds buttons

- **Bottom Bar:**
  - Repeat mode: Off / Repeat Verse / Repeat Surah
  - Playback speed: 1.0x, 1.25x
  - Sleep Timer icon 🌙

**Styling:**
- Center emblem: Islamic calligraphy style, gold/emerald tones
- Progress slider: Emerald track with gold thumb
- Buttons: Emerald background #1B5E20 / Gold accent #C5A059
- Text: #1E2421 (light) / #F5F0E8 (dark)
- Waveform: Semi-transparent gold bars

---

## Interaction Flows

### 1. From Home to Mushaf Reading
- User taps on Surah list item → Navigates to Mushaf Reading Screen for that Surah
- User taps "Continue Reading" → Opens last read Surah at last verse

### 2. From Mushaf to Audio Player
- User taps play button on top bar → Opens Audio Player Screen
- User taps verse-end marker → Starts recitation from that verse

### 3. Audio Player Controls
- Play/Pause toggles state
- Skip +/- 10 seconds moves position
- Repeat mode cycles: Off → Repeat Verse → Repeat Surah
- Speed changes update playback tempo
- Sleep timer sets automatic stop time

### 4. Theme Switching
- Light/Dark/Sepia toggle persists across screens
- Sepia mode: #F5E9DC background, #7D5A22 text

---

## Islamic Design Elements

- **Geometric Patterns:** Based on traditional Islamic geometry
- **Calligraphy:** Naskh/Thuluth styles for UI headers
- **Golden Accents:** #C5A059 / #E8DFD1 for highlights and borders
- **Emerald Accents:** #1B5E20 / #2E7D32 for primary actions
- **Parchment Texture:** Subtle background texture mimicking traditional Mushaf pages
- **Verse Markers:** Ornate end-of-verse markers with traditional Arabic numerals

---

## Technical Specifications

- **Screen Resolution:** 390x844 (iPhone 15 Pro Max / similar)
- **Direction:** Right-to-Left (RTL) for Arabic content
- **Offline-First:** All content available without internet connection
- **Audio:** Pre-loaded Sheikh Al-Minshawi recitations, streaming optional
- **Font Support:** Must support Uthmanic Hafs script characters

---

*Design generated for Holy Quran application with spiritual aesthetic focus, balancing traditional Islamic design elements with modern mobile UI/UX principles.*