module Blackbox
	module Work
		module Interfaces
			class Chat < Interface


				def join_room(room_id = nil)
				  return false unless active?
				  room = room_id || @config[:default_room]
				  @chat_room = ChatRoom.new(
				    login: @agent.id,
				    room: room,
				    workspace: @workspace
				  )
				  publish_event(:chat_joined, { room: room })
				  true
				end

				def leave_room
				  return false unless @chat_room
				  @chat_room.leave
				  publish_event(:chat_left, { room: @chat_room.room })
				  @chat_room = nil
				  true
				end

				def send_chat(message, to: nil)
				  return false unless @chat_room&.active?
				  @chat_room.broadcast(message, to: to)
				  publish_event(:chat_sent, { message: message, to: to })
				  true
				end

				protected

				def setup
				  @chat_room = nil
				  join_room if @config[:auto_join]
				end

				def cleanup
				  leave_room if @chat_room
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
