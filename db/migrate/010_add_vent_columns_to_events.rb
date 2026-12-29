# frozen_string_literal: true

class AddVentColumnsToEvents < ActiveRecord::Migration[7.2]
  def change
    add_column :events, :payload, :json
    add_column :events, :record_type, :string
    add_column :events, :record_id, :string

    add_index :events, [:record_type, :record_id], name: "index_events_on_record"
    add_index :events, :action
  end
end
