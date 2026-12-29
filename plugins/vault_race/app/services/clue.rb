module Blackbox
  module VaultRace
    Clue = Struct.new(:id, :text, :source_object_id, :room_id, keyword_init: true)
  end
end
