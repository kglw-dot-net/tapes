require "cgi"

class ApiController < ApplicationController
  before_action :set_cache_headers

  def docs
    redirect_to "/api/docs"
  end

  def shows
    shows = Rails.cache.fetch("api/shows.json", expires_in: 4.hours) do
      Show
        .where(is_active: true)
        .map do |show|
        {
          id: show.slug,
          date: show.date,
          venuename: show.venue.name,
          artist_name: show.artist&.name,
          location: [ show.venue.city, show.venue.region, show.venue.country&.name ].reject { |s| s.blank? }.join(", "),
          title: show.title,
          order: show.order,
          poster_url: show.poster_url,
          average_rating: show.average_rating,
          count_ratings: show.count_ratings,
          weighted_rating: show.bayesian_rating,
          tags: show.show_tags.map(&:id),
          recording_type_ids: show.recordings.where(is_active: true).map(&:recording_type_id).uniq,
          is_incomplete_recordings_only: show.recordings.where(is_active: true).all?(&:is_incomplete)
        }
      end
    end
    render json: shows
  end

  def show
    show_data = Rails.cache.fetch("api/shows/#{params[:id]}.json", expires_in: 4.hours) do
      show = Show.find_by(slug: params[:id], is_active: true) ||
             Show.find_by(songfishID: params[:id], is_active: true)

      next nil if show.nil?

      {
        id: show.slug,
        date: show.date,
        order: show.order,
        poster_url: show.poster_url,
        notes: show.notes,
        title: show.title,

        average_rating: show.average_rating,
        count_ratings: show.count_ratings,
        weighted_rating: show.bayesian_rating,

        kglw_net: {
          id: show.songfishID,
          permalink: show.songfishPermalink
        },

        artist_id: show.artist_id,
        venue_id: show.venue_id,
        tour_id: show.tour_id,

        tags: show.show_tags.map(&:id),

        sets: show.setlists.map do |setlist|
          {
            number: setlist.setnumber,
            is_encore: setlist.is_encore,
            set_type_id: setlist.set_type_id,
            set_type: setlist.set_type&.name,
            songs: setlist.set_songs.order(:position).map do |set_song|
              {
                song: {
                  id: set_song.song_id,
                  slug: set_song.song.slug,
                  name: set_song.song.name
                },
                position: set_song.position,
                duration: set_song.duration,
                footnote: set_song.footnote,
                is_notable: set_song.is_jamchart,
                notable_description: set_song.jamchart_notes,
                transition: set_song.transition&.separator
              }
            end
          }
        end,

        recordings: show.recordings.where(is_active: true).map do |recording|
          {
            id: recording.id,
            uploaded_at: recording.uploaded_at,
            type: recording.recording_type&.name,
            source: recording.source,
            lineage: recording.lineage,
            taper: recording.taper&.name,
            taper_id: recording.taper_id,
            files_path_prefix: "https://archive.org/download/" + recording.id + "/",

            is_incomplete: recording.is_incomplete,

            internet_archive: {
              is_lma: recording.is_lma
            },

            files: recording.recording_files.where("name LIKE :ext", ext: "%#{recording.preferred_format}").map do |file|
              {
                filename: file.name,
                length: file.length,
                title: file.title_override || file.title
              }
            end
          }
        end
      }
    end

    raise ActionController::RoutingError.new("Not Found") if show_data.nil?

    render json: show_data
  end

  def search
    query = params[:q]&.strip

    # Using CGI.parse as it can handle multiple set_type_id values, e.g. ?set_type_id=1&set_type_id=2
    x = CGI.parse request.query_string

    recording_type_id = x["recording_type_id"].present? ? x["recording_type_id"].map(&:to_i).presence : nil
    set_type_id = x["set_type_id"].present? ? x["set_type_id"].map(&:to_i).presence : nil
    show_tag_id = x["show_tag_id"].present? ? x["show_tag_id"].map(&:to_i).presence : nil

    shows = Searcher.search(query, set_type_id, show_tag_id, recording_type_id)
                    .map do |show|
      {
        id: show.slug,
        date: show.date,
        venuename: show.venue.name,
        artist_name: show.artist&.name,
        location: [ show.venue.city, show.venue.region, show.venue.country&.name ].reject { |s| s.blank? }.join(", "),
        title: show.title,
        order: show.order,
        poster_url: show.poster_url,
        average_rating: show.average_rating,
        count_ratings: show.count_ratings,
        weighted_rating: show.bayesian_rating,
        tags: show.show_tags.map(&:id),
        recording_type_ids: show.recordings.where(is_active: true).map(&:recording_type_id).uniq,
        is_incomplete_recordings_only: show.recordings.where(is_active: true).all?(&:is_incomplete)
      }
    end

    render json: shows
  end

  def years
    render json: Searcher.years
  end

  def stats
    render json: Searcher.stats
  end

  def venues
    x = CGI.parse request.query_string

    id = x["id"].present? ? x["id"].map(&:to_i).presence : nil
    country_id = x["country_id"].present? ? x["country_id"].map(&:to_i).presence : nil

    venues = Rails.cache.fetch([
                                 "api/venues",
                                 id&.sort&.uniq,
                                 country_id&.sort&.uniq
                               ], expires_in: 4.hours) do
      data = Venue
               .joins(:shows)
               .where(shows: { is_active: true })

      data = data.where(id: id) if id.present?
      data = data.where(country_id: country_id) if country_id.present?

      data.distinct.map do |venue|
        {
          id: venue.id,
          slug: "#{venue.country.slug}/#{venue.slug}",
          name: venue.name,
          city: venue.city,
          region: venue.region,
          region_name: venue.country.name == "USA" ? ISO3166::Country["US"].subdivisions[venue.region]&.name : nil,
          country_id: venue.country_id,
          longitude: venue.longitude,
          latitude: venue.latitude,
          address: venue.address,
          show_count: venue.shows.where(is_active: true).count
        }
      end
    end

    render json: venues
  end

  def artists
    artists = Rails.cache.fetch("api/artists.json", expires_in: 4.hours) do
      Artist
        .joins(:shows)
        .where(shows: { is_active: true })
        .distinct
        .map do |artist|
        {
          id: artist.id,
          slug: artist.slug,
          name: artist.name,
          show_count: artist.shows.where(is_active: true).count
        }
      end
    end

    render json: artists
  end

  def tapers
    tapers = Rails.cache.fetch("api/tapers.json", expires_in: 4.hours) do
      Taper.joins(recordings: :show)
           .where(recordings: { is_active: true, shows: { is_active: true } })
           .distinct
           .map do |taper|
        {
          id: taper.id,
          name: taper.name,
          is_anon: taper.is_anon,
          recordings: taper.recordings
                           .joins(:show)
                           .where(
                             recordings: { is_active: true },
                             shows: { is_active: true }
                           )
                           .map do |recording|
            {
              id: recording.id,
              show_id: recording.show.id
            }
          end
        }
      end
    end

    render json: tapers
  end

  def countries
    countries = Rails.cache.fetch("api/countries.json", expires_in: 4.hours) do
      Country
        .joins(venues: :shows)
        .where(shows: { is_active: true })
        .distinct
        .map do |country|
        {
          id: country.id,
          name: country.name,
          show_count: country.venues.joins(:shows).where(shows: { is_active: true }).count
        }
      end
    end

    render json: countries
  end

  def songs
    songs = Rails.cache.fetch("api/songs.json", expires_in: 4.hours) do
      Searcher.songs.map do |song|
        {
          id: song.id,
          slug: song.slug,
          name: song.name,
          show_count: song.show_count,
          album_id: song.album_id,
          track_number: song.track_number
        }
      end
    end

    render json: songs
  end

  def song
    song = Song.find_by(slug: params[:slug])

    raise ActionController::RoutingError.new("Not Found") if song.nil?

    render json: {
      id: song.id,
      slug: song.slug,
      name: song.name,
      album_id: song.album_id,
      track_number: song.track_number,
      shows: song.set_songs
                 .joins(setlist: :show)
                 .where(setlists: { shows: { is_active: true } })
                 .map do |set_song|
        {
          id: set_song.setlist.show.id,
          is_notable: set_song.is_jamchart,
          notable_description: set_song.jamchart_notes
        }
      end
    }
  end

  def albums
    albums = Rails.cache.fetch("api/albums.json", expires_in: 4.hours) do
      Album
        .all
        .map do |album|
        {
          id: album.id,
          title: album.title,
          cover_art_url: album.cover_art_url,
          subtitle: album.subtitle,
          release_date: album.release_date
        }
      end
    end

    render json: albums
  end

  def recording_types
    recording_types = Rails.cache.fetch("api/recording_types.json", expires_in: 4.hours) do
      RecordingType
        .all
        .map do |recording_type|
        {
          id: recording_type.id,
          name: recording_type.name
        }
      end
    end

    render json: recording_types
  end

  def set_types
    set_types = Rails.cache.fetch("api/set_types.json", expires_in: 4.hours) do
      SetType
        .all
        .map do |set_type|
        {
          id: set_type.id,
          name: set_type.name,
          show_count: set_type.setlists.joins(:show).where(shows: { is_active: true }).count
        }
      end
    end

    render json: set_types
  end

  def show_tags
    show_tags = Rails.cache.fetch("api/show_tags.json", expires_in: 4.hours) do
      ShowTag
        .joins(:shows)
        .where(shows: { is_active: true })
        .distinct
        .map do |show_tag|
        {
          id: show_tag.id,
          slug: show_tag.slug,
          name: show_tag.name,
          show_count: show_tag.shows.where(is_active: true).count
        }
      end
    end

    render json: show_tags
  end

  def curated
    curated = Rails.cache.fetch("api/notables/curated.json", expires_in: 4.hours) do
      SetSong
        .includes(:song)
        .includes(setlist: { show: { venue: :country } })
        .where(setlist: { shows: { is_active: true } })
        .where(is_jamchart: true)
        .map do |set_song|
        show = set_song.setlist.show
        {
          song_name: set_song.song.name,
          position: set_song.position,
          duration: set_song.duration,
          footnote: set_song.footnote,
          is_notable: set_song.is_jamchart,
          notable_description: set_song.jamchart_notes,
          is_reprise: set_song.is_reprise,
          is_verified: set_song.is_verified,
          is_recommended: set_song.is_recommended,
          is_jam: set_song.is_jam,
          transition_separator: set_song.transition&.separator,
          upvotes: set_song.upvotes,

          show: {
            id: show.slug,
            date: show.date,
            venuename: show.venue.name,
            artist_name: show.artist&.name,
            location: [ show.venue.city, show.venue.region, show.venue.country&.name ].reject { |s| s.blank? }.join(", "),
            title: show.title,
            order: show.order,
            poster_url: show.poster_url,
            average_rating: show.average_rating,
            count_ratings: show.count_ratings,
            weighted_rating: show.bayesian_rating,
            tags: show.show_tags.map(&:id)
          }
        }
      end
    end

    render json: curated
  end

  def upvoted
    upvoted = Rails.cache.fetch("api/notables/upvoted.json", expires_in: 4.hours) do
      SetSong
        .includes(setlist: { show: { venue: :country } })
        .where(setlists: { shows: { is_active: true } })
        .where("set_songs.upvotes > ?", 3)
        .order("set_songs.upvotes DESC")
        .map do |set_song|
        show = set_song.setlist.show
        {
          song_name: set_song.song.name,
          position: set_song.position,
          duration: set_song.duration,
          footnote: set_song.footnote,
          is_notable: set_song.is_jamchart,
          notable_description: set_song.jamchart_notes,
          is_reprise: set_song.is_reprise,
          is_verified: set_song.is_verified,
          is_recommended: set_song.is_recommended,
          is_jam: set_song.is_jam,
          transition_separator: set_song.transition&.separator,
          upvotes: set_song.upvotes,

          show: {
            id: show.slug,
            date: show.date,
            venuename: show.venue.name,
            artist_name: show.artist&.name,
            location: [ show.venue.city, show.venue.region, show.venue.country&.name ].reject { |s| s.blank? }.join(", "),
            title: show.title,
            order: show.order,
            poster_url: show.poster_url,
            average_rating: show.average_rating,
            count_ratings: show.count_ratings,
            weighted_rating: show.bayesian_rating,
            tags: show.show_tags.map(&:id)
          }
        }
      end
    end

    render json: upvoted
  end

  private

  def set_cache_headers
    response.headers["Cache-Control"] = "public, max-age=#{4.hours.to_i}"
  end
end
