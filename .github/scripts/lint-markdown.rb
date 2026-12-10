require "yaml"
require_relative "event-heading"
require "kramdown"
require "kramdown-parser-gfm"

# Inspect parsed destinations, not raw brackets: code examples and images
# wrapped in a normal link are both valid Markdown.
def check_links(node, path)
  errors = 0
  if node.type == :a && node.attr["href"].to_s.match?(/\A\[.*\]\(.*\)\z/m)
    warn "ERROR: #{path}:#{node.options[:location]}: nested Markdown link in destination; use [name](URL), with just the URL inside the parentheses."
    errors += 1
  end
  errors + node.children.sum { |child| check_links(child, path) }
end

errors = 0
Dir["index.md", "docs/**/*.md", "_templates/*.md"].each do |path|
  # Jekyll removes YAML before parsing Markdown. Keep its newlines so
  # diagnostics point to the original source lines.
  metadata = {}
  body = File.read(path).sub(/\A---[ \t]*\r?\n.*?^(?:---|\.\.\.)[ \t]*\r?\n/m) do |yaml|
    if path.start_with?("docs/Events/")
      metadata = YAML.safe_load(yaml.lines[1...-1].join, permitted_classes: [Date, Time], aliases: true) || {}
    end
    "\n" * yaml.count("\n")
  end
  document = Kramdown::Document.new(body, input: "GFM")
  errors += check_links(document.root, path)
  next unless ["Upcoming Events", "Past Events"].include?(metadata["parent"])

  heading = document.root.children.find { |node| node.type == :header && node.options[:level] == 1 }
  errors += EventHeading.check(metadata["title"].to_s, heading, path) if heading
end
exit 1 unless errors.zero?
