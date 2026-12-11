# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_09_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_files", force: :cascade do |t|
    t.string "key"
    t.oid "oid"
    t.index ["key"], name: "index_active_storage_files_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "api_services", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.string "driver", null: false, comment: "What API spec does this service conform to, e.g. OpenAI or Anthropic"
    t.string "name", null: false
    t.string "token"
    t.datetime "updated_at", null: false
    t.string "url", null: false
    t.bigint "user_id", null: false
    t.string "service_type", null: false
    t.index ["user_id", "deleted_at"], name: "index_api_services_on_user_id_and_deleted_at"
    t.index ["user_id"], name: "index_api_services_on_user_id"
  end

  create_table "assistants", force: :cascade do |t|
    t.jsonb "conversation_starters", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.string "description"
    t.text "external_id", comment: "The Backend AI's (e.g OpenAI) assistant id"
    t.string "instructions"
    t.bigint "language_model_id"
    t.string "name"
    t.integer "position"
    t.string "slug"
    t.jsonb "tools", default: [], null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["external_id"], name: "index_assistants_on_external_id", unique: true
    t.index ["language_model_id"], name: "index_assistants_on_language_model_id"
    t.index ["user_id", "deleted_at"], name: "index_assistants_on_user_id_and_deleted_at"
    t.index ["user_id", "position"], name: "index_assistants_on_user_id_and_position"
    t.index ["user_id", "slug"], name: "index_assistants_on_user_id_and_slug", unique: true, where: "(slug IS NOT NULL)"
    t.index ["user_id"], name: "index_assistants_on_user_id"
  end

  create_table "authentications", force: :cascade do |t|
    t.bigint "client_id", null: false
    t.datetime "created_at", null: false
    t.bigint "credential_id", null: false
    t.datetime "deleted_at", precision: nil
    t.datetime "updated_at", null: false
    t.index ["client_id"], name: "index_authentications_on_client_id"
    t.index ["credential_id"], name: "index_authentications_on_credential_id"
  end

  create_table "bookmarks", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "bookmarkable_type", null: false
    t.bigint "bookmarkable_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["bookmarkable_type", "bookmarkable_id"], name: "index_bookmarks_on_bookmarkable"
    t.index ["user_id", "bookmarkable_type", "bookmarkable_id"], name: "index_bookmarks_on_user_and_bookmarkable", unique: true
    t.index ["user_id"], name: "index_bookmarks_on_user_id"
  end

  create_table "chats", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_chats_on_user_id"
  end

  create_table "clients", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.bigint "person_id", null: false
    t.string "platform", comment: "e.g. ios android web"
    t.string "token", null: false, comment: "Auto-generated by rails and saved in browser cookie"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.index ["person_id"], name: "index_clients_on_person_id"
    t.index ["token"], name: "index_clients_on_token", unique: true
  end

  create_table "collections", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "description"
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_collections_on_user_id"
  end

  create_table "connectors", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.jsonb "disabled_tool_names", default: [], null: false
    t.string "name", null: false
    t.string "token"
    t.jsonb "tools", default: [], null: false, comment: "The tools the MCP server listed when the connector was last saved"
    t.datetime "updated_at", null: false
    t.string "url", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_connectors_on_user_id"
  end

  create_table "conversations", force: :cascade do |t|
    t.bigint "assistant_id", null: false
    t.datetime "created_at", null: false
    t.text "external_id", comment: "The Backend AI system (e.g OpenAI) Thread Id"
    t.integer "input_token_total_count", default: 0, null: false
    t.bigint "last_assistant_message_id"
    t.integer "output_token_total_count", default: 0, null: false
    t.integer "pin_position"
    t.bigint "scheduled_prompt_id"
    t.string "share_token"
    t.string "title"
    t.boolean "unread", default: false, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["assistant_id"], name: "index_conversations_on_assistant_id"
    t.index ["external_id"], name: "index_conversations_on_external_id", unique: true
    t.index ["last_assistant_message_id"], name: "index_conversations_on_last_assistant_message_id"
    t.index ["scheduled_prompt_id"], name: "index_conversations_on_scheduled_prompt_id"
    t.index ["share_token"], name: "index_conversations_on_share_token"
    t.index ["updated_at"], name: "index_conversations_on_updated_at"
    t.index ["user_id", "pin_position"], name: "index_conversations_on_user_id_and_pin_position"
    t.index ["user_id"], name: "index_conversations_on_user_id"
  end

  create_table "credentials", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "external_id", comment: "Credential models will alias this for their purpose (e.g. Google and HTTP Header)"
    t.datetime "last_authenticated_at", precision: nil
    t.string "oauth_email"
    t.string "oauth_refresh_token"
    t.string "oauth_token"
    t.string "password_digest"
    t.jsonb "properties"
    t.string "type"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["external_id"], name: "index_credentials_on_external_id"
    t.index ["type", "external_id"], name: "index_credentials_on_type_and_external_id", unique: true, where: "((type)::text = ANY (ARRAY[('GoogleCredential'::character varying)::text, ('MicrosoftGraphCredential'::character varying)::text, ('HttpHeaderCredential'::character varying)::text]))"
    t.index ["type", "oauth_email"], name: "index_credentials_on_type_and_oauth_email", unique: true, where: "((type)::text = ANY (ARRAY[('GoogleCredential'::character varying)::text, ('MicrosoftGraphCredential'::character varying)::text]))"
    t.index ["type", "user_id", "external_id"], name: "index_credentials_on_type_user_id_and_external_id", unique: true, where: "((type)::text = ANY (ARRAY[('GmailCredential'::character varying)::text, ('GoogleTasksCredential'::character varying)::text, ('GoogleCalendarCredential'::character varying)::text]))"
    t.index ["type", "user_id", "oauth_email"], name: "index_credentials_on_type_user_id_and_oauth_email", unique: true, where: "((type)::text = ANY (ARRAY[('GmailCredential'::character varying)::text, ('GoogleTasksCredential'::character varying)::text, ('GoogleCalendarCredential'::character varying)::text]))"
    t.index ["user_id"], name: "index_credentials_on_user_id"
  end

  create_table "documents", force: :cascade do |t|
    t.bigint "assistant_id"
    t.integer "bytes", null: false
    t.bigint "collection_id"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.bigint "message_id"
    t.string "purpose", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["assistant_id"], name: "index_documents_on_assistant_id"
    t.index ["collection_id"], name: "index_documents_on_collection_id"
    t.index ["message_id"], name: "index_documents_on_message_id"
    t.index ["user_id"], name: "index_documents_on_user_id"
  end

  create_table "feature_flags", force: :cascade do |t|
    t.string "name", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_feature_flags_on_name", unique: true
  end

  create_table "language_models", force: :cascade do |t|
    t.string "api_name", null: false, comment: "This is the name that API calls are expecting."
    t.bigint "api_service_id"
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.string "name", null: false
    t.integer "position", null: false
    t.boolean "supports_images", null: false
    t.boolean "supports_pdf", default: false, null: false
    t.boolean "supports_system_message", default: false
    t.boolean "supports_thinking", default: false, null: false
    t.boolean "supports_tools", default: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["api_service_id"], name: "index_language_models_on_api_service_id"
    t.index ["user_id", "deleted_at"], name: "index_language_models_on_user_id_and_deleted_at"
    t.index ["user_id"], name: "index_language_models_on_user_id"
  end

  create_table "memories", force: :cascade do |t|
    t.bigint "assistant_id"
    t.datetime "created_at", null: false
    t.string "detail"
    t.bigint "message_id"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["assistant_id"], name: "index_memories_on_assistant_id"
    t.index ["message_id"], name: "index_memories_on_message_id"
    t.index ["user_id"], name: "index_memories_on_user_id"
  end

  create_table "messages", force: :cascade do |t|
    t.bigint "assistant_id", null: false
    t.boolean "branched", default: false, null: false
    t.integer "branched_from_version"
    t.datetime "cancelled_at"
    t.bigint "content_document_id"
    t.string "content_text"
    t.jsonb "content_tool_calls"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "failed_at"
    t.integer "index", null: false
    t.decimal "input_token_cost", precision: 30, scale: 15, default: "0.0", null: false
    t.integer "input_token_count", default: 0, null: false
    t.decimal "output_token_cost", precision: 30, scale: 15, default: "0.0", null: false
    t.integer "output_token_count", default: 0, null: false
    t.datetime "processed_at", precision: nil
    t.string "role", null: false
    t.bigint "run_id"
    t.boolean "spoken", default: false, null: false
    t.text "thinking_signature"
    t.text "thinking_text"
    t.string "tool_call_id"
    t.datetime "truncated_at"
    t.datetime "updated_at", null: false
    t.integer "version", null: false
    t.jsonb "content_citations"
    t.index ["assistant_id"], name: "index_messages_on_assistant_id"
    t.index ["content_document_id"], name: "index_messages_on_content_document_id"
    t.index ["conversation_id", "index", "version"], name: "index_messages_on_conversation_id_and_index_and_version", unique: true
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
    t.index ["index"], name: "index_messages_on_index"
    t.index ["run_id"], name: "index_messages_on_run_id"
    t.index ["updated_at"], name: "index_messages_on_updated_at"
    t.index ["version"], name: "index_messages_on_version"
  end

  create_table "notes", force: :cascade do |t|
    t.bigint "chat_id", null: false
    t.text "content"
    t.datetime "created_at", null: false
    t.integer "parent_id"
    t.datetime "updated_at", null: false
    t.index ["chat_id"], name: "index_notes_on_chat_id"
    t.index ["parent_id"], name: "index_notes_on_parent_id"
  end

  create_table "people", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email"
    t.bigint "personable_id"
    t.string "personable_type"
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_people_on_email", unique: true
    t.index ["personable_type", "personable_id"], name: "index_people_on_personable"
  end

  create_table "reactions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "conversation_id", null: false
    t.string "emoji", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_reactions_on_conversation_id"
    t.index ["user_id", "conversation_id", "emoji"], name: "index_reactions_on_user_conversation_and_emoji", unique: true
    t.index ["user_id"], name: "index_reactions_on_user_id"
  end

  create_table "replies", force: :cascade do |t|
    t.text "content"
    t.datetime "created_at", null: false
    t.bigint "note_id", null: false
    t.datetime "updated_at", null: false
    t.index ["note_id"], name: "index_replies_on_note_id"
  end

  create_table "runs", force: :cascade do |t|
    t.string "additional_instructions"
    t.bigint "assistant_id", null: false
    t.datetime "cancelled_at", precision: nil
    t.datetime "completed_at", precision: nil
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "expired_at", precision: nil, null: false
    t.text "external_id", comment: "The Backend AI system (e.g OpenAI) Run Id"
    t.datetime "failed_at", precision: nil
    t.jsonb "file_ids", default: [], null: false
    t.string "instructions"
    t.jsonb "last_error"
    t.string "model", null: false
    t.jsonb "required_action"
    t.datetime "started_at", precision: nil
    t.string "status", null: false
    t.jsonb "tools", default: [], null: false
    t.datetime "updated_at", null: false
    t.index ["assistant_id"], name: "index_runs_on_assistant_id"
    t.index ["conversation_id"], name: "index_runs_on_conversation_id"
  end

  create_table "scheduled_prompts", force: :cascade do |t|
    t.bigint "assistant_id", null: false
    t.integer "consecutive_failures", default: 0, null: false
    t.datetime "created_at", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "last_run_at"
    t.datetime "next_run_at"
    t.text "prompt", null: false
    t.string "schedule", null: false
    t.string "time_zone", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["assistant_id"], name: "index_scheduled_prompts_on_assistant_id"
    t.index ["next_run_at"], name: "index_scheduled_prompts_on_next_run_at"
    t.index ["user_id"], name: "index_scheduled_prompts_on_user_id"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.string "concurrency_key", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "error"
    t.bigint "job_id", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "active_job_id"
    t.text "arguments"
    t.string "class_name", null: false
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at"
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname"
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.text "metadata"
    t.string "name", null: false
    t.integer "pid", null: false
    t.bigint "supervisor_id"
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.datetime "run_at", null: false
    t.string "task_key", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.text "arguments"
    t.string "class_name"
    t.string "command", limit: 2048
    t.datetime "created_at", null: false
    t.text "description"
    t.string "key", null: false
    t.integer "priority", default: 0
    t.string "queue_name"
    t.string "schedule", null: false
    t.boolean "static", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", default: 1, null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "steps", force: :cascade do |t|
    t.bigint "assistant_id", null: false
    t.datetime "cancelled_at", precision: nil
    t.datetime "completed_at", precision: nil
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.jsonb "details", null: false
    t.datetime "expired_at", precision: nil
    t.text "external_id", comment: "The Backend AI system (e.g OpenAI) Step Id"
    t.datetime "failed_at", precision: nil
    t.string "kind", null: false
    t.jsonb "last_error"
    t.bigint "run_id", null: false
    t.string "status", null: false
    t.datetime "updated_at", null: false
    t.index ["assistant_id"], name: "index_steps_on_assistant_id"
    t.index ["conversation_id"], name: "index_steps_on_conversation_id"
    t.index ["run_id"], name: "index_steps_on_run_id"
  end

  create_table "tombstones", force: :cascade do |t|
    t.datetime "erected_at"
  end

  create_table "users", force: :cascade do |t|
    t.string "first_name", null: false
    t.bigint "last_cancelled_message_id"
    t.string "last_name"
    t.jsonb "preferences"
    t.datetime "registered_at", default: -> { "CURRENT_TIMESTAMP" }
    t.boolean "admin", default: false, null: false
    t.index ["last_cancelled_message_id"], name: "index_users_on_last_cancelled_message_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "api_services", "users"
  add_foreign_key "assistants", "language_models"
  add_foreign_key "assistants", "users"
  add_foreign_key "authentications", "clients"
  add_foreign_key "authentications", "credentials"
  add_foreign_key "bookmarks", "users"
  add_foreign_key "chats", "users"
  add_foreign_key "clients", "people"
  add_foreign_key "collections", "users"
  add_foreign_key "connectors", "users"
  add_foreign_key "conversations", "assistants"
  add_foreign_key "conversations", "messages", column: "last_assistant_message_id"
  add_foreign_key "conversations", "scheduled_prompts"
  add_foreign_key "conversations", "users"
  add_foreign_key "credentials", "users"
  add_foreign_key "documents", "assistants"
  add_foreign_key "documents", "collections"
  add_foreign_key "documents", "messages"
  add_foreign_key "documents", "users"
  add_foreign_key "language_models", "api_services"
  add_foreign_key "language_models", "users"
  add_foreign_key "memories", "assistants"
  add_foreign_key "memories", "messages"
  add_foreign_key "memories", "users"
  add_foreign_key "messages", "assistants"
  add_foreign_key "messages", "conversations"
  add_foreign_key "messages", "documents", column: "content_document_id"
  add_foreign_key "messages", "runs"
  add_foreign_key "notes", "chats"
  add_foreign_key "reactions", "conversations"
  add_foreign_key "reactions", "users"
  add_foreign_key "replies", "notes"
  add_foreign_key "runs", "assistants"
  add_foreign_key "runs", "conversations"
  add_foreign_key "scheduled_prompts", "assistants"
  add_foreign_key "scheduled_prompts", "users"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "steps", "assistants"
  add_foreign_key "steps", "conversations"
  add_foreign_key "steps", "runs"
  add_foreign_key "users", "messages", column: "last_cancelled_message_id"
end
