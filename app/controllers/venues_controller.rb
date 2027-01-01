class VenuesController < ApplicationController
  # GET /venues
  def index
    @venues_count = Venue
                      .joins(:shows)
                      .where(shows: { is_active: true })
                      .distinct
                      .count

    @countries = Country
                   .joins(venues: :shows)
                   .where(shows: { is_active: true })
                   .select(
                     "countries.*,
     COUNT(DISTINCT shows.id) AS show_count,
     COUNT(DISTINCT venues.id) AS venue_count,

     (
       SELECT shows.poster_url
       FROM shows
       INNER JOIN venues ON venues.id = shows.venue_id
       WHERE venues.country_id = countries.id
         AND shows.is_active = TRUE
         AND shows.poster_url IS NOT NULL
       ORDER BY shows.date DESC, shows.id DESC
       LIMIT 1
     ) AS poster_url,

     (
       SELECT shows.slug
       FROM shows
       INNER JOIN venues ON venues.id = shows.venue_id
       WHERE venues.country_id = countries.id
         AND shows.is_active = TRUE
       LIMIT 1
     ) AS single_show_slug,

     (
       SELECT venues.slug
       FROM venues
       INNER JOIN shows ON shows.venue_id = venues.id
       WHERE venues.country_id = countries.id
         AND shows.is_active = TRUE
       GROUP BY venues.id
       LIMIT 1
     ) AS single_venue_slug"
                   )
                   .group("countries.id")
                   .order(:name)
  end

  # GET /venues/:country
  def country
    @country = Country.find_by(slug: params[:country])

    raise ActionController::RoutingError.new("Not Found") if @country.nil?

    @venues = Venue
                .joins(:shows)
                .where(country: @country, shows: { is_active: true })
                .distinct
                .order(:name)
                .all
  end

  # GET /venues/:country/:slug
  def venue
    @venue = find_venue

    @shows = Show
               .includes(:recordings)
               .includes(venue: :country)
               .where(venue: @venue, is_active: true)
               .order(:date)
               .load

    @tapes = Recording.where(show: @shows, is_active: true).count

    @other_venues = Venue
                      .joins(:shows)
                      .where(country: @venue.country, region: @venue.region, shows: { is_active: true })
                      .where.not(id: @venue.id)
                      .select("venues.*, COUNT(DISTINCT shows.id) AS show_count")
                      .group("venues.id")
                      .order("show_count DESC", :name)
  end

  # GET /venues/:country/:slug/random
  def random
    venue = find_venue

    redirect_to Show.where(venue: venue, is_active: true).order("RANDOM()").first
  end

  private

  def find_venue
    country = Country.find_by(slug: params[:country])

    if country
      venue = Venue
                .joins(:shows)
                .where(country: country, slug: params[:slug], shows: { is_active: true })
                .order(:id)
                .first
    end

    raise ActionController::RoutingError.new("Not Found") if venue.nil?

    venue
  end
end
