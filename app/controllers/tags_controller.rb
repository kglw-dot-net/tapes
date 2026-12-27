class TagsController < ApplicationController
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
