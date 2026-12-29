# frozen_string_literal: true

class CreateTags < ActiveRecord::Migration[7.2]
  def change
    create_table "tags", force: :cascade do |t|
      t.datetime "created_at", null: false
      t.string "name"
      t.integer "taggings_count", default: 0
      t.datetime "updated_at", null: false

      t.index ["name"], unique: true
    end

  end
end
