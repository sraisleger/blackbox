# frozen_string_literal: true

class CreateBlackboxWorkTables < ActiveRecord::Migration[8.0]
  def change
    create_table "blackbox_sessions", id: :string, force: :cascade do |t|
      t.string "workspace_id"
      t.string "workgroup_id"
      t.string "interaction_type"
      t.string "status"
      t.datetime "started_at"
      t.datetime "ended_at"
      t.json "data"
      t.datetime "created_at", null: false
      t.datetime "updated_at", null: false

      t.index ["workspace_id"]
      t.index ["workgroup_id"]
      t.index ["status"]
    end

    create_table "blackbox_transcripts", id: :string, force: :cascade do |t|
      t.string "session_id", null: false
      t.string "event_id"
      t.string "message_type"
      t.json "content"
      t.json "metadata"
      t.datetime "created_at", null: false
      t.datetime "updated_at", null: false

      t.index ["session_id"]
      t.index ["event_id"]
      t.index ["message_type"]
    end
  end
end
