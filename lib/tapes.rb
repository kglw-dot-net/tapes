module Tapes
  def self.setDefaults
    puts "For each show without a slug, if there is only one show with the same date, set the slug to date in YYYY-MM-DD format"
    Show.where(slug: [ nil, "" ])
      .where(is_active: nil)
      .find_each do |show|
      next if Show.where(date: show.date).count > 1
      show.update(slug: show.date.strftime("%Y-%m-%d"))
    end

    puts "If there are multiple active shows with the same slug, set them both to is_active: nil"
    Show.where.not(slug: [ nil, "" ])
      .where(is_active: true)
      .group(:slug)
      .having("COUNT(*) > 1")
      .find_each do |show|
      Show.where(slug: show.slug)
        .where(is_active: true)
        .update_all(is_active: nil)
    end

    puts "Matching recordings to shows based on dates..."
    Recording.where(show_id: nil)
      .where(is_active: nil)
      .find_each do |recording|
      shows = Show.where(date: recording.recorded_at)
        .where(is_active: true)
        .or(Show.where(date: recording.recorded_at).where(is_active: nil))
      next if shows.count != 1
      recording.update(show_id: shows.sole.id)
    end

    puts "Setting default recording formats..."
    Recording
      .where(preferred_format: [ nil, "" ])
      .where(is_active: nil)
      .joins(:recording_files)
      .where("LOWER(recording_files.name) LIKE ? OR LOWER(recording_files.name) LIKE ?", "%.mp3", "%.m4a")
      .distinct
      .find_each do |recording|
      if recording.recording_files.where("LOWER(name) LIKE ?", "%mp3").exists?
        puts "\tSetting default recording format for recording #{recording.id} to MP3..."
        recording.update(preferred_format: "MP3")
      else
        if recording.recording_files.where("LOWER(name) LIKE ?", "%m4a").exists?
          puts "\tSetting default recording format for recording #{recording.id} to M4A..."
          recording.update(preferred_format: "M4A")
        end
      end
    end

    puts "Setting LMA recordings active..."
    Recording.where(is_lma: true)
      .where.not(preferred_format: [ nil, "" ])
      .where.not(show_id: nil)
      .where.not(recording_type_id: nil)
      .where(is_active: nil)
      .find_each do |recording|
      recording.is_active = true
      recording.save
    end

    puts "Setting community audio uploads active..."
    Recording.where(is_lma: false)
      .where.not(preferred_format: nil)
      .where.not(show_id: nil)
      .where.not(recording_type_id: nil)
      .where(is_active: nil)
      .find_each do |recording|
      showLMAUploads = Recording.where(show_id: recording.show_id)
        .where(is_lma: true)

      # If this community audio upload is already active, only deactivate it once the LMA upload is active
      if recording.is_active
        showLMAUploads = showLMAUploads.where(is_active: true)
      end

      recording.is_active = !showLMAUploads.exists?

      recording.save
    end

    puts "Resetting active shows with no active recordings..."
    Show.where(is_active: true)
      .where.not(id: Recording.where(is_active: true).where.not(show_id: nil).select(:show_id))
      .update_all(is_active: nil)

    puts "Setting shows active..."
    Show.where(is_active: nil)
      .where.not(slug: [ nil, "" ])
      .joins(:recordings)
      .where("recordings.is_active = ?", true)
      .distinct
      .find_each do |show|
      shows_with_same_slug = Show.where(slug: show.slug).count
      next if shows_with_same_slug > 1
      show.update(is_active: true)
    end
  end

  def self.setShowColors
    shows = Show.includes(venue: :country).where.not(date: nil).order(:date).to_a

    getShowRuns(shows).each do |run|
      pending = run.select { |show| show.color.nil? && show.poster_url.present? }
      next if pending.empty?

      candidates = run.map do |show|
        next [ { rgb: parseColor(show.color), score: 1.0 } ].select { |c| c[:rgb] } unless pending.include?(show)

        puts "\tGetting colors for show #{show.slug || show.id}..."
        pixels = getPosterPixels(show.poster_url)
        pixels.nil? ? [] : posterColorCandidates(pixels)
      end

      run.zip(pickDistinctColors(candidates)).each do |show, rgb|
        next if rgb.nil? || !pending.include?(show)

        puts "\tSetting color for show #{show.slug || show.id} to #{rgb.join(",")}..."
        show.update(color: rgb.join(","))
      end
    end
  end

  def self.getShowRuns(shows)
    state_countries = %w[USA Canada Australia]

    places = shows.group_by do |show|
      venue = show.venue
      place = state_countries.include?(venue&.country&.name) ? venue&.region.presence || venue&.city : venue&.city
      [ show.artist_id, venue&.country_id, place ]
    end

    places.values.flat_map do |group|
      group.slice_when { |a, b| (b.date - a.date).to_i > 2 }.to_a
    end
  end

  def self.pickDistinctColors(candidate_lists)
    options = candidate_lists.map do |candidates|
      top = candidates.first&.fetch(:score).to_f
      candidates.first(4).map { |c| [ c[:rgb], top.positive? ? c[:score] / top : 0.0 ] }
    end

    best_total = -Float::INFINITY
    best = nil

    search = lambda do |i, chosen, total|
      if i == options.size
        best_total, best = total, chosen if total > best_total
        return
      end

      return search.(i + 1, chosen + [ nil ], total) if options[i].empty?

      options[i].each do |rgb, score|
        penalty = chosen.each_with_index.sum do |other, j|
          other && getColorDistance(rgb, other) < 0.12 ? 2.0 / (i - j) : 0
        end
        search.(i + 1, chosen + [ rgb ], total + score - penalty)
      end
    end

    search.(0, [], 0.0)
    best
  end

  def self.getColorDistance(rgb_a, rgb_b)
    a, b = [ rgb_a, rgb_b ].map do |rgb|
      lightness, chroma, hue = getOklch(rgb)
      [ lightness, chroma * Math.cos(hue * Math::PI / 180), chroma * Math.sin(hue * Math::PI / 180) ]
    end

    Math.sqrt(a.zip(b).sum { |x, y| (x - y)**2 })
  end

  # "r,g,b" or "r, g, b" to [r, g, b], or nil if it isn't a valid colour
  def self.parseColor(color)
    match = color.to_s.match(/\A\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\z/)
    rgb = match&.captures&.map(&:to_i)
    rgb if rgb&.all? { |c| c <= 255 }
  end

  def self.getPosterColor(url)
    pixels = getPosterPixels(url)
    return nil if pixels.nil?

    pickPosterColor(pixels)
  end

  def self.getPosterPixels(url)
    return nil if url.nil?

    uri = URI.parse(url)
    return nil unless uri.is_a?(URI::HTTP) or uri.is_a?(URI::HTTPS)

    response = Net::HTTP.get_response(uri)
    return nil unless response.is_a?(Net::HTTPSuccess)

    image = MiniMagick::Image.read(response.body)

    image.format("png") do |c|
      c.colorspace "sRGB"
      c.resize "120x120>"
    end

    image.get_pixels
  ensure
    image&.destroy!
  end

  POSTER_HUE_BIN_DEGREES = 10
  POSTER_MIN_CHROMA = 0.08

  def self.pickPosterColor(rows)
    posterColorCandidates(rows).first&.fetch(:rgb)&.join(",")
  end

  def self.posterColorCandidates(rows)
    height = rows.size
    width = rows.first&.size.to_i
    return [] if height.zero? || width.zero?

    # Weight each pixel towards the centre
    pixels = rows.each_with_index.flat_map do |row, y|
      row.each_with_index.map do |rgb, x|
        dx = (x + 0.5) / width - 0.5
        dy = (y + 0.5) / height - 0.5
        lightness, chroma, hue = getOklch(rgb)
        { rgb: rgb, lightness: lightness, chroma: chroma, hue: hue, weight: Math.exp(-(dx**2 + dy**2) / (2 * 0.25**2)) }
      end
    end

    # B&W posters -> pure black or white
    if pixels.count { |p| p[:chroma] >= 0.04 } < pixels.size * 0.05
      dark = pixels.count { |p| p[:lightness] < 0.5 }
      return [ { rgb: dark >= pixels.size * 0.5 ? [ 0, 0, 0 ] : [ 255, 255, 255 ], score: 1.0 } ]
    end

    colourful = pixels.select { |p| p[:chroma] >= POSTER_MIN_CHROMA && p[:lightness] >= 0.25 }
    return [ { rgb: mostCommonMidTone(pixels), score: 1.0 } ] if colourful.size < pixels.size * 0.01

    # Split the colourful pixels into hue families (e.g. all the shades of one ink), by building a hue
    # histogram and assigning each hue bin to the peak it climbs to
    bins = 360 / POSTER_HUE_BIN_DEGREES
    bin_of = ->(p) { (p[:hue] / POSTER_HUE_BIN_DEGREES).floor % bins }

    histogram = Array.new(bins, 0.0)
    colourful.each { |p| histogram[bin_of[p]] += p[:weight] }
    smoothed = (0...bins).map { |i| histogram[(i - 1) % bins] * 0.25 + histogram[i] * 0.5 + histogram[(i + 1) % bins] * 0.25 }

    peak_of = (0...bins).map do |bin|
      loop do
        neighbour = [ (bin - 1) % bins, (bin + 1) % bins ].max_by { |i| smoothed[i] }
        break bin if smoothed[neighbour] <= smoothed[bin]
        bin = neighbour
      end
    end

    total_weight = pixels.sum { |p| p[:weight] }

    # The best family covers the most of the poster (centre-weighted) with the strongest, brightest colour
    colourful.group_by { |p| peak_of[bin_of[p]] }.values.map do |family|
      weight = family.sum { |p| p[:weight] }
      chroma = family.sum { |p| p[:chroma] * p[:weight] } / weight
      lightness = family.sum { |p| p[:lightness] * p[:weight] } / weight

      { rgb: familyShade(family), score: weight / total_weight * chroma * lightness }
    end.sort_by { |candidate| -candidate[:score] }
  end

  # The shade of a hue family that pops most: the most vivid and bright lightness band that isn't just a
  # few pixels, then the more colourful half of it
  def self.familyShade(family)
    bands = family.group_by { |p| (p[:lightness] * 10).floor }.values.select { |band| band.size >= family.size * 0.1 }
    bands = [ family ] if bands.empty?

    shade = bands.max_by { |band| band.sum { |p| p[:chroma] } * band.sum { |p| p[:lightness] } / band.size**2 }
    shade = shade.max_by([ shade.size / 2, 1 ].max) { |p| p[:chroma] }

    shade.map { |p| p[:rgb] }.transpose.map { |channel| (channel.sum.to_f / channel.size).round }
  end

  # Most common colour that isn't near-black or near-white, for posters with colour but nothing vivid
  def self.mostCommonMidTone(pixels)
    mid_tones = pixels.select { |p| p[:lightness].between?(0.3, 0.9) }
    mid_tones = pixels if mid_tones.empty?

    mid_tones.map { |p| p[:rgb].map { |c| c / 16 * 16 + 8 } }.tally.max_by { |_, count| count }.first
  end

  # OKLCH lightness (0-1), chroma (0 to ~0.37) and hue (degrees) of an sRGB colour
  def self.getOklch(rgb)
    r, g, b = rgb.map { |x| x /= 255.0; x <= 0.04045 ? x / 12.92 : ((x + 0.055) / 1.055)**2.4 }

    l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)

    lightness = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    b = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s

    [ lightness, Math.hypot(a, b), Math.atan2(b, a) * 180 / Math::PI % 360 ]
  end

  def self.importAlbums(path)
    ymlalbums = YAML.load_file(path)

    ymlalbums.each do |ymlalbum|
      puts "Loading album #{ymlalbum["title"]}..."

      album = Album.find_or_create_by(title: ymlalbum["title"])

      album.update(
        year: ymlalbum["year"],
        cover_art_url: ymlalbum["image"],
      )

      ymlalbum["songs"].each do |ymlsong|
        song = Song.find_by!(songfishID: ymlsong)
        song.update(album_id: album.id)
      end
    end
  end

  def self.calculateWeightedRatings
    minimum_ratings = Show.average(:count_ratings)
    all_shows_mean_rating = Show.where.not(average_rating: nil).average(:average_rating)

    Show.all.each do |show|
      show.bayesian_rating = show.average_rating.nil? ? nil : Bayesian.calculate(show.average_rating, show.count_ratings, minimum_ratings, all_shows_mean_rating)
      show.save
    end
  end
end
