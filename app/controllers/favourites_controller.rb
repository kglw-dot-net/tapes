class FavouritesController < ApplicationController
  def index
  end

  def shows
    @shows = Show
               .includes(:recordings, venue: :country)
               .where(slug: Array(params[:slugs]), is_active: true)
               .order(:date)
               .load

    @tours = Tour.where(id: @shows.map(&:tour_id), is_real: true).count

    render turbo_stream: turbo_stream.update("favourites", partial: "favourites/listing")
  end
end
