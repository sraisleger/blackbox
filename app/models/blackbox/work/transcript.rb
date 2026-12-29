module Blackbox
	module Work
		class Transcript < ApplicationRecord


			belongs_to :session
			belongs_to :event

			before_create { self.id ||= SecureRandom.uuid }

			validates :message_type, presence: true
			validates :content, presence: true

			scope :chronological, -> { joins(:event).order('events.occurred_at ASC') }
			scope :agent_messages, -> { where(message_type: 'agent_message') }
			scope :llm_interactions, -> { where(message_type: 'llm_interaction') }

			def self.generate_summary(session_id)
			  transcript = where(session_id: session_id).chronological

			  {
			    messages: summarize_messages(transcript.agent_messages),
			    llm_interactions: summarize_llm_interactions(transcript.llm_interactions),
			    timeline: generate_timeline(transcript)
			  }
			end

			def self.export_conversation(session_id)
			  messages = where(session_id: session_id)
			    .agent_messages
			    .chronological
			    .map do |entry|
			      {
			        from: entry.event.actor.role,
			        message: entry.content,
			        timestamp: entry.event.occurred_at
			      }
			    end
			  format_conversation(messages)
			end

			def self.export_llm_interactions(session_id)
			  where(session_id: session_id)
			    .llm_interactions
			    .chronological
			    .map do |entry|
			      {
			        agent: entry.event.actor.role,
			        prompt: entry.content['prompt'],
			        response: entry.content['response'],
			        timestamp: entry.event.occurred_at
			      }
			    end
			end

			private

			def self.summarize_messages(messages)
			  messages.group_by { |m| m.event.actor_id }.transform_values do |actor_messages|
			    {
			      role: actor_messages.first.event.actor.role,
			      message_count: actor_messages.size,
			      first_message_at: actor_messages.first.event.occurred_at,
			      last_message_at: actor_messages.last.event.occurred_at
			    }
			  end
			end

			def self.summarize_llm_interactions(interactions)
			  return {} if interactions.empty?

			  {
			    total_interactions: interactions.size,
			    total_tokens: calculate_total_tokens(interactions),
			    interactions_by_agent: interactions.group_by { |i| i.event.actor_id }.transform_values(&:count)
			  }
			end

			def self.generate_timeline(transcript)
			  transcript.map do |entry|
			    {
			      timestamp: entry.event.occurred_at,
			      type: entry.message_type,
			      actor: entry.event.actor.role,
			      summary: summarize_entry(entry)
			    }
			  end
			end

			def self.format_conversation(messages)
			  messages.map do |msg|
			    "[#{msg[:timestamp].strftime('%H:%M:%S')}] #{msg[:from]}: #{msg[:message]}"
			  end.join("\n")
			end

			def self.calculate_total_tokens(interactions)
			  interactions.sum do |interaction|
			    # This is a simple estimation - adjust based on your token calculation logic
			    prompt_tokens = interaction.content['prompt'].to_s.split.size
			    response_tokens = interaction.content['response'].to_s.split.size
			    prompt_tokens + response_tokens
			  end
			end

			def self.summarize_entry(entry)
			  case entry.message_type
			  when 'agent_message'
			    entry.content.truncate(100)
			  when 'llm_interaction'
			    "Prompt: #{entry.content['prompt'].to_s.truncate(50)}"
			  else
			    "Unknown entry type"
			  end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
