module WorkerTools
  module Utils
    class SerializedArrayType < ActiveRecord::Type::Json
      def initialize(type: nil) # rubocop:disable Lint/MissingSuper
        @type = type
      end

      def deserialize(value)
        super&.map { |d| @type.deserialize(d) }
      end

      def serialize(value)
        raise 'not an array' unless value.is_a?(Array)

        super
      end
    end
  end
end
