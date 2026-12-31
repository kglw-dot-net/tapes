module ApplicationHelper
  def external_links_in_new_tab(html)
    fragment = Loofah.html5_fragment(html.to_s)

    fragment.css("a[href]").each do |link|
      uri = URI.parse(link["href"].strip) rescue next
      next unless %w[http https].include?(uri.scheme) && uri.host != request.host

      link["target"] = "_blank"
      link["rel"] = "noopener noreferrer"
    end

    fragment.to_html.html_safe
  end

  def format_track_length(seconds)
    return "" if seconds.nil?

    hours, rest = seconds.to_i.divmod(3600)
    minutes, secs = rest.divmod(60)

    hours.positive? ? format("%d:%02d:%02d", hours, minutes, secs) : format("%d:%02d", minutes, secs)
  end

  def format_short_date_range(first, last)
    return first.strftime("%-d %b") if first == last

    "#{first.strftime('%-d %b')} – #{last.strftime('%-d %b')}"
  end
end
