# frozen_string_literal: true

class CreateInferences < ActiveRecord::Migration[7.2]
  def change
    create_table "inferences", force: :cascade do |t|
      t.decimal "cost", precision: 10, scale: 6, default: "0.0"
      t.datetime "created_at", null: false
      t.text "error_message"
      t.integer "inferable_id", null: false
      t.string "inferable_type", null: false
      t.integer "input_tokens", default: 0
      t.integer "latency_ms"
      t.string "model"
      t.integer "output_tokens", default: 0
      t.string "prediction_id"
      t.string "provider"
      t.json "request_data", default: {}
      t.json "response_data", default: {}
      t.string "status"
      t.integer "total_tokens", default: 0
      t.datetime "updated_at", null: false

      t.index ["created_at"]
      t.index ["inferable_type", "inferable_id"]
      t.index ["model"]
      t.index ["prediction_id"]
      t.index ["provider"]
      t.index ["status"]
    end

  end
end
