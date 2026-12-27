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
end
