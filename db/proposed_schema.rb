proposed_schema.md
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

ActiveRecord::Schema[8.2].define(version: 2026_03_01_152747) do

  create_table "conxs", id: :string, force: :cascade do |t|
    t.string "type"
    t.string "name"
    t.string "description"
    t.string "src_id"
    t.string "dst_id"
    t.string "parent_id"
    t.integer "seq"
    t.string "status"
    t.json "data"
    t.json "settings"
    t.datetime "updated_at"
    t.datetime "created_at"
    t.datetime "deleted_at"

    t.index ["dst_id"], name: "index_conxs_on_dst_id"
    t.index ["parent_id"], name: "index_conxs_on_parent_id"
    t.index ["src_id"], name: "index_conxs_on_src_id"
    t.index ["type"], name: "index_conxs_on_type"
  end

  create_table "events", id: :string, force: :cascade do |t|
    t.string "type"
    t.string "actor_id"
    t.string "action"
    t.text "description"
    t.string "status"
    t.text "content"
    t.json "data"
    t.json "settings"    
    t.datetime "occurred_at"
    t.datetime "updated_at"
    t.datetime "created_at"
    t.datetime "deleted_at"

    t.index ["actor_id"], name: "index_events_on_actor_id"
    t.index ["type"], name: "index_events_on_type"
  end

  create_table "ledgers", id: :string, force: :cascade do |t|
    t.string "type"
    t.string "description"
    t.string "uom"
    t.integer "qty"
    t.decimal "amount", precision: 10, scale: 2
    t.string "status"
    t.string "actor_id"
    t.string "item_id"
    t.json "data"
    t.json "settings"
    t.text "summary"
    t.datetime "updated_at"
    t.datetime "created_at"
    t.datetime "deleted_at"

    t.index ["actor_id"], name: "index_ledgers_on_actor_id"
    t.index ["item_id"], name: "index_ledgers_on_item_id"
    t.index ["type"], name: "index_ledgers_on_type"
  end

  create_table "locs", id: :string, force: :cascade do |t|
    t.string "type"
    t.string "name"
    t.string "description"
    t.string "status"
    t.string "address"
    t.string "uri"
    t.string "parent_id"
    t.decimal "lat", precision: 10, scale: 6
    t.decimal "lng", precision: 10, scale: 6
    t.text "content"
    t.json "data"
    t.json "settings"
    t.datetime "updated_at"
    t.datetime "created_at"
    t.datetime "deleted_at"

    t.index ["parent_id"], name: "index_locs_on_parent_id"
    t.index ["type"], name: "index_locs_on_type"
    t.index ["uri"], name: "index_locs_on_uri"
  end

  create_table "msgs", id: :string, force: :cascade do |t|
    t.string "type"
    t.string "status"
    t.json "data"
    t.json "settings"
    t.text "body"
    t.text "summary"
    t.string "conx_id"
    t.string "topic"
    t.datetime "sent_at"
    t.datetime "opened_at"
    t.datetime "deleted_at"
    t.datetime "created_at"
    t.datetime "updated_at"

    t.index ["conx_id"], name: "index_msgs_on_conx_id"
    t.index ["type"], name: "index_msgs_on_type"
  end

  create_table "objs", id: :string, force: :cascade do |t|
    t.string "type"
    t.string "name"
    t.string "description"
    t.string "status"
    t.string "frmt"
    t.integer "seq"
    t.string "parent_id"
    t.string "owner_id"
    t.string "group_id"
    t.string "loc_id"
    t.string "alt_id"
    t.json "data"
    t.json "settings"
    t.text "content"
    t.text "summary"
    t.datetime "updated_at"
    t.datetime "created_at"
    t.datetime "deleted_at"

    t.index ["group_id"], name: "index_objs_on_group_id"
    t.index ["owner_id"], name: "index_objs_on_owner_id"
    t.index ["parent_id"], name: "index_objs_on_parent_id"
    t.index ["type"], name: "index_objs_on_type"
  end
  
  #BELOW THIS LINE IS OPTIONAL IF WE WANT TO TRACK LLM CALLS AND ACTSASTAGGABLEON FOR TAGGING?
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
    t.index ["inferable_type", "inferable_id"], name: "index_inferences_on_inferable"
    t.index ["inferable_type", "inferable_id"], name: "index_inferences_on_inferable_type_and_inferable_id"
    t.index ["model"], name: "index_inferences_on_model"
    t.index ["prediction_id"], name: "index_inferences_on_prediction_id"
    t.index ["provider"], name: "index_inferences_on_provider"
    t.index ["status"], name: "index_inferences_on_status"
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
