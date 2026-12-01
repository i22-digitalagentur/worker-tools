source 'https://rubygems.org'

gemspec

# CI runs the suite against every roo major our apps use (.github/workflows/ci.yml)
roo_version = ENV.fetch('ROO_VERSION', '')
gem 'roo', roo_version unless roo_version.empty?

gem 'activerecord'
gem 'database_cleaner-active_record'
gem 'minitest'
gem 'mocha'
gem 'pry'
gem 'rake'
gem 'rubocop'
gem 'simplecov'
gem 'sqlite3'
