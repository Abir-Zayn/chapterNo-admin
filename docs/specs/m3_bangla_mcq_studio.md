# Milestone 3 Spec — Bangla MCQ Studio + Live 360dp Mobile Preview

> **Status:** Ready for Implementation  
> **Target Route:** `/mcq-studio` (create) and `/mcq-studio?id=<uuid>` (edit)  
> **Replaces:** `MilestonePlaceholderScreen` in `lib/config/router/app_router.dart`

---

## 1. Objective

Build **Bangla MCQ Studio** inside ChapterNo Admin Dashboard so content authors (`editor`, `reviewer`, `super_admin`) can create and edit SSC/HSC MCQs in **UTF-8 Bangla Unicode** across all 3 NCTB formats with a **live 360dp student phone preview**, LaTeX math rendering, Bijoy ANSI rejection, diagram upload for stimulus questions, and atomic version bumping (`version = version + 1`) on edits.

---

## 2. Existing Codebase Context (MUST Reuse, Do Not Duplicate)

1. **Database tables already exist** in `supabase/migrations/0003_mcq_bank_and_import.sql`:
   - `public.mcq_questions` (`id uuid`, `external_code text`, `subject_id bigint`, `chapter_id bigint`, `topic_id bigint`, `stimulus_id uuid`, `question_type text`, `title text`, `statements jsonb`, `options jsonb`, `correct_option text`, `explanation text`, `difficulty text`, `source_type text`, `board_id uuid`, `exam_year integer`, `rights_status text`, `status text`, `is_verified boolean`, `version integer`, `archived_at timestamptz`).
   - `public.question_stimuli` (`id uuid`, `chapter_id bigint`, `topic_id bigint`, `content_bn text`, `media_url text`, `archived_at timestamptz`).
   - **Important:** Do **NOT** create a separate `mcq_answer_keys` table. Answer-leak prevention is already enforced in `0003` via admin-only RLS on `mcq_questions` and the student-safe `public.get_published_mcqs()` RPC.
2. **Existing Domain Types & Entities to reuse:**
   - `McqQuestion`, `McqOption` (`lib/feature/question_bank/domain/entities/mcq_question.dart`)
   - `McqQuestionType`, `McqDifficulty`, `McqSourceType`, `McqRightsStatus`, `McqStatus` (`lib/feature/question_bank/types/question_bank_types.dart`)
   - `AdminRole` (`lib/feature/auth/types/admin_role.dart`)
   - `CurriculumRepository` (`lib/feature/curriculum/domain/repositories/curriculum_repository.dart`) for Levels, Boards, Subjects, Chapters, and Topics.
3. **Existing Shared Widgets & Utilities to reuse:**
   - `MathPreviewText` (`lib/shared/widgets/math_preview_text.dart`) for `$...$` LaTeX rendering.
   - `BijoyDetector` (`lib/feature/bulk_import/utils/bijoy_detector.dart`) to detect and reject legacy Bijoy ANSI text.
   - `AppLoadingView`, `AppErrorView`, `AppEmptyView` (`lib/shared/widgets/state_views.dart`) and `status_badges.dart`.
4. **Design System:**
   - The app uses **Forui** (`FCard`, `FButton`, `FTextField`, `FSelect`, `FBadge`, `FSwitch`, `FAlert`, `FTabs`, `FTooltip`, `FPhosphorIcons`, `context.theme.colors`, `context.theme.typography`).
   - Support both Light and Dark themes via `context.theme`.
   - **Strictly NO glassmorphism, backdrop blur, or frosted translucent panels.**
   - **Mobile-friendly:** Responsive layout must work cleanly on both desktop and narrow/mobile screens.

---

## 3. Architecture & File Placement Rules (Strict)

Follow `AGENTS.md` and `markdown-readme.md` without exception:

- **Every manually maintained Dart file** must:
  - Start with a 2–3 line purpose comment.
  - Keep imports in a paired `imports/<file_name>_imports.dart` barrel file inside an `imports/` subfolder in the same directory.
  - Stay under **300 physical lines** (150–220 preferred).
- **Domain layer** must remain pure Dart (no Flutter, Bloc, or Supabase imports).
- **DI:** Constructor injection via `RepositoryProvider` / `BlocProvider` in `lib/app.dart` and `lib/bootstrap.dart` (no Riverpod or `get_it`).
- **All feature enums** live in `types/`.

### Target Folder Structure

```text
lib/feature/mcq_studio/
├── domain/
│   ├── entities/
│   │   ├── imports/
│   │   ├── mcq_studio_draft.dart
│   │   └── question_stimulus.dart
│   ├── repositories/
│   │   ├── imports/
│   │   └── mcq_studio_repository.dart
│   └── usecase/
│       ├── imports/
│       ├── load_mcq_for_edit.dart
│       ├── save_mcq_studio_item.dart
│       └── upload_stimulus_diagram.dart
├── data/
│   ├── models/
│   │   ├── imports/
│   │   ├── mcq_studio_payload.dart
│   │   └── question_stimulus_model.dart
│   ├── repositories/
│   │   ├── imports/
│   │   └── supabase_mcq_studio_repository.dart
│   └── resource/
│       ├── imports/
│       └── mcq_studio_resources.dart
├── screens/
│   ├── imports/
│   ├── mcq_studio_screen.dart
│   ├── bloc/
│   │   ├── imports/
│   │   ├── mcq_studio_cubit.dart
│   │   └── mcq_studio_state.dart
│   └── widgets/
│       ├── imports/
│       ├── mcq_context_section.dart
│       ├── mcq_type_selector.dart
│       ├── mcq_stimulus_section.dart
│       ├── mcq_stem_and_statements_form.dart
│       ├── mcq_options_editor.dart
│       ├── mcq_metadata_section.dart
│       ├── mcq_mobile_preview_card.dart
│       └── mcq_studio_action_bar.dart
├── types/
│   └── mcq_studio_types.dart
└── utils/
    ├── imports/
    ├── bangla_option_labels.dart
    └── mcq_studio_validator.dart
```

---

## 4. Database & Storage Migration (`0004_mcq_studio_storage_and_rpc.sql`)

Create an idempotent migration at `supabase/migrations/0004_mcq_studio_storage_and_rpc.sql` with:

### 4.1 Storage Bucket (`mcq-diagrams`)
- Create bucket `mcq-diagrams` (`public = true`, `file_size_limit = 2097152` [2 MB], `allowed_mime_types = array['image/png', 'image/jpeg', 'image/webp']`).
- RLS policies on `storage.objects` for `bucket_id = 'mcq-diagrams'`:
  - `SELECT`: public / authenticated read.
  - `INSERT` & `UPDATE`: `TO authenticated` where `public.has_admin_role(array['super_admin', 'editor', 'reviewer'])`.
  - `DELETE`: `TO authenticated` where `public.has_admin_role(array['super_admin', 'editor'])`.

### 4.2 Transactional Save RPC: `public.save_mcq_studio_item(p_payload jsonb)`
- `SECURITY DEFINER`, `set search_path = public, pg_temp`.
- Grants: `revoke all from public; grant execute to authenticated;`.
- **Authorization & Review Gate (matches `0003`):**
  - Require `public.has_admin_role(array['super_admin', 'editor', 'reviewer'])` (else raise `42501`).
  - If caller is `editor` (not `super_admin`/`reviewer`):
    - Reject `status = 'published'` or `is_verified = true` (`42501`).
    - On update (`id` present): reject if the existing row is already `status = 'published'` or `is_verified = true` (`42501`).
  - If caller is `reviewer` (not `super_admin`/`editor`):
    - Allow updating existing rows (including publishing/verifying); reject creating brand-new rows if desired or align with `0003` insert policy (`super_admin` + `editor` only for INSERT).
- **Stimulus handling (atomic in same transaction):**
  - When `question_type = 'stimulus'`:
    - If `stimulus.id` is provided and `stimulus.content_bn` is updated -> update `public.question_stimuli`.
    - Else if `stimulus.id` is provided with no content edit -> reuse existing `stimulus_id`.
    - Else -> insert into `public.question_stimuli (chapter_id, topic_id, content_bn, media_url)` and capture `v_stimulus_id`.
  - When `question_type <> 'stimulus'` -> set `stimulus_id = null`.
- **Question Create vs Update:**
  - **Create (`id` is null):** Insert into `public.mcq_questions` with `version = 1`.
  - **Update (`id` is present):** Update `public.mcq_questions` and **atomically bump `version = version + 1`**.
  - Validate `subject_id` matches `chapters.subject_id` and `topic_id` (if present) belongs to `chapter_id`.
  - Validate `options` array has >= 2 `{key, text}` items with unique keys, and `correct_option` matches one of them.
- **Return value:** `jsonb` containing the saved `question` row and `stimulus` row (if linked), so the client immediately receives the new `id`, `version`, `updated_at`, and `stimulus_id`.

---

## 5. Functional Requirements

### 5.1 Curriculum Context Picker (`mcq_context_section.dart`)
- Cascading selectors: **Education Level** -> **Subject** -> **Chapter** -> **Topic (optional)**.
- Changing Level resets Subject/Chapter/Topic; changing Subject loads Chapters and resets Chapter/Topic; changing Chapter updates Topics and fetches existing chapter stimuli for reuse.

### 5.2 All 3 NCTB MCQ Formats (`mcq_type_selector.dart` + forms)
1. **Simple MCQ (`simple`)**
   - `title` (Bangla UTF-8 stem, supports `$...$` LaTeX).
   - 4 options (default keys `'A'`, `'B'`, `'C'`, `'D'`; displayed with Bangla badges **`ক`, `খ`, `গ`, `ঘ`**).
   - *Legacy compatibility:* When editing an imported question whose option keys are `'1'..'4'`, preserve those keys and still render `ক, খ, গ, ঘ` badges by index/mapping (`bangla_option_labels.dart`).
2. **Multiple-Completion (`multiple_completion`)**
   - `title` (lead-in stem, e.g., `"নিচের কোনটি সঠিক?"`).
   - `statements`: Dynamic list of statements (default 3 items labeled `i.`, `ii.`, `iii.`), with Add / Remove / Reorder controls (minimum 2 statements).
   - Provide a **1-click helper button** ("Fill standard i/ii/iii options") that populates the 4 options with `i ও ii`, `i ও iii`, `ii ও iii`, `i, ii ও iii`.
3. **Stimulus / Passage-based (`stimulus`)**
   - Toggle between **"Create / Edit Stimulus"** and **"Link Existing Stimulus"** (dropdown of existing non-archived stimuli in the selected chapter).
   - `content_bn`: Multi-line Bangla UTF-8 passage (supports LaTeX).
   - **Diagram Upload:** `file_picker` button for PNG/JPG/WebP (<= 2 MB) -> uploads to `mcq-diagrams/<chapter_id>/<uuid>.<ext>` -> shows inline thumbnail preview + Remove/Replace button.
   - Question `title`, optional `statements` (for stimulus + multiple-completion combos), and 4 options.

### 5.3 Options, Answer Key & Explanation (`mcq_options_editor.dart`)
- 4 option text inputs with `ক`, `খ`, `গ`, `ঘ` badges and a radio/selector to mark the **Correct Option**.
- Support adding/removing options (minimum 2, maximum 6; default 4).
- Multi-line **Explanation (`explanation`)** field (supports LaTeX) with clear helper hint for `$...$` math syntax.

### 5.4 Metadata & Provenance (`mcq_metadata_section.dart`)
- **Difficulty:** `L1 · Low`, `L2 · Medium`, `L3 · Hard` (`McqDifficulty`).
- **Source Type:** `Curated`, `Board`, `AI Generated` (`McqSourceType`).
- When `Source Type == Board`: show **Board** selector (filtered by selected Level) and **Exam Year** numeric input (`1990–2100`).
- **Rights Status:** `Internal`, `Public Board`, `Licensed`, `Pending Review` (`McqRightsStatus`).
- **External Code (optional):** Unique idempotent code string.

### 5.5 Live 360dp Student Mobile Preview (`mcq_mobile_preview_card.dart`)
- **Desktop (`>= 1024px`):** Two-column split pane — scrollable authoring form on the left, sticky **360dp-wide** student phone preview card on the right.
- **Mobile / Narrow (`< 1024px`):** Clean `FTabs` or segmented switch (`Editor` | `360dp Preview`) so the screen stays fully usable on mobile viewports.
- **Preview Contents:**
  - Crisp 360dp phone frame (`border`, `borderRadius`, solid surface — no blur/glassmorphism).
  - Typography: `Hind Siliguri` for Bangla text, `Inter` for English/UI chips.
  - Renders **Stimulus card** (passage + diagram image if present), **Stem**, **Statements (`i.`, `ii.`, `iii.`)** if present, **`ক, খ, গ, ঘ` option rows**, and **Metadata chips** (Difficulty, Board + Year).
  - All Bangla/math text rendered via `MathPreviewText` so editors immediately spot clipped vowel marks (কার/ফলা) or broken LaTeX.
  - **"Show Answer & Explanation" switch** inside the preview header:
    - `OFF`: Student pre-submit view (no answer highlighted, explanation hidden).
    - `ON`: Post-submit review view (correct option highlighted in green + explanation box rendered).

### 5.6 Validation & Bijoy Rejection (`mcq_studio_validator.dart`)
Run live & on-submit validation:
- `subjectId` and `chapterId` must be selected.
- `title` must be non-empty.
- At least 2 non-empty options, unique keys, and `correctOption` must match a non-empty option.
- If `questionType == multipleCompletion`: at least 2 non-empty `statements`.
- If `questionType == stimulus`: either existing `stimulusId` selected or non-empty `stimulusContentBn`.
- If `examYear` is entered: must be integer in `1990..2100`.
- **Bijoy ANSI check:** Run `BijoyDetector.check(...)` across `title`, every `statement`, `stimulusContentBn`, every `option.text`, and `explanation`. Reject save and highlight the offending field if legacy Bijoy text is detected.

### 5.7 Role-Based Save Actions (`mcq_studio_action_bar.dart`)
- **`editor`:**
  - Can **Save Draft** (`status: draft`) and **Submit for Review** (`status: in_review`).
  - Cannot publish directly.
  - If opening a `published` or `isVerified` question in edit mode -> show read-only `FAlert` banner ("Published/verified questions are frozen for editors") and disable save buttons.
- **`reviewer`:**
  - Can edit existing questions and **Save Draft**, **Submit for Review**, or **Save & Publish** (`status: published`, `is_verified: true`).
  - Cannot create brand-new questions (matches `0003` INSERT RLS; show read-only notice on `/mcq-studio` create mode).
- **`super_admin`:**
  - Full create + edit + **Save Draft**, **Submit for Review**, **Save & Publish**.
- **Post-Save UX:**
  - Show success `FToast` (including updated version number, e.g., `"Saved · v2"`).
  - Offer **"New Question"** reset button (preserving selected Subject/Chapter/Topic for fast authoring!) and **"Back to Question Bank"** button when opened from Question Bank.

---

## 6. Routing & Question Bank Integration

1. **`lib/config/router/app_router.dart`:**
   - Replace `MilestonePlaceholderScreen` on `/mcq-studio` with `McqStudioScreen(questionId: state.uri.queryParameters['id'])`.
2. **`lib/app.dart` & `lib/bootstrap.dart`:**
   - Wire `SupabaseMcqStudioRepository` -> `McqStudioRepository` in `bootstrap.dart` and `ChapterNoAdminApp`.
   - Provide `McqStudioCubit` in `MultiBlocProvider` (or scoped to `McqStudioScreen` using `RepositoryProvider.of<McqStudioRepository>` + `CurriculumRepository` + `AuthCubit`).
3. **`lib/feature/question_bank/`:**
   - Add an **"Edit in Studio"** button in `QuestionDetailDialog` (and optional quick edit icon on `QuestionBankListView`) that navigates to `/mcq-studio?id=${question.id}`.
   - After saving an edit in Studio, trigger a refresh on `QuestionBankCubit` if available so the list stays fresh.

---

## 7. Testing & Verification Checklist

The implementing agent MUST write tests and pass all checks before reporting back:

1. **Unit Tests (`test/feature/mcq_studio/`):**
   - `bangla_option_labels_test.dart` — maps `'A'..'D'`, `'1'..'4'`, and indices to `ক, খ, গ, ঘ`.
   - `mcq_studio_validator_test.dart` — tests all 3 formats, missing fields, invalid year, and Bijoy ANSI rejection.
   - `mcq_studio_cubit_test.dart` — tests format switching, cascading curriculum selection, create vs edit (`version` bump), role gating (`editor` frozen on published, `reviewer` publish), and diagram upload state.
   - `supabase_mcq_studio_repository_test.dart` — tests RPC payload shaping and error mapping (`AppFailure`).
2. **Widget Test (`test/feature/mcq_studio/mcq_studio_screen_test.dart`):**
   - Renders Create mode, switches between Simple / Multiple-Completion / Stimulus, verifies Live 360dp Preview updates immediately, toggles "Show Answer & Explanation", and verifies Bijoy validation error display.
3. **Final Gate Commands (all must pass with 0 errors):**
   ```powershell
   dart format .
   flutter analyze
   flutter test
   ```
