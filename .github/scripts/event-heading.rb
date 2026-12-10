require "date"

module EventHeading
  YEAR = /(?:19|20)\d{2}/
  MONTH = ((Date::MONTHNAMES + Date::ABBR_MONTHNAMES).compact + ["Sept"]).join("|")
  DAY = /\d{1,2}(?:st|nd|rd|th)?/
  DATE = /\b(?:\d{1,2}\/\d{1,2}\/#{YEAR}|#{YEAR}-\d{2}-\d{2}|
             #{DAY}\s+(?:#{MONTH})\.?,?\s+#{YEAR}|(?:#{MONTH})\.?\s+#{DAY},?\s+#{YEAR})\b/ix
  ACADEMIC_YEAR = /\b(#{YEAR})\s*[-–—\/]\s*(\d{4}|\d{2})\b/

  def self.markers(text)
    dates = []
    editions = []
    # Remove full dates first: neither end of a date range is an edition.
    rest = text.gsub(DATE) do |date|
      begin
        dates << Date.parse(date).iso8601
      rescue Date::Error
        # An invalid date is not evidence that these two fields disagree.
      end
      " "
    end
    rest = rest.gsub(ACADEMIC_YEAR) do |match|
      start_year, end_year = Regexp.last_match.captures
      following = (start_year.to_i + 1).to_s
      next match unless following.end_with?(end_year)

      editions << "#{start_year}-#{following}"
      " "
    end
    {
      "date" => dates,
      "academic year" => editions,
      "edition" => rest.scan(/\b(\d+)(?:st|nd|rd|th)\s+(?:edition|annual)\b/i).flatten,
      "year" => rest.scan(/\b#{YEAR}\b/)
    }
  end

  def self.check(title, heading, path)
    expected = markers(title)
    actual = markers(heading.options.fetch(:raw_text))
    # A shorter heading may omit details. Compare like with like: the edition
    # and the calendar date can legitimately start in different years.
    # If only the heading uses a bare year, it can refer to the date or to
    # either end of the academic year. A matching date must not hide a stale year.
    expected["year"] = mentioned_years(expected) if expected["year"].empty?
    conflicts = actual.select do |kind, values|
      expected[kind].any? && (values - expected[kind]).any?
    end

    # "Research Day 2025" also conflicts with a title that only gives a
    # full 2026 date. Don't guess when a single year fits either end of an edition.
    if conflicts.empty?
      heading_years = mentioned_years(actual)
      title_years = mentioned_years(expected)
      if heading_years.any? && title_years.any? && (heading_years & title_years).empty?
        conflicts["year"] = heading_years
        expected["year"] = title_years
      end
    end

    conflicts.each do |kind, values|
      warn "ERROR: #{path}:#{heading.options[:location]}: event heading #{kind} " \
           "(#{values.uniq.join(', ')}) disagrees with sidebar title (#{expected[kind].uniq.join(', ')})."
    end
    conflicts.size
  end

  def self.mentioned_years(markers)
    markers.values_at("date", "academic year", "year").flatten.join(" ").scan(YEAR).uniq
  end
end
