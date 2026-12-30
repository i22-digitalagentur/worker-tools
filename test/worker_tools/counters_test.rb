require 'test_helper'

describe WorkerTools::Counters do
  class Counter
    include WorkerTools::Basics
    include WorkerTools::Counters

    wrappers :basics, :counters
    counters :foo, :bar

    def model_class
      Import
    end

    def model_kind
      'foo'
    end

    def run; end
  end

  describe '#counters' do
    before :each do
      import = create_import
      @importer = Counter.new
      @importer.perform(import)
    end

    it 'returns an array of counters' do
      expect(@importer.class.read_counters).must_equal %i[foo bar]
    end

    it 'creates for each counter a getter method' do
      @importer.class.read_counters.each do |counter|
        expect(@importer.respond_to?(counter)).must_equal true
      end
    end

    it 'creates for each counter a setter method' do
      @importer.class.read_counters.each do |counter|
        expect(@importer.respond_to?("#{counter}=")).must_equal true
      end
    end

    it 'creates for each counter an incrementer method' do
      @importer.class.read_counters.each do |counter|
        expect(@importer.respond_to?("increment_#{counter}")).must_equal true
      end
    end

    describe '#counters_increment' do
      it 'increments the counter by 1 by default' do
        @importer.class.read_counters.each do |counter|
          @importer.send("#{counter}=", 0)
          @importer.send("increment_#{counter}")
          expect(@importer.send(counter)).must_equal 1
        end
      end

      it 'increments the counter by the given amount' do
        @importer.class.read_counters.each do |counter|
          @importer.send("#{counter}=", 0)
          @importer.send("increment_#{counter}", 2)
          expect(@importer.send(counter)).must_equal 2
        end
      end
    end

    describe '#counter=' do
      it 'overwrites the current counter value' do
        @importer.class.read_counters.each do |counter|
          @importer.send("#{counter}=", 5)
          expect(@importer.send(counter)).must_equal 5

          @importer.send("#{counter}=", 2)
          expect(@importer.send(counter)).must_equal 2
        end
      end
    end

    describe '#counter' do
      it 'returns value of counter' do
        @importer.class.read_counters.each do |counter|
          @importer.send("#{counter}=", 2)
          expect(@importer.send(counter)).must_equal 2
        end
      end
    end
  end

  describe '#with_wrapper_counters' do
    before :each do
      @import = create_import
      @importer = Counter.new
    end

    it 'should call reset_counters function' do
      @importer.expects(:reset_counters).returns(true)
      @importer.perform(@import)
    end
  end

  describe 'reset_counters' do
    before :each do
      import = create_import
      @importer = Counter.new
      @importer.perform(import)
    end

    it 'resets the counters' do
      @importer.class.read_counters.each do |counter|
        @importer.send("#{counter}=", 1)
        expect(@importer.send(counter)).must_equal 1
      end

      @importer.reset_counters

      @importer.class.read_counters.each do |counter|
        expect(@importer.send(counter)).must_equal 0
      end
    end
  end

  describe '#validate_error_rate!' do
    it 'returns the fraction of rejected records, accepting the limit itself and an empty input' do
      importer = Counter.new
      assert_equal 0.0, importer.validate_error_rate!(errors: 0, total: 0, maximum: 0)
      assert_equal 0.2, importer.validate_error_rate!(errors: 2, total: 10, maximum: 0.2)
    end

    it 'aborts a run above the limit and retains the final counts' do
      import = create_import
      importer = Counter.new
      def importer.run
        increment_foo(10)
        increment_bar(3)
        validate_error_rate!(errors: bar, total: foo, maximum: 0.2)
        increment_foo
      end

      importer.perform(import)
      assert_equal 'failed', import.reload.state
      assert_equal({ 'foo' => 10, 'bar' => 3 }, import.meta)
    end

    it 'lets the recorder persist the reason for the failure' do
      importer = Class.new(Counter) do
        include WorkerTools::Recorder
        wrappers :basics, :recorder

        def run
          validate_error_rate!(errors: 2, total: 3, maximum: 0.5)
        end
      end.new
      importer.stubs(:logger).returns(Logger.new(nil))
      import = create_import

      importer.perform(import)
      assert_equal 'failed', import.reload.state
      assert_equal 'error', import.notes.first['level']
      assert_includes import.notes.first['message'], '2 of 3 records failed'
    end

    it 'explains which threshold was exceeded' do
      error = assert_raises(WorkerTools::Errors::ErrorRateExceeded) do
        Counter.new.validate_error_rate!(errors: 2, total: 3, maximum: 0.5)
      end
      assert_includes error.message, '2 of 3'
      assert_includes error.message, '50%'
    end

    it 'rejects impossible counts and out-of-range limits' do
      [[-1, 1, 0], [1, 0, 1], [1.2, 2, 1], [0, -1, 0], [0, 1, -1], [0, 1, 2]].each do |errors, total, maximum|
        assert_raises(ArgumentError) { Counter.new.validate_error_rate!(errors: errors, total: total, maximum: maximum) }
      end
    end
  end
end
