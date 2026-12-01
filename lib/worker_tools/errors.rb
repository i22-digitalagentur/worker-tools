module WorkerTools
  class Error < StandardError
  end

  module Errors
    class Silent < Error
    end

    class WrongNumberOfColumns < Silent
    end

    class DuplicatedColumns < Silent
    end

    class MissingColumns < Silent
    end

    class EmptyFile < Silent
      def initialize(msg = 'The file is empty')
        super
      end
    end
  end
end
