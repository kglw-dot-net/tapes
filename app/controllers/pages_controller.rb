class PagesController < ApplicationController
  def get_hero_photos
    [
      { url: "https://images.kglw.net/MxtbhSr.jpeg", slug: "2022-05-22", vPosition: 42, credit: "Mason D, 2022-05-22 @ Millvale PA, USA" },
      { url: "https://images.kglw.net/9ZkIXqu.jpeg", slug: "2022-10-15", vPosition: 66, credit: "PurpleMoustache, 2022-10-15 @ Chicago IL, USA" },
      { url: "https://images.kglw.net/zpHsooR.jpeg", slug: "2022-10-15", vPosition: 80, credit: "TimelandIsWacky, 2022-10-15 @ Chicago IL, USA" },
      { url: "https://images.kglw.net/McaDBtQ.jpeg", slug: "2022-10-15", vPosition: 67, credit: "TimelandIsWacky, 2022-10-15 @ Chicago IL, USA" },
      { url: "https://images.kglw.net/GdfqPya.jpeg", slug: "2023-06-12", vPosition: 69, credit: "TimelandIsWacky, 2023-06-12 @ Chicago IL, USA" },
      { url: "https://images.kglw.net/fdF9Eih.jpeg", slug: "2023-06-12", vPosition: 65, credit: "TimelandIsWacky, 2023-06-12 @ Chicago IL, USA" },
      { url: "https://images.kglw.net/Lcmqy3R.jpeg", slug: "2023-06-13", vPosition: 80, credit: "TimelandIsWacky, 2023-06-13 @ Chicago IL, USA" },
      { url: "https://images.kglw.net/7SeKDAf.jpeg", slug: "2023-06-13", vPosition: 52, credit: "TimelandIsWacky, 2023-06-13 @ Chicago IL, USA" },
      # { url: "https://images.kglw.net/iitPRcK.jpeg", slug: "2023-08-22", vPosition: 35, credit: "Jakov Šafran, 2023-08-22 @ Padua, IT" },
      # { url: "https://images.kglw.net/zYad5tv.jpg",  slug: "2023-08-22", vPosition: 41, credit: "Jakov Šafran, 2023-08-22 @ Padua, IT" },
      { url: "https://images.kglw.net/67r4c2o.jpeg", slug: "2024-05-22", vPosition: 24, credit: "ToraTapes, 2024-05-22 @ Hamburg, DEU" },
      { url: "https://images.kglw.net/EwOzwvQ.jpeg", slug: "2024-05-22", vPosition: 30, credit: "ToraTapes, 2024-05-22 @ Hamburg, DEU" },
      { url: "https://images.kglw.net/rZMIv1D.jpeg", slug: "2024-05-23", vPosition: 79, credit: "ToraTapes, 2024-05-23 @ Amsterdam, NL" },
      { url: "https://images.kglw.net/3GSPnAv.jpeg", slug: "2024-05-23", vPosition: 44, credit: "ToraTapes, 2024-05-23 @ Amsterdam, NL" },
      { url: "https://images.kglw.net/k5UuLsK.jpeg", slug: "2024-05-23", vPosition: 69, credit: "ToraTapes, 2024-05-23 @ Amsterdam, NL" },
      { url: "https://images.kglw.net/XAiaTWu.jpeg", slug: "2024-08-16", vPosition: 36, credit: "Frytography3540, 2024-08-16 @ Queens NY, USA" },
      { url: "https://images.kglw.net/vPTUIjH.jpeg", slug: "2024-08-19", vPosition: 65, credit: "Shan Horan, 2024-08-19 @ Boston MA USA" },
      { url: "https://images.kglw.net/co2LcZx.jpeg", slug: "2024-08-20", vPosition: 55, credit: "Mark Davidson, 2024-08-20 @ Portland ME, USA" },
      { url: "https://images.kglw.net/95r8DHS.jpeg", slug: "2024-08-20", vPosition: 60, credit: "Mark Davidson, 2024-08-20 @ Portland ME, USA" },
      { url: "https://images.kglw.net/mARaZSM.jpeg", slug: "2024-08-20", vPosition: 72, credit: "Mark Davidson, 2024-08-20 @ Portland ME, USA" },
      { url: "https://images.kglw.net/T72u04p.jpeg", slug: "2024-08-20", vPosition: 40, credit: "Mark Davidson, 2024-08-20 @ Portland ME, USA" },
      { url: "https://images.kglw.net/3LM4wSW.jpeg", slug: "2024-08-27", vPosition: 23, credit: "David Avidan, 2024-08-27 @ Philadelphia PA, USA" },
      { url: "https://images.kglw.net/702gWrN.jpeg", slug: "2024-08-27", vPosition: 44, credit: "David Avidan, 2024-08-27 @ Philadelphia PA, USA" },
      { url: "https://images.kglw.net/cZ7H1s4.jpeg", slug: "2024-08-27", vPosition: 53, credit: "David Avidan, 2024-08-27 @ Philadelphia PA, USA" },
      { url: "https://images.kglw.net/RPfFQnm.jpeg", slug: "2024-08-27", vPosition: 20, credit: "David Avidan, 2024-08-27 @ Philadelphia PA, USA" },
      { url: "https://images.kglw.net/sQKrODS.jpeg", slug: "2024-08-27", vPosition: 55, credit: "Joe Lugo, 2024-08-27 @ Philadelphia PA, USA" },
      { url: "https://images.kglw.net/LI2y3ZI.jpeg", slug: "2024-08-28", vPosition: 42, credit: "Elliot Crotteau, 2024-08-28 @ Richmond VA, USA" },
      { url: "https://images.kglw.net/nWPCl6C.jpeg", slug: "2024-08-28", vPosition: 50, credit: "Elliot Crotteau, 2024-08-28 @ Richmond VA, USA" },
      { url: "https://images.kglw.net/sOYEmqF.jpeg", slug: "2024-08-28", vPosition: 42, credit: "Elliot Crotteau, 2024-08-28 @ Richmond VA, USA" },
      { url: "https://images.kglw.net/D9qgiYX.jpeg", slug: "2024-09-01", vPosition: 40, credit: "the.bread.photography, 2024-09-01 @ Chicago IL, USA" },
      { url: "https://images.kglw.net/FprUDnN.jpeg", slug: "2024-09-01", vPosition: 50, credit: "the.bread.photography, 2024-09-01 @ Chicago IL, USA" },
      { url: "https://images.kglw.net/4GRF3Qw.jpeg", slug: "2024-09-01", vPosition: 68, credit: "the.bread.photography, 2024-09-01 @ Chicago IL, USA" },
      { url: "https://images.kglw.net/z4tBeEr.jpeg", slug: "2024-09-01", vPosition: 70, credit: "the.bread.photography, 2024-09-01 @ Chicago IL, USA" },
      { url: "https://images.kglw.net/r0XieGb.jpeg", slug: "2024-09-09late", vPosition: 53, credit: "lucid, 2024-09-09 @ Morrison CO, USA" },
      { url: "https://images.kglw.net/Dlvl9z6.jpeg", slug: "2024-09-09early", vPosition: 50, credit: "Kevin Kenly, 2024-09-09 @ Red Rocks, USA" },
      { url: "https://images.kglw.net/9nKT99B.jpeg", slug: "2024-09-09late", vPosition: 43, credit: "Bret Koons, 2024-09-09 @ Red Rocks, USA" },
      { url: "https://images.kglw.net/qk4PHM2.jpeg", slug: "2024-09-14", vPosition: 30, credit: "Theo Bahner, 2024-09-14 @ The Gorge, USA" },
      { url: "https://images.kglw.net/khDmosK.jpeg", slug: "2024-09-14", vPosition: 64, credit: "Theo Bahner, 2024-09-14 @ The Gorge, USA" },
      { url: "https://images.kglw.net/JYiu7TH.jpeg", slug: "2024-11-03", vPosition: 33, credit: "Axe, 2024-11-03 @ Paso Robles CA, USA" },
      { url: "https://images.kglw.net/K2aNZr1.jpeg", slug: "2024-11-03", vPosition: 70, credit: "Axe, 2024-11-03 @ Paso Robles CA, USA" },
      { url: "https://images.kglw.net/PD3UNxn.jpeg", slug: "2024-11-04", vPosition: 40, credit: "Axe, 2024-11-04 @ Stanford CA, USA" },
      { url: "https://images.kglw.net/LLXzXWk.jpeg", slug: "2024-11-04", vPosition: 60, credit: "Axe, 2024-11-04 @ Stanford CA, USA" },
      { url: "https://images.kglw.net/lIxdgPN.jpeg", slug: "2024-11-10", vPosition: 20, credit: "/u/roadhogmtn, 2024-11-10 @ Albuquerque NM, USA" },
      { url: "https://images.kglw.net/DJz1gnQ.jpeg", slug: "2024-09-14", vPosition: 67, credit: "photon.obscura, 2024-09-14 @ The Gorge, George WA, USA" },
      { url: "https://images.kglw.net/nzJDFgv.jpeg", slug: "2024-11-02", vPosition: 100, credit: "photon.obscura, 2024-11-02 @ San Diego CA, USA" },
      { url: "https://images.kglw.net/FoOvMtm.jpeg", slug: "2024-11-03", vPosition: 75, credit: "photon.obscura, 2024-11-03 @ Paso Robles CA, USA" },
      { url: "https://images.kglw.net/zpxt05W.jpeg", slug: "2024-11-04", vPosition: 45, credit: "photon.obscura, 2024-11-04 @ The Frost, Stanford CA, USA" },
      { url: "https://images.kglw.net/tdiJzr9.jpeg", slug: "2024-11-06", vPosition: 70, credit: "photon.obscura, 2024-11-06 @ San Francisco CA, USA" },
      { url: "https://images.kglw.net/riZG18C.jpeg", slug: "2024-11-19", vPosition: 80, credit: "photon.obscura, 2024-11-19 @ Atlanta GA, USA" },
      { url: "https://images.kglw.net/MPKk3d2.jpeg", slug: "2025-05-19", vPosition: 50, credit: "saffron, 2025-05-19 @ Lisbon, Portugal" },
      { url: "https://images.kglw.net/CQDZY9p.jpeg", slug: "2025-05-19", vPosition: 44, credit: "saffron, 2025-05-19 @ Lisbon, Portugal" },
      { url: "https://images.kglw.net/9DOzZ99.jpeg", slug: "2025-05-19", vPosition: 50, credit: "saffron, 2025-05-19 @ Lisbon, Portugal" },
      { url: "https://images.kglw.net/KGLWnet_06112025_Tilburg_Poppodium-HU8A8092.jpg", slug: "2025-11-06", vPosition: 25, credit: "dandy_gonna_wallop, 2025-11-06 @ Tilburg, Netherlands" }
    ]
  end

  def home
    @shows_per_card = 6

    # Get the most recent n shows
    @most_recent_shows = Searcher.most_recent_shows.limit(@shows_per_card)

    # Get the latest added n shows
    @recently_uploaded_shows = Searcher.archival_uploads.limit(@shows_per_card)

    # Get n shows from today's date
    # e.g. if today is 2024-12-26, get all shows with on December 26th regardless of year
    @today_shows = Searcher.today_shows.limit(@shows_per_card)

    @top_shows = Searcher.top_shows.limit(@shows_per_card)

    # Get n random shows
    # No real need to exclude posterless shows, just looks nicer on the front page
    # First impressions and all that

    exclude_from_random_shows = @most_recent_shows.map(&:id) +
                                @today_shows.map(&:id) +
                                @recently_uploaded_shows.map(&:id) +
                                @top_shows.map(&:id)

    @random_shows = Show
      .includes(venue: :country)
      .includes(:recordings)
      .where(is_active: true)
      .where.not(poster_url: nil)
      .where.not(id: exclude_from_random_shows)
      .order(Arel.sql("RANDOM()"))
      .limit(@shows_per_card)

    stats = Searcher.stats

    @latest_year = stats[:latest_year]
    @earliest_year = stats[:earliest_year]

    @total_shows = stats[:total_shows]
    @total_recordings = stats[:total_recordings]
    @hours = stats[:hours]
    @minutes = stats[:minutes]
    @sbd_count = stats[:sbd_count]
    @aud_count = stats[:aud_count]

    @hero_photo = get_hero_photos.sample
    @hero_photo[:credit] = @hero_photo[:credit].sub(", ", ", <a class='link link-hover link-primary' href='/#{@hero_photo[:slug]}'>") + "</a>"
  end

  def hero_photos
    @hero_photos = get_hero_photos

    render json: @hero_photos
  end

  def about
  end
end
