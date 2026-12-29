# frozen_string_literal: true

class CreateObjs < ActiveRecord::Migration[7.2]
  def change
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

      t.index ["group_id"]
      t.index ["owner_id"]
      t.index ["parent_id"]
      t.index ["type"]
    end

  end
end
