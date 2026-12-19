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

ActiveRecord::Schema[8.1].define(version: 2026_12_19_110100) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pgcrypto"
  enable_extension "unaccent"

  create_table "active_storage_attachments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.uuid "record_id", null: false
    t.uuid "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "adjustments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "checkin_id", null: false
    t.date "date"
    t.integer "delta_kcal"
    t.float "delta_volume"
    t.text "notes"
    t.string "rule"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["checkin_id"], name: "index_adjustments_on_checkin_id"
  end

  create_table "admins", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "email"
    t.string "name"
    t.string "role"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.index ["reset_password_token"], name: "index_admins_on_reset_password_token", unique: true
  end

  create_table "ai_generations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id"
    t.uuid "user_id"
    t.uuid "admin_id"
    t.string "kind", null: false
    t.integer "count", default: 5, null: false
    t.jsonb "brief", default: {}, null: false
    t.string "status", default: "queued", null: false
    t.string "model"
    t.uuid "item_ids", default: [], null: false, array: true
    t.jsonb "rejected", default: [], null: false
    t.string "error_code"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "block_id"
    t.jsonb "warnings", default: [], null: false
    t.index ["admin_id"], name: "index_ai_generations_on_admin_id"
    t.index ["block_id"], name: "index_ai_generations_on_block_id"
    t.index ["organization_id", "created_at"], name: "index_ai_generations_on_organization_id_and_created_at"
    t.index ["user_id"], name: "index_ai_generations_on_user_id"
    t.check_constraint "count >= 1 AND count <= 10", name: "ai_generations_count_check"
    t.check_constraint "kind::text = ANY (ARRAY['exercise'::character varying::text, 'recipe'::character varying::text, 'training_session'::character varying::text, 'training_week'::character varying::text, 'training_program'::character varying::text, 'nutrition_day'::character varying::text, 'nutrition_week'::character varying::text])", name: "ai_generations_kind_check"
    t.check_constraint "status::text = ANY (ARRAY['queued'::character varying::text, 'running'::character varying::text, 'succeeded'::character varying::text, 'partial'::character varying::text, 'failed'::character varying::text])", name: "ai_generations_status_check"
  end

  create_table "ai_usages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id"
    t.uuid "ai_generation_id"
    t.string "model", null: false
    t.integer "input_tokens", default: 0, null: false
    t.integer "output_tokens", default: 0, null: false
    t.decimal "cost_usd", precision: 10, scale: 6, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.uuid "image_generation_id"
    t.index ["ai_generation_id"], name: "index_ai_usages_on_ai_generation_id"
    t.index ["image_generation_id"], name: "index_ai_usages_on_image_generation_id"
    t.index ["organization_id", "created_at"], name: "index_ai_usages_on_organization_id_and_created_at"
  end

  create_table "block_exercises", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "block_id", null: false
    t.uuid "exercise_id", null: false
    t.integer "position", default: 0, null: false
    t.integer "sets"
    t.string "reps"
    t.integer "duration_seconds"
    t.integer "distance_m"
    t.string "intensity"
    t.integer "rest_seconds"
    t.integer "rounds"
    t.text "notes"
    t.jsonb "metrics", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["block_id"], name: "index_block_exercises_on_block_id"
    t.index ["exercise_id"], name: "index_block_exercises_on_exercise_id"
  end

  create_table "block_recipes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "block_id", null: false
    t.uuid "recipe_id", null: false
    t.integer "position", default: 0, null: false
    t.float "servings", default: 1.0, null: false
    t.string "meal_type"
    t.string "time"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["block_id", "position"], name: "index_block_recipes_on_block_id_and_position"
    t.index ["recipe_id"], name: "index_block_recipes_on_recipe_id"
  end

  create_table "block_slots", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "parent_block_id", null: false
    t.uuid "child_block_id", null: false
    t.integer "day_offset", default: 0, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["child_block_id"], name: "index_block_slots_on_child_block_id"
    t.index ["parent_block_id", "day_offset", "position"], name: "idx_on_parent_block_id_day_offset_position_c8d8798e86"
  end

  create_table "blocks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id"
    t.string "kind", null: false
    t.string "sport"
    t.string "session_type"
    t.string "name", null: false
    t.text "description"
    t.string "tags", default: [], null: false, array: true
    t.string "status", default: "draft", null: false
    t.string "source", default: "manual", null: false
    t.uuid "created_by_id"
    t.uuid "copied_from_id"
    t.uuid "source_session_id"
    t.integer "version", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "target"
    t.boolean "allow_substitutions", default: true, null: false
    t.string "catalog_key"
    t.index ["catalog_key"], name: "index_blocks_on_catalog_key", unique: true
    t.index ["created_by_id"], name: "index_blocks_on_created_by_id"
    t.index ["organization_id", "kind"], name: "index_blocks_on_organization_id_and_kind"
    t.index ["tags"], name: "index_blocks_on_tags", using: :gin
  end

  create_table "calendar_operations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "client_id", null: false
    t.uuid "performed_by_id"
    t.string "kind", null: false
    t.uuid "block_id"
    t.uuid "reapplied_from_id"
    t.string "mode"
    t.date "starts_on"
    t.date "ends_on"
    t.jsonb "payload", default: {}, null: false
    t.datetime "undone_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["block_id"], name: "index_calendar_operations_on_block_id"
    t.index ["client_id", "created_at"], name: "index_calendar_operations_on_client_id_and_created_at"
    t.index ["organization_id"], name: "index_calendar_operations_on_organization_id"
    t.index ["performed_by_id"], name: "index_calendar_operations_on_performed_by_id"
    t.index ["reapplied_from_id"], name: "index_calendar_operations_on_reapplied_from_id"
  end

  create_table "checkin_reviews", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "checkin_id", null: false
    t.uuid "coach_client_id", null: false
    t.string "status", default: "proposed", null: false
    t.string "rule"
    t.integer "delta_kcal", default: 0, null: false
    t.float "delta_volume", default: 0.0, null: false
    t.text "notes"
    t.text "comment"
    t.datetime "decided_at"
    t.uuid "decided_by_id"
    t.uuid "calendar_operation_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["calendar_operation_id"], name: "index_checkin_reviews_on_calendar_operation_id"
    t.index ["checkin_id"], name: "index_checkin_reviews_on_checkin_id", unique: true
    t.index ["coach_client_id", "status"], name: "index_checkin_reviews_on_coach_client_id_and_status"
    t.index ["decided_by_id"], name: "index_checkin_reviews_on_decided_by_id"
    t.check_constraint "status::text = ANY (ARRAY['proposed'::character varying::text, 'applied'::character varying::text, 'modified'::character varying::text, 'discarded'::character varying::text, 'superseded'::character varying::text])", name: "checkin_reviews_status_values"
  end

  create_table "checkins", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.integer "week"
    t.date "date"
    t.float "weight"
    t.integer "energy"
    t.integer "hunger"
    t.integer "sleep"
    t.integer "adherence"
    t.integer "workouts_done"
    t.integer "digest_bloating"
    t.integer "digest_transit"
    t.integer "rpe"
    t.integer "performance"
    t.string "discomfort"
    t.jsonb "extras"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "week"], name: "index_checkins_on_user_id_and_week", unique: true
    t.index ["user_id"], name: "index_checkins_on_user_id"
  end

  create_table "coach_client_assistants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "coach_client_id", null: false
    t.uuid "assistant_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assistant_id"], name: "index_coach_client_assistants_on_assistant_id"
    t.index ["coach_client_id", "assistant_id"], name: "idx_on_coach_client_id_assistant_id_821ca5640c", unique: true
  end

  create_table "coach_clients", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "coach_id", null: false
    t.uuid "client_id"
    t.uuid "invited_by_id"
    t.string "status", default: "invited", null: false
    t.string "email"
    t.string "code", null: false
    t.datetime "expires_at", null: false
    t.datetime "accepted_at"
    t.datetime "archived_at"
    t.boolean "engine_plans", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["client_id"], name: "index_coach_clients_on_client_id"
    t.index ["client_id"], name: "index_coach_clients_one_active_per_client", unique: true, where: "((status)::text = 'active'::text)"
    t.index ["coach_id"], name: "index_coach_clients_on_coach_id"
    t.index ["code"], name: "index_coach_clients_on_code", unique: true
    t.index ["email"], name: "index_coach_clients_on_email"
    t.index ["invited_by_id"], name: "index_coach_clients_on_invited_by_id"
    t.index ["organization_id", "coach_id"], name: "index_coach_clients_on_organization_id_and_coach_id"
  end

  create_table "completions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "kind", null: false
    t.uuid "entity_id", null: false
    t.uuid "plan_id", null: false
    t.integer "week"
    t.integer "day"
    t.uuid "catalog_id"
    t.string "source", default: "user", null: false
    t.integer "kcal"
    t.float "protein"
    t.float "carbs"
    t.float "fat"
    t.datetime "completed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "kind", "entity_id"], name: "index_completions_on_user_id_and_kind_and_entity_id", unique: true
    t.index ["user_id", "plan_id"], name: "index_completions_on_user_id_and_plan_id"
  end

  create_table "conversations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "coach_client_id", null: false
    t.datetime "last_message_at"
    t.datetime "coach_read_at"
    t.datetime "client_read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["coach_client_id"], name: "index_conversations_on_coach_client_id", unique: true
  end

  create_table "exercises", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "type"
    t.string "muscle_group"
    t.string "equipment"
    t.string "sport"
    t.string "level"
    t.string "video_url"
    t.string "image_url"
    t.string "status", default: "draft", null: false
    t.jsonb "ai_origin"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "instructions"
    t.string "image_origin"
    t.string "image_credit"
    t.string "metrics", default: [], null: false, array: true
    t.uuid "organization_id"
    t.uuid "created_by_id"
    t.uuid "copied_from_id"
    t.boolean "engine_candidate", default: true, null: false
    t.index ["created_by_id"], name: "index_exercises_on_created_by_id"
    t.index ["organization_id"], name: "index_exercises_on_organization_id"
    t.index ["sport", "equipment", "level"], name: "index_exercises_on_sport_and_equipment_and_level"
    t.index ["status"], name: "index_exercises_on_status"
  end

  create_table "foods", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "source"
    t.string "source_ref"
    t.float "kcal_100g"
    t.float "protein_100g"
    t.float "carbs_100g"
    t.float "fat_100g"
    t.float "fiber_100g"
    t.string "allergens", default: [], array: true
    t.string "tags", default: [], array: true
    t.string "household_unit"
    t.string "status", default: "draft", null: false
    t.jsonb "ai_origin"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "organization_id"
    t.uuid "created_by_id"
    t.uuid "copied_from_id"
    t.index ["created_by_id"], name: "index_foods_on_created_by_id"
    t.index ["organization_id"], name: "index_foods_on_organization_id"
    t.index ["status"], name: "index_foods_on_status"
  end

  create_table "goals", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "profile_id", null: false
    t.string "event_type"
    t.date "target_date", null: false
    t.string "target_metric"
    t.string "starting_level"
    t.integer "priority"
    t.string "status", default: "active"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["profile_id"], name: "index_goals_on_profile_id"
  end

  create_table "image_generations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "image_style_id", null: false
    t.uuid "organization_id"
    t.uuid "user_id"
    t.uuid "admin_id"
    t.string "sample_type", null: false
    t.uuid "sample_id", null: false
    t.string "provider", null: false
    t.string "model", null: false
    t.text "prompt", null: false
    t.text "negative_prompt"
    t.string "aspect_ratio", null: false
    t.integer "seed"
    t.string "status", default: "queued", null: false
    t.string "error_code"
    t.decimal "estimated_cost_usd", precision: 10, scale: 4, default: "0.0", null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "purpose", default: "preview", null: false
    t.uuid "batch_id"
    t.string "review_status"
    t.string "variation_note", limit: 200
    t.integer "attempts", default: 0, null: false
    t.datetime "reviewed_at"
    t.index ["admin_id"], name: "index_image_generations_on_admin_id"
    t.index ["batch_id"], name: "index_image_generations_on_batch_id"
    t.index ["image_style_id", "created_at"], name: "index_image_generations_on_image_style_id_and_created_at"
    t.index ["organization_id", "created_at"], name: "index_image_generations_on_organization_id_and_created_at"
    t.index ["sample_type", "sample_id", "review_status"], name: "index_image_generations_on_sample_and_review"
    t.index ["sample_type", "sample_id"], name: "index_image_generations_on_sample_type_and_sample_id"
    t.index ["user_id"], name: "index_image_generations_on_user_id"
    t.check_constraint "purpose::text = ANY (ARRAY['preview'::character varying::text, 'item'::character varying::text])", name: "image_generations_purpose_check"
    t.check_constraint "review_status IS NULL OR (review_status::text = ANY (ARRAY['pending'::character varying::text, 'approved'::character varying::text, 'discarded'::character varying::text]))", name: "image_generations_review_status_check"
    t.check_constraint "sample_type::text = ANY (ARRAY['Recipe'::character varying::text, 'Exercise'::character varying::text])", name: "image_generations_sample_type_check"
    t.check_constraint "status::text = ANY (ARRAY['queued'::character varying::text, 'running'::character varying::text, 'succeeded'::character varying::text, 'failed'::character varying::text])", name: "image_generations_status_check"
  end

  create_table "image_styles", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id"
    t.uuid "created_by_id"
    t.string "name", limit: 80, null: false
    t.string "item_kind", null: false
    t.string "provider", default: "fal", null: false
    t.string "model", null: false
    t.text "base_prompt", null: false
    t.text "negative_prompt"
    t.string "aspect_ratio", default: "16:9", null: false
    t.string "style_url", limit: 500
    t.integer "seed"
    t.boolean "active", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_image_styles_on_created_by_id"
    t.index ["item_kind"], name: "index_image_styles_one_active_global", unique: true, where: "(active AND (organization_id IS NULL))"
    t.index ["organization_id", "item_kind"], name: "index_image_styles_one_active_per_organization", unique: true, where: "(active AND (organization_id IS NOT NULL))"
    t.index ["organization_id"], name: "index_image_styles_on_organization_id"
    t.check_constraint "aspect_ratio::text = ANY (ARRAY['16:9'::character varying::text, '4:3'::character varying::text, '1:1'::character varying::text, '3:4'::character varying::text, '9:16'::character varying::text])", name: "image_styles_aspect_ratio_check"
    t.check_constraint "item_kind::text = ANY (ARRAY['recipe'::character varying::text, 'exercise'::character varying::text])", name: "image_styles_item_kind_check"
    t.check_constraint "seed IS NULL OR seed >= 0", name: "image_styles_seed_check"
  end

  create_table "injuries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "profile_id", null: false
    t.string "area"
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["profile_id"], name: "index_injuries_on_profile_id"
  end

  create_table "invitations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "invited_by_id"
    t.string "email", null: false
    t.string "role", null: false
    t.string "token", null: false
    t.datetime "expires_at", null: false
    t.datetime "accepted_at"
    t.uuid "accepted_by_id"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["accepted_by_id"], name: "index_invitations_on_accepted_by_id"
    t.index ["invited_by_id"], name: "index_invitations_on_invited_by_id"
    t.index ["organization_id", "email"], name: "index_invitations_on_organization_id_and_email"
    t.index ["token"], name: "index_invitations_on_token", unique: true
  end

  create_table "library_favorites", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "item_type", null: false
    t.uuid "item_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["item_type", "item_id"], name: "index_library_favorites_on_item_type_and_item_id"
    t.index ["user_id", "item_type", "item_id"], name: "index_library_favorites_uniqueness", unique: true
  end

  create_table "manual_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key"
    t.string "title", null: false
    t.string "category", null: false
    t.integer "position", default: 0, null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category", "position"], name: "index_manual_entries_on_category_and_position"
    t.index ["key"], name: "index_manual_entries_on_key", unique: true
  end

  create_table "meals", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "nutrition_plan_id", null: false
    t.uuid "recipe_id", null: false
    t.integer "day"
    t.string "type"
    t.float "servings"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "origin", default: "engine", null: false
    t.uuid "source_block_id"
    t.string "time"
    t.text "notes"
    t.integer "position", default: 0, null: false
    t.uuid "calendar_operation_id"
    t.boolean "allow_substitutions", default: true, null: false
    t.index ["calendar_operation_id"], name: "index_meals_on_calendar_operation_id"
    t.index ["nutrition_plan_id"], name: "index_meals_on_nutrition_plan_id"
    t.index ["recipe_id"], name: "index_meals_on_recipe_id"
    t.index ["source_block_id"], name: "index_meals_on_source_block_id"
  end

  create_table "measurements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.date "date"
    t.float "weight"
    t.float "body_fat_pct"
    t.jsonb "measurements"
    t.string "photo_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "date"], name: "index_measurements_on_user_id_and_date"
    t.index ["user_id"], name: "index_measurements_on_user_id"
  end

  create_table "memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "user_id", null: false
    t.string "role", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "user_id"], name: "index_memberships_on_organization_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_memberships_on_user_id"
  end

  create_table "messages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "conversation_id", null: false
    t.uuid "sender_id", null: false
    t.text "body", null: false
    t.string "image_url"
    t.uuid "session_id"
    t.uuid "meal_id"
    t.datetime "created_at", null: false
    t.index ["conversation_id", "created_at"], name: "index_messages_on_conversation_id_and_created_at"
    t.index ["meal_id"], name: "index_messages_on_meal_id"
    t.index ["sender_id"], name: "index_messages_on_sender_id"
    t.index ["session_id"], name: "index_messages_on_session_id"
  end

  create_table "notices", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "kind", null: false
    t.jsonb "payload", default: {}, null: false
    t.string "dedupe_key"
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "dedupe_key"], name: "index_notices_on_user_id_and_dedupe_key", unique: true
    t.index ["user_id", "read_at"], name: "index_notices_on_user_id_and_read_at"
  end

  create_table "notification_deliveries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "dedupe_key", null: false
    t.datetime "created_at", null: false
    t.index ["user_id", "dedupe_key"], name: "index_notification_deliveries_on_user_id_and_dedupe_key", unique: true
  end

  create_table "notification_preferences", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "kind", null: false
    t.string "channel", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "kind", "channel"], name: "index_notification_preferences_unique", unique: true
  end

  create_table "nutrition_plans", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.date "starts_on"
    t.integer "week"
    t.integer "target_kcal"
    t.float "protein"
    t.float "carbs"
    t.float "fat"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "origin", default: "engine", null: false
    t.uuid "source_block_id"
    t.index ["source_block_id"], name: "index_nutrition_plans_on_source_block_id"
    t.index ["user_id"], name: "index_nutrition_plans_on_user_id"
  end

  create_table "organizations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "ai_monthly_token_limit"
    t.decimal "image_monthly_budget_usd", precision: 10, scale: 2
  end

  create_table "phases", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "goal_id", null: false
    t.string "phase_type"
    t.date "starts_on"
    t.date "ends_on"
    t.float "volume_multiplier"
    t.string "intensity_note"
    t.string "carb_band"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["goal_id"], name: "index_phases_on_goal_id"
  end

  create_table "plan_exports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "coach_client_id", null: false
    t.uuid "requested_by_id"
    t.date "starts_on", null: false
    t.date "ends_on", null: false
    t.string "content", default: "all", null: false
    t.string "status", default: "queued", null: false
    t.string "error_code"
    t.datetime "finished_at"
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["coach_client_id", "created_at"], name: "index_plan_exports_on_coach_client_id_and_created_at"
    t.index ["expires_at"], name: "index_plan_exports_on_expires_at"
    t.index ["requested_by_id"], name: "index_plan_exports_on_requested_by_id"
    t.check_constraint "content::text = ANY (ARRAY['all'::character varying::text, 'training'::character varying::text, 'nutrition'::character varying::text])", name: "plan_exports_content_check"
    t.check_constraint "ends_on >= starts_on", name: "plan_exports_range_check"
    t.check_constraint "status::text = ANY (ARRAY['queued'::character varying::text, 'running'::character varying::text, 'succeeded'::character varying::text, 'failed'::character varying::text])", name: "plan_exports_status_check"
  end

  create_table "profiles", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.integer "age"
    t.string "sex"
    t.float "weight"
    t.float "height"
    t.float "body_fat_pct"
    t.string "goal"
    t.string "sport"
    t.string "level"
    t.integer "days_per_week"
    t.integer "session_minutes"
    t.string "equipment"
    t.string "diet_prefs", default: [], null: false, array: true
    t.string "allergies", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "meal_times", default: {}, null: false
    t.text "food_aversions"
    t.text "secondary_goal"
    t.index ["user_id"], name: "index_profiles_on_user_id"
  end

  create_table "recipe_foods", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "recipe_id", null: false
    t.uuid "food_id", null: false
    t.float "quantity_g"
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["food_id"], name: "index_recipe_foods_on_food_id"
    t.index ["recipe_id"], name: "index_recipe_foods_on_recipe_id"
  end

  create_table "recipes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.integer "base_servings", default: 1, null: false
    t.text "instructions"
    t.integer "kcal"
    t.float "protein"
    t.float "carbs"
    t.float "fat"
    t.float "fiber_g"
    t.jsonb "plant_species"
    t.string "tags", default: [], array: true
    t.string "image_url"
    t.string "status", default: "draft", null: false
    t.jsonb "ai_origin"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "image_origin"
    t.string "image_credit"
    t.uuid "organization_id"
    t.uuid "created_by_id"
    t.uuid "copied_from_id"
    t.index ["created_by_id"], name: "index_recipes_on_created_by_id"
    t.index ["organization_id"], name: "index_recipes_on_organization_id"
    t.index ["status"], name: "index_recipes_on_status"
    t.index ["tags"], name: "index_recipes_on_tags", using: :gin
  end

  create_table "session_exercises", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "session_id", null: false
    t.uuid "exercise_id", null: false
    t.integer "sets"
    t.string "reps"
    t.integer "rpe"
    t.integer "rest_seconds"
    t.integer "position"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "duration_seconds"
    t.integer "distance_m"
    t.integer "rounds"
    t.string "intensity"
    t.text "notes"
    t.jsonb "metrics", default: {}, null: false
    t.index ["exercise_id"], name: "index_session_exercises_on_exercise_id"
    t.index ["session_id"], name: "index_session_exercises_on_session_id"
  end

  create_table "session_feedbacks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "session_id", null: false
    t.uuid "plan_id", null: false
    t.boolean "skipped", default: false, null: false
    t.integer "rpe"
    t.text "comment"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "session_id"], name: "index_session_feedbacks_on_user_id_and_session_id", unique: true
    t.check_constraint "rpe >= 1 AND rpe <= 10", name: "session_feedbacks_rpe_range"
  end

  create_table "sessions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "training_plan_id", null: false
    t.integer "day"
    t.string "type"
    t.integer "duration_minutes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "origin", default: "engine", null: false
    t.uuid "source_block_id"
    t.string "name"
    t.string "sport"
    t.text "notes"
    t.integer "position", default: 0, null: false
    t.uuid "calendar_operation_id"
    t.boolean "allow_substitutions", default: true, null: false
    t.index ["calendar_operation_id"], name: "index_sessions_on_calendar_operation_id"
    t.index ["source_block_id"], name: "index_sessions_on_source_block_id"
    t.index ["training_plan_id"], name: "index_sessions_on_training_plan_id"
  end

  create_table "sports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "icon"
    t.string "session_types", default: [], null: false, array: true
    t.string "metrics", default: [], null: false, array: true
    t.boolean "engine_supported", default: false, null: false
    t.integer "position", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_sports_on_key", unique: true
  end

  create_table "substitutions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "type"
    t.uuid "entity_id"
    t.uuid "original_id"
    t.uuid "new_id"
    t.string "reason"
    t.string "source"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_substitutions_on_user_id"
  end

  create_table "support_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "admin_id", null: false
    t.uuid "organization_id", null: false
    t.string "action", null: false
    t.string "resource_type"
    t.uuid "resource_id"
    t.string "detail"
    t.datetime "created_at", null: false
    t.index ["admin_id"], name: "index_support_events_on_admin_id"
    t.index ["organization_id", "created_at"], name: "index_support_events_on_organization_id_and_created_at"
    t.check_constraint "action::text = ANY (ARRAY['enter'::character varying::text, 'exit'::character varying::text, 'create'::character varying::text, 'update'::character varying::text, 'destroy'::character varying::text])", name: "support_events_action_check"
  end

  create_table "training_plans", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.date "starts_on"
    t.integer "week"
    t.string "status"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "phase_id"
    t.string "origin", default: "engine", null: false
    t.uuid "source_block_id"
    t.index ["phase_id"], name: "index_training_plans_on_phase_id"
    t.index ["source_block_id"], name: "index_training_plans_on_source_block_id"
    t.index ["user_id"], name: "index_training_plans_on_user_id"
  end

  create_table "users", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.string "name"
    t.string "subscription", default: "free", null: false
    t.string "jti", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "role", default: "athlete", null: false
    t.datetime "consented_at"
    t.integer "disclaimer_version"
    t.datetime "disclaimer_accepted_at"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["jti"], name: "index_users_on_jti", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["role"], name: "index_users_on_role"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "adjustments", "checkins"
  add_foreign_key "ai_generations", "admins", on_delete: :nullify
  add_foreign_key "ai_generations", "blocks", on_delete: :nullify
  add_foreign_key "ai_generations", "organizations", on_delete: :cascade
  add_foreign_key "ai_generations", "users", on_delete: :nullify
  add_foreign_key "ai_usages", "ai_generations", on_delete: :nullify
  add_foreign_key "ai_usages", "image_generations", on_delete: :nullify
  add_foreign_key "ai_usages", "organizations", on_delete: :cascade
  add_foreign_key "block_exercises", "blocks", on_delete: :cascade
  add_foreign_key "block_exercises", "exercises"
  add_foreign_key "block_recipes", "blocks", on_delete: :cascade
  add_foreign_key "block_recipes", "recipes"
  add_foreign_key "block_slots", "blocks", column: "child_block_id"
  add_foreign_key "block_slots", "blocks", column: "parent_block_id", on_delete: :cascade
  add_foreign_key "blocks", "organizations"
  add_foreign_key "blocks", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "calendar_operations", "blocks", on_delete: :nullify
  add_foreign_key "calendar_operations", "calendar_operations", column: "reapplied_from_id", on_delete: :nullify
  add_foreign_key "calendar_operations", "organizations"
  add_foreign_key "calendar_operations", "users", column: "client_id"
  add_foreign_key "calendar_operations", "users", column: "performed_by_id", on_delete: :nullify
  add_foreign_key "checkin_reviews", "calendar_operations", on_delete: :nullify
  add_foreign_key "checkin_reviews", "checkins", on_delete: :cascade
  add_foreign_key "checkin_reviews", "coach_clients", on_delete: :cascade
  add_foreign_key "checkin_reviews", "users", column: "decided_by_id", on_delete: :nullify
  add_foreign_key "checkins", "users"
  add_foreign_key "coach_client_assistants", "coach_clients"
  add_foreign_key "coach_client_assistants", "users", column: "assistant_id"
  add_foreign_key "coach_clients", "organizations"
  add_foreign_key "coach_clients", "users", column: "client_id"
  add_foreign_key "coach_clients", "users", column: "coach_id"
  add_foreign_key "coach_clients", "users", column: "invited_by_id"
  add_foreign_key "completions", "users"
  add_foreign_key "conversations", "coach_clients", on_delete: :cascade
  add_foreign_key "exercises", "organizations"
  add_foreign_key "exercises", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "foods", "organizations"
  add_foreign_key "foods", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "goals", "profiles"
  add_foreign_key "image_generations", "admins", on_delete: :nullify
  add_foreign_key "image_generations", "image_styles", on_delete: :cascade
  add_foreign_key "image_generations", "organizations", on_delete: :cascade
  add_foreign_key "image_generations", "users", on_delete: :nullify
  add_foreign_key "image_styles", "organizations", on_delete: :cascade
  add_foreign_key "image_styles", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "injuries", "profiles"
  add_foreign_key "invitations", "organizations"
  add_foreign_key "invitations", "users", column: "accepted_by_id"
  add_foreign_key "invitations", "users", column: "invited_by_id"
  add_foreign_key "library_favorites", "users", on_delete: :cascade
  add_foreign_key "meals", "blocks", column: "source_block_id", on_delete: :nullify
  add_foreign_key "meals", "calendar_operations", on_delete: :nullify
  add_foreign_key "meals", "nutrition_plans"
  add_foreign_key "meals", "recipes"
  add_foreign_key "measurements", "users"
  add_foreign_key "memberships", "organizations"
  add_foreign_key "memberships", "users"
  add_foreign_key "messages", "conversations", on_delete: :cascade
  add_foreign_key "messages", "meals", on_delete: :nullify
  add_foreign_key "messages", "sessions", on_delete: :nullify
  add_foreign_key "messages", "users", column: "sender_id", on_delete: :cascade
  add_foreign_key "notices", "users", on_delete: :cascade
  add_foreign_key "notification_deliveries", "users", on_delete: :cascade
  add_foreign_key "notification_preferences", "users", on_delete: :cascade
  add_foreign_key "nutrition_plans", "blocks", column: "source_block_id", on_delete: :nullify
  add_foreign_key "nutrition_plans", "users"
  add_foreign_key "phases", "goals"
  add_foreign_key "plan_exports", "coach_clients", on_delete: :cascade
  add_foreign_key "plan_exports", "users", column: "requested_by_id", on_delete: :nullify
  add_foreign_key "profiles", "users"
  add_foreign_key "recipe_foods", "foods"
  add_foreign_key "recipe_foods", "recipes"
  add_foreign_key "recipes", "organizations"
  add_foreign_key "recipes", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "session_exercises", "exercises"
  add_foreign_key "session_exercises", "sessions"
  add_foreign_key "session_feedbacks", "users"
  add_foreign_key "sessions", "blocks", column: "source_block_id", on_delete: :nullify
  add_foreign_key "sessions", "calendar_operations", on_delete: :nullify
  add_foreign_key "sessions", "training_plans"
  add_foreign_key "substitutions", "users"
  add_foreign_key "support_events", "admins"
  add_foreign_key "support_events", "organizations", on_delete: :cascade
  add_foreign_key "training_plans", "blocks", column: "source_block_id", on_delete: :nullify
  add_foreign_key "training_plans", "phases"
  add_foreign_key "training_plans", "users"
end
