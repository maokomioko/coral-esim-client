require_relative 'lib/coral_esim/version'

Gem::Specification.new do |spec|
  spec.name = 'coral-esim-client'
  spec.version = CoralEsim::VERSION
  spec.authors = ['Mike Eirih']
  spec.homepage = 'https://github.com/maokomioko/coral-esim-client'
  spec.license = 'Nonstandard'
  spec.summary = 'Ruby client for the Coral eSIM partner API'
  spec.description = 'OAuth, product search, order creation, status, cancellation and webhook signature verification for Coral eSIM.'
  spec.required_ruby_version = '>= 4.0'
  spec.metadata = {
    'source_code_uri' => spec.homepage,
    'bug_tracker_uri' => "#{spec.homepage}/issues",
    'allowed_push_host' => 'https://rubygems.org',
    'rubygems_mfa_required' => 'true'
  }
  spec.files = Dir['lib/**/*.rb', 'sig/**/*.rbs']
  spec.require_paths = ['lib']

  spec.add_dependency 'bigdecimal'
  spec.add_dependency 'dry-monads'
  spec.add_dependency 'faraday'
  spec.add_dependency 'faraday-retry'
  spec.add_dependency 'openssl'
end
