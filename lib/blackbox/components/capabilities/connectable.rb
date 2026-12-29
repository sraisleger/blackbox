module Blackbox
  module Components
    module Capabilities
      module Connectable
	# agent gets :in, :out, :thru channels and will automatically dump everything else to :back channel messages 
	attr_reader :plugs 


	def unplugged? 
		plugs.empty? 
	end 

	def wired? 
		!unplugged?
	end

	def plug_in(service)
		plugs << service
	end 

	def pass_thru(obj, *arr, **params)
		thru(obj, *arr, **params)
	end 

	def thru 
		plug[:thru]
	end 

	def inbound 
		plug[:in]
	end 

	def outbound 
		plug[:out]
	end  

	def method_missing(name, *args, **params, &block)
		return_to_sender(*args) if name == :back
		puts "#{name} : got missed in connectable"
		super(name, *args, **params, &block)
	end  
      end
    end
  end
end