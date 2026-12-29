module Blackbox
	module Work
		module Interfaces
			class Primer < Interface


				def inject_context(context)
				  return false unless active?
				  @agent.inject_context(context)
				  publish_event(:context_injected, { context: context })
				  true
				end

				def request_help(topic)
				  return false unless active?
				  context = @primer.get_help(topic, agent: @agent)
				  inject_context(context) if @config[:auto_inject]
				  publish_event(:help_requested, { topic: topic })
				  context
				end

				def add_training(topic, content)
				  return false unless active?
				  @primer.add_training(topic, content)
				  publish_event(:training_added, { topic: topic })
				  true
				end

				protected

				def setup
				  @primer = @workspace.primer_service
				  setup_auto_training if @config[:auto_train]
				end

				private

				def setup_auto_training
				  @workspace.router.register_handler(:task_assigned) do |event|
				    if event.agent == @agent
				      task = event.payload[:task]
				      context = @primer.get_context_for_task(task)
				      inject_context(context) if context
				    end
				  end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
