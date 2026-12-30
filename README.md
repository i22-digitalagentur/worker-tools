# WorkerTools

[![Build Status][build-badge]][build-url]
[![MIT License][license-shield]][license-url]
[![Release][release-shield]][release-url]
![Maintenance][maintained-shield]

<br>

<details open="open">
  <summary>Table of Contents</summary>
  <ol>
    <li>
      <a href="#about-the-project">About The Project</a>
    </li>
    <li>
      <a href="#installation">Installation</a>
    </li>
    <li><a href="#conventions">Conventions</a></li>
    <li><a href="#module-basics">Module 'Basics'</a></li>
    <li><a href="#module-recorder">Module 'Recorder'</a></li>
    <li><a href="#module-slackerrornotifier">Module 'SlackErrorNotifier'</a></li>
    <li><a href="#wrappers">Wrappers</a></li>
    <li><a href="#module-notes">Module 'Notes'</a></li>
    <li><a href="#attachments">Attachments</a></li>
    <li>
      <a href="#complete-examples">Complete Examples</a>
      <ul>
        <li><a href="#xlsx-input-example">XLSX Input Example</a></li>
        <li><a href="#csv-input-example">CSV Input Example</a></li>
        <li><a href="#csv-output-example">CSV Output Example</a></li>
        <li><a href="#xlsx-output-example">XLSX Output Example</a></li>
      </ul>
    </li>
    <li><a href="#changelog">Changelog</a></li>
    <li><a href="#requirements">Requirements</a></li>
    <li><a href="#development">Development</a></li>
    <li><a href="#contributing">Contributing</a></li>
    <li><a href="#license">License</a></li>
    <li><a href="#acknowledgement">Acknowledgement</a></li>
  </ol>
</details>

## About The Project

WorkerTools is a collection of modules meant to speed up how we write background tasks following a few basic patterns. The structure of plain independent modules with limited abstraction allows to define and override a few methods according to your needs without requiring a deep investment in the library.

These modules provide some features and conventions to address the following points with little configuration on your part:

- How to save the state the task.
- How to save notes relevant to the admins / customers.
- How to log the details
- How to handle exceptions and send notifications
- How to process CSV files (as input and output)
- How to process XLSX files (as input and output)
- How to set options

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'worker_tools'
```

And then execute:

    $ bundle

Or install it yourself as:

    $ gem install worker_tools

## Conventions

Most of the modules require an ActiveRecord model to keep track of the state, notes, and files related to the job. The class of this model is typically an Import, Export, Report.. or something more generic like a JobEntry.

An example of this model for an Import using Paperclip would be something like this:

```ruby
class Import < ApplicationRecord
  enum :state, %w[
    waiting
    complete
    complete_with_warnings
    failed
    running
    empty
  ].index_by(&:itself)

  enum :kind, { foo: 0, bar: 1 }

  has_attached_file :attachment

  validates :kind, presence: true
  validates :state, presence: true
end
```

The state `complete` and `failed` are used by the modules. Both `state` and `kind` could be an enum or just a string field. Whether you have one, none or many attachments, and which library you use to handle it's up to you.

The state `complete_with_warnings` indicates that the model contains notes that did not lead to a failure but should get some attention. By default those levels are `warning` and `errors` and can be customized.

The state `empty` is automatically set by the CSV and XLSX input modules when the input file does not exist or is empty (0 bytes).

In this case the migration would be something like this:

```ruby
  def change
    create_table :imports do |t|
      t.integer :kind, null: false
      t.string :state, default: 'waiting', null: false
      t.json :notes, default: []
      t.json  :options, default: {}
      t.json :meta, default: {}

      t.string :attachment_file_name
      t.integer :attachment_file_size
      t.string :attachment_content_type

      t.timestamps
    end
```

## Module 'Basics'

the [basics module](/lib/worker_tools/basics.rb) takes care of finding or creating the model, marking it as completed or failed, and calling any flow control wrappers around `run` that had been specified. (See wrappers)

A simple example would be as follows:

```ruby
class MyImporter
  include WorkerTools::Basics
  wrappers :basics

  def model_class
    Import
  end

  def model_kind
    'foo'
  end

  def run
    # do stuff
  end
end
```

The basics module contains a `perform` method, which is the usual entry point for ApplicationJob and Sidekiq. It can receive the id of the model, the model instance, or nothing, in which case it will attempt to create this model on its own.

By default errors subclassed from WorkerTools::Errors::Silent (such as those related to wrong headers in the input modules) will mark the model as failed but not raise. The method `silent_error?` lets you modifiy this behaviour.

## Module 'Recorder'

Provides some methods to manage a log and the `notes` field of the model. The main methods are `add_note`, `add_log`, and `record` (which both logs and appends the message to the notes field). See all methods in [recorder](/lib/worker_tools/recorder.rb)

Use `add_info('Mapped 25 rows')` to add an informational note without
writing to the log. Informational notes leave the default completion state
unchanged.

This module has a _recorder_ wrapper that will register the exception details into the log and notes field in case of error:

```ruby
class MyImporter
  include WorkerTools::Basics
  wrappers :basics, :recorder
  # ...
end
```

If you only want the logger functions, without worrying about persisting a model, you can use the `logger` wrapper and include the module as a stand alone component (without the basics module), like this:

```ruby
  class StandAloneWithLogging
    include WorkerTools::Recorder

    def perform
      with_wrapper_logger do
        # do stuff
      end
    end
  end
```

## Module SlackErrorNotifier

Provides a Slack error notifier wrapper. To do this, you need to define SLACK_NOTIFIER_WEBHOOK as well as SLACK_NOTIFIER_CHANNEL. Then you need to include the SlackErrorNotifier module in your class and append slack_error_notifier to your wrappers. Below you can see an example.

```ruby
  class MyImporter
    include WorkerTools::Basics
    include WorkerTools::SlackErrorNotifier

    wrappers :basics, :slack_error_notifier

    def run
      # do stuff
    end

    # ..
  end
```

See all methods in [slack_error_notifier](/lib/worker_tools/slack_error_notifier.rb)

## Module CSV Input

See all methods in [csv_input](/lib/worker_tools/csv_input.rb)

### Skipping File Presence Check

By default, the CSV Input module checks if the file exists and is not empty. If you need to skip this validation (for example, if an empty file is valid for your process), you can override the `csv_input_file_presence_check` method:

```ruby
class CsvInputExample
  include WorkerTools::CsvInput

  def csv_input_file_presence_check
    true
  end

  # ... rest of your implementation
end
```

## Module CSV Output

See all methods in [csv_output](/lib/worker_tools/csv_output.rb)

## Module XLSX Input

By default each named header must be present and unique. Use `optional`
or `allow_repetition` on individual columns when the spreadsheet varies.

```ruby
def xlsx_input_columns
  {
    id: 'ID',
    description: { match: 'Description', optional: true },
    links: { match: 'Link', allow_repetition: true }
  }
end
```

`match` accepts the same strings, regular expressions and procs as a plain
column. A missing optional header gives `nil`. A repeated column always
gives an array in sheet order, preserving blank cells as `nil`. For example,
two Link columns with the first cell empty give `[nil, 'second']`. Combine
both options to get `[]` when there are no matching headers.

See all methods in [xlsx_input](/lib/worker_tools/xlsx_input.rb)

## Module XLSX Output

See all methods in [xlsx_output](/lib/worker_tools/xlsx_output.rb)

## Wrappers

In the [basics module](/lib/worker_tools/basics.rb), `perform` calls your custom method `run` to do the actual work of the task, and wraps it around any methods expecting a block that you might have had defined using `wrappers`. That gives us a systematic way to add logic depending on the output of `run` and any exceptions that might arise, such as logging the error and context, sending a chat notification, retrying under some circumstances, etc.

The following code

```ruby
class MyImporter
  include WorkerTools::Basics
  wrappers :basics

  def run
    # do stuff
  end

  # ..
end
```

is internally handled as

```ruby
def perform(model_id)
  # set model
  with_wrapper_basics do
    run
  end
end
```

where this wrapper method looks like

```ruby
def with_wrapper_basics(&block)
  block.yield # calls run
  # marks the import as complete
  rescue Exception
  # marks the import as failed
  raise
end
```

if we also add a wrapper to send notifications, such as
`wrappers :basics, :rocketchat_error_notifier`

the resulting nested calls would look like

```ruby
def perform(model_id)
  # set model
  with_wrapper_basics do
    with_wrapper_rocketchat_error_notifier do
      run
    end
  end
end
```

## Run Modes

It is possible to run the same task in different modes by providing the key `run_mode` inside `options`. For example, by setting it to `:destroy`, the method `run_in_destroy_mode` will get called instead of the usual `run`

```ruby
    # options[:run_mode] = :destroy

    def run_in_destroy_mode
      # add_some note
      # delete plenty of stuff, take your time
    end
```

As a convention, use `options[:run_mode_option]` to provide more context:

```ruby
    # options[:run_mode] = :destroy
    # options[:run_mode_option] = :all / :only_foos / :only_bars
    def run_in_destroy_mode
      case run_mode_option
      when :all then kaboom
      when :only_foos then delete_foos
      when :only_bars then delete_bars
      end
    end
```

If the corresponding run method is not available an exeception will be raised. A special case is the run_mode `:repeat` which will try to use the method `:run_in_repeat_mode` and fallback to `run` if not present.

## Counter

There is a counter wrapper that you can use to add custom counters to the meta attribute. To do this, you need to complete the following tasks:

- include WorkerTools::Counters to your class
- add :counters to the wrappers method props
- call counters method with your custom counters
  You can see an example below. After that, you can access your custom counters via the meta attribute.

```ruby
class MyImporter
  include WorkerTools::Counters
  wrappers :counters
  counters :foo, :bar

  def run
    example_foo_counter_methods
  end

  def example_foo_counter_methods
    # you can use the increment helper
    10.times { increment_foo } # +1
    increment_foo(5) # +5

    # the counter works like a regular accessor, you can read it and modify it
    # directly
    self.bar = 100
    puts bar # => 100
  end

  # ..
end
```

### Check the error rate

Use `validate_error_rate!` in a worker that includes `WorkerTools::Counters`.
For example, after mapping a batch with counters named `processed` and
`rejected`, allow at most 5% rejected records.

```ruby
validate_error_rate!(errors: rejected, total: processed, maximum: 0.05)
```

Count all processed records in `total`, including rejections. The method
returns the fraction of rejected records (zero for an empty batch).
A rate strictly above `maximum` raises `WorkerTools::Errors::ErrorRateExceeded`.
As with other silent input errors, `wrappers :basics, :recorder, :counters`
marks the import as failed and records the counts and limit in its notes.
Choose when to check the rate in your worker. This does not roll back
previously saved rows.

## Benchmark

There is a benchmark wrapper that you can use to record the benchmark. The only thing you need to do is to include the benchmark module and append the name to the wrapper array. Below you can see an example of the integration.

```ruby
class MyImporter
  include WorkerTools::Benchmark
  wrappers :benchmark

  def run
    # do stuff
  end

  # ..
end
```

## MemoryUsage

There is a memory usage wrapper that you can use to record the memory consumption of your worker tasks. The memory usage is recorded in megabytes and stored in `model.meta['memory_usage']`. The module uses the `get_process_mem` gem to measure memory usage before and after the task execution.

```ruby
class MyImporter
  include WorkerTools::MemoryUsage
  wrappers :memory_usage

  def run
    # do stuff that consumes memory
  end

  # ..
end
```

The memory usage will be automatically recorded in the model's meta attribute as `memory_usage` with the value in megabytes (rounded to 2 decimal places). The measurement represents the difference in memory usage before and after the task execution.

## Module 'Notes'

If you use ActiveRecord you may need to modify the serializer as well as deserializer from the note attribute. After that you can easily serialize hashes and array of hashes with indifferent access. For that purpose the gem provides two utility methods. (HashWithIndifferentAccessType, SerializedArrayType). There is an example of how you can use it.

```ruby
  class ServiceTask < ApplicationRecord

    attribute :notes, SerializedArrayType.new(type: HashWithIndifferentAccessType.new)
  end
```

See all methods in [utils](/lib/worker_tools/utils)

## Attachments

The modules that generate a file expect the model to provide an `add_attachment` method with following signature:

```ruby
  def add_attachment(file, file_name: nil, content_type: nil)
    # your logic
  end
```

You can skip this convention by overwriting the module related method, for example after including `CsvOutput`

```ruby
def csv_output_add_attachment
  # default implementation
  # model.add_attachment(csv_output_tmp_file, file_name: csv_output_file_name, content_type: 'text/csv')

  # your method
  ftp_upload(csv_output_tmp_file)
end
```

## Complete Examples

### XLSX Input Example

```ruby
class XlsxInputExample
  include Sidekiq::Worker
  include WorkerTools::Basics
  include WorkerTools::Recorder
  include WorkerTools::XlsxInput

  wrappers %i[basics recorder]

  def model_class
    Import
  end

  def model_kind
    'xlsx_input_example'
  end

  def run
    xlsx_input_foreach.each { |row| SomeModel.create!(row) }
  end

  def xlsx_input_columns
    {
      foo: 'Your Foo',
      bar: 'Your Bar'
    }
  end
end
```

### CSV Input Example

```ruby
class CsvInputExample
  include Sidekiq::Worker
  include WorkerTools::Basics
  include WorkerTools::Recorder
  include WorkerTools::CsvInput

  wrappers %i[basics recorder]

  def model_class
    Import
  end

  def model_kind
    'csv_input_example'
  end

  def csv_input_columns
    {
      flavour: 'Flavour',
      number: 'Number'
    }
  end

  def run
    csv_input_foreach.map { |row| do_something row_to_attributes(row) }
  end

  def row_to_attributes(row)
    {
      flavour: row['flavour'].downcase,
      number: row['number'].to_i * 10
    }
  end
end
```

### CSV Output Example

```ruby
# More complex example with CsvOutput
class CsvOutputExample
  include Sidekiq::Worker
  include WorkerTools::Basics
  include WorkerTools::CsvOutput
  include WorkerTools::Recorder

  wrappers %i[basics recorder]

  def model_class
    Report
  end

  def model_kind
    'csv_out_example'
  end

  def model_file_name
    "#{model_kind}-#{Date.current}.csv"
  end

  def run
    csv_output_write_file
  end

  def csv_output_column_headers
    @csv_output_column_headers ||= {
      foo: 'Foo',
      bar: 'Bar'
    }
  end

  def csv_output_entries
    @csv_output_entries ||= User.includes(...).find_each.lazy.map do |user|
      {
        foo: user.foo,
        bar: user.bar
      }
    end
  end

end
```

### XLSX Output Example

```ruby
# ExampleXlsxOutput
class XlsxOutputExample
  include Sidekiq::Worker
  include WorkerTools::Basics
  include WorkerTools::Recorder
  include WorkerTools::XlsxOutput

  wrappers %i[basics recorder]

  def model_class
    Export
  end

  def model_kind
    'xlsx_output_example'
  end

  def run
    xlsx_output_write_file
  end

  def xlsx_output_column_headers
    @xlsx_output_column_headers ||= {
      foo: 'Foo',
      bar: 'Bar'
    }
  end

  def xlsx_output_entries
    @xlsx_output_entries ||= SomeArray.lazy.map do |entry|
      {
        foo: entry.foo,
        bar: entry.bar
      }
    end
  end
end
```

## Changelog

See [CHANGELOG](CHANGELOG.md)

## Requirements

- ruby >= 3.3

## Development

With a local Ruby (see `.tool-versions`):

    $ bin/setup
    $ bundle exec rake

Without one, the same in a container:

    $ docker compose run --rm dev bin/setup
    $ docker compose run --rm dev bundle exec rake

CI runs the tests on every supported Ruby and roo major. To do the same locally, see the comments in `compose.yml`.

## Contributing

Contributions are what make the open source community such an amazing place to be learn, inspire, and create. Any contributions you make are **greatly appreciated**.

1. Fork the Project
2. Create your Feature Branch (`git checkout -b feature/new_feature`)
3. Commit your Changes (`git commit -m 'feat: Add new feature'`)
4. Push to the Branch (`git push origin feature/new_feature`)
5. Open a Pull Request

## License

The gem is available under the MIT License. See `LICENSE` for more information.

## Acknowledgement

- [Img Shields](https://shields.io)

<!--shield-styles-->

[build-badge]: https://github.com/i22-digitalagentur/worker-tools/actions/workflows/ci.yml/badge.svg?branch=master
[build-url]: https://github.com/i22-digitalagentur/worker-tools/actions/workflows/ci.yml
[maintained-shield]: https://img.shields.io/badge/Maintained%3F-yes-green.svg?style=flat
[release-shield]: https://img.shields.io/gem/v/worker_tools.svg?style=flat
[release-url]: https://rubygems.org/gems/worker_tools
[license-shield]: https://img.shields.io/badge/License-MIT-yellow.svg?style=flat
[license-url]: https://github.com/i22-digitalagentur/worker-tools/blob/master/LICENSE
