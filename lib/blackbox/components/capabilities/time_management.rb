module Blackbox
	module Components
		module Capabilities
			module TimeManagement
				
				#aware of current date/time, ability to manage a schedule, estimate time, and calculate duration
				def current_date 
				  Date.today 
				end 

				def current_time 
				  Time.now 
				end 

				def current_datetime
				  DateTime.now
				end 

				def rsvp(*objs, start_time:, end_time:, **params)
				  RSVP.new(obj, start_time, end_time, **opts) # RSVP WILL MANAGE THE SCHEDULES OF ALL AGENTS AND RESERVE RESOURCES
				end 

				def check_schedule(dt = Date.today, start_time: Time.now, end_time: Time.end_of_day, **params)
				  scheduled_events = schedule.for(agent).on(dt).from(start_time..end_time)
				end

				def schedule(event, start_time, end_time, **params)
				  # check schedule for the start_time..end_time, if no event overlaps, create the new scheduled event 
				end 

				def cancel_event(event, **params)
				  # check schedule to make sure the event was scheduled in the first place. if it was, remove it from the agents schedule. (may require supervisor approval)
				end 

				def duration(start_time, end_time = nil, **params)
				  end_time = DateTime.now if end_time.nil? # duration so far if the end_time is still unknown.  
				  calculate_duration(start_time, end_time, **params)
				end        

				def calculate_duration(start_time = nil, end_time = nil, **params)
				    return 0 unless start_time
				    (end_time || Time.now) - @start_time
				  end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
