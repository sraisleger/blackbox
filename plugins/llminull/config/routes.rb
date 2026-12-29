# frozen_string_literal: true

# LLMINULL plugin routes — loaded by Blackbox engine from plugin config/routes.rb

get "/api/plugins/llminull/rooms/:room_id", to: "llminull#room"
get "/api/plugins/llminull/hallway", to: "llminull#hallway"
post "/api/plugins/llminull/hooks/:hook_id", to: "llminull#inspect_hook"
post "/api/plugins/llminull/input", to: "llminull#player_input"
