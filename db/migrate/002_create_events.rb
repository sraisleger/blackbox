# frozen_string_literal: true

class CreateEvents < ActiveRecord::Migration[7.2]
  def change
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

      t.index ["actor_id"]
      t.index ["type"]
    end

  end
end
