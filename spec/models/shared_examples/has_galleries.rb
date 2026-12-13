shared_examples "a model with galleries" do |factory, galleries|
  describe "attached galleries" do
    if galleries.include?(:videos)
      it { should have_many(:videos).dependent(:destroy) }
    end
    (galleries - [:videos]).each do |gallery|
      it { should have_many_attached(gallery) }
    end
  end

  (galleries - [:videos]).each do |gallery|
    describe "#image_gallery for #{gallery}" do
      it "loads the requested field with its viewer's votes" do
        object = FactoryBot.create(factory)
        object.public_send(gallery).attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
        attachment = object.public_send(gallery).attachments.sole
        viewer = FactoryBot.create(:user)
        attachment.reactions.create!(user: viewer, kind: :like)

        images = object.image_gallery(gallery, viewer:)

        expect(images.field).to eq(gallery)
        expect(images.ranked).to eq([attachment])
        expect(images.summaries).to eq(attachment => {counts: {"like" => 1}, selection: "like"})
      end
    end

    describe "##{gallery.to_s.singularize}" do
      context "when there are no #{gallery}" do
        context "when use_fallback is true" do
          it "returns the fallback asset" do
            object = FactoryBot.create(factory)
            expect(object.send(gallery.to_s.singularize)).to eq HasGalleries::GALLERY_FALLBACKS[gallery]
          end
        end

        context "when use_fallback is false" do
          it "returns nil" do
            object = FactoryBot.create(factory)
            expect(object.send(gallery.to_s.singularize, use_fallback: false)).to be_nil
          end
        end
      end

      context "when there are #{gallery}" do
        let(:object) do
          FactoryBot.create(factory, gallery => [
            Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"),
            Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")
          ])
        end
        let(:first) { object.public_send(gallery).attachments.order(:id).first }
        let(:winner) { object.public_send(gallery).attachments.order(:id).last }

        it "keeps the first attachment when no images have votes" do
          expect(object.public_send(gallery.to_s.singularize)).to eq(first)
        end

        context "when a later image ranks first" do
          before { winner.reactions.create!(user: FactoryBot.create(:user), kind: :like) }

          it "returns the highest-ranked attachment" do
            expect(object.public_send(gallery.to_s.singularize)).to eq(winner)
          end

          HasGalleries::VARIANTS.each_key do |variant|
            it "returns the #{variant} variant of the highest-ranked attachment" do
              result = object.public_send(gallery.to_s.singularize, variant:)

              expect(result).to be_a(ActiveStorage::VariantWithRecord)
              expect(result.blob).to eq(winner.blob)
              expect(result.variation.digest).to eq(winner.variant(variant).variation.digest)
            end
          end
        end
      end
    end
  end

  describe "#available_galleries" do
    it "returns the available galleries" do
      object = FactoryBot.create(factory)
      expect(object.available_galleries).to eq galleries
    end
  end
end
