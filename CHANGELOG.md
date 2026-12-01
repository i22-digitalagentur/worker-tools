# Changelog

## [1.4.0] - Unreleased

No changes to the modules or their methods.

### Changed

- Requires Ruby 3.3 or newer.
- `benchmark` and `csv` are declared as dependencies: they are no longer default gems in current Rubies.
- The modules require the standard libraries they use (`benchmark`, `tempfile`, `logger`, `fileutils`) instead of relying on something else having loaded them. Outside a full Rails app the `Benchmark` wrapper ended in `NameError: uninitialized constant Benchmark` with Active Record 8.1.
- The gem package only ships `lib`, the README, the changelog and the license.

### Internal

- GitHub Actions instead of Travis: tests on Ruby 3.3, 3.4 and 4.0 against roo 2, 3 and 4.
- rubocop is gone, it was pinned to a version from 2019 and ran as a test.
- `compose.yml` for developing without a local Ruby.

## [1.3.2] - 2026-12-01

### Fixed

- `XlsxInput`: the rows enumerator did not keep the Roo workbook alive. Roo removes the extracted files as soon as the workbook is garbage collected, so reading could fail with `Errno::ENOENT` (`/tmp/roo_.../roo_sheet1`) or, more misleading, with `DuplicatedColumns: [""]`, depending on when the garbage collector ran. All previous versions are affected. `xlsx_rows_enum` now reads the rows through the workbook, which lives as long as the enumerator does.

## [1.3.1] - 2026-01-12

- `CsvInput` and `XlsxInput` raise `Errors::EmptyFile` when the file is missing or has 0 bytes, `Basics` then sets the state `empty`.

## [1.3.0] - 2025-09-24

- `MemoryUsage` wrapper.

## [1.2.0] - 2025-03-18

- `xlsx_output_number_format`.

## [1.1.1] - 2024-02-01

- The `Recorder` logger creates its log directory.

## [1.1.0] - 2023-07-13

### New

- Custom run_modes
- XlsxInput without headers
- Custom reset hook
- Increment counters by a given amount

### BREAKING CHANGES

`WorkerTools::Errors::Invalid` has being replaced with `WorkerTools::Errors::Silent`

The method `non_failure_error?` has being replaced with `silent_error?`

## [1.0.2] - 2022-07-26

- Fixes an error of the `Benchmark` wrapper being raised again in later runs.

## [1.0.1] - 2022-07-24

- The `Benchmark` wrapper records the duration even if the task fails.

## [1.0.0] - 2022-05-20

Compared to 0.2.1

### New

- Namespaced errors and non failure logic
- Support for status running and complete_with_warnings
- Benchmark wrapper
- Counters wrapper
- Notes instead of information field
- Filter for slack errors (`slack_error_notifiable`)
- Model attachments convention
- Complete specification of csv open arguments

### BREAKING CHANGES

Instead of writing the final csv or xlsx to a folder, the gem assumes that the model provides an add_attachment method.

Both csv and xlsx output modules use entry hashes for content (`csv_output_entries`, `xlsx_output_entries`). The mapper methods `csv_output_row_values` and `xlsx_output_row_values` do not need (in most cases) to be defined, there is a default now. See the complete examples in the README.

These methods were renamed

- `xlsx_output_values` => `xlsx_output_row_values`
- `xlsx_insert_headers` => `xlsx_output_insert_headers`
- `xlsx_insert_rows` => ` xlsx_output_insert_rows`
- `xlsx_iterators` => `xlsx_output_iterators`
- `xlsx_style_columns` => `xlsx_output_style_columns`
- `xlsx_write_sheet` => `xlsx_output_write_sheet`

These methods were removed

- `add_info` in favor of `add_note`
- `create_model_if_not_available`, a model is always created.
- `format_log_message`, `format_info_message` in favor of `format_message`
- `csv_output_target`
- `cvs_output_target_folder`
- `csv_output_target_file_name`
- `csv_ouput_ensure_target_folder`
- `csv_output_write_target`
- `xlsx_output_target`
- `xlsx_output_target_folder`
- `xlsx_ensure_output_target_folder`
- `xlsx_write_output_target`

[1.0.0]: https://github.com/i22-digitalagentur/worker-tools/compare/0.2.1...1.0.0
