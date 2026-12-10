require "fileutils"
require "open3"
require "rbconfig"
require "tmpdir"
require "yaml"

lint = File.expand_path("../scripts/lint-markdown.rb", __dir__)
sidebar = "2026-2027 L+QC Annual Research Day [Southampton, 20/11/2026]"
Dir.mktmpdir do |dir|
  events = File.join(dir, "docs/Events")
  FileUtils.mkdir_p(events)
  write_page = lambda do |name, title, body, parent = "Past Events"|
    metadata = { "parent" => parent, "title" => title }.to_yaml
    File.write(File.join(events, "#{name}.md"), "#{metadata}---\n\n#{body}\n")
  end

  write_page.call("short", sidebar, "# What we learned in Southampton")
  write_page.call("formatted", sidebar, "# **2026/27**: recap, November 20th, 2026")
  write_page.call("dates", "Sessions [17/01/2025-21/02/2025]", "# Final session, 2025-02-21")
  write_page.call("code", sidebar, "```md\n# Research Day 2025\n```\n\n# Recap, 20 Nov 2026")
  write_page.call("section", "Events 2026", "# Archive 2025", "Events")
  output, status = Open3.capture2e(RbConfig.ruby, lint, chdir: dir)
  abort "Valid headings failed:\n#{output}" unless status.success?

  write_page.call("edition", sidebar, "# 2025–2026 Annual Research Day [Southampton, 20/11/2026]")
  write_page.call("date", sidebar, "# 2026/27 recap, 21 November 2026", "Upcoming Events")
  write_page.call("year", "School workshop [20/11/2026]", "# 2025 workshop")
  write_page.call("mixed", sidebar, "# Research Day 2025, 20 November 2026")
  write_page.call("ordinal", "4th annual workshop", "3rd edition recap\n=================")
  output, status = Open3.capture2e(RbConfig.ruby, lint, chdir: dir)
  abort "Expected conflicting headings to fail" unless status.exitstatus == 1
  { "edition" => "academic year", "date" => "date", "year" => "year", "mixed" => "year", "ordinal" => "edition" }.each do |name, kind|
    abort "Missing #{name} diagnostic:\n#{output}" unless output.include?("docs/Events/#{name}.md:6: event heading #{kind} ")
  end
end
