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

  # 2022–24, or '22–'24 when short
  def format_year_range(first, last, short: false)
    return first.to_s if first == last
    return "'#{first.to_s[-2..]}–'#{last.to_s[-2..]}" if short

    first / 100 == last / 100 ? "#{first}–#{last.to_s[-2..]}" : "#{first}–#{last}"
  end

  def region_name(country, region)
    iso_code = { "Australia" => "AU", "Canada" => "CA", "USA" => "US" }[country.name]

    (ISO3166::Country[iso_code].subdivisions[region]&.name if iso_code && region.present?) || region
  end
end
