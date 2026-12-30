# TODO: Don't hardcode Songfish URL

require "json"
require "faraday"

module Songfish
  @@url = "https://kglw.net"

  def self.update
    Faraday.default_connection_options = { headers: { user_agent: "Gizz Tapes 2" } }

    updateVenues
    updateCountries
    updateSongs
    updateShows
    updateSetlists
    Tapes.calculateWeightedRatings
  end

  def self.full_update
    Faraday.default_connection_options = { headers: { user_agent: "Gizz Tapes 2" } }

    updateVenues
    updateCountries
    updateSongs
    updateShows(true)
    updateSetlists
    updateSongUpvotes
    Tapes.calculateWeightedRatings
  end

  def self.updateCountries
    puts "\tUpdating countries..."

    Country.where(slug: nil).each do |country|
      country.slug = country.name.parameterize
      country.save
    end
  end

  def self.updateVenues
    puts "\tUpdating venues..."

    url = URI.join(@@url, "/api/v2/venues")

    conn = Faraday.new(url) do |f|
      f.response :json
    end

    response = conn.get().body

    if response["error"]
      puts "\tError updating venues: #{response["error_message"]}"
      return
    end

    songfish_venues = response["data"]

    songfish_venues.each do |songfish_venue|
      venue = Venue.find_or_create_by(songfishID: songfish_venue["venue_id"])

      venue.name = CGI.unescapeHTML songfish_venue["venuename"]

      puts "\t\tUpdating #{venue.name}..."

      venue.city = songfish_venue["city"]
      venue.region = songfish_venue["state"]
      venue.slug = songfish_venue["slug"]

      venue.country = Country.find_or_create_by(name: songfish_venue["country"])

      url = URI.join(@@url, "/venues/#{venue.slug}")
      page = Faraday.new.get(url).body

      venue.latitude, venue.longitude = page.match(/L\.marker\(\[([\d.-]+),\s*([\d.-]+)\]/)&.captures&.map(&:to_f)
      venue.longitude = normalize_longitude(venue.longitude) unless venue.longitude.nil?

      venue.address = page.match(/var venueAddress = "([^"]+)"/)&.[](1)&.gsub(/\\u([0-9a-fA-F]{4})/) { [ $1.to_i(16) ].pack("U") }
      venue.address = CGI.unescapeHTML venue.address unless venue.address.nil?

      venue.save
    end
  end

  def self.normalize_longitude(longitude)
    ((longitude + 180) % 360 + 360) % 360 - 180
  end

  def self.updateSongs
    url = URI.join(@@url, "/api/v2/songs")

    conn = Faraday.new(url) do |f|
      f.response :json
    end

    response = conn.get().body

    if response["error"]
      puts "\tError updating songs: #{response["error_message"]}"
      return
    end

    songfish_songs = response["data"]

    songfish_songs.each do |songfish_song|
      song = Song.find_or_create_by(songfishID: songfish_song["id"])

      song.name = songfish_song["name"]
      song.slug = songfish_song["slug"]
      song.is_original = songfish_song["isoriginal"]

      song.save
    end
  end

  def self.updateSongUpvotes
    puts "\tUpdating upvotes..."

    Song.joins(set_songs: { setlist: :show })
        .where(shows: { is_active: true })
        .distinct
        .each do |song|
      url = URI.join(@@url, "/song/#{song.slug}")
      page = Faraday.new.get(url).body
      doc = Nokogiri::HTML(page)

      table = doc.at_css("#tabletwitter\\:description")

      next unless table

      table.css("tbody tr").each do |row|
        cells = row.css("td")

        upvote_count = cells[0]&.at_css(".upvote-count")&.text&.to_i || 0
        show_date = cells[1]&.at_css("a")&.[]("href")&.sub!("/setlists/?date=", "")
        location = cells[2]&.text
        track_time = cells[5]&.text

        previous_song_name = cells[6]&.at_css("a")&.text
        previous_song_slug = cells[6]&.at_css("a")&.[]("href")&.sub!("/song/", "")

        next_song_name = cells[7]&.at_css("a")&.text
        next_song_slug = cells[7]&.at_css("a")&.[]("href")&.sub!("/song/", "")

        seconds = getDuration track_time
        venue_name = location.nil? ? nil : location.split(", ")[0]

        set_songs = SetSong
                      .joins(setlist: { show: :venue })
                      .where(shows: { date: show_date })
                      .where(song_id: song.id)
                      .all

        set_songs = set_songs.where(duration: seconds)
        set_songs = set_songs.where("venues.name LIKE ?", "#{venue_name}%") unless venue_name.nil?

        if set_songs.length == 0
          puts "\t\tCould not find SetSong for #{song.id} (#{song.name}) on #{show_date} with duration #{seconds} and venue #{venue_name}"
          next
        end

        if set_songs.length > 1
          if previous_song_name.nil?
            set_songs = set_songs.where(position: 1)
          else
            previous_songs = SetSong
                              .joins(setlist: { show: :venue })
                              .joins(:song)
                              .where(shows: { date: show_date })
                              .where(song: { slug: previous_song_slug })
                              .all
            previous_songs = previous_songs.where("venues.name LIKE ?", "#{venue_name}%") unless venue_name.nil?

            if previous_songs.length == 1
              position = previous_songs.sole.position + 1
              set_songs = set_songs.where(position: position)
            else
              next_songs = SetSong
              .joins(setlist: { show: :venue })
              .joins(:song)
              .where(shows: { date: show_date })
              .where(song: { slug: next_song_slug })
              .all
              next_songs = next_songs.where("venues.name LIKE ?", "#{venue_name}%") unless venue_name.nil?

              if next_songs.length == 1
                position = next_songs.sole.position - 1
                set_songs = set_songs.where(position: position)
              end
            end
          end

          if set_songs.length > 1
            puts set_songs.to_sql
            puts "\t\tToo many SetSongs for #{song.id} (#{song.name}) on #{show_date} with duration #{seconds}, venue #{venue_name} and previous track #{previous_song_name}"
            next
          end
        end

        set_songs.sole.update(upvotes: upvote_count)
      end
    end
  end

  # Convert string e.g. "1:23" to number of seconds e.g. 83.0
  def self.getDuration(time)
    return nil if time.blank?

    parts = time.split(":")
    return nil if parts.length != 2

    minutes = parts[0].to_i
    seconds = parts[1].to_i

    minutes * 60 + seconds
  end

  def self.updateSetlists
    puts "\tUpdating setlists..."

    songfish_set_song_ids = []
    failed_years = []

    show_ids = Show.pluck(:songfishID, :id).to_h
    song_ids = Song.pluck(:songfishID, :id).to_h
    set_types = Hash.new { |h, name| h[name] = SetType.find_or_create_by(name: name) }
    transitions = Hash.new { |h, id| h[id] = Transition.find_or_create_by(songfishID: id) }

    (2010..Time.current.year).each do |year|
      puts "\t\tUpdating setlists for #{year}..."

      setlists = getSetlistsForYear(year)

      if setlists.nil?
        failed_years << year
        next
      end

      last_sets = setlists.reject { |setlist| setlist["setnumber"] == "e" }
                          .group_by { |setlist| setlist["show_id"] }
                          .transform_values { |rows| rows.map { |setlist| setlist["setnumber"].to_i }.max }

      sets = {}
      set_songs = SetSong.where(songfishID: setlists.map { |setlist| setlist["uniqueid"] }).index_by(&:songfishID)

      setlists.each do |setlist|
        songfish_set_song_ids << setlist["uniqueid"]

        song_id = song_ids[setlist["song_id"].to_i]

        next if song_id.nil?

        show_id = show_ids[setlist["show_id"].to_i]
        is_encore = setlist["setnumber"] == "e"
        setnumber = is_encore ? (last_sets[setlist["show_id"]] || 0) + 1 : setlist["setnumber"].to_i
        set = sets[[ show_id, setnumber, is_encore ]] ||= Setlist.find_or_create_by(show_id: show_id, setnumber: setnumber, is_encore: is_encore)

        set.set_type = set_types[setlist["settype"]]

        set.save!

        set_song = set_songs[setlist["uniqueid"].to_i] || SetSong.find_or_create_by(songfishID: setlist["uniqueid"])

        set_song.setlist_id = set.id
        set_song.song_id = song_id
        set_song.position = setlist["position"]
        set_song.duration = getDuration(setlist["tracktime"])
        set_song.footnote = setlist["footnote"]
        set_song.is_jamchart = setlist["isjamchart"]
        set_song.jamchart_notes = setlist["jamchart_notes"]
        set_song.is_reprise = setlist["isreprise"]
        set_song.is_verified = setlist["isverified"]
        set_song.is_recommended = setlist["isrecommended"]
        set_song.is_jam = setlist["isjam"]

        transition = transitions[setlist["transition_id"]]

        transition.separator = setlist["transition"]

        transition.save

        set_song.transition = transition

        set_song.save

        # opener	""
        # soundcheck	""
        # css_class	null
      end
    end

    if failed_years.empty?
      SetSong.where.not(songfishID: songfish_set_song_ids).destroy_all
    else
      puts "\t\tNot removing old setlist entries, as setlists for #{failed_years.join(", ")} failed to load"
    end

    Setlist.where.missing(:set_songs).delete_all

    durations = SetSong.joins(:setlist).group("setlists.show_id").sum(:duration)

    Show.find_each do |show|
      show.update(duration: durations[show.id] || 0)
    end
  end

  def self.getUploads
    url = URI.join(@@url, "/api/v2/uploads")

    conn = Faraday.new(url) do |f|
      f.response :json
    end

    response = conn.get().body

    if response["error"]
      puts "\tError getting uploads: #{response["error_message"]}"
      return []
    end

    response["data"]
  end

  def self.getSetlistsForYear(year)
    url = URI.join(@@url, "/api/v2/setlists/showyear/#{year}")

    conn = Faraday.new(url) do |f|
      f.response :json
    end

    response = conn.get().body

    if !response.is_a?(Hash) || response["error"] || !response["data"].is_a?(Array)
      puts "\tError getting #{year} setlists: #{response.is_a?(Hash) ? response["error_message"] : "unexpected response"}"
      return nil
    end

    response["data"]
  end

  def self.getPosterUrlFromWebScraper(doc)
    poster_link = doc.at_css("#setlist-card-poster-art a")
    poster_link&.attr("href")
  end

  def self.getRatings
    url = URI.join(@@url, "/charts/top-rated")
    site = Faraday.new.get(url).body
    doc = Nokogiri::HTML(site)
    table = doc.at_css("table.table.table-striped.sortable")
    return [] unless table

    table.css("tbody tr").filter_map do |row|
      cells = row.css("td")

      rating = Float(cells[0]&.text&.strip) rescue nil
      count = Integer(cells[1]&.text&.strip) rescue nil

      link = cells[2]&.at_css("a")
      show_link = link&.[]("href")

      next if rating.nil? || count.nil? || show_link.nil?

      { rating: rating, count: count, show_link: show_link.sub!("/setlists/", "") }
    end
  end

  def self.updateShows(is_replace_posters = false)
    puts "\tUpdating shows..."

    poster_uploads = getUploads.select { |u| u["upload_type"] == "poster-art" }.group_by { |u| u["show_id"] }.transform_values(&:first)
    ratings = getRatings.group_by { |r| r[:show_link] }.transform_values(&:first)

    # TODO: Don't hardcode starting year
    (2010..Time.current.year).each do |year|
      puts "\t\tUpdating shows for #{year}..."

      url = URI.join(@@url, "/api/v2/shows/show_year/#{year}")

      conn = Faraday.new(url) do |f|
        f.response :json
      end

      response = conn.get().body

      if response["error"]
        puts "\t\tError updating shows for #{year}: #{response["error_message"]}"
        next
      end

      songfish_shows = response["data"]

      setlists = getSetlistsForYear(year) || []

      songfish_shows.each do |songfish_show|
        show = Show.find_or_create_by(songfishID: songfish_show["show_id"])

        show.date = songfish_show["showdate"]
        show.venue = Venue.find_by(songfishID: songfish_show["venue_id"])

        show.tour = Tour.find_or_create_by(songfishID: songfish_show["tour_id"])
        show.tour.update(name: songfish_show["tourname"]) if show.tour.name != songfish_show["tourname"]

        show.show_tags = (songfish_show["show_tags"] || []).map do |tag_data|
          tag = ShowTag.find_or_create_by(slug: tag_data["tag_slug"])
          tag.update(name: tag_data["tag"]) if tag.name != tag_data["tag"]
          tag
        end

        show.songfishPermalink = songfish_show["permalink"]
        show.title = songfish_show["showtitle"].empty? ? nil : songfish_show["showtitle"]
        show.order = songfish_show["showorder"]

        show.artist = Artist.find_or_create_by(songfishID: songfish_show["artist_id"])

        unless show.artist.name == songfish_show["artist"]
          show.artist.name = songfish_show["artist"]
          show.artist.slug = show.artist.name.parameterize
          show.artist.save
        end

        setlist = setlists.find { |s| s["show_id"] == songfish_show["show_id"] }

        if setlist
          show.notes = setlist["shownotes"]
        end

        doc = nil

        # show.notes = setlists[0]["notes"] unless setlists.nil? or setlists.empty?

        poster_upload = poster_uploads[songfish_show["show_id"].to_s]

        if poster_upload
          show.poster_url = poster_upload["URL"]
        else
          if show.poster_url.blank? or is_replace_posters
            doc = scrapeShowPage(show) if doc.nil?
            poster_url = getPosterUrlFromWebScraper(doc)
            show.poster_url = poster_url unless poster_url.nil?
          end
        end

        rating = ratings[show.songfishPermalink]

        if rating.nil?
          doc = scrapeShowPage(show) if doc.nil?

          show.count_ratings = doc.at_css("#sf-rating-count").text.strip.to_i
          show.average_rating = show.count_ratings == 0 ? nil : doc.at_css("#sf-rating-avg").text.strip.to_f
        else
          show.count_ratings = rating[:count]
          show.average_rating = rating[:rating]
        end

        show.save
      end
    end
  end

  def self.scrapeShowPage(show)
    url = URI.join(@@url, "/setlists/#{show.songfishPermalink}")
    site = Faraday.new.get(url).body
    Nokogiri::HTML(site)
  end

  def self.loadOverrides(path)
    overrides = YAML.load_file(path)

    overrides.each do |override|
      show = Show.find_by(songfishID: override["kglwnetid"])

      next if show.nil?

      if override["ignore"] == true
        show.is_active = false
      end

      unless override["path"].blank?
        show.slug = override["path"]
      end

      show.save

      next if override["archiveids"].nil?

      override["archiveids"].each do |archiveid|
        recording = Recording.find_by(id: archiveid)
        recording.update(show_id: show.id) unless recording.nil? or recording.show_id == show.id
      end
    end
  end
end
