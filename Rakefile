# frozen_string_literal: true

require "open3"
require "rake/testtask"

Rake::TestTask.new(:test) do |t|
  t.libs << "lib" << "test"
  t.pattern = "test/**/*_test.rb"
  t.warning = false
end

SOURCE_FILES = Dir.glob("{app,lib}/**/*.rb").sort
FLOG_MAX = 25.0
FLAY_MAX = 40

desc "Run flog complexity checks"
task :flog do
  stdout, stderr, status = Open3.capture3("bundle", "exec", "flog", "-a", "-m", *SOURCE_FILES)
  abort "flog failed:\n#{stderr}\n#{stdout}" unless status.success?

  offenders = []
  stdout.each_line do |line|
    if (match = line.match(/^\s*(\d+\.\d+):\s+(.+?)\s+(\S+:\d+-\d+)\s*$/))
      score = match[1].to_f
      offenders << "#{score.round(1)} #{match[2]} (#{match[3]})" if score > FLOG_MAX
    end
  end

  if offenders.any?
    abort "flog exceeded max (#{FLOG_MAX}):\n  #{offenders.join("\n  ")}"
  end
  puts "flog OK (max #{FLOG_MAX})"
end

desc "Run flay duplication checks"
task :flay do
  stdout, stderr, _status = Open3.capture3("bundle", "exec", "flay", *SOURCE_FILES)
  match = stdout.match(/Total score \(lower is better\) = (\d+)/)
  abort "flay output unparseable:\n#{stderr}\n#{stdout}" unless match

  score = match[1].to_i
  if score > FLAY_MAX
    abort "flay exceeded max (#{FLAY_MAX}): score #{score}\n#{stdout}"
  end
  puts "flay OK (score #{score} <= #{FLAY_MAX})"
end

task default: :test
