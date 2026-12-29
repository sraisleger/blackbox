# frozen_string_literal: true

class CreateTaggings < ActiveRecord::Migration[7.2]
  def change
    create_table "taggings", force: :cascade do |t|
      t.string "context", limit: 128
      t.datetime "created_at", precision: nil
      t.integer "tag_id"
      t.integer "taggable_id"
      t.string "taggable_type"
      t.integer "tagger_id"
      t.string "tagger_type"

      t.index ["context"]
      t.index ["tag_id", "taggable_id", "taggable_type", "context", "tagger_id", "tagger_type"], unique: true
      t.index ["tag_id"]
      t.index ["taggable_id", "taggable_type", "context"]
      t.index ["taggable_id", "taggable_type", "tagger_id", "context"]
      t.index ["taggable_id"]
      t.index ["taggable_type", "taggable_id"]
      t.index ["taggable_type"]
      t.index ["tagger_id", "tagger_type"]
      t.index ["tagger_id"]
      t.index ["tagger_type", "tagger_id"]
    end
    add_foreign_key "taggings", "tags"
  end
end
