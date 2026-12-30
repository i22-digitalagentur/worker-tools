require 'test_helper'

describe WorkerTools::XlsxInput do
  class FooXlsxInputWithoutColumns
    include WorkerTools::XlsxInput
  end

  class FooXlsxInputWithoutHeaders
    include WorkerTools::XlsxInput

    def xlsx_input_columns
      %w[col_1 col_2 col_3]
    end

    def xlsx_input_headers_present
      false
    end
  end

  class FooXlsxInput
    include WorkerTools::XlsxInput

    def xlsx_input_columns
      {
        col_1: 'Col 1',
        col_3: 'Col 3'
      }
    end
  end

  class FooXlsxInputWithSampleFile < FooXlsxInput
    def xlsx_input_file_path
      "#{test_gem_path}/test/fixtures/sample.xlsx"
    end
  end

  def setup
    @klass = FooXlsxInput.new
  end

  it 'raises an error if xlsx_input_columns are not defined' do
    err = assert_raises(StandardError) { FooXlsxInputWithoutColumns.new.xlsx_input_columns }
    assert_includes err.message, 'xlsx_input_columns has to be defined in'
  end

  describe '#xlsx_input_header_normalized' do
    it 'should remove leading and trailing spaces' do
      assert_equal 'hallo', @klass.xlsx_input_header_normalized("  \thallo \n\t   \t")
    end

    it 'should return string' do
      assert_equal '', @klass.xlsx_input_header_normalized(nil)
      assert_equal '6', @klass.xlsx_input_header_normalized(6)
      assert_equal '6.66', @klass.xlsx_input_header_normalized(6.66)
    end
  end

  describe '#xlsx_input_value_cleanup' do
    it 'should remove leading and trailing spaces for strings' do
      assert_equal 'hallo', @klass.xlsx_input_value_cleanup("  \thallo \n\t   \t")
    end

    it 'should not cast type' do
      assert @klass.xlsx_input_value_cleanup("  \thallo \n\t   \t").is_a? String
      assert @klass.xlsx_input_value_cleanup(6).is_a? Integer
      assert @klass.xlsx_input_value_cleanup(6.66).is_a? Float
    end
  end

  describe '#xlsx_input_columns_check' do
    describe 'xlsx_input_columns is an array' do
      it 'raises a WrongNumberOfColumns error if the number of columns differ' do
        @klass.stubs(:xlsx_input_columns).returns(%w[foo])
        xlsx_enum = [%w[foo foo2], %w[test test2]]
        err = assert_raises(WorkerTools::Errors::WrongNumberOfColumns) { @klass.xlsx_input_columns_check(xlsx_enum) }
        assert_includes err.message, 'The number of columns'
      end

      it 'successfully checks the amount of columns' do
        @klass.stubs(:xlsx_input_columns).returns(%w[foo])
        xlsx_enum = [%w[foo], %w[test]]
        assert_nil @klass.xlsx_input_columns_check(xlsx_enum)
      end
    end

    describe 'xlsx_input_columns is a hash' do
      it 'successfully checks the amount of columns' do
        xlsx_enum = [['Col 1', 'Col 3'], %w[test test2]]
        assert_nil @klass.xlsx_input_columns_check(xlsx_enum)
      end
    end

    it 'raise a DuplicatedColumns error on duplicated columns' do
      xlsx_enum = [['foo', 'foo', 'Col 1', 'Col 3'], %w[test test2 tes test]]
      err = assert_raises(WorkerTools::Errors::DuplicatedColumns) { @klass.xlsx_input_columns_check(xlsx_enum) }
      assert_includes err.message, 'The file contains duplicated columns:'
    end

    describe 'raises on missing columns' do
      it 'should raise on missing columns' do
        @klass.stubs(:xlsx_input_columns).returns(
          col_1: 'Col 1',
          col_2: /Col 2/i,
          col_3: ->(name) { name.downcase == 'col 3' }
        )
        xlsx_enum = [['Col X', 'Col 2', 'Col 3'], %w[test test test]]
        err = assert_raises(WorkerTools::Errors::MissingColumns) { @klass.xlsx_input_columns_check(xlsx_enum) }
        assert_includes err.message, 'Some columns are missing:'

        xlsx_enum = [['Col 1', 'Col X', 'Col 3'], %w[test test test]]
        err = assert_raises(WorkerTools::Errors::MissingColumns) { @klass.xlsx_input_columns_check(xlsx_enum) }
        assert_includes err.message, 'Some columns are missing:'

        xlsx_enum = [['Col 1', 'Col 2', 'Col X'], %w[test test test]]
        err = assert_raises(WorkerTools::Errors::MissingColumns) { @klass.xlsx_input_columns_check(xlsx_enum) }
        assert_includes err.message, 'Some columns are missing:'

        xlsx_enum = [['Col 1', 'Col 2', 'Col 3'], %w[test test test]]
        assert_nil @klass.xlsx_input_columns_check(xlsx_enum)
      end
    end
  end

  describe '#xlsx_input_mapping_order_for_hash' do
    it 'should find the matching positions' do
      @klass.stubs(:xlsx_input_columns).returns(
        col_1: 'Col 1',
        col_2: /Col 2/i,
        col_3: ->(name) { name.downcase == 'col 3' }
      )
      header_names = ['COL 3', 'CoL 2', 'Col 1']
      assert_equal({ col_1: 2, col_2: 1, col_3: 0 }, @klass.xlsx_input_mapping_order_for_hash(header_names))
    end
  end

  describe '#xlsx_rows_enum' do
    # Roo removes the extracted files as soon as the workbook is garbage
    # collected. The enumerator is built in its own frame, so that nothing
    # but the enumerator itself is left to keep the workbook alive.
    def rows_enum_of_discarded_reader
      FooXlsxInputWithSampleFile.new.xlsx_rows_enum
    end

    it 'can still be read after a garbage collection' do
      5.times do
        rows_enum = rows_enum_of_discarded_reader
        GC.start

        assert_equal ['Col 1', 'Col 2', 'Col 3'], rows_enum.first.map(&:value)
        assert_equal 3, rows_enum.count
      end
    end
  end

  describe '#xlsx_input_foreach' do
    it 'should run by default' do
      @klass.stubs(:xlsx_input_file_path).returns("#{test_gem_path}/test/fixtures/sample.xlsx")
      content = @klass.xlsx_input_foreach.to_a
      assert_equal ({ 'col_1' => 'cell_1.1', 'col_3' => 'cell_1.3' }), content.first
      assert_equal ({ 'col_1' => 'cell_2.1', 'col_3' => 'cell_2.3' }), content.second
    end

    it 'should run where all columns are read for hash' do
      @klass.stubs(:xlsx_input_file_path).returns("#{test_gem_path}/test/fixtures/sample.xlsx")
      @klass.stubs(:xlsx_input_include_other_columns).returns(true)
      content = @klass.xlsx_input_foreach.to_a
      assert_equal ({ 'col_1' => 'cell_1.1', 'col 2' => 'cell_1.2', 'col_3' => 'cell_1.3' }), content.first
      assert_equal ({ 'col_1' => 'cell_2.1', 'col 2' => 'cell_2.2', 'col_3' => 'cell_2.3' }), content.second
    end

    it 'should work with files without headers' do
      klass = FooXlsxInputWithoutHeaders.new
      klass.stubs(:xlsx_input_file_path).returns("#{test_gem_path}/test/fixtures/sample_without_headers.xlsx")

      content = klass.xlsx_input_foreach.to_a
      assert_equal ({ 'col_1' => 'cell_1.1', 'col_2' => 'cell_1.2', 'col_3' => 'cell_1.3' }), content.first
      assert_equal ({ 'col_1' => 'cell_2.1', 'col_2' => 'cell_2.2', 'col_3' => 'cell_2.3' }), content.second
    end

    it 'should raise EmptyFile error when file does not exist' do
      @klass.stubs(:xlsx_input_file_path).returns("#{test_gem_path}/test/fixtures/nonexistent_file.xlsx")
      err = assert_raises(WorkerTools::Errors::EmptyFile) { @klass.xlsx_input_foreach }
      assert_equal 'The file does not exist', err.message
    end

    it 'should raise EmptyFile error when file is empty (0 bytes)' do
      @klass.stubs(:xlsx_input_file_path).returns("#{test_gem_path}/test/fixtures/empty_file")
      err = assert_raises(WorkerTools::Errors::EmptyFile) { @klass.xlsx_input_foreach }
      assert_equal 'The file is empty', err.message
    end
  end

  describe 'column options' do
    it 'streams repeated headers in sheet order, retaining gaps and unmapped columns' do
      path = File.join(test_tmp_path, 'repeated.xlsx')
      book = RubyXL::Workbook.new
      rows = [
        ['Link', 'ID', 'Other', ' LINK ', 'link'],
        [' first ', 1, 'extra', nil, 'last'],
        ['only', 2]
      ]
      rows.each_with_index do |row, i|
        row.each_with_index { |value, j| book[0].add_cell(i, j, value) unless value.nil? }
      end
      book.write(path)
      @klass.stubs(:xlsx_input_file_path).returns(path)
      @klass.stubs(:xlsx_input_include_other_columns).returns(true)
      @klass.stubs(:xlsx_input_columns).returns(
        id: 'ID',
        description: { match: 'Description', optional: true },
        links: { match: 'Link', allow_repetition: true }
      )

      first, second = @klass.xlsx_input_foreach.to_a
      assert_equal({ 'id' => 1, 'description' => nil, 'links' => ['first', nil, 'last'], 'other' => 'extra' }, first)
      assert_equal ['only', nil, nil], second[:links]
    end

    it 'keeps a consistent array shape for optional and single repeated columns' do
      @klass.stubs(:xlsx_input_file_path).returns("#{test_gem_path}/test/fixtures/sample.xlsx")
      @klass.stubs(:xlsx_input_columns).returns(
        single: { match: /col 1/, allow_repetition: true },
        absent: { match: ->(name) { name == 'link' }, optional: true, allow_repetition: true },
        present: { match: 'Col 3', optional: true }
      )
      assert_equal({ 'single' => ['cell_1.1'], 'absent' => [], 'present' => 'cell_1.3' }, @klass.xlsx_input_foreach.first)
    end

    it 'still checks required, optional-but-unique and unrelated columns' do
      @klass.stubs(:xlsx_input_columns).returns(
        links: { match: /link/, allow_repetition: true },
        id: { match: 'ID', optional: true }
      )
      assert_raises(WorkerTools::Errors::MissingColumns) { @klass.xlsx_input_columns_check([%w[ID]]) }
      assert_raises(WorkerTools::Errors::DuplicatedColumns) { @klass.xlsx_input_columns_check([%w[Link ID id]]) }
      assert_raises(WorkerTools::Errors::DuplicatedColumns) { @klass.xlsx_input_columns_check([%w[Link X x]]) }
    end
  end
end
