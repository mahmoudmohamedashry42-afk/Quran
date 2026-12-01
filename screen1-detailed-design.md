# Screen 1: Detailed Design - Home / Surah Index

## Design Overview
**Screen Name:** Home / Surah Index Screen  
**Resolution:** 390x844 (Mobile)  
**Direction:** Right-to-Left (RTL)  
**Mode:** Light & Dark supported  
**Primary Color:** #1B5E20 (Deep Emerald Green)  
**Secondary Color:** #C5A059 (Muted Gold)  
**Background:** #FAF7F2 (Warm Parchment/Cream)  
**Text Color:** #1E2421 (Dark Charcoal)

---

## Layout Structure

### Top Header Section
```
┌─────────────────────────────────────────────────────┐
│ greeting_text   |  search_bar   |  user_avatar_icon │
│  "صباح الخير"   │   [🔍]        │  [Profile Picture] │
├─────────────────────────────────────────────────────┤
```

**Components:**
- **Greeting Text:** "صباح الخير" (Good morning) - Large, friendly typography
- **Search Bar:** Offline instant search for verses/surahs
  - Placeholder: "ابحث في القرآن..." (Search Quran...)
  - Magnifier icon on left side
  - Subtle border with rounded corners
  - Background: #F5F5F5 (light) / #2A3039 (dark)
- **User Profile:** Circular avatar with initials or profile picture

**Header Styling:**
- Background: Transparent or subtle parchment tint
- Text Color: #1E2421 (light) / #F5F0E8 (dark)
- Search Bar Height: 52px
- Search Bar Border Radius: 28px (fully rounded)
- Search Bar Padding: 16px left (for icon) + 16px right margin

---

### Segmented Tabs Section
```
┌─────────────────────────────────────────────────────┐
│  [Surahs]  [Juz]   [Bookmarks]                      │
├─────────────────────────────────────────────────────┤
```

**Tab Components:**
- **Three Clickable Tabs:** Surahs, Juz, Bookmarks
- **Active Tab:** Highlighted with Emerald accent
- **Inactive Tabs:** Gray tint, normal text
- **Tab Height:** 44px
- **Tab Width:** Equal distribution (each ~33%)
- **Tab Border Radius:** 22px (pills shape)
- **Tab Font Size:** 14px medium weight
- **Tab Active State:** Background #1B5E20, White text
- **Tab Inactive State:** Background transparent, text #6B7B8C

**Tab Interaction:**
- On tap: Switch tab content, animate active state
- Visual feedback: Scale effect or background color transition
- Accessibility: Keyboard focus visible

---

### Surah List Section
```
┌─────────────────────────────────────────────────────┐
│  List Items:                                        │
│  • 1  فاتحة  |  7 verses  |  ✕ audio icon         │
│  • 2  البقرة  |  286 verses |  ▶️ audio icon        │
│  • 3  آل عمران |  200 verses|  ▶️ audio icon        │
│  ...                                                  │
└─────────────────────────────────────────────────────┘
```

**List Item Components (per Surah):**

1. **Surah Number Badge:**
   - Shape: Islamic geometric star/octagon or circular
   - Size: 36x36px minimum
   - Background: #C5A059 (Gold) in light mode, #E8DFD1 in dark mode
   - Text Color: #1E2421 (light) / #F5F0E8 (dark)
   - Font: Tajawal Bold, 14px
   - Content: Surah number (١, ٢, ٣...)

2. **Arabic Surah Name:**
   - Font: Tajawal or Cairo, 16px Regular
   - Color: #1E2421 (light) / #F5F0E8 (dark)
   - Line Height: 20px
   - Example: "الفاتحة", "البقرة", "آل عمران"

3. **Revelation Type:**
   - Text: "مكية" or "مدنية"
   - Font: Tajawal, 11px Small
   - Color: #6B7B8C (muted gray)
   - Position: Below or next to verse count

4. **Verse Count:**
   - Text: "٧ آيات", "٢٨٦ آية", "٢٠٠ آية"
   - Font: Tajawal, 12px Medium
   - Color: #6B7B8C (muted gray)

5. **Audio Play Icon:**
   - Shape: Circular button with play triangle
   - Size: 32x32px
   - Background: #E8F4FD (light) / #2A3A45 (dark)
   - Border: 1px solid #1B5E20 / #2E7D32
   - Text: "▶" White color
   - Action: Play Al-Minshawi recitation for this Surah

**List Item Layout (RTL order):**
```
┌─────────────────────────────────────┐
│ [Badge: ١]  [Name: الفاتحة]        │
│ [Details: ٧ آيات Meccan]           │
│ [Icon: ▶]                          │
└─────────────────────────────────────┘
```

**List Item Styling:**
- **Background:** #FAFAFA (light) / #2A3039 (dark)
- **Height:** 72px per item
- **Border Radius:** 16px
- **Padding:** 12px horizontal, 8px vertical
- **Hover State:** #F5F5FA (light) / #353D47 (dark)
- **Selected State:** rgba(27, 94, 32, 0.1) (light) / rgba(46, 125, 50, 0.15) (dark)

**Separator:**
- Thin line between items: 1px solid #E0E0E0 (light) / #37474F (dark)
- Or subtle shadow

---

### Continue Reading Card
```
┌─────────────────────────────────────────────────────┐
│  ┌─────────────┐  ┌─────────────────────┐          │
│  │  Card BG    │  │  Last Read Surah      │          │
│  │  (Gold gradient)│ │  Al-Fatiha, Page 1   │          │
│  │               │  │  [Quick Resume]       │          │
│  └─────────────┘  └─────────────────────┘          │
├─────────────────────────────────────────────────────┤
│  "متابعة القراءة"  (Continue Reading)              │
└─────────────────────────────────────────────────────┘
```

**Card Components:**
- **Card Background:** Gold gradient #C5A059 to #E8DFD1, or parchment texture
- **Card Radius:** 20px
- **Card Padding:** 24px
- **Card Height:** ~120px

**Card Content:**
- **Icon/Visual:** Islamic geometric pattern or calligraphy initial
- **Title:** "متابعة القراءة" (Continue Reading) - 16px Bold, #1B5E20
- **Last Read Info:**
  - Surah Name: "السورة: الفاتحة" - 14px Regular, #6B7B8C
  - Page Number: "الصفحة: ١" - 14px Regular, #6B7B8C
- **Quick Resume Button:**
  - Text: "استكمال" (Resume)
  - Background: #1B5E20 (Emerald)
  - Text Color: White
  - Font Size: 13px Semibold
  - Border Radius: 20px
  - Padding: 8px 16px
  - Hover: #145018 (darker emerald)

**Card Interaction:**
- On tap: Open Surah Index at last read position
- Smooth transition animation
- Accessible via screen readers

---

### Visual Hierarchy
1. **Header:** Greeting + Search (most prominent)
2. **Tabs:** Surahs/Juz/Bokmarks (secondary navigation)
3. **Surah List:** Main content area (primary)
4. **Continue Card:** Highlighted section (secondary action)

---

### Interaction Flows

**1. Tab Switching:**
- Tap "Surahs" → Show surah list, hide Juz/Bookmarks content
- Tap "Juz" → Show Juz-based navigation
- Tap "Bookmarks" → Show saved/bookmarked surahs only
- Animation: 200ms fade/slide transition

**2. Surah Item Click:**
- User taps any surah list item
- Navigate to Mushaf Reading Screen for that Surah
- Pass surah number (1-114)
- Smooth page transition (0.3s)

**3. Continue Reading:**
- User taps "استكمال" (Resume) on card
- Open last read Surah at last verse number
- Highlight in list with visual indicator
- Update "Last Read" metadata

**4. Audio Play:**
- User taps ▶ icon on any surah
- Open Audio Player Screen with Al-Minshawi recitation
- Start from Surah beginning
- Show progress timeline

**5. Search Functionality:**
- User types in search bar
- Filter surah list in real-time
- Search by: Surah number, Arabic name, revelation type
- "No results" state with friendly message

---

### Accessibility Considerations
- **Touch Targets:** Minimum 48px height for all interactive elements
- **Contrast Ratio:** 4.5:1 minimum for text vs background
- **Screen Reader:** Proper ARIA labels on all interactive elements
- **Focus Management:** Visible focus ring on keyboard navigation
- **RTL Support:** All text, icons, and layout mirror for Arabic

---

### Dark Mode Adaptation
When user enables Dark Mode:

| Element | Light Mode | Dark Mode |
|---------|-----------|-----------|
| Background | #FAF7F2 | #121614 |
| Surface | #FFFFFF | #1A222A |
| Primary Accent | #1B5E20 | #2E7D32 |
| Secondary Accent | #C5A059 | #E8DFD1 |
| Text | #1E2421 | #F5F0E8 |
| Muted Text | #6B7B8C | #888888 |
| Search Bar BG | #F5F5F5 | #2A3039 |
| List Item BG | #FAFAFA | #2A3039 |
| Active Tab | #1B5E20 bg, white text | #2E7D32 bg, white text |
| Badge BG | #C5A059 | #E8DFD1 |
| Hover State | #F5F5FA | #353D47 |
| Selected Item | rgba(27,94,32,0.1) | rgba(46,125,50,0.15) |

---

### Islamic Design Enhancements
- **Geometric Pattern Background:** Subtle Islamic geometric pattern as subtle overlay
- **Golden Ratio Layout:** Dimensions follow Islamic geometric principles
- **Calligraphy Elements:** Initial Arabic letters in decorative font
- **Parchment Texture:** Subtle texture on backgrounds for authenticity
- **Star/Octagon Badges:** Based on traditional Islamic geometric shapes

---

### Technical Specifications
- **Font Family:** Tajawal (UI), Amiri or custom Uthmanic Hafs (if text rendering)
- **Font Size Scale:** 12px (details) to 22px (headers)
- **Color Palette:** Full specification as above
- **Border Radii:** 8px (components), 16px (cards), 20px (major sections), 28px (search bar)
- **Shadows:** 
  - Elevated: 0 2px 8px rgba(0,0,0,0.08)
  - Card: 0 4px 12px rgba(0,0,0,0.05)
  - Floating: 0 4px 16px rgba(27,94,32,0.15)

---

### Asset Requirements
- **Surah Icons:** Play triangle icon, geometric badges
- **Background Patterns:** Islamic geometric, parchment texture
- **Avatar Images:** User profile placeholders
- **State Icons:** Selected, hover, disabled states
- **Audio Controls:** Play/pause, seek markers

---

*Design specification for Screen 1 of Holy Quran application, optimized for spiritual experience with modern minimalist Islamic aesthetic.*