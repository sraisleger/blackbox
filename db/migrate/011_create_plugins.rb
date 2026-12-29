# frozen_string_literal: true

class CreatePlugins < ActiveRecord::Migration[7.2]
  def change
    create_table :plugins do |t|
      t.string :identifier, null: false
      t.boolean :enabled, default: true, null: false
      t.json :metadata, default: {}

      t.timestamps
    end

    add_index :plugins, :identifier, unique: true
  end
end
