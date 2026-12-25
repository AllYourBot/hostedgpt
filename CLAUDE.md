## Project Overview

HostedGPT is a Ruby on Rails 8.1 app providing a multi-provider conversational AI UI (OpenAI, Anthropic, Groq, Google Gemini, and others via OpenAI-compatible APIs). Users bring their own API keys, create assistants bound to language models, chat with streaming responses, switch models/providers mid-conversation, attach images/files, and use tool/function calling where the provider supports it.

## Commands

### Running locally
- Outside Docker: `bin/dev` starts Puma, SolidQueue worker, and tailwindcss watcher (via Overmind/Procfile.dev). Do **not** run `db:setup` directly — it won't configure encryption; `bin/dev` handles `db:prepare` correctly.
- With Docker: `docker compose up --build`.
- `just start` / `just bash` / `just overmind` / `just teardown` are Docker convenience wrappers (see `justfile`).

### Tests
- Full suite: `bin/rails test` and `bin/rails test:system` (system tests need a real browser and do not run inside Docker; they run automatically on PRs).
- Single file: `bin/rails test test/models/message_test.rb`
- Single test by line: `bin/rails test test/models/message_test.rb:42`
- JavaScript (voice mode `app/javascript/blocks/`) tests use Jest, pinned in `test/package.json`: run `(cd test && npm install)` once, then `bin/blocks test` from the repo root. Accepts a file or `file.test.js:LINE` for a single test, and `-d` to debug. CI runs `npm test` in `test/`, which calls the same script.
- Docker equivalent: `docker compose run base rails test`
- Load sample data (users/conversations/etc.) into dev DB: `bin/rails db:fixtures:load`

### Models & assistants seed data
- `models.yml` and `assistants.yml` declaratively define the language models / assistants provisioned for each user on registration (`User::Registerable`).
- Re-import after editing `models.yml`: `rails models:import` (also runs automatically on `db:prepare` / server restart).
- Export current models: `rails models:export[tmp/models.json]`.
- Similar `rails assistants:import` / `assistants:export[path]` tasks exist for `assistants.yml`.
- `rails models:refresh` and the admin **Sync models with RubyLLM** button (Admin > API Services) both run `LanguageModel::RefreshFromRubyLLM`, which adds the chat models in RubyLLM's registry that the canonical provider services are missing. RubyLLM keeps that registry in its JSON cache file: `config/initializers/ruby_llm.rb` clears the `ruby_llm_models` table store its Rails integration would set.

### Linting
- RuboCop is configured (`.rubocop.yml`, parser target Ruby 3.4 while the app runs Ruby 4.0, Rails cops enabled).

## Architecture

### AI provider abstraction
- `app/services/ai_backend/ruby_llm.rb` (`AIBackend::RubyLLM`) is the transport for every chat provider identity, riding the `ruby_llm` gem. The base `AIBackend` (`ai_backend.rb`) holds the shared helpers and error contract (`tools.rb` function-calling concern, `utilities.rb`; build each user message from `documents_for(message, history)`, not `message.documents`, or the assistant's context images and PDFs are silently dropped).
- Per-provider **facts and policy** live in `app/services/ai_backend/policy/` — one PORO class per identity (`OpenAI`, `Anthropic`, `Gemini`, `Groq`, `OpenRouter`), owning `key_error_message`, `billing_url`, display name, tool policy (`Policy::Groq` denies tools), and OpenRouter's and TrustedRouter's attribution headers. A service's **provider identity** (`APIService#provider_identity`: the driver plus, for openai-dialect vendors, the canonical URL — so Groq and OpenRouter are distinct identities riding the `openai` driver) resolves its policy class and dispatch: `APIService#ai_backend` returns `AIBackend::RubyLLM` for every chat provider identity and `nil` for identities RubyLLM can't serve (brave, or a nil driver). Error facts (`key_error_message`, `billing_url`, `provider_name`) always resolve through the identity's policy class.
- `APIService#effective_token` falls back to a shared default key (`Setting.default_*_key`) when `Feature.default_llm_keys?` is enabled and the user hasn't set their own token.
- Adding a new provider: add a base URL constant, map it in `APIService#provider_identity`, add an `AIBackend::Policy::<NewProvider>` class + a `POLICY_CLASSES` entry (RubyLLM usually speaks the provider natively, or via the openai-compatible path with the base-URL override in `configure_context`; add provider-specific transport bits like `build_chat` header injection only when needed), and add default models to `models.yml`.

### Message generation flow
- `MessagesController` creates the user's message, then enqueues `GetNextAIMessageJob` to fetch the assistant's reply asynchronously (SolidQueue, optionally run in-process via `RUN_SOLID_QUEUE_IN_PUMA=true`).
- The job calls `ai_backend.new(...).stream_next_conversation_message`, accumulating chunks onto `message.content_text` and broadcasting partial updates over ActionCable (Turbo Streams) roughly every 100ms; the message is only persisted once the stream finishes.
- Generation can be cancelled mid-stream (`User#last_cancelled_message_id`); the job checks this and raises `ResponseCancelled` to stop cleanly.
- Tool/function calls come back as `content_tool_calls` on the message (not streamed incrementally). `GetNextAIMessageJob#call_tools_before_wrapping_up` executes each tool call via `AIBackend#get_tool_messages_by_calling` (each Toolbox function is a real `RubyLLM::Tool`, `Toolbox::RubyLLMTool`, run by RubyLLM's `Chat#run_tools`), persists a message per tool result, and enqueues a follow-up `GetNextAIMessageJob` so the assistant can respond to the tool output (tools implemented in `app/services/toolbox/`, e.g. `gmail.rb`, `google_tasks.rb`, `image.rb`, `memory.rb`, `open_weather.rb`). The user's connectors (`Connector`, Settings > Connectors) add the tools of remote MCP servers to the same list: `Toolbox.ruby_llm_tools` appends a `Toolbox::ConnectorTool` for each tool the connector left enabled, which calls the server through `MCPClient`; the tool list is fetched when the connector is saved, not on every message. An AskUser call (`Toolbox::AskUser`) is the exception: its question ends the turn with no follow-up job, and the user's picked choice (or typed reply) continues it as an ordinary user message.
- Image generation (`Toolbox::Image` → `AIBackend::RubyLLM.generate_image`) and voice replies (`generate_speech`) don't use the assistant's service: they go through the user's canonical-URL OpenAI service, or their canonical-URL Gemini service when there's no OpenAI key, whatever provider the assistant uses.
- Provider errors are translated into user-facing chat messages (invalid key, billing/quota, blank response, connection failure) rather than raised to the user; unexpected errors retry up to 3 attempts with backoff before giving up.
- A message that fails is stamped `failed_at` (`wrap_up_the_failed_message`) and rendered with a Retry button, which regenerates the reply as a new version. A stream that simply stops arriving — worker died, websocket dropped — leaves no server-side trace, so `stream_watchdog_controller.js` watches the streaming re-renders of `[data-role="inner-message"]` and reveals the same Retry button once they've been quiet for `seconds` (default 120).
- Scheduled prompts (`ScheduledPrompt`, listed at `/scheduled`, the **Scheduled** link beside Bookmarks on the home page, where they are also created and edited) enter the same flow: `RunDueScheduledPromptsJob`, run every minute from `config/recurring.yml`, claims each due prompt and `ScheduledPrompt#run!` posts it as the user's message in a new unread conversation linked back to the prompt. `GetNextAIMessageJob#wrap_up_the_message` reports each reply to that prompt, which pauses itself after three failed runs in a row. Recurring tasks only fire where SolidQueue's scheduler runs (`bin/rake solid_queue:start` or the Puma plugin); the same file also clears finished jobs hourly, which SolidQueue otherwise keeps forever.
- A reply the provider stopped at its output token limit (RubyLLM's `max_tokens?`) is saved as usual and stamped `truncated_at`. While it is the conversation's latest message it renders a Continue button, which posts a "Continue" user message so the assistant picks up where it left off.

### Message versioning / branching
- Conversations support editing a message and regenerating replies without losing history. Each `Message` has an `index` (position in the conversation) and a `version`; editing/regenerating creates a new `version` starting at that index, and `branched` + `branched_from_version` track where a version forked from another. See `app/models/message/version.rb` and `conversations.yml` fixtures (`:versioned` example) for the exact scheme.
- Use `conversation.messages.for_conversation_version(version_or_:latest)` rather than querying `messages` directly — it resolves the correct set of messages across branches/versions via a real SQL join, not just an association scope.
- The edit form's **Save & Submit** creates that new version and asks for a reply; its **Save** button instead patches the message's text in place through `MessagesController#update`, which only accepts `content_text` and `cancelled_at` (the Stop button) so the form's branching fields can't move the message. No version is created, so every version that shares that message row shows the new text, and the replies after it are kept as they were.
- An assistant's reply has an edit link too (`data-role="reply-edit"`, not `message-edit`, which ↑ in the composer looks for), and its edit form offers only Save: the form itself patches the reply, so ⌘ RETURN saves it as well. A reply's text is blank while it is being written, so `Message` only refuses an empty `content_text` on update once the reply has text.

### Identity model: Person / User / Client / Credential
- `Person` is a `delegated_type` (`personable: User | Tombstone`) — the stable identity record; `User` is the "real" account data, `Tombstone` represents a deleted-but-referenced person (e.g. left behind so old messages still resolve an author).
- Assigning `Current.user` (login, `Current.set(user:)` in jobs) also sets `Time.zone` to the user's `time_zone` preference (Settings > Your Account), falling back to `config.time_zone`; `Current`'s `resets` restores it. Code that runs for a user outside `Current` — a job that never sets it — still gets the app's zone.
- `Client` (`belongs_to :person`) represents one login session/device (`platform`: ios/android/web/api) and has at most one active `Authentication` at a time (`authenticate_with!` / `logout!` soft-delete the old one).
- `Credential` is an STI-ish per-auth-method row (`password_credential`, `google_credential`, `gmail_credential`, `google_tasks_credential`, `google_calendar_credential`, `microsoft_graph_credential`, `http_header_credential`, `google_app.rb`) belonging to `User`, each holding encrypted OAuth/external identifiers.
- Multiple auth methods (password, Google OAuth, Microsoft Graph OAuth, HTTP header) are gated by feature flags; enabling HTTP header auth automatically disables password and Google auth (see `Feature.features`).

### Feature flags & settings
- All flags/settings are declared in `config/options.yml` and read through `Feature.<name>?` / `Setting.<name>` (both use `method_missing`; an undeclared name raises/aborts loudly rather than silently returning nil — check `options.yml` before adding a new flag name).
- `Feature.enabled?` resolves precedence as the admin database override (`FeatureFlag`) -> the per-user `Current.user.preferences[:feature][name]` -> the global default from `options.yml`. It intentionally falls back to the config default when the feature-flag table or lookup is unavailable.

### Soft deletion
- Many models (`APIService`, `LanguageModel`, `Assistant`, `Authentication`, etc.) use a `deleted_at` timestamp + `not_deleted` scope instead of hard deletes, to preserve historical integrity (e.g. old messages still reference the language model that generated them). Associations typically come in pairs: `has_many :things` (scoped `not_deleted`) and `has_many :things_including_deleted`.

### Frontend
- Hotwire (Turbo + Stimulus) + Tailwind; no SPA framework. Streaming UI updates arrive via Turbo Stream broadcasts over ActionCable (PostgreSQL adapter), rendered from `app/views/messages/_message.html.erb` partials re-rendered server-side per chunk.

### Storage
- Active Storage for uploaded/generated images, backed by Postgres by default or Cloudflare R2 when `Feature.cloudflare_storage?` is enabled.

## Conventions (from repo-wide instructions)
- Prefer service objects/POROs in `app/services` for provider logic; keep controllers lean.
- Prefer early returns over nested conditionals; keep service methods short (~25 lines where practical).
- Don't hard-code model lists in code — use `models.yml` + the import task.
- Don't introduce provider-specific conditionals in controllers — encapsulate per-provider behavior in the `AIBackend` layer.
- For provider tests, stub the network client (see `test/support/test_client/`) rather than recording HTTP cassettes.
- When changing streaming logic, add a test asserting partial-chunk emission order as well as final persistence.
- API tokens are stored via `encrypts :token`; never log raw tokens (length-only logging is fine). HTTP header auth treats the configured headers as trusted — don't reuse them for untrusted input.
