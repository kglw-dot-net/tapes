class ShowsController < ApplicationController
  # GET /years
  def years
    @years = Searcher.years
    @shows = Show
               .where(is_active: true)
               .includes(venue: :country)
               .distinct
  end

  # GET /:year
  def year
    @year = params[:year]

    all_shows = Show
      .where(is_active: true)
      .where("date >= ? AND date <= ?", "#{@year}-01-01", "#{@year}-12-31")

    raise ActionController::RoutingError.new("Not Found") unless all_shows.exists?

    @all_years = Searcher.years

    @shows = all_shows
      .includes(:recordings, venue: :country)
      .distinct

    @tours = Tour
      .joins(:shows)
      .where("shows.id IN (?)", all_shows.pluck(:id))
      .select("tours.*, MIN(shows.date) AS min_show_date")
      .group("tours.id")
      .order("min_show_date ASC")
  end

  # GET /random
  # GET /:year/random
  def random
    @year = params[:year]

    shows = Show.where(is_active: true)
    shows = shows.where("date >= ? AND date <= ?", "#{@year}-01-01", "#{@year}-12-31") if @year.present?
    show = shows.order("RANDOM()").first

    raise ActionController::RoutingError.new("Not Found") if show.nil?

    redirect_to show
  end

  # GET /:slug
  def show
    @show = Show.find_by(slug: params[:slug], is_active: true)

    raise ActionController::RoutingError.new("Not Found") if @show.nil?

    @total_seconds = @show.setlists
      .joins(:set_songs)
      .sum(:duration)

    @hours = (@total_seconds / 3600).floor
    @minutes = ((@total_seconds % 3600) / 60).floor

    @songs = @show.setlists
      .joins(:set_songs)
      .pluck(:song_id)
      .count

    neighbours = Show.where(is_active: true, artist_id: @show.artist_id).where.not(id: @show.id).includes(venue: :country)
    position = { date: @show.date, order: @show.order, slug: @show.slug }

    @previous_show = neighbours
      .where(<<~SQL, position)
        shows.date < :date OR (shows.date = :date AND (shows."order" < :order OR (shows."order" = :order AND shows.slug < :slug)))
      SQL
      .order(date: :desc, order: :desc, slug: :desc)
      .first

    @next_show = neighbours
      .where(<<~SQL, position)
        shows.date > :date OR (shows.date = :date AND (shows."order" > :order OR (shows."order" = :order AND shows.slug > :slug)))
      SQL
      .order(:date, :order, :slug)
      .first
  end

  def embed
    @show = Show.find_by(slug: params[:slug], is_active: true)

    raise ActionController::RoutingError.new("Not Found") if @show.nil?

    response.headers.delete("X-Frame-Options")
  end

  # GET /:month
  def month
    @month_name = params[:month]

    @months = Date::MONTHNAMES.compact

    @month = Date::MONTHNAMES.compact.index { |m| m.casecmp(@month_name) == 0 } + 1

    @days = Show.where(is_active: true)
      .where("strftime('%m', date) = ?", "%02d" % @month)
      .select("cast(strftime('%e', date) as int) AS day, COUNT(*) AS show_count")
      .group("day")
      .load

    raise ActionController::RoutingError.new("Not Found") if @days.empty?
  end

  # GET /:month/:date
  def date
    @month_name = params[:month]

    @months = Date::MONTHNAMES.compact

    @month = Date::MONTHNAMES.compact.index { |m| m.casecmp(@month_name) == 0 } + 1

    @days = Show
      .where(is_active: true)
      .where("strftime('%m', date) = ?", "%02d" % @month)
      .select("cast(strftime('%e', date) as int) AS day")
      .distinct
      .map(&:day)
      .sort!

    @date = params[:date]

    @shows = Show
      .includes(venue: :country)
      .includes(:recordings)
      .where(is_active: true)
      .where("strftime('%m', date) = ?", "%02d" % @month)
      .where("strftime('%d', date) = ?", "%02d" % @date)
      .order(date: :desc)
      .load

    raise ActionController::RoutingError.new("Not Found") if @shows.empty?
  end

  # GET /:slug/partials/featured
  def featured
    @show = Show.find_by(slug: params[:slug], is_active: true)

    raise ActionController::RoutingError.new("Not Found") if @show.nil?

    respond_to do |format|
      format.turbo_stream {
         render turbo_stream: turbo_stream.append(
          "favourites-grid",
          partial: "show",
          locals: { show: @show }
        )
      }
    end
  end

  # GET /archival
  def archival
    @shows = Searcher.archival_uploads
  end

  def top
    @shows = Searcher.top_shows
  end

  # GET /today/:month/:date
  def today
    month = params[:month]
    date = params[:date]

    @day_text = month.capitalize + " " + date
    @day_url = url_for(controller: "shows", action: "date", month: month, date: date)

    month_idx = Date::MONTHNAMES.compact.index { |m| m.casecmp(month) == 0 } + 1

    @shows = Show
      .includes(venue: :country)
      .includes(:recordings)
      .where(is_active: true)
      .where("strftime('%m', date) = ?", "%02d" % month_idx)
      .where("strftime('%d', date) = ?", "%02d" % date)
      .order(date: :desc)

    render partial: "today"
  end
end
