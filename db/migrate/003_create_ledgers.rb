# frozen_string_literal: true

class CreateLedgers < ActiveRecord::Migration[7.2]
  def change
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

      t.index ["actor_id"]
      t.index ["item_id"]
      t.index ["type"]
    end

  end
end
