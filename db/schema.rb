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

ActiveRecord::Schema[8.1].define(version: 2027_01_01_150000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"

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
    t.text "colours", default: ["#f7567c"], array: true
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "uploaded_by_id"
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
    t.index ["uploaded_by_id"], name: "index_active_storage_blobs_on_uploaded_by_id"
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "admin_accesses", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.text "permissions", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_admin_accesses_on_user_id", unique: true
  end

  create_table "alternative_names", force: :cascade do |t|
    t.bigint "country_id", null: false
    t.datetime "created_at", null: false
    t.string "name"
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.string "type"
    t.datetime "updated_at", null: false
    t.index ["country_id"], name: "index_alternative_names_on_country_id"
    t.index ["record_type", "record_id"], name: "index_alternative_names_on_record"
  end

  create_table "cast_members", force: :cascade do |t|
    t.string "character", null: false
    t.datetime "created_at", null: false
    t.bigint "person_id", null: false
    t.integer "position"
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.datetime "updated_at", null: false
    t.index ["person_id", "record_type", "record_id"], name: "index_unique_cast_members", unique: true
    t.index ["person_id"], name: "index_cast_members_on_person_id"
    t.index ["record_type", "record_id"], name: "index_cast_members_on_record"
  end

  create_table "certifications", force: :cascade do |t|
    t.string "code", null: false
    t.bigint "country_id", null: false
    t.datetime "created_at", null: false
    t.string "description", null: false
    t.string "media_type", null: false
    t.integer "position", null: false
    t.datetime "updated_at", null: false
    t.index ["country_id"], name: "index_certifications_on_country_id"
  end

  create_table "collection_formats", force: :cascade do |t|
    t.bigint "user_id"
    t.string "name", null: false
    t.string "normalized_name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["normalized_name"], name: "collection_formats_unique_common_name", unique: true, where: "(user_id IS NULL)"
    t.index ["user_id", "normalized_name"], name: "collection_formats_unique_custom_name", unique: true, where: "(user_id IS NOT NULL)"
    t.index ["user_id"], name: "index_collection_formats_on_user_id"
    t.check_constraint "length(TRIM(BOTH FROM name)) > 0 AND length(TRIM(BOTH FROM normalized_name)) > 0", name: "collection_formats_valid_name"
  end

  create_table "collection_item_formats", force: :cascade do |t|
    t.bigint "collection_item_id", null: false
    t.bigint "collection_format_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["collection_format_id"], name: "index_collection_item_formats_on_collection_format_id"
    t.index ["collection_item_id", "collection_format_id"], name: "collection_item_formats_unique_assignment", unique: true
    t.index ["collection_item_id"], name: "index_collection_item_formats_on_collection_item_id"
  end

  create_table "collection_items", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "item_type", null: false
    t.bigint "item_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["item_type", "item_id"], name: "index_collection_items_on_item"
    t.index ["user_id", "item_type", "item_id"], name: "index_collection_items_on_user_id_and_item_type_and_item_id", unique: true
    t.index ["user_id"], name: "index_collection_items_on_user_id"
    t.check_constraint "item_type::text = ANY (ARRAY['Movie'::character varying::text, 'Episode'::character varying::text])", name: "collection_items_supported_types"
  end

  create_table "comments", force: :cascade do |t|
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "user_id"
    t.bigint "parent_id"
    t.text "body"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["parent_id", "created_at", "id"], name: "index_comments_on_parent_id_and_created_at_and_id"
    t.index ["record_type", "record_id", "parent_id", "created_at", "id"], name: "idx_on_record_type_record_id_parent_id_created_at_i_176b6be5e5"
    t.index ["user_id"], name: "index_comments_on_user_id"
    t.check_constraint "deleted_at IS NULL AND user_id IS NOT NULL AND body IS NOT NULL OR deleted_at IS NOT NULL AND body IS NULL", name: "comments_body_matches_deletion_state"
  end

  create_table "companies", force: :cascade do |t|
    t.bigint "country_id"
    t.datetime "created_at", null: false
    t.string "description"
    t.string "homepage"
    t.string "name"
    t.string "name_kebab", null: false
    t.datetime "updated_at", null: false
    t.index ["country_id"], name: "index_companies_on_country_id"
  end

  create_table "company_assignments", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.datetime "created_at", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "record_type", "record_id"], name: "index_unique_company_assignments", unique: true
    t.index ["company_id"], name: "index_company_assignments_on_company_id"
    t.index ["record_type", "record_id"], name: "index_company_assignments_on_record"
  end

  create_table "confirmation_tokens", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "token", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["token"], name: "index_confirmation_tokens_on_token", unique: true
    t.index ["user_id"], name: "index_confirmation_tokens_on_user_id"
  end

  create_table "content_ratings", force: :cascade do |t|
    t.bigint "certification_id", null: false
    t.datetime "created_at", null: false
    t.bigint "show_id", null: false
    t.datetime "updated_at", null: false
    t.index ["certification_id"], name: "index_content_ratings_on_certification_id"
    t.index ["show_id", "certification_id"], name: "index_unique_content_ratings", unique: true
    t.index ["show_id"], name: "index_content_ratings_on_show_id"
  end

  create_table "countries", force: :cascade do |t|
    t.string "code"
    t.datetime "created_at", null: false
    t.string "original_name"
    t.string "translated_name"
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_countries_on_code", unique: true
  end

  create_table "crew_members", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "person_id", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.datetime "updated_at", null: false
    t.index ["job_id"], name: "index_crew_members_on_job_id"
    t.index ["person_id", "record_type", "record_id", "job_id"], name: "index_unique_crew_members", unique: true
    t.index ["person_id"], name: "index_crew_members_on_person_id"
    t.index ["record_type", "record_id"], name: "index_crew_members_on_record"
  end

  create_table "episodes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "episode_type", default: "standard", null: false
    t.string "imdb_id"
    t.integer "number", null: false
    t.date "original_air_date"
    t.string "original_name", null: false
    t.text "overview"
    t.string "production_code"
    t.integer "runtime", default: 0, null: false
    t.bigint "season_id", null: false
    t.string "translated_name", null: false
    t.datetime "updated_at", null: false
    t.index ["season_id", "number"], name: "index_unique_episodes_number_season", unique: true
    t.index ["season_id"], name: "index_episodes_on_season_id"
  end

  create_table "franchise_items", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date"
    t.bigint "franchise_id", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.datetime "updated_at", null: false
    t.index ["franchise_id"], name: "index_franchise_items_on_franchise_id"
    t.index ["record_type", "record_id"], name: "index_franchise_items_on_record"
    t.index ["record_type", "record_id"], name: "index_unique_franchise_items", unique: true
  end

  create_table "franchises", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "homepage"
    t.string "original_title", null: false
    t.string "overview"
    t.string "title_kebab", null: false
    t.string "translated_title", null: false
    t.datetime "updated_at", null: false
  end

  create_table "genre_assignments", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "genre_id", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.datetime "updated_at", null: false
    t.index ["genre_id", "record_type", "record_id"], name: "index_unique_genre_assignments", unique: true
    t.index ["genre_id"], name: "index_genre_assignments_on_genre_id"
    t.index ["record_type", "record_id"], name: "index_genre_assignments_on_record"
  end

  create_table "genres", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name"
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_genres_on_name", unique: true
  end

  create_table "history_items", force: :cascade do |t|
    t.datetime "consumed_at"
    t.datetime "created_at", null: false
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["item_type", "item_id", "consumed_at"], name: "index_history_items_on_item_type_and_item_id_and_consumed_at"
    t.index ["item_type", "item_id"], name: "index_history_items_on_item"
    t.index ["user_id", "consumed_at"], name: "index_history_items_on_user_id_and_consumed_at"
    t.index ["user_id", "item_type", "item_id"], name: "index_history_items_on_user_id_and_item_type_and_item_id"
    t.index ["user_id"], name: "index_history_items_on_user_id"
  end

  create_table "jobs", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "department", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
  end

  create_table "languages", force: :cascade do |t|
    t.string "code"
    t.datetime "created_at", null: false
    t.string "original_name"
    t.string "translated_name"
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_languages_on_code", unique: true
  end

  create_table "movies", force: :cascade do |t|
    t.decimal "budget", default: "0.0", null: false
    t.bigint "country_id"
    t.datetime "created_at", null: false
    t.string "homepage"
    t.string "imdb_id"
    t.bigint "language_id"
    t.string "original_title", null: false
    t.text "overview"
    t.date "release_date"
    t.decimal "revenue", default: "0.0", null: false
    t.integer "runtime", default: 0, null: false
    t.string "status", default: "in production", null: false
    t.string "title_kebab", null: false
    t.string "translated_title", null: false
    t.datetime "updated_at", null: false
    t.index ["country_id"], name: "index_movies_on_country_id"
    t.index ["language_id"], name: "index_movies_on_language_id"
  end

  create_table "notification_events", force: :cascade do |t|
    t.bigint "recipient_id", null: false
    t.string "subject_type", null: false
    t.bigint "subject_id", null: false
    t.string "event_key", null: false
    t.index ["recipient_id", "subject_type", "subject_id", "event_key"], name: "idx_on_recipient_id_subject_type_subject_id_event_k_3e4bfd033d", unique: true
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "recipient_id", null: false
    t.bigint "actor_id"
    t.string "source_type", null: false
    t.bigint "source_id", null: false
    t.string "kind", null: false
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_notifications_on_actor_id"
    t.index ["read_at"], name: "index_notifications_on_read_at", where: "(read_at IS NOT NULL)"
    t.index ["recipient_id", "created_at", "id"], name: "index_notifications_on_recipient_id_and_created_at_and_id"
    t.index ["source_type", "source_id"], name: "index_notifications_on_source"
  end

  create_table "people", force: :cascade do |t|
    t.string "alias"
    t.text "biography"
    t.datetime "created_at", null: false
    t.date "dob"
    t.date "dod"
    t.string "gender", default: "unknown"
    t.string "imdb_id"
    t.string "known_for"
    t.string "name_kebab", null: false
    t.string "original_name", null: false
    t.string "translated_name", null: false
    t.datetime "updated_at", null: false
  end

  create_table "popularities", force: :cascade do |t|
    t.string "item_type", null: false
    t.bigint "item_id", null: false
    t.decimal "score", precision: 24, scale: 6, default: "0.0", null: false
    t.decimal "viewing_score", precision: 24, scale: 6, default: "0.0", null: false
    t.decimal "rating_score", precision: 24, scale: 6, default: "0.0", null: false
    t.decimal "watchlist_score", precision: 24, scale: 6, default: "0.0", null: false
    t.decimal "collection_score", precision: 24, scale: 6, default: "0.0", null: false
    t.decimal "stack_score", precision: 24, scale: 6, default: "0.0", null: false
    t.datetime "calculated_at"
    t.integer "calculation_version", default: 1, null: false
    t.datetime "next_refresh_at"
    t.bigint "requested_revision", default: 0, null: false
    t.bigint "processed_revision", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["item_type", "item_id"], name: "index_popularities_on_item", unique: true
    t.index ["item_type", "item_id"], name: "index_popularities_on_pending_work", where: "(requested_revision > processed_revision)"
    t.index ["item_type", "next_refresh_at"], name: "index_popularities_on_due_refresh", where: "(next_refresh_at IS NOT NULL)"
    t.index ["item_type", "score", "item_id"], name: "index_popularities_on_type_and_score", order: { score: :desc }
    t.check_constraint "calculation_version > 0", name: "popularities_valid_version"
    t.check_constraint "collection_score >= 0::numeric AND collection_score <> 'NaN'::numeric", name: "popularities_valid_collection_score"
    t.check_constraint "item_type::text = ANY (ARRAY['Movie'::character varying::text, 'Show'::character varying::text, 'Person'::character varying::text])", name: "popularities_supported_types"
    t.check_constraint "processed_revision >= 0 AND requested_revision >= processed_revision", name: "popularities_valid_revisions"
    t.check_constraint "rating_score >= 0::numeric AND rating_score <> 'NaN'::numeric", name: "popularities_valid_rating_score"
    t.check_constraint "score >= 0::numeric AND score <> 'NaN'::numeric", name: "popularities_valid_score"
    t.check_constraint "stack_score >= 0::numeric AND stack_score <> 'NaN'::numeric", name: "popularities_valid_stack_score"
    t.check_constraint "viewing_score >= 0::numeric AND viewing_score <> 'NaN'::numeric", name: "popularities_valid_viewing_score"
    t.check_constraint "watchlist_score >= 0::numeric AND watchlist_score <> 'NaN'::numeric", name: "popularities_valid_watchlist_score"
  end

  create_table "popularity_contributions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "item_type", null: false
    t.bigint "item_id", null: false
    t.string "signal", null: false
    t.datetime "activity_at", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["item_type", "item_id"], name: "index_popularity_contributions_on_item"
    t.index ["user_id", "item_type", "item_id", "signal"], name: "index_popularity_contributions_on_user_item_signal", unique: true
    t.check_constraint "item_type::text = ANY (ARRAY['Movie'::character varying::text, 'Show'::character varying::text])", name: "popularity_contributions_supported_types"
    t.check_constraint "signal::text = ANY (ARRAY['viewing'::character varying::text, 'rating'::character varying::text, 'watchlist'::character varying::text, 'collection'::character varying::text, 'stack'::character varying::text])", name: "popularity_contributions_supported_signals"
  end

  create_table "ratings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.integer "score", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["item_type", "item_id"], name: "index_ratings_on_item"
    t.index ["user_id", "item_type", "item_id"], name: "index_ratings_on_user_id_and_item_type_and_item_id", unique: true
    t.check_constraint "item_type::text = ANY (ARRAY['Movie'::character varying::text, 'Show'::character varying::text, 'Season'::character varying::text, 'Episode'::character varying::text])", name: "ratings_supported_types"
    t.check_constraint "score >= 1 AND score <= 10", name: "ratings_valid_score"
  end

  create_table "reactions", force: :cascade do |t|
    t.string "reactable_type", null: false
    t.bigint "reactable_id", null: false
    t.bigint "user_id", null: false
    t.string "kind", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["reactable_type", "reactable_id", "user_id"], name: "index_reactions_on_reactable_type_and_reactable_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_reactions_on_user_id"
  end

  create_table "releases", force: :cascade do |t|
    t.bigint "certification_id", null: false
    t.datetime "created_at", null: false
    t.date "date", null: false
    t.bigint "movie_id", null: false
    t.string "note"
    t.string "type", null: false
    t.datetime "updated_at", null: false
    t.index ["certification_id"], name: "index_releases_on_certification_id"
    t.index ["movie_id"], name: "index_releases_on_movie_id"
  end

  create_table "reports", force: :cascade do |t|
    t.string "reportable_type", null: false
    t.bigint "reportable_id", null: false
    t.bigint "reporter_id"
    t.string "reason", null: false
    t.text "context"
    t.string "status", default: "open", null: false
    t.bigint "reviewer_id"
    t.datetime "reviewed_at"
    t.text "internal_note"
    t.boolean "automatically_resolved", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["reportable_type", "reportable_id"], name: "index_reports_on_reportable"
    t.index ["reporter_id", "reportable_type", "reportable_id", "reason"], name: "index_unique_open_reports", unique: true, where: "((status)::text = 'open'::text)"
    t.index ["reporter_id"], name: "index_reports_on_reporter_id"
    t.index ["reviewer_id"], name: "index_reports_on_reviewer_id"
    t.index ["status", "created_at", "id"], name: "index_reports_on_status_and_created_at_and_id"
    t.check_constraint "status::text = 'open'::text AND reviewed_at IS NULL AND reviewer_id IS NULL AND internal_note IS NULL AND NOT automatically_resolved OR (status::text = ANY (ARRAY['resolved'::character varying, 'dismissed'::character varying]::text[])) AND reviewed_at IS NOT NULL AND NOT automatically_resolved OR status::text = 'resolved'::text AND reviewed_at IS NOT NULL AND automatically_resolved AND reviewer_id IS NULL", name: "reports_review_state"
  end

  create_table "seasons", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "number"
    t.string "original_name", null: false
    t.string "overview"
    t.date "premiere_date"
    t.bigint "show_id", null: false
    t.string "show_translated_title", null: false
    t.string "translated_name", null: false
    t.datetime "updated_at", null: false
    t.index ["show_id", "number"], name: "index_unique_seasons_number_show", unique: true
    t.index ["show_id"], name: "index_seasons_on_show_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "shows", force: :cascade do |t|
    t.bigint "country_id", null: false
    t.datetime "created_at", null: false
    t.string "homepage"
    t.string "imdb_id"
    t.bigint "language_id", null: false
    t.string "original_title", null: false
    t.string "overview"
    t.date "premiere_date"
    t.string "status", null: false
    t.string "title_kebab"
    t.string "translated_title", null: false
    t.string "type", null: false
    t.datetime "updated_at", null: false
    t.index ["country_id"], name: "index_shows_on_country_id"
    t.index ["language_id"], name: "index_shows_on_language_id"
  end

  create_table "stack_items", force: :cascade do |t|
    t.datetime "added_at", null: false
    t.datetime "created_at", null: false
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.integer "position", default: 0, null: false
    t.bigint "stack_id", null: false
    t.datetime "updated_at", null: false
    t.index ["item_type", "item_id"], name: "index_stack_items_on_item"
    t.index ["item_type", "item_id"], name: "index_stack_items_on_item_type_and_item_id"
    t.index ["stack_id", "item_type", "item_id"], name: "index_stack_items_on_stack_id_and_item_type_and_item_id", unique: true
    t.index ["stack_id", "position"], name: "index_stack_items_on_stack_id_and_position"
    t.index ["stack_id"], name: "index_stack_items_on_stack_id"
  end

  create_table "stacks", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "description"
    t.string "name", null: false
    t.string "name_kebab", null: false
    t.boolean "private", default: false, null: false
    t.string "sorting_direction", default: "asc", null: false
    t.string "sorting_method", default: "added_at", null: false
    t.string "type", default: "standard", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["user_id", "type"], name: "index_stacks_on_user_id_and_type"
    t.index ["user_id"], name: "index_stacks_on_user_id"
  end

  create_table "taggings", force: :cascade do |t|
    t.string "context", limit: 128
    t.datetime "created_at", precision: nil
    t.bigint "tag_id"
    t.bigint "taggable_id"
    t.string "taggable_type"
    t.bigint "tagger_id"
    t.string "tagger_type"
    t.string "tenant", limit: 128
    t.index ["context"], name: "index_taggings_on_context"
    t.index ["tag_id", "taggable_id", "taggable_type", "context", "tagger_id", "tagger_type"], name: "taggings_idx", unique: true
    t.index ["tag_id"], name: "index_taggings_on_tag_id"
    t.index ["taggable_id", "taggable_type", "context"], name: "taggings_taggable_context_idx"
    t.index ["taggable_id", "taggable_type", "tagger_id", "context"], name: "taggings_idy"
    t.index ["taggable_id"], name: "index_taggings_on_taggable_id"
    t.index ["taggable_type", "taggable_id"], name: "index_taggings_on_taggable_type_and_taggable_id"
    t.index ["taggable_type"], name: "index_taggings_on_taggable_type"
    t.index ["tagger_id", "tagger_type"], name: "index_taggings_on_tagger_id_and_tagger_type"
    t.index ["tagger_id"], name: "index_taggings_on_tagger_id"
    t.index ["tagger_type", "tagger_id"], name: "index_taggings_on_tagger_type_and_tagger_id"
    t.index ["tenant"], name: "index_taggings_on_tenant"
  end

  create_table "taglines", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "position", default: 0, null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.string "tagline", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id"], name: "index_taglines_on_record"
  end

  create_table "tags", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name"
    t.integer "taggings_count", default: 0
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "ban_reason"
    t.datetime "banned_at"
    t.bigint "banned_by_id"
    t.text "biography"
    t.datetime "confirmation_reminder_sent_at"
    t.datetime "confirmed_at"
    t.datetime "created_at", null: false
    t.string "email_address", null: false
    t.boolean "email_notifications", default: true, null: false
    t.string "password_digest", null: false
    t.boolean "private", default: false, null: false
    t.datetime "updated_at", null: false
    t.string "username", null: false
    t.index "lower((username)::text)", name: "index_users_on_LOWER_username", unique: true
    t.index ["banned_by_id"], name: "index_users_on_banned_by_id"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  create_table "versions", force: :cascade do |t|
    t.string "item_type", null: false
    t.bigint "item_id", null: false
    t.string "catalog_record_type", null: false
    t.bigint "catalog_record_id", null: false
    t.string "event", null: false
    t.string "whodunnit", null: false
    t.jsonb "object"
    t.jsonb "object_changes"
    t.datetime "created_at", null: false
    t.jsonb "reference_labels"
    t.string "related_catalog_record_type"
    t.bigint "related_catalog_record_id"
    t.index ["catalog_record_type", "catalog_record_id", "created_at", "id"], name: "index_versions_on_catalog_record_and_timeline"
    t.index ["item_type", "item_id"], name: "index_versions_on_item"
    t.index ["related_catalog_record_type", "related_catalog_record_id", "created_at", "id"], name: "index_versions_on_related_catalog_record_and_timeline", where: "(related_catalog_record_id IS NOT NULL)"
  end

  create_table "videos", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name"
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.string "source", null: false
    t.string "source_key", null: false
    t.string "thumbnail_url"
    t.string "type", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id"], name: "index_videos_on_record"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_blobs", "users", column: "uploaded_by_id", on_delete: :nullify
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "admin_accesses", "users"
  add_foreign_key "alternative_names", "countries"
  add_foreign_key "cast_members", "people"
  add_foreign_key "certifications", "countries"
  add_foreign_key "collection_formats", "users"
  add_foreign_key "collection_item_formats", "collection_formats"
  add_foreign_key "collection_item_formats", "collection_items", on_delete: :cascade
  add_foreign_key "collection_items", "users"
  add_foreign_key "comments", "comments", column: "parent_id"
  add_foreign_key "comments", "users"
  add_foreign_key "company_assignments", "companies"
  add_foreign_key "confirmation_tokens", "users"
  add_foreign_key "content_ratings", "certifications"
  add_foreign_key "content_ratings", "shows"
  add_foreign_key "crew_members", "jobs"
  add_foreign_key "crew_members", "people"
  add_foreign_key "episodes", "seasons"
  add_foreign_key "franchise_items", "franchises"
  add_foreign_key "genre_assignments", "genres"
  add_foreign_key "history_items", "users"
  add_foreign_key "notification_events", "users", column: "recipient_id", on_delete: :cascade
  add_foreign_key "notifications", "users", column: "actor_id", on_delete: :nullify
  add_foreign_key "notifications", "users", column: "recipient_id", on_delete: :cascade
  add_foreign_key "popularity_contributions", "users", on_delete: :cascade
  add_foreign_key "ratings", "users", on_delete: :cascade
  add_foreign_key "reactions", "users", on_delete: :cascade
  add_foreign_key "releases", "certifications"
  add_foreign_key "releases", "movies"
  add_foreign_key "reports", "users", column: "reporter_id", on_delete: :nullify
  add_foreign_key "reports", "users", column: "reviewer_id", on_delete: :nullify
  add_foreign_key "seasons", "shows"
  add_foreign_key "sessions", "users"
  add_foreign_key "shows", "countries"
  add_foreign_key "shows", "languages"
  add_foreign_key "stack_items", "stacks"
  add_foreign_key "stacks", "users"
  add_foreign_key "taggings", "tags"
  add_foreign_key "users", "users", column: "banned_by_id"
end
