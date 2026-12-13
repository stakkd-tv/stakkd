require "rails_helper"

RSpec.describe ImageUploadsHelper, type: :helper do
  describe "#image_upload_layout" do
    portrait_layout = {
      width: 300..2000, height: 450..3000, ratio: "2:3",
      aspect: "aspect-2/3", grid: "grid-cols-2 md:grid-cols-3 lg:grid-cols-4", fit: "object-cover"
    }

    {
      posters: portrait_layout,
      images: portrait_layout,
      backgrounds: {
        width: 1280..3840, height: 720..2160, ratio: "16:9",
        aspect: "aspect-video", grid: "grid-cols-1 md:grid-cols-3", fit: "object-cover"
      },
      logos: {
        width: 400..3000, height: 400..3000, ratio: "1:1",
        aspect: "aspect-square", grid: "grid-cols-1 md:grid-cols-3", fit: "object-contain"
      }
    }.each do |field, expected_layout|
      context "for #{field}" do
        it "returns the dimensions and layout for a symbol field" do
          expect(helper.image_upload_layout(field)).to eq expected_layout
        end

        it "returns the dimensions and layout for a string field" do
          expect(helper.image_upload_layout(field.to_s)).to eq expected_layout
        end
      end
    end

    [:videos, "unknown"].each do |field|
      it "rejects the unsupported field #{field.inspect}" do
        expect { helper.image_upload_layout(field) }.to raise_error(KeyError)
      end
    end
  end
end
