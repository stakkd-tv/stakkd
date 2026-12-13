module HasGalleries
  extend ActiveSupport::Concern

  GALLERY_FALLBACKS = {
    posters: "2:3.png",
    backgrounds: "16:9.png",
    logos: "1:1.png",
    videos: "16:9.png",
    images: "2:3.png"
  }

  VARIANTS = {
    medium: 250,
    small: 160,
    thumb: 50
  }

  included do
    class_attribute :available_galleries, default: []
  end

  def image_gallery(field, viewer: nil)
    Galleries::Images.new(self, field, viewer:)
  end

  class_methods do
    def has_galleries(*galleries)
      raise ArgumentError, "Gallery can only be one of: #{GALLERY_FALLBACKS.keys.join(", ")}" unless galleries.all? { valid_gallery?(it) }
      galleries -= available_galleries
      self.available_galleries += galleries
      videos = galleries.delete(:videos)
      if videos
        has_many :videos, as: :record, dependent: :destroy
      end

      galleries.each do |gallery|
        has_many_attached gallery do |attachable|
          VARIANTS.each do |variant, size|
            dimensions = restrict_height?(gallery) ? [nil, size] : [size, nil]
            attachable.variant variant, resize_to_limit: dimensions
          end
        end

        define_method(gallery) do
          super().extend(DetachGallery)
        end

        define_method(gallery.to_s.singularize) do |variant: nil, use_fallback: true|
          fallback = use_fallback ? GALLERY_FALLBACKS[gallery] : nil
          image = image_gallery(gallery).ranked.first
          image = image.variant(variant) if image && variant
          image || fallback
        end
      end
    end

    private

    def valid_gallery?(gallery)
      GALLERY_FALLBACKS.key?(gallery)
    end

    def restrict_height?(gallery)
      gallery == :backgrounds
    end
  end
end
