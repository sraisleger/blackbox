module Blackbox
	module Work
		module Interfaces
			class Adapter


				attr_reader :interface, :adapted_interface

				def initialize(interface, options = {})
					@interface = interface
					@options = options
					@adapted_interface = nil
					@method_mappings = {}

					setup_adapter
				end

				def setup_adapter
					interface_type = detect_interface_type

					case interface_type
					when :messaging
						adapt_messaging_interface
					when :chat
						adapt_chat_interface
					when :memory
						adapt_memory_interface
					when :task_pool
						adapt_task_pool_interface
					when :fs
						adapt_fs_interface
					when :resource
						adapt_resource_interface
					else
						adapt_generic_interface
					end
				end

				def method_missing(method, *args, &block)
					if @method_mappings.key?(method)
						mapped_method = @method_mappings[method]

						if mapped_method.is_a?(Symbol)
							@interface.send(mapped_method, *args, &block)
						elsif mapped_method.is_a?(Proc)
							instance_exec(*args, &mapped_method)
						else
							super
						end
					elsif @interface.respond_to?(method)
						@interface.send(method, *args, &block)
					else
						super
					end
				end

				def respond_to_missing?(method, include_private = false)
					@method_mappings.key?(method) || @interface.respond_to?(method, include_private) || super
				end

				private

				def detect_interface_type
					if @interface.class.name.include?('::')
						class_path = @interface.class.name.split('::')
						interface_name = class_path.last.underscore.to_sym

						return interface_name
					end

					# Try to detect by methods
					if @interface.respond_to?(:send_message) && @interface.respond_to?(:receive_message)
						return :messaging
					elsif @interface.respond_to?(:send_chat) || @interface.respond_to?(:chat_history)
						return :chat
					elsif @interface.respond_to?(:remember) || @interface.respond_to?(:recall)
						return :memory
					elsif @interface.respond_to?(:fetch_task) || @interface.respond_to?(:submit_task_result)
						return :task_pool
					elsif @interface.respond_to?(:read_file) || @interface.respond_to?(:write_file)
						return :fs
					elsif @interface.respond_to?(:request_resource) || @interface.respond_to?(:get_quota)
						return :resource
					end

					:generic
				end

				def adapt_messaging_interface
					@method_mappings = {
						send: :send_message,
						receive: :receive_message,
						messages: :get_messages
					}
				end

				def adapt_chat_interface
					@method_mappings = {
						send_message: lambda { |to, content, metadata={}|
							@interface.send_chat(to, content, metadata)
						},
						receive_message: lambda { |from, content, metadata={}|
							@interface.receive_chat(from, content, metadata)
						},
						get_messages: lambda { |opts={}|
							@interface.chat_history(opts)
						}
					}
				end

				def adapt_memory_interface
					@method_mappings = {
						remember: :create_memory,
						recall: :retrieve_memory,
						forget: :delete_memory,
						memories: :list_memories
					}
				end

				def adapt_task_pool_interface
					@method_mappings = {
						get_task: :fetch_task,
						submit_result: :submit_task_result,
						list_tasks: :get_available_tasks,
						create_task: :add_task
					}
				end

				def adapt_fs_interface
					@method_mappings = {
						read: :read_file,
						write: :write_file,
						list: :list_directory,
						exists?: :file_exists?
					}
				end

				def adapt_resource_interface
					@method_mappings = {
						request: :request_resource,
						quota: :get_quota,
						usage: :get_usage
					}
				end

				def adapt_generic_interface
					# No specific mappings, just pass through
					@method_mappings = {}
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
