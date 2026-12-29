# frozen_string_literal: true

class CreateMsgs < ActiveRecord::Migration[7.2]
  def change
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

      t.index ["conx_id"]
      t.index ["type"]
    end

  end
end
