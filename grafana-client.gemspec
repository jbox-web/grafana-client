# frozen_string_literal: true

require_relative 'lib/grafana/version'

Gem::Specification.new do |s|
  s.name        = 'grafana-client'
  s.version     = Grafana::VERSION::STRING
  s.platform    = Gem::Platform::RUBY
  s.authors     = ['Nicolas Rodriguez']
  s.email       = ['nico@nicoladmin.fr']
  s.homepage    = 'https://github.com/jbox-web/grafana-client'
  s.summary     = 'Idiomatic, business-oriented Grafana client'
  s.description = 'A thin, hand-written business wrapper over the grafana-api transport layer.'
  s.license     = 'MIT'

  s.required_ruby_version = '>= 3.2.0'

  s.files = Dir['README.md', 'CHANGELOG.md', 'LICENSE', 'lib/**/*.rb']

  # Transport layer. The source is supplied by the Gemfile (path:/github:) until
  # grafana-api is published to RubyGems; the constraint stays loose (`>= 0.1`)
  # meanwhile and is tightened to `~> 0.1` on first release.
  s.add_dependency 'grafana-api', '>= 0.1'
  s.add_dependency 'zeitwerk'
end
