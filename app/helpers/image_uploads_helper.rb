module ImageUploadsHelper
  PORTRAIT_UPLOAD_LAYOUT = {
    width: 300..2000, height: 450..3000, ratio: "2:3",
    aspect: "aspect-2/3", grid: "grid-cols-2 md:grid-cols-3 lg:grid-cols-4", fit: "object-cover"
  }.freeze

  IMAGE_UPLOAD_LAYOUTS = {
    posters: PORTRAIT_UPLOAD_LAYOUT,
    images: PORTRAIT_UPLOAD_LAYOUT,
    backgrounds: {
      width: 1280..3840, height: 720..2160, ratio: "16:9",
      aspect: "aspect-video", grid: "grid-cols-1 md:grid-cols-3", fit: "object-cover"
    },
    logos: {
      width: 400..3000, height: 400..3000, ratio: "1:1",
      aspect: "aspect-square", grid: "grid-cols-1 md:grid-cols-3", fit: "object-contain"
    }
  }.freeze

  def image_upload_layout(field)
    IMAGE_UPLOAD_LAYOUTS.fetch(field.to_sym)
  end
end
