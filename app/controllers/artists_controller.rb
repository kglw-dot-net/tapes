class ArtistsController < ApplicationController
  def index
    @artists = side_projects
    @show_count = @artists.sum(&:show_count)
  end

  def show
    @artist = Artist.find_by!(slug: params[:id])

    @shows = Show
               .includes(:recordings)
               .includes(venue: :country)
               .where(artist: @artist, is_active: true)
               .order(:date)
               .load

    raise ActionController::RoutingError.new("Not Found") if @shows.empty?
  end

  def random
    shows = Show.where(is_active: true)
    shows =
      if params[:id].present?
        shows.joins(:artist).where(artists: { slug: params[:id] })
      else
        shows.where(artist_id: side_projects.map(&:id))
      end

    show = shows.order("RANDOM()").first

    raise ActionController::RoutingError.new("Not Found") if show.nil?

    redirect_to show
  end

  private

  # Every artist with active shows, except the main one (w/ most shows)
  def side_projects
    Artist
      .joins(:shows)
      .where(shows: { is_active: true })
      .select(
        "artists.*,
     COUNT(shows.id) AS show_count,
     CAST(strftime('%Y', MIN(shows.date)) AS INTEGER) AS first_year,
     CAST(strftime('%Y', MAX(shows.date)) AS INTEGER) AS last_year,

     (
       SELECT s.poster_url
       FROM shows s
       WHERE s.artist_id = artists.id
         AND s.is_active = TRUE
         AND s.poster_url IS NOT NULL
       ORDER BY s.date DESC, s.id DESC
       LIMIT 1
     ) AS poster_url"
      )
      .group("artists.id")
      .order(Arel.sql("show_count DESC"))
      .to_a
      .drop(1)
      .sort_by(&:name)
  end
end
