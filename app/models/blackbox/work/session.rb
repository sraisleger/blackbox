module Blackbox
	module Work
		class Session < ApplicationRecord


			# workspace/workgroup are runtime objects (POROs), not AR models —
			# their persisted counterparts live in the objs table
			belongs_to :workspace, class_name: 'Blackbox::Obj', optional: true
			belongs_to :workgroup, class_name: 'Blackbox::Obj', optional: true

			has_many :events, as: :record, dependent: :destroy
			has_many :transcripts, dependent: :destroy

			validates :interaction_type, presence: true
			validates :status, presence: true

			before_validation :set_default_status
			before_create { self.id ||= SecureRandom.uuid }
			after_create :record_session_started

			enum :status, {
			  pending: 'pending',
			  running: 'running',
			  paused: 'paused',
			  completed: 'completed',
			  failed: 'failed'
			}

			def start!
			  return false unless pending?

			  transaction do
			    update!(status: :running, started_at: Time.current)
			    record_event(Interactions::Event::Started)
			  end
			end

			def complete!
			  return false unless running?

			  transaction do
			    update!(status: :completed, ended_at: Time.current)
			    record_event(Interactions::Event::Completed)
			  end
			end

			def fail!(error = nil)
			  return if completed?

			  transaction do
			    update!(status: :failed, ended_at: Time.current)
			    record_event(Interactions::Event::Failed, details: { error: error })
			  end
			end

			def pause!
			  return false unless running?

			  transaction do
			    update!(status: :paused)
			    record_event(Interactions::Event::Paused)
			  end
			end

			def resume!
			  return false unless paused?

			  transaction do
			    update!(status: :running)
			    record_event(Interactions::Event::Resumed)
			  end
			end

			def record_message(from:, to:, message:)
			  event = record_event(
			    Interactions::Event::MessageSent,
			    actor: from,
			    data: {
			      message: message,
			      recipient: to.id
			    }
			  )

			  create_transcript_entry(
			    event,
			    message_type: 'agent_message',
			    content: message
			  )
			end

			def record_llm_interaction(agent:, prompt:, response:)
			  event = record_event(
			    Interactions::Event::MessageSent,
			    actor: agent,
			    data: {
			      prompt: prompt,
			      response: response
			    }
			  )

			  create_transcript_entry(
			    event,
			    message_type: 'llm_interaction',
			    content: {
			      prompt: prompt,
			      response: response
			    }
			  )
			end

			def replay_events
			  events.chronological.find_each do |event|
			    event.replay
			  end
			end

			def transcript_summary
			  {
			    session_id: id,
			    interaction_type: interaction_type,
			    duration: ended_at ? (ended_at - started_at) : nil,
			    status: status,
			    event_count: events.count,
			    message_count: transcripts.where(message_type: 'agent_message').count,
			    llm_interaction_count: transcripts.where(message_type: 'llm_interaction').count
			  }
			end

			private

			def set_default_status
			  self.status ||= :pending
			end

			def record_session_started
			  record_event(Interactions::Event::Started)
			end

			def record_event(event_type, actor: nil, data: nil, details: nil)
			  event_type.create!(
			    actor: actor,
			    record: self,
			    action: event_type.name.demodulize.underscore,
			    data: data,
			    details: details
			  )
			end

			def create_transcript_entry(event, message_type:, content:)
			  transcripts.create!(
			    event: event,
			    message_type: message_type,
			    content: content,
			    metadata: {
			      workspace_id: workspace_id,
			      workgroup_id: workgroup_id
			    }
			  )
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
