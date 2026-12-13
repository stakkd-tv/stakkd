class GalleriesController < ApplicationController
  include Polymorphism::NestedRoutes
  include Polymorphism::Relatable

  before_action :require_gallery

  def images
    @gallery = @relatable.image_gallery(action_name.to_sym, viewer: current_user)
  end
  alias_method :posters, :images
  alias_method :backgrounds, :images
  alias_method :logos, :images

  def videos
    @videos = @relatable.videos
  end

  private

  def associations_to_load
    (params[:action] == "videos") ? [:videos] : []
  end

  def require_gallery
    head :not_found unless @relatable.available_galleries.include?(action_name.to_sym)
  end
end
