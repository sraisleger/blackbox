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

ActiveRecord::Schema[8.1].define(version: 11) do
  create_table "conxs", id: :string, force: :cascade do |t|
    t.datetime "created_at"
    t.json "data"
    t.datetime "deleted_at"
    t.string "description"
    t.string "dst_id"
    t.string "name"
    t.string "parent_id"
    t.integer "seq"
    t.json "settings"
    t.string "src_id"
    t.string "status"
    t.string "type"
    t.datetime "updated_at"
    t.index ["dst_id"], name: "index_conxs_on_dst_id"
    t.index ["parent_id"], name: "index_conxs_on_parent_id"
    t.index ["src_id"], name: "index_conxs_on_src_id"
    t.index ["type"], name: "index_conxs_on_type"
  end

  create_table "wired_events", force: :cascade do |t|
    t.string "aggregate_id", null: false
    t.string "aggregate_type", null: false
    t.string "clock_source"
    t.datetime "created_at", null: false
    t.string "event_type", null: false
    t.text "payload", null: false
    t.integer "sequence", default: 1, null: false
    t.datetime "updated_at", null: false
    t.index ["aggregate_id", "sequence"], name: "index_wired_events_on_aggregate_id_and_sequence", unique: true
    t.index ["clock_source"], name: "index_wired_events_on_clock_source"
    t.index ["event_type"], name: "index_wired_events_on_event_type"
  end

  create_table "events", id: :string, force: :cascade do |t|
    t.string "action"
    t.string "actor_id"
    t.text "content"
    t.datetime "created_at"
    t.json "data"
    t.datetime "deleted_at"
    t.text "description"
    t.datetime "occurred_at"
    t.json "payload"
    t.string "record_id"
    t.string "record_type"
    t.json "settings"
    t.string "status"
    t.string "type"
    t.datetime "updated_at"
    t.index ["action"], name: "index_events_on_action"
    t.index ["actor_id"], name: "index_events_on_actor_id"
    t.index ["record_type", "record_id"], name: "index_events_on_record"
    t.index ["type"], name: "index_events_on_type"
  end

  create_table "inferences", force: :cascade do |t|
    t.decimal "cost", precision: 10, scale: 6, default: "0.0"
    t.datetime "created_at", null: false
    t.text "error_message"
    t.integer "inferable_id", null: false
    t.string "inferable_type", null: false
    t.integer "input_tokens", default: 0
    t.integer "latency_ms"
    t.string "model"
    t.integer "output_tokens", default: 0
    t.string "prediction_id"
    t.string "provider"
    t.json "request_data", default: {}
    t.json "response_data", default: {}
    t.string "status"
    t.integer "total_tokens", default: 0
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_inferences_on_created_at"
    t.index ["inferable_type", "inferable_id"], name: "index_inferences_on_inferable_type_and_inferable_id"
    t.index ["model"], name: "index_inferences_on_model"
    t.index ["prediction_id"], name: "index_inferences_on_prediction_id"
    t.index ["provider"], name: "index_inferences_on_provider"
    t.index ["status"], name: "index_inferences_on_status"
  end

  create_table "ledgers", id: :string, force: :cascade do |t|
    t.string "actor_id"
    t.decimal "amount", precision: 10, scale: 2
    t.datetime "created_at"
    t.json "data"
    t.datetime "deleted_at"
    t.string "description"
    t.string "item_id"
    t.integer "qty"
    t.json "settings"
    t.string "status"
    t.text "summary"
    t.string "type"
    t.string "uom"
    t.datetime "updated_at"
    t.index ["actor_id"], name: "index_ledgers_on_actor_id"
    t.index ["item_id"], name: "index_ledgers_on_item_id"
    t.index ["type"], name: "index_ledgers_on_type"
  end

  create_table "locs", id: :string, force: :cascade do |t|
    t.string "address"
    t.text "content"
    t.datetime "created_at"
    t.json "data"
    t.datetime "deleted_at"
    t.string "description"
    t.decimal "lat", precision: 10, scale: 6
    t.decimal "lng", precision: 10, scale: 6
    t.string "name"
    t.string "parent_id"
    t.json "settings"
    t.string "status"
    t.string "type"
    t.datetime "updated_at"
    t.string "uri"
    t.index ["parent_id"], name: "index_locs_on_parent_id"
    t.index ["type"], name: "index_locs_on_type"
    t.index ["uri"], name: "index_locs_on_uri"
  end

  create_table "msgs", id: :string, force: :cascade do |t|
    t.text "body"
    t.string "conx_id"
    t.datetime "created_at"
    t.json "data"
    t.datetime "deleted_at"
    t.datetime "opened_at"
    t.datetime "sent_at"
    t.json "settings"
    t.string "status"
    t.text "summary"
    t.string "topic"
    t.string "type"
    t.datetime "updated_at"
    t.index ["conx_id"], name: "index_msgs_on_conx_id"
    t.index ["type"], name: "index_msgs_on_type"
  end

  create_table "objs", id: :string, force: :cascade do |t|
    t.string "alt_id"
    t.text "content"
    t.datetime "created_at"
    t.json "data"
    t.datetime "deleted_at"
    t.string "description"
    t.string "frmt"
    t.string "group_id"
    t.string "loc_id"
    t.string "name"
    t.string "owner_id"
    t.string "parent_id"
    t.integer "seq"
    t.json "settings"
    t.string "status"
    t.text "summary"
    t.string "type"
    t.datetime "updated_at"
    t.index ["group_id"], name: "index_objs_on_group_id"
    t.index ["owner_id"], name: "index_objs_on_owner_id"
    t.index ["parent_id"], name: "index_objs_on_parent_id"
    t.index ["type"], name: "index_objs_on_type"
  end

  create_table "plugins", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.boolean "enabled", default: true, null: false
    t.string "identifier", null: false
    t.json "metadata", default: {}
    t.datetime "updated_at", null: false
    t.index ["identifier"], name: "index_plugins_on_identifier", unique: true
  end

  create_table "taggings", force: :cascade do |t|
    t.string "context", limit: 128
    t.datetime "created_at", precision: nil
    t.integer "tag_id"
    t.integer "taggable_id"
    t.string "taggable_type"
    t.integer "tagger_id"
    t.string "tagger_type"
    t.index ["context"], name: "index_taggings_on_context"
    t.index ["tag_id", "taggable_id", "taggable_type", "context", "tagger_id", "tagger_type"], name: "idx_on_tag_id_taggable_id_taggable_type_context_tag_4e7dd1aeb2", unique: true
    t.index ["tag_id"], name: "index_taggings_on_tag_id"
    t.index ["taggable_id", "taggable_type", "context"], name: "index_taggings_on_taggable_id_and_taggable_type_and_context"
    t.index ["taggable_id", "taggable_type", "tagger_id", "context"], name: "idx_on_taggable_id_taggable_type_tagger_id_context_72eb419f98"
    t.index ["taggable_id"], name: "index_taggings_on_taggable_id"
    t.index ["taggable_type", "taggable_id"], name: "index_taggings_on_taggable_type_and_taggable_id"
    t.index ["taggable_type"], name: "index_taggings_on_taggable_type"
    t.index ["tagger_id", "tagger_type"], name: "index_taggings_on_tagger_id_and_tagger_type"
    t.index ["tagger_id"], name: "index_taggings_on_tagger_id"
    t.index ["tagger_type", "tagger_id"], name: "index_taggings_on_tagger_type_and_tagger_id"
  end

  create_table "tags", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name"
    t.integer "taggings_count", default: 0
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  add_foreign_key "taggings", "tags"
end
