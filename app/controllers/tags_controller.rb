class TagsController < ApplicationController
  def index
    @tags = ShowTag
              .joins(:shows)
              .where(shows: { is_active: true })
              .select(
                "show_tags.*,
     COUNT(DISTINCT shows.id) AS show_count,
     CAST(strftime('%Y', MIN(shows.date)) AS INTEGER) AS first_year,
     CAST(strftime('%Y', MAX(shows.date)) AS INTEGER) AS last_year,

     (
       SELECT s.poster_url
       FROM shows s
       INNER JOIN show_tags_shows sts ON sts.show_id = s.id
       WHERE sts.show_tag_id = show_tags.id
         AND s.is_active = TRUE
         AND s.poster_url IS NOT NULL
       ORDER BY s.date DESC, s.id DESC
       LIMIT 1
     ) AS poster_url,

     MIN(shows.slug) AS single_show_slug"
              )
              .group("show_tags.id")
              .order(:name)

    @show_count = Show.joins(:show_tags).where(is_active: true).distinct.count
  end

  def random
    shows = Show.joins(:show_tags).where(is_active: true)
    shows = shows.where(show_tags: { slug: params[:slug].downcase }) if params[:slug].present?

    show = shows.order("RANDOM()").first

    raise ActionController::RoutingError.new("Not Found") if show.nil?

    redirect_to show
  end

  def tag
    slug = params[:slug].downcase
    return redirect_to("/tags/#{slug}", status: :moved_permanently) if slug != params[:slug]

    @show_tag = ShowTag.find_by!(slug: slug)

    @shows = Show.joins(:show_tags)
                 .where(show_tags: { slug: slug })
                 .distinct
                 .where(is_active: true)
                 .order(date: :desc)
  end
end
