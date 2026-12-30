module WorkerTools
  module Counters
    extend ActiveSupport::Concern

    # Counts are supplied explicitly so callers choose when to check and
    # which rejected records count towards the limit.
    def validate_error_rate!(errors:, total:, maximum:)
      unless total.is_a?(Integer) && errors.is_a?(Integer) && errors.between?(0, total)
        raise ArgumentError, 'Expected integer counts with 0 <= errors <= total'
      end
      unless maximum.is_a?(Numeric) && maximum.real? && maximum.between?(0, 1)
        raise ArgumentError, 'Expected a maximum error rate between 0 and 1'
      end

      rate = total.zero? ? 0.0 : errors.fdiv(total)
      return rate if rate <= maximum

      raise Errors::ErrorRateExceeded,
            format('%d of %d records failed, exceeding the maximum error rate of %g%%', errors, total, maximum * 100)
    end

    included do
      def self.counters(*args)
        @counters ||= args.flatten
        add_counter_methods
      end

      def self.read_counters
        @counters || []
      end

      def self.add_counter_methods
        @counters.each do |name|
          # ex `inserts`
          define_method(name) { model.meta[name] }

          # ex `inserts=`
          define_method("#{name}=") { |value| model.meta[name] = value }

          # ex `increment_inserts`
          define_method("increment_#{name}") { |inc = 1| model.meta[name] += inc }
        end
      end

      def with_wrapper_counters(&block)
        reset_counters
        block.call
      end

      def reset_counters
        self.class.read_counters.each do |name|
          model.meta[name] = 0
        end
      end
    end
  end
end
