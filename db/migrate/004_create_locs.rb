# frozen_string_literal: true

class CreateLocs < ActiveRecord::Migration[7.2]
  def change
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

      t.index ["parent_id"]
      t.index ["type"]
      t.index ["uri"]
    end

  end
end
