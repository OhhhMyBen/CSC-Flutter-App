# CSC Reviewer (`CSCApp`) — Design System & Screen Specifications

> **Purpose:** Complete UI/UX design system and screen-by-screen specification for Stitch AI and Flutter Material 3 implementation.

---

## 1. Design System & Visual Tokens

### 1.1 Brand & Layout Foundations
- **App Name:** `CSC Reviewer`
- **Brand Logo:** `logo.jpeg` (rounded square `ClipRRect`, radius `16–20dp` on hero screens, `6dp` at `28dp` size in AppBar)
- **Design Language:** Material 3 (`useMaterial3: true`), clean educational productivity aesthetic
- **Max Content Width:** `640dp` (`AppSpacing.maxContentWidth`) centered on wide/tablet viewports
- **Minimum Touch Target:** `48dp × 48dp` (`AppSpacing.minTapTarget`)
- **Spacing Scale:** `xs = 4dp`, `sm = 8dp`, `md = 16dp`, `lg = 24dp`, `xl = 32dp`, `xxl = 48dp`
- **Corner Radii:** `radiusSm = 8dp` (chips/badges/choice tiles), `radiusMd = 12dp` (inputs/buttons), `radiusLg = 20dp` (cards)

### 1.2 Typography
- **Headlines (`headlineMedium`, `headlineSmall`):** Bold (`700`)
- **Titles (`titleLarge`, `titleMedium`):** Semi-bold (`600`)
- **Body (`bodyLarge`, `bodyMedium`):** Regular (`400`), line height `1.4`
- **Monospace:** Used in JSON editors (`DatabaseManagerScreen`, `QuestionImportScreen`)

### 1.3 Color Palette & 7 Theme Modes
- **Brand Seed:** `#1E4DB7` (Royal Cobalt Blue)
- **Semantic Feedback Colors (always paired with an icon & label, never color-only):**
  - **Correct:** `#1B7F3B` (Light/Sepia) · `#6FD08C` (Dark/OLED/Dim/High Contrast)
  - **Wrong / Error:** `#B3261E` (Light/Sepia) · `#F2B8B5` (Dark/OLED/Dim/High Contrast)
  - **Warning:** `#8A5A00` (Light/Sepia) · `#FFC857` (Dark/OLED/Dim/High Contrast)
  - **Quiz Choice Feedback Tile:** `0.16` alpha tint of Correct/Wrong color + `2dp` solid border + `onSurface` text

| Theme Mode | Background (`surface`) | Card (`surfaceContainerLow`) | Primary Text (`onSurface`) | Accent / Notes |
| --- | --- | --- | --- | --- |
| **Light Mode** | Material 3 Light (`#F8F9FC`) | `#F2F4F8` | `#1A1C1E` | Seed `#1E4DB7` |
| **Dark Mode** | Material 3 Dark (`#121316`) | `#1C1D21` | `#E3E2E6` | Seed `#1E4DB7` |
| **OLED / True Black** | `#000000` | `#0A0A0A` | `#FFFFFF` | Outline `#2C2C2C`, deep contrast |
| **Dim / Night Mode** | `#15202B` | `#1E2732` | `#E7E9EA` | Seed `#4A78B8`, muted slate/navy |
| **Sepia / Reading** | `#F4ECD8` | `#EDE0C8` | `#3E2F20` | Primary `#7A4E24`, warm paper tones |
| **High Contrast** | `#000000` | `#0D0D0D` | `#FFFFFF` | Primary `#00E5FF`, Secondary `#FFD600`, `1.5dp` white borders |
| **System Default** | Follows OS Light/Dark | — | — | Switches automatically |

### 1.4 Shared Component Patterns
- **AppBar:** Centered title, `0dp` elevation (`2dp` scrolledUnderElevation), surface background.
- **Cards:** Flat (`0dp` elevation) with `1dp` (`1.5dp` in High Contrast) `outlineVariant` border and `20dp` radius.
- **Inputs:** Filled (`surfaceContainerHighest` at `40%` alpha), outlined border (`12dp` radius), `16dp` padding.
- **Quiz Answer Choices (Practice & Mock Exam):**
  - Shuffled order per question; **no `A/B/C/D` letter prefixes** (bullet/radio icon in `leading` + plain choice text).
  - Unanswered: `1dp` divider border, `radio_button_unchecked` icon.
  - Correct feedback: `0.16` alpha green tint, `2dp` green border, `check_circle` icon, bold text.
  - Wrong feedback: `0.16` alpha red tint, `2dp` red border, `cancel` icon, bold text.

---

## 2. Screen-by-Screen UI Specifications

### A. Splash & Authentication

#### 1. `SplashScreen`
- **Layout:** Centered vertical column on `SafeArea`.
- **Components:** `AppLogo` (`96dp`, radius `20dp`), App Title (`CSC Reviewer`, `headlineMedium`), centered `CircularProgressIndicator`.

#### 2. `LoginScreen`
- **Layout:** Centered scrollable form (`maxWidth: 640dp`, `24dp` padding).
- **Components:**
  - `AppLogo` (`88dp`, radius `18dp`) + `CSC Reviewer` title + subtitle `"Sign in to continue your review"`.
  - Conditional error `StatusBanner`.
  - `TextFormField`: `"Email or username"` (`Icons.person_outline`).
  - `TextFormField`: `"Password"` (`Icons.lock_outline`, visibility toggle).
  - Right-aligned `TextButton`: `"Forgot password?"`.
  - Primary `FilledButton`: `"Sign in"`.
  - Bottom `TextButton`: `"Create an account"`.

#### 3. `RegisterScreen`
- **AppBar:** `"Create account"`.
- **Layout:** Scrollable multi-section form (`maxWidth: 640dp`).
- **Components:**
  - Header `"Register"` + info `StatusBanner` explaining the 20-character registration code requirement.
  - **Registration Code** input (20-char uppercase alphanumeric).
  - **Personal Info:** First Name, Middle Name, Last Name, Birth Date picker (min age 13), Profession dropdown (`Student`, `Graduate`, `Working`, `Other`), Address.
  - **Account Credentials:** Username, Email, Password, Confirm Password.
  - Primary `FilledButton`: `"Create account"`.

#### 4. `ForgotPasswordScreen`
- **AppBar:** `"Reset password"`.
- **Components:** Instruction text, Email `TextFormField`, success/error `StatusBanner`, primary `FilledButton` (`"Send reset link"`).

#### 5. `AccountStatusScreen`
- **Layout:** Centered status view for `inactive` or `banned` accounts.
- **Components:** Large status icon (`Icons.block` or `Icons.pause_circle_outline`), error `StatusBanner`, `OutlinedButton.icon` (`"Sign out"`).

---

### B. Student Experience

#### 6. `HomeScreen` (Dashboard)
- **AppBar:** `AppLogo` (`28dp`) + `"CSC Reviewer"` title; trailing `IconButton` (`Icons.settings_outlined`, tooltip `"Settings"`).
- **Body (`SingleChildScrollView`, `maxWidth: 640dp`):**
  1. **Profile Greeting Card:** `CircleAvatar` (user initial), `"Welcome, {firstName}"`, email, compact role chip (`ADMIN` / `STUDENT`) and status chip (`ACTIVE`).
  2. **Admin Banner Card (Admin only):** Purple-accented `ListTile` (`"Admin Control Portal"`, subtitle `"Manage questions, categories, users & registration keys"`).
  3. **Section `"Core Reviewer Features"`** — 5 vertical feature cards (`ListTile` with colored `CircleAvatar` icon + title + subtitle + chevron):
     - **Practice CSC Questions** (Blue, `assignment_outlined`)
     - **Timed Mock Examination** (Indigo, `timer_outlined`)
     - **Weak Topics & Spaced Repetition** (Deep Orange, `psychology_outlined`)
     - **Performance & CSC Readiness** (Teal, `analytics_outlined`)
     - **Bookmarked Questions** (Amber, `bookmarks_outlined`, subtitle shows live saved count e.g. `"3 saved questions ready to review"`).

#### 7. `SettingsScreen`
- **AppBar:** `"Settings"`.
- **Body (`SingleChildScrollView`, `maxWidth: 640dp`):**
  1. **Account Information Card:** Avatar, Full Name, `@username`, email, Role & Status chips, divider, and icon rows for Profession, Birth Date, and Address.
  2. **App Theme Card:** Vertical list of 7 selectable theme rows with circular color preview swatch, title, description, and check indicator (`System Default`, `Light Mode`, `Dark Mode`, `OLED / True Black`, `Dim / Night Mode`, `Sepia / Reading`, `High Contrast`).
  3. **Log Out Button:** Full-width error-colored `FilledButton.icon` (`"Log Out"`).

#### 8. `PracticeSetupScreen`
- **AppBar:** `"Practice Mode Setup"`.
- **Body (`SingleChildScrollView`, `maxWidth: 640dp`):**
  - Conditional **Resumable Practice Session** card (`primaryContainer` surface, `"Resume Session"` + `"Discard"` buttons).
  - Header `"Customize Your Practice"`.
  - **Select Category** `DropdownButtonFormField` (`All Categories` + categories from `/questions`).
  - Conditional **Select Subcategory** `DropdownButtonFormField` (appears when selected category has subcategories).
  - **Number of Questions** `DropdownButtonFormField`: `10 Questions`, `20 Questions`, `30 Questions`, `Custom` (filtered to available count).
  - Conditional **Custom Number of Questions** numeric `TextFormField` (digits only, capped at available question count).
  - `SwitchListTile`: `"Randomize Question Order"`.
  - Full-width `ElevatedButton.icon`: `"Start Practice Session"`.

#### 9. `PracticeSessionScreen`
- **AppBar:** `"{Category} Practice"`; actions: Bookmark toggle (`bookmark` / `bookmark_border`), Report Issue (`report_problem_outlined`).
- **Header:** `"Question X of Y"`, subcategory chip, question count badge, `LinearProgressIndicator`.
- **Body:**
  - Question text `Card`.
  - Shuffled, letterless choice `ListTile`s. **Tapping a choice auto-checks immediately** (green/red highlight + icon) and reveals the **Explanation** card below.
- **Sticky Bottom Bar:** `"Previous"` (`TextButton.icon`) and `"Next"` / `"Finish"` (`ElevatedButton.icon`).
- **Finish Modal:** `AlertDialog` `"Practice Complete"` with score, percentage, correct/wrong/unanswered counts, time spent, `"Review Answers"`, and `"Return to Setup"`.

#### 10. `MockExamSetupScreen`
- **AppBar:** `"Mock Exam Setup"`.
- **Body (`SingleChildScrollView`, `maxWidth: 640dp`):**
  - Conditional **In-Progress Mock Exam Found** card (`"Resume Exam"` + `"Discard"`).
  - Header `"Timed Mock Examinations"`.
  - **Select Category** `DropdownButtonFormField` (`All Categories` or specific category, helper showing available count).
  - **Exam Preset Cards:**
    - `Official CSC Simulation` (`170 Questions • 190 Minutes`)
    - `Standard Mock Exam` (`50 Questions • 60 Minutes`)
    - `Quick Timed Exam` (`20 Questions • 25 Minutes`)
    - `Custom Mock Exam` (shows numeric `"Number of Exam Questions"` `TextFormField` capped at available count).
  - **Time Pressure Mode Card:** `SwitchListTile` (`"Time Pressure Mode (10s / question)"`) + `ChoiceChip`s (`10s`, `15s`, `20s`, `30s`).
  - **Exam Rules** info card.
  - Full-width `ElevatedButton.icon`: `"Begin Timed Examination"`.

#### 11. `MockExamScreen`
- **AppBar:** Live countdown timer (`MM:SS` in standard mode, `10s / Q` turning red at `<= 3s` in Time Pressure mode); actions: Question Palette (`grid_view`, hidden in Time Pressure), Bookmark toggle, Report Issue.
- **Header:** `"Question X of Y"`, `"Answered: N/Y"`, `LinearProgressIndicator`.
- **Body:** Question `Card` + shuffled, letterless choice `ListTile`s.
  - Tapping a choice highlights green (correct) or red (wrong) for `450ms`, then **auto-advances** to the next question—or **auto-finishes** on the last question.
  - In Time Pressure mode, expiring timer marks the question wrong and auto-advances (or auto-submits on the last question).
- **Sticky Bottom Bar:** `"Previous"` (disabled in Time Pressure) and `"Next"` / `"Submit Exam"`.

#### 12. `MockExamResultScreen`
- **AppBar:** `"Exam Performance Summary"` (or `"Answer Review"` in review mode).
- **Summary View:** Pass/Fail banner card (80% passing threshold), Score/Accuracy/Time metrics, Per-Category breakdown, `"Review Answers"` + `"Return"` buttons.
- **Review View:** Question-by-question cards with green/red answer highlight (no letter prefixes) and Explanation card.

#### 13. `WeakTopicsScreen`
- **AppBar:** `"Weak Topics & Spaced Repetition"`.
- **Body:** Empty state (`"No Weak Topics!"`) or summary banner (`"X Target Question(s)"`), `"Retest Weak Topics"` CTA button launching `PracticeSessionScreen`, and list of missed questions with wrong/correct counts. Questions answered correctly are automatically removed.

#### 14. `AnalyticsScreen`
- **AppBar:** `"Performance & Readiness Analytics"` + Refresh icon.
- **Body (`RefreshIndicator`):**
  1. **Estimated CSC Exam Readiness** hero card (large percentage, readiness chip: High/Moderate/Low).
  2. **Overall Performance Summary** card (`Total Exams`, `Overall Accuracy`, `Passed Exams`).
  3. **Per-Category Performance** cards (`General Information`, `Numerical Ability`, `Verbal Ability` with `correct/total (acc%)` and `LinearProgressIndicator`).
  4. **Past Exam History Log** list of completed practice and mock exam sessions.

#### 15. `BookmarkedQuestionsScreen`
- **AppBar:** `"Bookmarked Questions"`.
- **Body:** Header row (`"X saved questions"` + `"Practice All"` `FilledButton.icon`) and list of bookmarked question cards with remove-bookmark button and tap-to-view detail dialog (choices + correct answer + explanation).

---

### C. Admin Management Portal

#### 16. `AdminDashboardScreen`
- **AppBar:** `"Admin Management Portal"`.
- **Body:** Responsive `GridView` (2 columns on phone, 3 on tablet) of 7 tool cards:
  1. **Question Bank** (Blue)
  2. **Category Manager** (Teal)
  3. **JSON Question Import** (Indigo)
  4. **User Management** (Purple)
  5. **Registration Codes** (Orange)
  6. **Reported Questions** (Red)
  7. **Database File Manager** (Brown)

#### 17. `QuestionListScreen` (Question Bank)
- **AppBar:** `"Question Bank & CRUD"`; actions: Bookmark filter toggle, Import JSON.
- **FAB:** `"New Question"`.
- **Body:** Search bar + Category & Difficulty dropdown filters; scrollable list of `Dismissible` question cards:
  - **Tap card** -> opens `QuestionFormScreen` to edit (no pen icon).
  - **Slide left (`endToStart`)** -> red Delete background + `QuickAlert` confirmation dialog.
  - **Trailing icon** -> persistent Bookmark toggle.
  - Badges for ID, Difficulty (`EASY`/`MEDIUM`/`HARD`), Answer key, and Status (`Active`/`Inactive`).

#### 18. `QuestionFormScreen`
- **AppBar:** `"Add Question"` / `"Edit Question"`.
- **Body:** Form for Category, Subcategory, Difficulty, Question text, Choices A–D, Correct Answer selector, Explanation, Keywords, Status (`Active`/`Inactive`), and Save button.

#### 19. `QuestionImportScreen`
- **AppBar:** `"Import Questions (JSON)"`.
- **Body:** File picker button (`.json`/`.txt`), raw JSON `TextField`, default category dropdown, Parse & Preview summary (valid count + error list), and `"Import Valid Questions"` button.

#### 20. `CategoryManagementScreen`
- **AppBar:** `"Manage Categories"`.
- **Body:** List of categories derived directly from `/questions` showing category name, question count, and rename/delete actions.

#### 21. `UserManagementScreen`
- **AppBar:** `"User Management"`.
- **Body:** Search/filter bar + user cards showing name, email, role chip, status chip (`ACTIVE`/`INACTIVE`/`BANNED`), and action menu to activate, deactivate, ban, or change role.

#### 22. `CodeManagementScreen`
- **AppBar:** `"Registration Codes"`.
- **Body:** Generate new 20-character registration code button + list of codes with copy-to-clipboard, status (`Unused`/`Used`), used-by info, and delete action.

#### 23. `ReportManagementScreen`
- **AppBar:** `"Reported Questions"`.
- **Body:** List of student-submitted issue reports with question ID, category, reason/comment, reporter, status, and Resolve / Dismiss / Edit Question actions.

#### 24. `DatabaseManagerScreen`
- **AppBar:** `"Database File Manager"`; actions: multi-select toggle, Refresh.
- **Breadcrumb Bar:** Clickable `Root / folder / ...` chips + Up arrow + Edit JSON + Clear folder.
- **Root View:**
  - **Quick Database Cleanup** card (`"Clear All Activity Data"` and `"Clear History Only"` buttons).
  - **Activity & Transient Collections** (`history`, `examResults`, `userProgress`, `weakTopics`, `reviewSchedules`, `questionReports`, `leaderboard`, `auditLogs`).
  - **Core Collections** (`questions`, `users`, `usernames`, `emails`, `registrationCodes`, `activation_keys`, `appSettings`).
- **Folder View:** Search bar, folder/file cards, FAB `"Add Entry"` (String, Number, Boolean, JSON) or `"Delete (N)"` in multi-select mode, and JSON/value editor dialog.
