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

ActiveRecord::Schema[8.0].define(version: 2026_07_09_080544) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pgcrypto"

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
    t.index ["status"], name: "index_foods_on_status"
  end

  create_table "injuries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "profile_id", null: false
    t.string "area"
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["profile_id"], name: "index_injuries_on_profile_id"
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
    t.string "diet_prefs"
    t.string "allergies"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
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
    t.index ["status"], name: "index_recipes_on_status"
    t.index ["tags"], name: "index_recipes_on_tags", using: :gin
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
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["jti"], name: "index_users_on_jti", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "injuries", "profiles"
  add_foreign_key "profiles", "users"
  add_foreign_key "recipe_foods", "foods"
  add_foreign_key "recipe_foods", "recipes"
end
