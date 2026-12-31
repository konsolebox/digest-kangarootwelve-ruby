require 'rake/tasklib'
require 'fileutils'
require 'pathname'

class DockerTask < Rake::TaskLib
  attr_accessor :image, :version, :version_cache_dir

  ROOT = Pathname(__dir__).parent
  CACHE_DIR = ROOT + '.cache'

  def initialize(version, image: nil)
    super()
    @version = version
    @image = image || "ruby:#{version}"
    @version_cache_dir = CACHE_DIR + version
    define
  end

private
  def define
    namespace :docker do
      namespace version do
        namespace :cache do
          desc "Prepare cache directories and Gemfiles for Docker Ruby #{version}"
          task :setup do
            FileUtils.mkdir_p(version_cache_dir)

            new_gemfile = ROOT.join('Gemfile').read.sub(/^\s*gemspec\b(.*)$/) do
              ["gemspec path: '../..'", Regexp.last_match(1)].reject(&:empty?).join(',')
            end

            version_cache_dir.join('Gemfile').write(new_gemfile)
          end

          desc "Clear Docker Ruby #{version} cache"
          task :clear do
            FileUtils.rm_rf(version_cache_dir)
          end
        end

        desc "Open an interactive Bash shell in Docker Ruby #{version}"
        task bash: "docker:#{version}:cache:setup" do
          run_in_docker('bash', interactive: true)
        end

        desc "Run 'rake test' in Docker Ruby #{version}"
        task test: "docker:#{version}:cache:setup" do
          opts = ARGV.grep(/\A--?/)
          run_in_docker("bundle exec rake clean test #{opts.join(' ')}")
        end
      end

      desc "Run test suite in Docker Ruby #{version}"
      task version => "#{version}:test"

      desc 'Clear all Docker Ruby cache'
      task :clear_all_cache do
        FileUtils.rm_rf(CACHE_DIR)
      end
    end
  end

  def run_in_docker(cmd, interactive: false, skip_check: false)
    tty_flag = interactive ? '-it' : '-t'
    steps = ["echo ':ssl_verify_mode: 0' > ~/.gemrc"]
    steps << '(bundle check || bundle install --without development)' unless skip_check
    steps << cmd

    relative_version_cache_dir = version_cache_dir.relative_path_from(ROOT)

    sh(
      'docker', 'run', '--rm', tty_flag,
      '-u', "#{Process.uid}:#{Process.gid}",
      '-e', 'HOME=/tmp',
      '-e', "BUNDLE_PATH=/app/#{relative_version_cache_dir}/bundle",
      '-e', "BUNDLE_APP_CONFIG=/app/#{relative_version_cache_dir}/.bundle",
      '-e', "BUNDLE_GEMFILE=/app/#{relative_version_cache_dir}/Gemfile",
      '-v', "#{Dir.pwd}:/app",
      '-w', '/app',
      image, 'bash', '-c', steps.join(' && ')
    )
  end
end

DockerTask.new('2.2')
