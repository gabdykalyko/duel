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

ActiveRecord::Schema[8.1].define(version: 2026_12_29_230834) do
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

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "announcements", force: :cascade do |t|
    t.text "body_en"
    t.text "body_kk"
    t.text "body_ru", null: false
    t.string "city"
    t.datetime "created_at", null: false
    t.string "link"
    t.integer "recipients_count"
    t.datetime "sent_at"
    t.datetime "updated_at", null: false
    t.index ["sent_at"], name: "index_announcements_on_sent_at"
  end

  create_table "arena_games", force: :cascade do |t|
    t.bigint "arena_id", null: false
    t.bigint "challenge_id"
    t.integer "court_number", null: false
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.bigint "player1_id", null: false
    t.bigint "player2_id", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "winner_id"
    t.index ["arena_id", "court_number"], name: "index_arena_games_one_per_court", unique: true, where: "(status = 0)"
    t.index ["arena_id"], name: "index_arena_games_on_arena_id"
    t.index ["challenge_id"], name: "index_arena_games_on_challenge_id"
    t.index ["player1_id"], name: "index_arena_games_on_player1_id"
    t.index ["player2_id"], name: "index_arena_games_on_player2_id"
    t.index ["winner_id"], name: "index_arena_games_on_winner_id"
  end

  create_table "arena_players", force: :cascade do |t|
    t.bigint "arena_id", null: false
    t.datetime "created_at", null: false
    t.integer "final_place"
    t.integer "losses", default: 0, null: false
    t.boolean "paused", default: false, null: false
    t.integer "points", default: 0, null: false
    t.integer "streak", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.datetime "waiting_since"
    t.integer "wins", default: 0, null: false
    t.index ["arena_id", "user_id"], name: "index_arena_players_on_arena_id_and_user_id", unique: true
    t.index ["arena_id"], name: "index_arena_players_on_arena_id"
    t.index ["user_id"], name: "index_arena_players_on_user_id"
  end

  create_table "arenas", force: :cascade do |t|
    t.string "city", null: false
    t.bigint "court_id"
    t.integer "courts_count", default: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "ends_at", null: false
    t.datetime "finished_at"
    t.bigint "host_id", null: false
    t.string "location", null: false
    t.string "name", null: false
    t.bigint "sport_id", null: false
    t.datetime "started_at"
    t.datetime "starts_at", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["court_id"], name: "index_arenas_on_court_id"
    t.index ["host_id"], name: "index_arenas_on_host_id"
    t.index ["sport_id"], name: "index_arenas_on_sport_id"
    t.index ["status", "starts_at"], name: "index_arenas_on_status_and_starts_at"
  end

  create_table "blocks", force: :cascade do |t|
    t.bigint "blocked_id", null: false
    t.bigint "blocker_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blocked_id"], name: "index_blocks_on_blocked_id"
    t.index ["blocker_id", "blocked_id"], name: "index_blocks_on_blocker_id_and_blocked_id", unique: true
    t.index ["blocker_id"], name: "index_blocks_on_blocker_id"
  end

  create_table "challenges", force: :cascade do |t|
    t.datetime "accepted_at"
    t.datetime "bumped_at"
    t.bigint "cancelled_by_id"
    t.boolean "cancelled_late", default: false, null: false
    t.datetime "challenger_confirmed_at"
    t.bigint "challenger_id", null: false
    t.bigint "court_id"
    t.datetime "created_at", null: false
    t.bigint "ladder_id"
    t.datetime "ladder_settled_at"
    t.bigint "league_division_id"
    t.string "location"
    t.text "message"
    t.datetime "no_show_reported_at"
    t.bigint "no_show_user_id"
    t.bigint "open_game_id"
    t.datetime "opponent_confirmed_at"
    t.bigint "opponent_id", null: false
    t.datetime "proposed_at", null: false
    t.boolean "rated", default: true, null: false
    t.datetime "reminded_day_at"
    t.datetime "reminded_soon_at"
    t.datetime "scheduled_for"
    t.bigint "sport_id", null: false
    t.integer "status", default: 0, null: false
    t.datetime "time_set_at"
    t.bigint "time_set_by_id"
    t.datetime "updated_at", null: false
    t.index ["cancelled_by_id"], name: "index_challenges_on_cancelled_by_id"
    t.index ["challenger_id"], name: "index_challenges_on_challenger_id"
    t.index ["court_id"], name: "index_challenges_on_court_id"
    t.index ["ladder_id"], name: "index_challenges_on_ladder_id"
    t.index ["league_division_id"], name: "index_challenges_on_league_division_id"
    t.index ["no_show_user_id"], name: "index_challenges_on_no_show_user_id"
    t.index ["open_game_id", "challenger_id"], name: "index_challenges_on_one_live_response_per_game", unique: true, where: "((open_game_id IS NOT NULL) AND (status = ANY (ARRAY[0, 1])))"
    t.index ["open_game_id"], name: "index_challenges_on_open_game_id"
    t.index ["opponent_id"], name: "index_challenges_on_opponent_id"
    t.index ["sport_id"], name: "index_challenges_on_sport_id"
    t.index ["status"], name: "index_challenges_on_status"
    t.index ["time_set_by_id"], name: "index_challenges_on_time_set_by_id"
  end

  create_table "conversations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "last_message_at"
    t.bigint "requester_id", null: false
    t.integer "status", default: 1, null: false
    t.datetime "updated_at", null: false
    t.bigint "user1_id", null: false
    t.bigint "user2_id", null: false
    t.index ["status"], name: "index_conversations_on_status"
    t.index ["user1_id", "user2_id"], name: "index_conversations_on_user1_id_and_user2_id", unique: true
    t.index ["user1_id"], name: "index_conversations_on_user1_id"
    t.index ["user2_id"], name: "index_conversations_on_user2_id"
  end

  create_table "court_follows", force: :cascade do |t|
    t.bigint "court_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["court_id"], name: "index_court_follows_on_court_id"
    t.index ["user_id", "court_id"], name: "index_court_follows_on_user_id_and_court_id", unique: true
    t.index ["user_id"], name: "index_court_follows_on_user_id"
  end

  create_table "courts", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "address"
    t.string "city", null: false
    t.datetime "created_at", null: false
    t.string "district"
    t.decimal "latitude", precision: 9, scale: 6
    t.decimal "longitude", precision: 9, scale: 6
    t.string "name", null: false
    t.string "phone"
    t.datetime "updated_at", null: false
    t.string "url"
    t.index ["active"], name: "index_courts_on_active"
    t.index ["city", "name"], name: "index_courts_on_city_and_name", unique: true
  end

  create_table "jwt_denylists", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "exp"
    t.string "jti"
    t.datetime "updated_at", null: false
    t.index ["jti"], name: "index_jwt_denylists_on_jti"
  end

  create_table "ladder_rungs", force: :cascade do |t|
    t.datetime "away_until"
    t.datetime "created_at", null: false
    t.bigint "ladder_id", null: false
    t.integer "position", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["ladder_id", "position"], name: "index_ladder_rungs_on_ladder_id_and_position"
    t.index ["ladder_id", "user_id"], name: "index_ladder_rungs_on_ladder_id_and_user_id", unique: true
    t.index ["ladder_id"], name: "index_ladder_rungs_on_ladder_id"
    t.index ["user_id"], name: "index_ladder_rungs_on_user_id"
  end

  create_table "ladders", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "city", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.integer "reach", default: 3, null: false
    t.bigint "sport_id", null: false
    t.datetime "updated_at", null: false
    t.index ["active", "city"], name: "index_ladders_on_active_and_city"
    t.index ["sport_id"], name: "index_ladders_on_sport_id"
  end

  create_table "league_divisions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.integer "position", null: false
    t.bigint "season_id", null: false
    t.datetime "updated_at", null: false
    t.index ["season_id", "position"], name: "index_league_divisions_on_season_id_and_position", unique: true
    t.index ["season_id"], name: "index_league_divisions_on_season_id"
  end

  create_table "league_entries", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "division_id"
    t.integer "final_place"
    t.bigint "season_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["division_id"], name: "index_league_entries_on_division_id"
    t.index ["season_id", "user_id"], name: "index_league_entries_on_season_id_and_user_id", unique: true
    t.index ["season_id"], name: "index_league_entries_on_season_id"
    t.index ["user_id"], name: "index_league_entries_on_user_id"
  end

  create_table "league_seasons", force: :cascade do |t|
    t.string "city", null: false
    t.datetime "created_at", null: false
    t.integer "division_size", default: 5, null: false
    t.datetime "ends_at", null: false
    t.datetime "finished_at"
    t.string "name", null: false
    t.bigint "sport_id", null: false
    t.datetime "starts_at", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["sport_id"], name: "index_league_seasons_on_sport_id"
    t.index ["status", "city"], name: "index_league_seasons_on_status_and_city"
  end

  create_table "match_feedbacks", force: :cascade do |t|
    t.boolean "again", null: false
    t.datetime "created_at", null: false
    t.bigint "match_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["match_id", "user_id"], name: "index_match_feedbacks_on_match_id_and_user_id", unique: true
    t.index ["match_id"], name: "index_match_feedbacks_on_match_id"
    t.index ["user_id"], name: "index_match_feedbacks_on_user_id"
  end

  create_table "match_shares", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "match_id", null: false
    t.string "token", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["match_id", "user_id"], name: "index_match_shares_on_match_id_and_user_id", unique: true
    t.index ["match_id"], name: "index_match_shares_on_match_id"
    t.index ["token"], name: "index_match_shares_on_token", unique: true
    t.index ["user_id"], name: "index_match_shares_on_user_id"
  end

  create_table "matches", force: :cascade do |t|
    t.bigint "challenge_id"
    t.datetime "confirmed_at"
    t.datetime "corrected_at"
    t.datetime "created_at", null: false
    t.datetime "disputed_at"
    t.datetime "played_at", null: false
    t.bigint "player1_id", null: false
    t.bigint "player2_id", null: false
    t.jsonb "rating_changes", default: {}, null: false
    t.integer "rating_outcome", default: 0, null: false
    t.datetime "reported_at", null: false
    t.bigint "reporter_id", null: false
    t.jsonb "score_data", default: {}, null: false
    t.bigint "sport_id", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "winner_id", null: false
    t.index ["challenge_id"], name: "index_matches_on_challenge_id", unique: true, where: "(challenge_id IS NOT NULL)"
    t.index ["played_at"], name: "index_matches_on_played_at"
    t.index ["player1_id"], name: "index_matches_on_player1_id"
    t.index ["player2_id"], name: "index_matches_on_player2_id"
    t.index ["rating_outcome"], name: "index_matches_on_rating_outcome"
    t.index ["reporter_id"], name: "index_matches_on_reporter_id"
    t.index ["sport_id"], name: "index_matches_on_sport_id"
    t.index ["status"], name: "index_matches_on_status"
    t.index ["winner_id"], name: "index_matches_on_winner_id"
  end

  create_table "messages", force: :cascade do |t|
    t.text "body", null: false
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "read_at"
    t.bigint "sender_id", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id", "created_at"], name: "index_messages_on_conversation_id_and_created_at"
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
    t.index ["sender_id"], name: "index_messages_on_sender_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.jsonb "data", default: {}, null: false
    t.integer "kind", null: false
    t.datetime "read_at"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id", "created_at"], name: "index_notifications_on_user_id_and_created_at"
    t.index ["user_id", "read_at"], name: "index_notifications_on_user_id_and_read_at"
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "open_games", force: :cascade do |t|
    t.string "city", null: false
    t.bigint "court_id"
    t.datetime "created_at", null: false
    t.string "location", null: false
    t.integer "max_level"
    t.integer "min_level"
    t.text "note"
    t.boolean "rated", default: true, null: false
    t.bigint "sport_id", null: false
    t.datetime "starts_at", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["court_id"], name: "index_open_games_on_court_id"
    t.index ["sport_id"], name: "index_open_games_on_sport_id"
    t.index ["status", "starts_at"], name: "index_open_games_on_status_and_starts_at"
    t.index ["user_id"], name: "index_open_games_on_user_id"
  end

  create_table "push_devices", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "token", null: false
    t.string "platform", null: false
    t.string "locale", default: "ru", null: false
    t.datetime "last_seen_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "secret_digest"
    t.index ["token"], name: "index_push_devices_on_token", unique: true
    t.index ["user_id"], name: "index_push_devices_on_user_id"
  end

  create_table "ratings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "last_rated_at"
    t.integer "matches_played", default: 0, null: false
    t.float "mu", default: 1500.0, null: false
    t.float "rd", default: 350.0, null: false
    t.integer "self_declared_level"
    t.bigint "sport_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.float "volatility", default: 0.06, null: false
    t.index ["sport_id"], name: "index_ratings_on_sport_id"
    t.index ["user_id", "sport_id"], name: "index_ratings_on_user_id_and_sport_id", unique: true
    t.index ["user_id"], name: "index_ratings_on_user_id"
  end

  create_table "recap_shares", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "league_season_id"
    t.string "token", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.integer "year", null: false
    t.index ["token"], name: "index_recap_shares_on_token", unique: true
    t.index ["user_id", "league_season_id"], name: "index_recap_shares_on_user_id_and_league_season_id", unique: true, where: "(league_season_id IS NOT NULL)"
    t.index ["user_id", "year"], name: "index_recap_shares_on_user_id_and_year", unique: true, where: "(league_season_id IS NULL)"
    t.index ["user_id"], name: "index_recap_shares_on_user_id"
  end

  create_table "reports", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "details"
    t.text "moderator_note"
    t.integer "reason", default: 0, null: false
    t.bigint "reported_id", null: false
    t.bigint "reporter_id", null: false
    t.datetime "reviewed_at"
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["reported_id", "status"], name: "index_reports_on_reported_id_and_status"
    t.index ["reported_id"], name: "index_reports_on_reported_id"
    t.index ["reporter_id", "reported_id"], name: "index_reports_on_one_open_per_pair", unique: true, where: "(status = 0)"
    t.index ["reporter_id"], name: "index_reports_on_reporter_id"
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", null: false
    t.binary "payload", null: false
    t.datetime "created_at", null: false
    t.bigint "channel_hash", null: false
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.binary "key", null: false
    t.binary "value", null: false
    t.datetime "created_at", null: false
    t.bigint "key_hash", null: false
    t.integer "byte_size", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_batch_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "batch_id", null: false
    t.datetime "created_at", null: false
    t.index ["batch_id"], name: "index_solid_queue_batch_executions_on_batch_id"
    t.index ["job_id"], name: "index_solid_queue_batch_executions_on_job_id", unique: true
  end

  create_table "solid_queue_batches", force: :cascade do |t|
    t.string "active_job_batch_id"
    t.string "description"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_failure"
    t.text "metadata"
    t.integer "total_jobs", default: 0, null: false
    t.integer "completed_jobs", default: 0, null: false
    t.integer "failed_jobs", default: 0, null: false
    t.datetime "enqueued_at"
    t.datetime "finished_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_batch_id"], name: "index_solid_queue_batches_on_active_job_batch_id", unique: true
    t.index ["finished_at"], name: "index_solid_queue_batches_on_finished_at"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "batch_id"
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["batch_id"], name: "index_solid_queue_jobs_on_batch_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "sports", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.jsonb "name_translations", default: {}, null: false
    t.string "slug", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_sports_on_slug", unique: true
  end

  create_table "telegram_logins", force: :cascade do |t|
    t.string "token", null: false
    t.string "poll_secret_digest", null: false
    t.string "status", default: "pending", null: false
    t.bigint "user_id"
    t.string "client_info"
    t.string "locale", default: "ru", null: false
    t.boolean "created_user", default: false, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "match_code", default: false, null: false
    t.index ["expires_at"], name: "index_telegram_logins_on_expires_at"
    t.index ["token"], name: "index_telegram_logins_on_token", unique: true
    t.index ["user_id"], name: "index_telegram_logins_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.boolean "admin", default: false, null: false
    t.text "bio"
    t.string "city"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "district"
    t.date "dob"
    t.string "email"
    t.string "first_name"
    t.integer "gender"
    t.string "invite_token", null: false
    t.string "last_name"
    t.string "locale", default: "ru", null: false
    t.datetime "onboarded_at"
    t.string "phone"
    t.datetime "phone_verified_at"
    t.datetime "sessions_revoked_at"
    t.boolean "show_city", default: true, null: false
    t.boolean "show_district", default: true, null: false
    t.boolean "show_full_name", default: true, null: false
    t.boolean "show_in_leaderboard", default: true, null: false
    t.boolean "show_phone_to_opponents", default: false, null: false
    t.datetime "suspended_at"
    t.text "suspension_reason"
    t.datetime "terms_accepted_at"
    t.string "terms_version"
    t.datetime "updated_at", null: false
    t.bigint "telegram_id"
    t.string "telegram_username"
    t.index ["email"], name: "index_users_on_email", unique: true, where: "(email IS NOT NULL)"
    t.index ["invite_token"], name: "index_users_on_invite_token", unique: true
    t.index ["phone"], name: "index_users_on_verified_phone", unique: true, where: "(phone_verified_at IS NOT NULL)"
    t.index ["show_in_leaderboard"], name: "index_users_on_show_in_leaderboard"
    t.index ["telegram_id"], name: "index_users_on_telegram_id", unique: true, where: "(telegram_id IS NOT NULL)"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "arena_games", "arenas"
  add_foreign_key "arena_games", "challenges"
  add_foreign_key "arena_games", "users", column: "player1_id"
  add_foreign_key "arena_games", "users", column: "player2_id"
  add_foreign_key "arena_games", "users", column: "winner_id"
  add_foreign_key "arena_players", "arenas"
  add_foreign_key "arena_players", "users"
  add_foreign_key "arenas", "courts"
  add_foreign_key "arenas", "sports"
  add_foreign_key "arenas", "users", column: "host_id"
  add_foreign_key "blocks", "users", column: "blocked_id"
  add_foreign_key "blocks", "users", column: "blocker_id"
  add_foreign_key "challenges", "courts"
  add_foreign_key "challenges", "ladders"
  add_foreign_key "challenges", "league_divisions"
  add_foreign_key "challenges", "open_games"
  add_foreign_key "challenges", "sports"
  add_foreign_key "challenges", "users", column: "cancelled_by_id"
  add_foreign_key "challenges", "users", column: "challenger_id"
  add_foreign_key "challenges", "users", column: "no_show_user_id"
  add_foreign_key "challenges", "users", column: "opponent_id"
  add_foreign_key "challenges", "users", column: "time_set_by_id"
  add_foreign_key "conversations", "users", column: "requester_id"
  add_foreign_key "conversations", "users", column: "user1_id"
  add_foreign_key "conversations", "users", column: "user2_id"
  add_foreign_key "court_follows", "courts"
  add_foreign_key "court_follows", "users"
  add_foreign_key "ladder_rungs", "ladders"
  add_foreign_key "ladder_rungs", "users"
  add_foreign_key "ladders", "sports"
  add_foreign_key "league_divisions", "league_seasons", column: "season_id"
  add_foreign_key "league_entries", "league_divisions", column: "division_id"
  add_foreign_key "league_entries", "league_seasons", column: "season_id"
  add_foreign_key "league_entries", "users"
  add_foreign_key "league_seasons", "sports"
  add_foreign_key "match_feedbacks", "matches"
  add_foreign_key "match_feedbacks", "users"
  add_foreign_key "match_shares", "matches"
  add_foreign_key "match_shares", "users"
  add_foreign_key "matches", "challenges"
  add_foreign_key "matches", "sports"
  add_foreign_key "matches", "users", column: "player1_id"
  add_foreign_key "matches", "users", column: "player2_id"
  add_foreign_key "matches", "users", column: "reporter_id"
  add_foreign_key "matches", "users", column: "winner_id"
  add_foreign_key "messages", "conversations"
  add_foreign_key "messages", "users", column: "sender_id"
  add_foreign_key "notifications", "users"
  add_foreign_key "open_games", "courts"
  add_foreign_key "open_games", "sports"
  add_foreign_key "open_games", "users"
  add_foreign_key "push_devices", "users"
  add_foreign_key "ratings", "sports"
  add_foreign_key "ratings", "users"
  add_foreign_key "recap_shares", "league_seasons"
  add_foreign_key "recap_shares", "users"
  add_foreign_key "reports", "users", column: "reported_id"
  add_foreign_key "reports", "users", column: "reporter_id"
  add_foreign_key "solid_queue_batch_executions", "solid_queue_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "telegram_logins", "users", on_delete: :cascade
end
