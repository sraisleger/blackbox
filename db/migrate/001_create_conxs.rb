# frozen_string_literal: true

class CreateConxs < ActiveRecord::Migration[7.2]
  def change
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

      t.index ["dst_id"]
      t.index ["parent_id"]
      t.index ["src_id"]
      t.index ["type"]
    end

  end
end
