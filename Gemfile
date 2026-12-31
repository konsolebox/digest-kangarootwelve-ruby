source 'https://rubygems.org'
gemspec

group :development, :test do
  gem 'minitest', '>= 5.8', '< 7.0'
  gem 'nokogiri'
  gem 'rake'
  gem 'rake-compiler', '~> 1.2', '>= 1.2.3'
end

group :development do
  if Gem::Version.new(RUBY_VERSION) >= Gem::Version.new('2.4')
    gem 'rubocop'
    gem 'rubocop-minitest'
    gem 'rubocop-rake'
  end
end
