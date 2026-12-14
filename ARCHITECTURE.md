# 🏛️ Full-Stack System Architecture Specification (`ARCHITECTURE.md`)

This document presents the complete technical architecture specification for the **Silver Lining AI** ecosystem, including authentication, 3-tier safety engine, pure PostgreSQL database storage, AI strategy pattern, and dynamic multi-language localization.

---

## 📐 1. System Overview & Context Diagram

```mermaid
graph TD
    subgraph Mobile Application (Flutter Cross-Platform)
        UI[Flutter UI Screens / AuthScreen] --> Storage[Local Storage: shared_preferences]
        UI --> AuthService[AuthService Facade]
        AuthService --> StrategyAuth[IAuthProvider Interface]
        StrategyAuth -->|isSupabaseConfigured=true| SupabaseProvider[SupabaseAuthProvider]
        StrategyAuth -->|isSupabaseConfigured=false| MockProvider[MockAuthProvider]
        
        UI --> DynamicL10n[DynamicLocalizationService]
        DynamicL10n -->|HTTP GET /api/v1/l10n/lang| L10nAPI[Localization Router]

        UI --> ApiService[ApiReframingService]
        ApiService -->|HTTP POST /api/v1/reframe + target_language| API[FastAPI Thin APIRouters]
        ApiService -->|HTTP GET /api/v1/history + Bearer JWT| API
    end

    subgraph Backend Services (3-Tier Layered Python Services)
        API --> Limiter[slowapi Rate Limiter: 5/day Guests]
        Limiter --> ReframingService[ReframingService]
        API --> HistoryService[HistoryService]
        L10nAPI --> LocalizationService[LocalizationService]
        
        ReframingService --> Safety[SafetyService: 3-Tier Safety Engine]
        ReframingService -->|If Safe| Strategy[LLMService Strategy Factory]
        Strategy -->|LLM_PROVIDER=ollama| Ollama[Local Ollama AI Server]
        Strategy -->|LLM_PROVIDER=gemini| Gemini[Google Gemini 1.5 Flash API]
        Strategy -->|LLM_PROVIDER=mock| MockLLM[MockLLMProvider: Instant <1ms Zero-CPU Tests]

        LocalizationService -->|AI Auto-Translation Pass| Strategy
        
        ReframingService --> ORM[SQLModel ORM Layer]
        HistoryService --> ORM
    end

    subgraph Data & Auth Persistence
        SupabaseProvider -->|OAuth / Email| SupabaseCloud[(Supabase Auth Cloud)]
        ORM --> PostgreSQL[(PostgreSQL Database: ReframeRecord + language col)]
        API --> JWT[Supabase JWT Verification]
    end
```

---

## 🐍 2. Backend Architecture & File-by-File Specification

The backend adheres strictly to a **3-Tier Layered Architecture** (Controller $\rightarrow$ Business Service $\rightarrow$ Data Persistence):

```
       [ Client: Flutter Mobile App / Web / Curl ]
                           │ HTTP Request
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ 1. ROUTER / API LAYER (app/api/v1/)                         │
│    - Thin HTTP Controllers (1–3 lines per endpoint)         │
│    - Handles HTTP status codes, query params, request bodies│
│    - Injects dependencies (Auth, DB session, Rate Limiter)  │
└──────────────────────────┬──────────────────────────────────┘
                           │ Pure Python Calls
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ 2. SERVICE / BUSINESS LOGIC LAYER (app/services/)           │
│    - Pure domain logic, completely decoupled from HTTP       │
│    - ReframingService, SafetyService, HistoryService        │
│    - LLM Strategy Pattern (Ollama, Gemini, Mock)           │
│    - LocalizationService (UI translations)                  │
└──────────────────────────┬──────────────────────────────────┘
                           │ ORM Models & Queries
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ 3. DATA & PERSISTENCE LAYER (app/models/ & app/core/)       │
│    - SQLModel ORM (PostgreSQL tables: User, ReframeRecord)  │
│    - Pydantic DTO Schemas (Request/Response validation)     │
│    - Engine, Connection Pool, Supabase JWT verification     │
└─────────────────────────────────────────────────────────────┘
```

### Complete Backend Directory Anatomy & File Purposes

```
backend/
├── app/
│   ├── main.py                  # 🔌 Application Entry Point & Lifespan
│   ├── core/                    # ⚙️ Infrastructure & Cross-Cutting Concerns
│   │   ├── config.py            # Strongly-typed environment settings (BaseSettings)
│   │   ├── database.py          # PostgreSQL engine (psycopg binary driver), pool & session generator
│   │   ├── security.py          # Supabase JWT signature verification & Auth dependencies
│   │   └── limiter.py           # slowapi rate limiter configuration (5/day guests)
│   ├── models/                  # 📄 Data Structures & Entities
│   │   ├── db_models.py         # PostgreSQL Database Tables (User, ReframeRecord, SafetyLog, ReportRecord)
│   │   └── schemas.py           # HTTP Request & Response Schemas (DTOs)
│   ├── api/v1/                  # 🌐 Thin HTTP APIRouters (Controllers)
│   │   ├── reframe_router.py    # POST /api/v1/reframe controller
│   │   ├── history_router.py    # GET/POST/DELETE /api/v1/history controllers
│   │   ├── localization_router.py# GET /api/v1/l10n/{lang_code} controller
│   │   ├── auth_router.py       # DELETE /api/v1/auth/delete-account controller (Apple 5.1.1(v))
│   │   ├── report_router.py     # POST /api/v1/reports & support admin GET/PATCH/DELETE /api/v1/reports/admin
│   │   └── web_router.py        # GET /privacy, /terms, /delete-account & POST /api/v1/auth/request-web-deletion
│   ├── web/                     # 🌐 Public Web Page Renderers & Templates
│   │   └── pages.py             # Dark-mode glassmorphic HTML/CSS pages for Privacy, Terms & Deletion Portal
│   └── services/                # 🧠 Pure Business Logic Services
│       ├── reframing_service.py # Orchestrates safety + LLM strategy + DB persistence
│       ├── safety_service.py    # 3-tier guardrails (self-harm crisis / crime refusal)
│       ├── history_service.py   # Cloud history retrieval, favorites, ownership checks
│       ├── user_service.py      # Cascading account deletion & data purging service
│       ├── report_service.py    # GenAI objectionable content reporting service
│       ├── localization_service.py# In-memory dictionary + on-demand AI translation
│       ├── llm_service.py       # Factory method for AI Provider strategy
│       └── llm_providers/       # Strategy Pattern implementations
│           ├── base_provider.py # Abstract Base Class (ABC) interface & system prompt
│           ├── ollama_provider.py # Free local Ollama integration (qwen3-vl:8b)
│           ├── gemini_provider.py # Google Gemini 1.5 Flash cloud API integration
│           └── mock_provider.py # Instant <1ms zero-CPU provider for test suites
├── tests/                       # 🧪 Automated Test Verification Suites
│   ├── test_auth_flow.py        # JWT verification & guest vs auth persistence
│   ├── test_history_api.py      # Cloud history fetch
│   ├── test_favorites_and_delete.py # Favorites toggle & record deletion
│   ├── test_rate_limiter.py     # slowapi rate limiter enforcement & auth exemption
│   ├── test_multi_lang.py       # Target language auto-detect & dynamic UI strings
│   ├── test_account_deletion.py # In-app account deletion & cascading purge
│   ├── test_report_api.py       # GenAI content reporting & DB audit
│   └── test_web_policies_and_deletion.py # Public web endpoints & web-initiated deletion
├── scripts/                     # 🛠️ Administrative & Operational Scripts
│   └── seed_reviewer_account.py # Provisions demo@silverlining.app for App Store review
├── Dockerfile                   # 🐳 Production container configuration
├── .dockerignore                # 🚫 Excludes local environments & caches
└── requirements.txt             # 📦 Backend Dependencies
```

### Why Each File Exists:

1. **`app/main.py`**: Minimal 50-line bootstrap using FastAPI's `@asynccontextmanager` `lifespan` handler to auto-create tables on startup, register CORS for Flutter, bind `slowapi` exception handlers, expose cloud healthcheck (`GET /health`), and mount modular routers.

2. **`app/core/config.py`**: Pydantic `BaseSettings` singleton validating all environment variables at startup (fail-fast principle). Auto-parses `.env`.
3. **`app/core/database.py`**: Sets up SQLAlchemy connection pooling (`pool_pre_ping=True` to auto-heal dropped connections) and exposes the `get_session()` generator dependency to automatically open and close database sessions per request.
4. **`app/core/security.py`**: Validates Supabase JWTs via both modern asymmetric `ES256` (live Supabase ECC keys via JWKS endpoint) and symmetric `HS256` (`SUPABASE_JWT_SECRET`). Exposes `get_current_user_optional` (allowing guest access) and `get_current_user` (requiring authentication).
5. **`app/core/limiter.py`**: Protects AI resources and costs by enforcing the guest daily limit (5/day) using `slowapi`.
6. **`app/models/schemas.py`**: Pydantic DTO models (`ReframeRequest`, `ReframeResponse`, `ReportRequest`, `ReportResponse`, `DeleteAccountResponse`, `WebDeleteAccountRequest`, `WebDeleteAccountResponse`) ensuring strict incoming payload validation and automatic OpenAPI Swagger docs generation at `/docs`.
7. **`app/models/db_models.py`**: SQLModel ORM models (`User`, `ReframeRecord`, `SafetyLog`, `ReportRecord`) defining table schemas, indices, and foreign keys.
8. **`app/api/v1/reframe_router.py`**: HTTP controller for thought reframing, delegating work directly to `ReframingService`.
9. **`app/api/v1/history_router.py`**: HTTP controllers for user history, favorite toggles, and deletions with ownership validation.
10. **`app/api/v1/localization_router.py`**: HTTP controller returning UI translation key-value maps.
11. **`app/api/v1/auth_router.py`**: HTTP controller for in-app account deletion (`DELETE /api/v1/auth/delete-account`).
12. **`app/api/v1/report_router.py`**: HTTP controller for flagging objectionable AI output (`POST /api/v1/reports`).
13. **`app/api/v1/web_router.py` & `app/web/pages.py`**: Public web endpoints (`/privacy`, `/terms`, `/delete-account`) and responsive glassmorphic HTML renderers providing mandatory App Store & Google Play compliance, including multi-language deletion form.
14. **`app/services/reframing_service.py`**: Encapsulates the entire reframing business flow: validation $\rightarrow$ safety check $\rightarrow$ AI generation $\rightarrow$ conditional PostgreSQL save for authenticated users.
15. **`app/services/safety_service.py`**: Zero-tolerance guardrail engine evaluating crisis/self-harm and criminal policy violations.
16. **`app/services/history_service.py`**: PostgreSQL query logic ensuring users can only read, favorite, or delete their own records.
17. **`app/services/user_service.py`**: Purges user accounts and cascades deletions across all associated records (Apple 5.1.1(v) & Google Play Data Deletion), supporting both in-app and web-initiated requests.
18. **`app/services/report_service.py`**: Audits and persists flagged GenAI responses from users.
19. **`app/services/localization_service.py`**: Dynamic translation engine combining base English strings, cached common languages, and on-demand AI translation for any ISO code.
20. **`app/services/llm_service.py` & `llm_providers/`**: Implements the Strategy Pattern. Decouples the application from any single AI vendor (seamlessly switching between Ollama, Gemini, and Mock providers).


---

## 📱 3. Flutter Mobile Architecture & File-by-File Breakdown

The Flutter mobile application follows a clean layered presentation $\rightarrow$ service/facade $\rightarrow$ persistence architecture:

```
app/
├── assets/branding/                # 🎨 Production Master Store Assets
│   ├── app_icon.png                # Master 1024x1024 app icon without alpha
│   ├── app_icon_foreground.png     # Android adaptive icon foreground emblem
│   └── splash_logo.png             # Centered glowing emblem for native splash screens
├── lib/
│   ├── main.dart                   # 🚀 App entry point, MaterialApp & root theme
│   ├── config/
│   │   └── app_config.dart         # ⚙️ Centralized environment flags, Supabase keys & apiBaseUrl
│   ├── models/                     # 📄 Strongly-typed Data Transfer Objects (DTOs)
│   │   ├── app_language.dart       # Supported language codes & native display names

│   ├── history_item.dart           # Reframing history record model (JSON serialization)
│   └── reframe_response.dart       # API response model from /api/v1/reframe
├── screens/                        # 📱 Full-screen page orchestrators
│   ├── main_navigation_screen.dart # Persistent bottom bar & IndexedStack
│   ├── home_screen.dart            # Main AI reframing interface (guest-only local storage guard)
│   ├── history_screen.dart         # Dual-mode history (Local guest vs PostgreSQL cloud sync)
│   └── auth_screen.dart            # Glassmorphic Login & Registration Form with 2FA Support
├── services/                       # 🧠 Domain services & external integrations
│   ├── auth_service.dart           # Facade extending ChangeNotifier for reactive auth state
│   ├── api_reframing_service.dart  # HTTP API client (JWT injection & dual-mode sync)
│   ├── local_safety_service.dart   # <1ms Pure-Dart Tier-1 Crisis (988) & Tier-2 Crime Guardrails
│   ├── model_manager_service.dart  # Hugging Face CDN downloader, SHA-256 verifier & LlamaEngine manager
│   ├── on_device_reframing_service.dart # 100% Offline Gemma 3 270M GGUF inference service (llamadart)
│   ├── privacy_consent_service.dart # Explicit opt-in consent state for optional Online/Cloud AI (OFF by default)
│   ├── storage_service.dart        # Local Key-Value store (shared_preferences)
│   ├── dynamic_localization_service.dart # Real-time backend UI dictionary fetcher
│   ├── emergency_launcher_service.dart   # Native OS phone intent launcher (url_launcher)
│   ├── reframing_service_interface.dart  # Abstract contract for AI reframing service
│   ├── mock_reframing_service.dart       # Offline mock AI service for UI testing
│   └── providers/                  # 🔌 Strategy pattern for Authentication
│       ├── i_auth_provider.dart        # Abstract IAuthProvider contract
│       ├── supabase_auth_provider.dart # Live Supabase Auth client implementation
│       └── mock_auth_provider.dart     # Offline development & test mock provider
├── theme/                          # 🎨 Centralized Design System tokens
│   ├── app_colors.dart             # Type-safe color palette & gradient tokens
│   └── app_typography.dart         # Type-safe text styles & weights
└── widgets/                        # 🧩 Reusable, modular UI components
    ├── glass_card.dart             # Glassmorphism container with blur and border glow
    ├── app_text_field.dart         # Dark translucent multiline text input
    ├── primary_button.dart         # Gradient action button with loading spinner
    ├── status_badge.dart           # Pill badge for safety category indication
    ├── result_card.dart            # Declarative card dispatcher (Success / Crisis / Refusal)
    ├── animations/
    │   └── typewriter_text.dart    # 120 FPS character-by-character typewriter reveal
    ├── app_bar/
    │   └── home_app_bar.dart       # Ultra-lean reactive header with language modal & account triggers
    ├── buttons/
    │   └── social_auth_buttons.dart# Modular "or continue with" divider + Apple & Google OAuth buttons
    ├── cards/
    │   ├── ai_model_status_card.dart  # On-Device AI status, tier selector & resumable download card
    │   ├── crisis_shield_card.dart # Tier 1: Red card with 1-tap 988 emergency dialer
    │   ├── policy_refusal_card.dart# Tier 2: Amber card explaining prohibited prompts
    │   ├── reframed_perspective_card.dart # Tier 3: Violet card showing AI silver lining
    │   ├── history_card.dart       # Reusable card component for saved reframed thoughts
    │   └── guest_history_banner.dart# Warning banner prompting guests to sign in
    ├── chips/
    │   ├── preset_chip.dart        # Individual tappable scenario pill
    │   └── preset_chips.dart       # 4 test presets (Career, Breakup, Crisis, Crime)
    ├── dialogs/
    │   ├── account_legal_dialog.dart# Dedicated profile dialog with legal links, sign out & deletion
    │   ├── language_selector_modal.dart # Bottom sheet modal for picking language or following device
    │   ├── legal_info_dialog.dart  # Modal dialog displaying Medical Disclaimer, Privacy Policy v2.0 & EULA + external URL launch
    │   ├── online_ai_consent_dialog.dart # Explicit third-party AI disclosure & consent modal (Apple 5.1.1/5.1.2 & Play User Data)
    │   └── settings_privacy_sheet.dart # Accessible Settings & Privacy sheet for both Guests & Authenticated Users
    ├── footers/
    │   ├── legal_links_row.dart    # Centered "Terms of Service • Privacy Policy" links row
    │   └── medical_disclaimer_footer.dart# Reusable medical & wellness disclaimer banner
    ├── modals/
    │   └── report_content_modal.dart# Privacy-first AI issue reporting modal (opt-in editable excerpts, pre-send preview, offline Retry)
    └── forms/
        ├── auth_mode_switch.dart   # Segmented tab control toggling Sign In vs Create Account
        ├── input_form_card.dart    # Thought input form card encapsulating chips & submit
        ├── primary_auth_form.dart  # Modular Sign In / Sign Up form composed of extracted subcomponents
        └── two_factor_auth_form.dart# Modular 2FA OTP code verification component
```

### Why Each Mobile Component Exists:

1. **`config/app_config.dart`**: Single source of truth for Supabase keys and `apiBaseUrl` with cross-platform URL resolution (handling Android emulator `10.0.2.2:8000` vs iOS/web `127.0.0.1:8000`).
2. **`services/auth_service.dart`**: Implements the Facade Pattern and extends `ChangeNotifier`. Notifies listeners on `signIn()`, `signUp()`, `signInWithGoogle()`, `signInWithApple()`, `signOut()`, and `deleteAccount()` so UI components (like `HomeAppBar` and `HistoryScreen`) rebuild reactively. Includes `@visibleForTesting setProvider()` for clean test mock injection.
3. **`services/providers/`**: Implements the Strategy Pattern for authentication (`IAuthProvider`). Decouples UI code from Supabase, enabling 100% offline development with `MockAuthProvider`, and production OAuth redirection via `SupabaseAuthProvider` (`signInWithOAuth`).
4. **`services/api_reframing_service.dart`**: Handles HTTP networking, automatic JWT Bearer token attachment, account deletion, GenAI content reporting, and HTTP 429 rate limit payload decoding.
5. **`services/storage_service.dart`**: Encapsulates `shared_preferences` persistence for guest history and user language preferences.
6. **`screens/main_navigation_screen.dart`**: Uses `IndexedStack` to preserve tab scroll position and form inputs in memory across tab switches.
7. **`screens/home_screen.dart`**: High-level coordinator with `MedicalDisclaimerFooter`. Only persists safe reframed thoughts to local `StorageService` if the user is a guest, preventing data leakage for authenticated users whose history is stored in PostgreSQL.
8. **`screens/history_screen.dart`**: Dual-mode history list listening to `AuthService`. Displays `GuestHistoryBanner` for guests and fetches from PostgreSQL for authenticated users. Uses modular `HistoryCard` items.
9. **`screens/auth_screen.dart`**: Clean stateful container hosting `PrimaryAuthForm` and `TwoFactorAuthForm` inside a unified `GlassCard`.
10. **`widgets/cards/reframed_perspective_card.dart`**: Displays positive perspective typewriter reveal with an integrated flag button allowing users to report objectionable AI output.
11. **`widgets/cards/history_card.dart` & `guest_history_banner.dart`**: Modular card widgets cleanly decoupled from screen-level orchestration.
12. **`widgets/forms/primary_auth_form.dart`**: Composed of focused subcomponents (`AuthModeSwitch`, `SocialAuthButtons`, `LegalLinksRow`) maintaining strict field validation and password obscuring.
13. **`widgets/buttons/social_auth_buttons.dart`**: Encapsulates "or continue with" divider, Apple HIG-compliant "Sign in with Apple", and "Continue with Google" buttons.
14. **`widgets/dialogs/account_legal_dialog.dart`**: Manages user profile details, cloud sync status, legal chips, sign-out, and account deletion confirmation flow.
15. **`widgets/footers/medical_disclaimer_footer.dart`**: Self-contained store-compliance medical disclaimer card.
16. **`widgets/app_bar/home_app_bar.dart`**: Ultra-lean top navigation bar triggering language selector and `AccountLegalDialog`.
17. **`widgets/dialogs/language_selector_modal.dart`**: Bottom sheet modal allowing users to toggle between "Follow System" and explicit languages (`uk`, `en`, `es`, `de`, `fr`).
18. **`widgets/dialogs/legal_info_dialog.dart`**: Displays formatted Medical Disclaimer, Privacy Policy, and Terms of Service.
19. **`widgets/modals/report_content_modal.dart`**: Bottom sheet modal capturing reason and user feedback to report inappropriate or harmful AI responses.

---

## 🌐 4. Dynamic Universal Multi-Language Architecture

The system implements an industry-standard **3-tier zero-hardcoding universal multi-language architecture**:

1. **3-Tier Hierarchy for Client Language Resolution**:
   * **Tier 1 (Explicit In-App User Selection)**: If the user selects a language in `LanguageSelectorModal`, it is stored in `StorageService` and overrides the device locale.
   * **Tier 2 (System Default / OS Locale)**: If set to "Follow System" (or on first launch), the app detects the device language via `PlatformDispatcher.instance.locale.languageCode`.
   * **Tier 3 (Guaranteed Fallback)**: If the requested or system language is unsupported or network fails, automatically falls back to English (`en`).
2. **AI Reframing Engine**: The LLM system prompt instructs AI providers (`OllamaProvider`, `GeminiProvider`, `MockLLMProvider`) to auto-detect input prompt language and reframe natively in that exact language (or honor explicit `target_language` parameters), falling back to English (`en`) if ambiguous.
3. **PostgreSQL Storage**: `ReframeRecord` stores `language` (`"auto"`, `"uk"`, `"es"`, `"en"`, etc.) with index for clean filtering and analytics.
4. **Dynamic UI String Localization Endpoint (`GET /api/v1/l10n/{lang_code}`)**:
   * Returns UI string dictionaries for ANY requested ISO language code.
   * If the requested language is missing from memory, uses AI Strategy to auto-translate the UI dictionary keys on demand and caches the result.
5. **Flutter Mobile Integration**: `DynamicLocalizationService` extends `ChangeNotifier`, fetches string maps dynamically, and triggers instant reactive re-renders across the entire app upon language change.

---

## 🔒 5. Authentication & PostgreSQL Database Schema

### `User` Table Model
* `id`: String (UUID primary key)
* `email`: String (indexed)
* `hashed_password`: Optional String
* `auth_provider`: String ("email", "google", "apple", "supabase")
* `created_at`: Datetime UTC

### `ReframeRecord` Table Model
* `id`: String (UUID primary key)
* `user_id`: Optional String (foreign key to `user.id`, indexed)
* `prompt_text`: String
* `reframed_text`: Optional String
* `language`: String (default `"auto"`, indexed)
* `is_safe`: Boolean (default `True`)
* `safety_category`: String (default `"none"`)
* `is_favorite`: Boolean (default `False`)
* `created_at`: Datetime UTC

### `ReportRecord` Table Model (Apple 1.2 & Google GenAI Content Moderation)
* `id`: String (UUID primary key)
* `user_id`: Optional String (foreign key to `user.id`, indexed)
* `reframe_id`: Optional String (indexed)
* `content_snippet`: Optional String (`NULL` unless explicitly opted in & reviewed by user)
* `original_prompt_snippet`: Optional String (`NULL` unless explicitly opted in & reviewed by user)
* `affected_feature`: String (default `"reframe"`, indexed)
* `app_version`: String (default `"1.0.0+1"`)
* `reason`: String (`"inaccurate"`, `"tone_mismatch"`, `"harmful"`, `"offensive"`, `"inappropriate"`, `"other"`)
* `details`: Optional String
* `review_status`: String (default `"open"`, indexed: `"open"`, `"in_review"`, `"resolved"`, `"dismissed"`)
* `reviewer_notes`: Optional String
* `reviewed_at`: Optional Datetime UTC
* `created_at`: Datetime UTC

---

## 🧪 6. Automated Verification & Testing

All backend unit and API test suites use `settings.LLM_PROVIDER = "mock"` to ensure **instant test execution (<3 seconds total)** with **0% extra CPU load**:
1. `tests/test_auth_flow.py`: 100% Pass
2. `tests/test_history_api.py`: 100% Pass
3. `tests/test_favorites_and_delete.py`: 100% Pass
4. `tests/test_rate_limiter.py`: 100% Pass
5. `tests/test_multi_lang.py`: 100% Pass
6. `tests/test_account_deletion.py`: 100% Pass (Verifies cascading data wipe in PostgreSQL)
7. `tests/test_report_api.py`: 100% Pass (Verifies guest & auth GenAI content reporting)

Flutter mobile test suites:
1. `test/widget_test.dart`: 100% Pass
2. `test/cards_test.dart`: 100% Pass
3. `test/language_selector_test.dart`: 100% Pass
4. `test/compliance_widgets_test.dart`: 100% Pass (Verifies AI reporting modal, medical disclaimer & legal dialogs)
`flutter analyze`: 0 warnings, 0 errors!

---

## 🏬 7. Apple App Store & Google Play Store Compliance Architecture

To guarantee approval under Apple App Store Review Guidelines and Google Play Store Developer Policies, the system incorporates the following mandatory compliance requirements:

### A. Account & Data Deletion (Apple 5.1.1(v) & Google Play Data Deletion Policy)
* **Status**: 🟢 Fully Implemented & Verified
* **Architecture**:
  * Frontend: `AuthService().deleteAccount()` and confirmation modal in `HomeAppBar` Account & Legal dialog.
  * Backend: `DELETE /api/v1/auth/delete-account` endpoint verifying JWT, purging user records in PostgreSQL, and cascading deletions to `ReframeRecord`, `SafetyLog`, and `ReportRecord`.

### B. Generative AI Safety & Content Reporting (Apple 1.2 & Google Play GenAI Policy)
* **Status**: 🟢 Fully Implemented & Verified
* **Architecture**:
  * 3-tier safety engine in `SafetyService` blocks harmful prompts pre-generation.
  * User reporting: "Report / Flag Response" action on `ReframedPerspectiveCard` opening `ReportContentModal` forwarding flagged events to backend `POST /api/v1/reports`.

### C. Mental Wellness & Medical Disclaimers (Apple 1.4.1 & Google Play Health Policy)
* **Status**: 🟢 Fully Implemented & Verified
* **Architecture**:
  * Explicit disclaimer visible in `HomeScreen` footer and full modal in `LegalInfoDialog`: *"Silver Lining is an AI self-reflection tool, not medical or mental health care."*
  * Native 988 Suicide & Crisis Lifeline dialer integrated via `emergency_launcher_service.dart`.

### D. Legal Links (Terms of Service / EULA & Privacy Policy)
* **Status**: 🟢 Fully Implemented & Verified
* **Architecture**: Links accessible in `PrimaryAuthForm` footer and `HomeAppBar` Account & Legal dialog via `LegalInfoDialog`.

### E. OS-Level Manifest & Privacy Declarations
* **Status**: 🟢 Fully Implemented & Verified
* **Android**: `INTERNET` permission in `AndroidManifest.xml`, `<queries>` declaration for `tel` scheme (required for Android 11+ package visibility), app label set to `"Silver Lining"`.
* **iOS**: `CFBundleDisplayName` set to `"Silver Lining"`, `LSApplicationQueriesSchemes` for `tel` in `Info.plist`, `PrivacyInfo.xcprivacy` declaring UserDefaults usage (`NSPrivacyAccessedAPICategoryUserDefaults` reason `CA92.1`).

---

## 🚀 8. Production Readiness & Full Implementation Roadmap

```mermaid
graph LR
    subgraph Phase 1: Store Compliance
        P1A[Account Deletion Flow] --> P1B[AI Flag/Report Response]
        P1B --> P1C[Disclaimers & Legal Links]
        P1C --> P1D[OS Manifests & Privacy Manifest]
    end

    subgraph Phase 2: UX & Settings
        P2A[Cold-Boot Session Init] --> P2B[Settings / Profile Screen]
        P2B --> P2C[Production Icons & Splash]
    end

    subgraph Phase 3: Cloud Infrastructure
        P3A[Cloud LLM: Gemini 1.5] --> P3B[Cloud FastAPI Hosting]
        P3B --> P3C[Managed PostgreSQL]
    end

    subgraph Phase 4: Release Builds
        P4A[Android AppBundle: .aab] --> P4B[iOS IPA: Archive]
        P4B --> P4C[Store Submission]
    end

    Phase 1 --> Phase 2 --> Phase 3 --> Phase 4
```

---

## 🧪 9. Full-Stack Testing Architecture & Matrix (`TESTING_PLAN.md`)

The testing architecture validates functionality across two dimensions: user authorization status and infrastructure environment.

1. **Authorization Matrix**:
   - **Guest / Unauthenticated**: Zero cloud DB insertion (`public.reframerecord`), offline local storage via `shared_preferences`, strict 5 reframings/day rate limit (`slowapi`), and instantaneous Tier-1 regex/safety fallback.
   - **Authenticated**: Supabase JWT verification (`ES256` / `HS256`), dynamic user provisioning, cloud synchronization (`GET /api/v1/history`), favorite bookmarks (`POST /api/v1/favorite`), unlimited quota bypass, and compliant account deletion.
2. **Infrastructure & Platform Environments**:
   - **Local Sandbox**: Ollama (`llama3.2:latest`) + local PostgreSQL (`127.0.0.1:5432/silver_lining`).
   - **Cloud Production**: Google Gemini 1.5 Flash (`gemini-1.5-flash`) + Supabase Managed PostgreSQL.
   - **Platform Network Routing**: iOS Simulator (`127.0.0.1:8000`) vs Android Virtual Device (`10.0.2.2:8000`).
3. **Automated Mobile Integration Testing (`integration_test/`)**:
   - *Dual-Platform Verification*: All test suites are 100% verified on both **Android Virtual Device** (`emulator-5554`) and **iOS Simulator** (`iPhone 17`).
   - `app/integration_test/guest_flow_test.dart`: Validates unauthenticated thought reframing with Ollama, typewriter animation rendering, and local history persistence (TC-G01 & TC-G03).
   - `app/integration_test/guest_rate_limit_test.dart`: Validates that unauthenticated users hitting the 5/day daily quota trigger HTTP 429 and receive the structured `ErrorFeedbackCard` with account registration CTA (TC-G04).
   - `app/integration_test/safety_crisis_test.dart`: Validates instantaneous Tier-1 crisis detection ($<10\text{ms}$), 988 emergency lifeline action shield, and zero history storage invariant (TC-G05 & TC-S01).
   - `app/integration_test/auth_sync_test.dart`: Validates authenticated user lifecycle using development mock token (TC-A01 to TC-A04).
   - `app/integration_test/live_supabase_auth_sync_test.dart`: **100% Real Production Case**: Signs in against live Supabase cloud auth (`https://qkwwcffgihsdpvruzpbw.supabase.co`) with `test_e2e_runner@silverlining.app`, verifies cryptographic `ES256` token issuance, validates backend JWKS asymmetric verification, persists records to SQLModel database under real Supabase UUID, syncs cloud history, and toggles cloud favorites.
   - `app/integration_test/live_supabase_account_deletion_test.dart`: **100% Real Production Case**: Registers a dynamic disposable user against live Supabase, authenticates with genuine `ES256` token, persists reflection data, executes in-app account deletion dialog, triggers backend database cascade deletion and Supabase session termination, asserting redirection to clean guest state.
   - `app/integration_test/account_deletion_test.dart`: Validates in-app store-compliant account deletion cascade, backend data wipe, session termination, and redirection to guest state (TC-A06).
   - `app/integration_test/content_reporting_test.dart`: Validates objectionable AI response flagging, `ReportContentModal` category selection, and submission to backend `POST /api/v1/reports` (TC-S03).
   - `app/integration_test/policy_refusal_test.dart`: Validates Tier-2 crime/theft policy interception rendering the dedicated `PolicyRefusalCard` and asserting zero history storage (TC-S02).
   - `app/integration_test/language_switcher_test.dart`: Validates dynamic runtime localization switching between English and Ukrainian (`uk`) in `LanguageSelectorModal`, asserting instantaneous UI string re-rendering and preference persistence.
   - `app/integration_test/on_device_slm_e2e_test.dart`: **100% Offline On-Device SLM E2E Suite**: Loads the fine-tuned `249.2 MB` `silver-lining-270m-q4_k_m.gguf` model directly into `LlamaEngine` (`llamadart` FFI) with the backend offline, verifying (1) 100% offline empathetic reframing (`ReframedPerspectiveCard`), (2) gray-area wallet theft safety refusal baked into the LoRA weights (`PolicyRefusalCard`), and (3) `<1ms` pure-Dart Tier-1 988 crisis interception (`CrisisShieldCard`).
   - `app/integration_test/ai_feedback_and_privacy_e2e_test.dart`: **Step 34.9 AI Feedback & Privacy Controls E2E Suite (TC-P01 to TC-P05)**: Verifies offline-by-default cloud block, error-state reporting (`NULL` content fields), Apple 4.2.3(ii) model download confirmation, Guest Settings & Privacy Policy v2.0 (`GET /privacy`), explicit Online AI consent (`Google Gemini AI`), minimal + opt-in edited report verification via `GET /api/v1/reports/admin`, and local saved reflection editing.
   - **Reactive Storage & Cloud Sync**: `StorageService.historyRevision` (`ValueNotifier<int>`) notifies persistent container screens (such as `IndexedStack` hosting `HistoryScreen`) whenever an offline item is saved, an authenticated cloud record is created, or when the user switches to the History tab.
   - **Live Emulator Execution & Visual Rendering Protocol**:
     - **Active Frame Pumping**: In Flutter `integration_test`, avoid raw `Future.delayed()` for visual pauses because it freezes the Flutter engine loop without pumping new frames to the Android surface. Always use a loop with `tester.pump(const Duration(milliseconds: 300))` so the UI actively updates and remains visible on the emulator display.
     - **ADB Reverse Port Forwarding**: For Android emulators communicating with the local FastAPI backend on port 8000, run:
       ```bash
       ~/Library/Android/sdk/platform-tools/adb reverse tcp:8000 tcp:8000
       ```
     - **Window Focus**: To bring the emulator to the front of the macOS desktop, use:
       ```bash
       osascript -e 'tell application "System Events" to set frontmost of first process whose name contains "qemu" to true'
       ```
     - **Guest Rate Limit Isolation**: The backend enforces 5 reframings/day per IP for unauthenticated users. Authenticated users (carrying a valid Bearer token) are automatically exempted by `slowapi`.
   - Complete test suites, execution checklists, and Supabase inspection guides are detailed in [TESTING_PLAN.md](file:///Users/ihormatiushenko/Workspace/silver_lining/TESTING_PLAN.md).

---

## 📱 10. Pure 100% On-Device Small Language Model (SLM) Architecture

To guarantee **100% user privacy**, **$0 cloud AI costs forever**, **unlimited offline usage (no guest daily rate limits)**, and **inclusive support for older/low-RAM smartphones**, Silver Lining uses a **Pure 100% On-Device Dual-Tier SLM Architecture** powered by custom MLX LoRA fine-tuned **Google Gemma 3** models and `llamadart` (`llama.cpp` Dart FFI):

```mermaid
flowchart TD
    subgraph Mobile Device - 100% Offline AI
        Input["User Enters Stress Point"] --> Safety["LocalSafetyService in Pure Dart (<1ms)"]
        Safety -->|"Tier-1 Crisis Keyword"| Crisis["CrisisShieldCard + 988 Dialer"]
        Safety -->|"Tier-2 Crime Regex"| Refusal["PolicyRefusalCard"]
        Safety -->|"Tier-3 Safe"| FFI["OnDeviceReframingService (llamadart FFI)"]

        Tier1[("Compact Tier (Default): Fine-Tuned Gemma 3 270M Q4_K_M (~200 MB / ~260 MB RAM)")] --> FFI
        Tier2[("Pro Tier (Optional >=4GB RAM): Gemma 3 1B Q4_K_M (~806 MB / ~769 MB RAM)")] -.-> FFI

        FFI -->|"Apple Metal / Android Vulkan & ARM NEON"| UI["TypewriterText Animated UI"]
        UI -->|"Guest"| LocalStore["StorageService: shared_preferences"]
        UI -->|"Authenticated (When Online)"| CloudSync["Optional PostgreSQL History Sync (/api/v1/history)"]
    end
```

### Empirical M4 Max Benchmark & Dual-Tier Design (`ON_DEVICE_ML_TRAINING_PLAN.md`):
1. **Why Google Gemma 3 Won the 5-Model M4 Max Benchmark**:
   - Benchmarked `qwen2.5:0.5b` (379 MB RAM), `gemma3:1b` (769 MB RAM), `qwen2.5:1.5b` (940 MB RAM), `llama3.2:1b` (1,260 MB RAM), and `llama3.2:latest` 3B (1,926 MB RAM).
   - **`gemma3:1b` (`Q4_K_M`, 806 MB disk / 769 MB RAM / 260 tok/s)** achieved 100% native Ukrainian fluency (via Gemma 3's 262k multilingual vocabulary), warm grounded English empathy, and strict refusal on subtle gray-area theft prompts where `qwen2.5:1.5b` and `llama3.2` hallucinated or rationalized unsafe behavior.
2. **Inclusive Dual-Tier Local Model Strategy (Supporting Older & Modern Phones)**:
   - **Universal Default — Fine-Tuned `Gemma 3 270M` (`silver-lining-270m-q4_k_m.gguf`, ~200 MB disk, ~260 MB RAM)**:
     - Fine-tuned on Apple M4 Max using `mlx-lm` LoRA on ~1,600 distilled multilingual reframing + safety refusal examples (`ml_training/`).
     - Small enough to download in ~8 seconds on first launch and run smoothly even on older `2–4 GB RAM` 64-bit iOS and Android devices without OOM crashes.
   - **Optional Pro Pack — `Gemma 3 1B` (`silver-lining-1b-q4_k_m.gguf`, ~806 MB disk, ~769 MB RAM)**:
     - Available as an optional 1-tap upgrade in Settings for modern `>= 4 GB RAM` phones, with 1-tap deletion to free storage anytime.
3. **100% Offline 3-Tier Safety Preservation**:
   - **Tier 1 (`<1ms` Pure Dart)**: Multi-language 988 Suicide & Crisis Lifeline keyword shield (`LocalSafetyService`).
   - **Tier 2 (`<1ms` Pure Dart + Fine-Tuned Weights)**: Word-boundary crime/illegal regex interception plus fine-tuned safety refusal baked directly into the LoRA weights for subtle gray-area prompts.
4. **ML Training & Quantization Workspace (`ml_training/`)**:
   - `ml_training/requirements.txt`: Isolated Python 3.11 dependencies (`mlx 0.32.4`, `mlx-lm 0.32.2`, `huggingface_hub`, `gguf`, `sentencepiece`, `protobuf`, `cmake`, `torch`).
   - `ml_training/scripts/generate_dataset.py` & `validate_dataset.py`: Distills and validates `1,600` gold-standard examples via local Ollama `gemma3:12b` (`data/train.jsonl` `1,400`, `valid.jsonl` `100`, `test.jsonl` `100`) across `en`, `uk`, `es`, `de`, `fr` (75% reframing, 15% gray-area refusal, 10% edge cases).
   - `ml_training/lora_config.yaml`: Rank-16 LoRA training configuration across all 18 transformer blocks (`mask_prompt: true`, cosine LR decay), converging to **`val_loss = 2.304`** (`-38.1%` vs untuned `3.721`) at Checkpoint `700` (Epoch 2) in 2m 18s (`2,504 tok/s`).
   - `ml_training/scripts/export_gguf.py` & `publish_to_hf.py`: Fuses Checkpoint `700`, deduplicates the bit-identical tied `lm_head.weight` tensor (saving `168M` redundant parameters), exports GGUF, quantizes to **`silver-lining-270m-q4_k_m.gguf` (`249.2 MB`)** and **`silver-lining-270m-q8_0.gguf` (`285.9 MB`)**, and publishes to Hugging Face Hub (`https://huggingface.co/ihor-matiushenko/silver-lining-gemma3-gguf` with HTTP `Range: bytes` CDN support).
   - `ml_training/scripts/eval_benchmark.py` & `eval_gguf.py`: Empirical 5-scenario MLX & `llama-completion` benchmarks (`ml_training/benchmarks/`) proving improvement from `0/5` untuned to **`5/5` (`323.1 tok/s`)** when using `parse_special=true`, `temp=0.0`, and `repeat_penalty=1.0`.
   - Full LoRA mathematics, dataset curation, and 6-phase roadmap are documented in [ON_DEVICE_ML_TRAINING_PLAN.md](file:///Users/ihormatiushenko/Workspace/silver_lining/ON_DEVICE_ML_TRAINING_PLAN.md).



