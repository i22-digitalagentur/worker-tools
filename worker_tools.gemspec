require_relative 'lib/worker_tools/version'

Gem::Specification.new do |spec|
  spec.name          = 'worker_tools'
  spec.version       = WorkerTools::VERSION
  spec.authors       = ['fsainz']
  spec.email         = ['fernando.sainz@i22.de']

  spec.summary       = 'A collection of modules to help writing common worker tasks'
  spec.homepage      = 'https://github.com/i22-digitalagentur/worker-tools'
  spec.license       = 'MIT'

  spec.required_ruby_version = '>= 3.3'

  spec.metadata['allowed_push_host'] = 'https://rubygems.org'
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['changelog_uri'] = "#{spec.homepage}/blob/master/CHANGELOG.md"

  spec.files         = Dir['lib/**/*.rb', 'CHANGELOG.md', 'LICENSE', 'README.md']
  spec.require_paths = ['lib']

  spec.add_dependency 'activesupport'
  # benchmark and csv are no longer default gems (Ruby 3.5 and 3.4)
  spec.add_dependency 'benchmark'
  spec.add_dependency 'csv'
  spec.add_dependency 'get_process_mem'
  spec.add_dependency 'roo'
  spec.add_dependency 'rubyXL'
  spec.add_dependency 'slack-notifier'
end
