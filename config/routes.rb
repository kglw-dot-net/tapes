require "date"

Rails.application.routes.draw do
  mount Scalar::UI, at: "/api/docs"
  mount Rswag::Api::Engine => "/swagger"

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # iOS universal links / Android app links
  get ".well-known/apple-app-site-association" => "well_known#apple_app_site_association", format: false
  get ".well-known/assetlinks.json" => "well_known#assetlinks", format: false

  # Application controller

  get "feed.xml" => "application#feed", defaults: { format: "xml" }

  # Pages controller

  root "pages#home"

  get "about" => "pages#about"

  # Discography controller

  get "songs" => "songs#index"
  get "songs/:slug" => "songs#song", constraints: lambda { |request|
    Song.where(slug: request.params[:slug]).exists?
  }

  # Venues controller

  get "venues" => "venues#index"

  get "venues/:country" => "venues#country", constraints: lambda { |request|
    Country.where(slug: request.params[:country]).exists?
  }

  get "venues/:country/:slug" => "venues#venue"
  get "venues/:country/:slug/random" => "venues#random"

  # Tags controller

  get "tags" => "tags#index"
  get "tags/random" => "tags#random"
  get "tags/:slug/random" => "tags#random"
  get "tags/:slug" => "tags#tag", constraints: lambda { |request|
    slug = request.params[:slug]
    Rails.cache.fetch("show_tag_slug_exists_#{slug}", expires_in: 2.hours) do
      ShowTag.exists?([ "slug = ?", slug.downcase ])
    end
  }

  # Notables controller

  get "notables/20-minute-jams" => "notables#twenty_minute_jams"
  get "notables/curated" => "notables#curated"
  get "notables/upvoted" => "notables#upvoted"

  # get "notables" => "notables#index"
  # get "notables/longest-shows" => "notables#longest_shows"
  # get "notables/shortest-shows" => "notables#shortest_shows"
  # get "notables/most-songs" => "notables#most_songs"
  # get "notables/least-songs" => "notables#least_songs"

  # Settings controller

  get "settings" => "settings#index"

  # Favourites controller

  get "favourites" => "favourites#index"

  # Search controller

  get "search" => "search#index"

  # Artists controller
  get "artists/random" => "artists#random"
  get "artists/:id/random" => "artists#random"
  resources "artists", only: [ :index, :show ]

  # API

  get "api" => "api#docs"

  get "api/v1/shows.json" => "api#shows"
  get "api/v1/shows/:id.json" => "api#show"
  get "api/v1/hero_photos.json" => "pages#hero_photos"
  get "api/v1/search" => "api#search"
  get "api/v1/years.json" => "api#years"
  get "api/v1/stats.json" => "api#stats"

  get "api/v1/venues.json" => "api#venues"
  get "api/v1/venues" => "api#venues"

  get "api/v1/countries.json" => "api#countries"

  get "api/v1/artists.json" => "api#artists"
  get "api/v1/tapers.json" => "api#tapers"

  get "api/v1/recording_types.json" => "api#recording_types"
  get "api/v1/set_types.json" => "api#set_types"
  get "api/v1/show_tags.json" => "api#show_tags"

  get "api/v1/notables/curated.json" => "api#curated"
  get "api/v1/notables/upvoted.json" => "api#upvoted"

  get "api/v1/songs.json" => "api#songs"
  get "api/v1/songs/:slug.json" => "api#song"
  get "api/v1/albums.json" => "api#albums"

  # Shows controller

  get "archival" => "shows#archival"
  get "top" => "shows#top"
  get "years" => "shows#years"
  get "months" => "shows#months"

  month = /#{Date::MONTHNAMES.compact.join("|")}/i
  day = /\d{1,2}/

  get "random" => "shows#random"
  get ":year/random" => "shows#random", constraints: { year: /\d{4}/ }
  get ":month/random" => "shows#random", constraints: { month: }
  get ":month/:date/random" => "shows#random", constraints: { month:, date: day }
  get ":year" => "shows#year", constraints: { year: /\d{4}/ }
  get ":month" => "shows#month", constraints: { month: }
  get ":month/:date" => "shows#date", constraints: { month:, date: day }
  get "today/:month/:date" => "shows#today", constraints: { month:, date: day }
  get ":slug" => "shows#show", as: :show
  get ":slug/partials/featured" => "shows#featured"
  get ":slug/embed" => "shows#embed"
end
