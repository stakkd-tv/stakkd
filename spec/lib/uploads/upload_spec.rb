require "rails_helper"

module Uploads
  RSpec.describe Upload do
    let(:record) { FactoryBot.create(:person) }
    let(:field) { :images }
    let(:image) { Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png") }
    let(:validator_class) { Uploads::Validators::PersonImagesValidator }
    let(:uploaded_by) { FactoryBot.create(:user) }
    let(:uploader) { Upload.new(record:, field:, image:, validator_class:, uploaded_by:) }

    describe "uploader verification" do
      it "rejects an unsaved user before creating or uploading a blob" do
        expect(ActiveStorage::Blob).not_to receive(:create_and_upload!)
        expect {
          Upload.new(record:, field:, image:, validator_class:, uploaded_by: User.new)
        }.to raise_error(ActiveRecord::RecordNotFound)
      end

      it "rejects a deleted user before creating or uploading a blob" do
        uploaded_by.destroy!
        expect(ActiveStorage::Blob).not_to receive(:create_and_upload!)
        expect { uploader }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    describe "delegated methods" do
      subject { uploader }
      it { should delegate_method(:errors).to(:validator) }
      it { should delegate_method(:url).to(:blob) }
    end

    describe "#validate_and_save!" do
      context "when the upload is valid" do
        it "returns true" do
          expect(uploader.validate_and_save!).to eq true
        end

        it "attaches the image to the record" do
          uploader.validate_and_save!
          expect(record.images.count).to eq 1
        end

        it "stores the uploader when the blob is created" do
          uploader.validate_and_save!
          expect(record.images.first.blob.uploaded_by).to eq uploaded_by
        end

        context "for an internal upload without a user" do
          let(:uploaded_by) { nil }

          it "allows an unattributed blob" do
            uploader.validate_and_save!
            expect(record.images.first.blob.uploaded_by).to be_nil
          end
        end
      end

      context "when the upload is not valid" do
        let(:image) { Rack::Test::UploadedFile.new("spec/support/assets/299x449.png", "image/png") }

        it "returns false" do
          expect(uploader.validate_and_save!).to eq false
        end

        it "purges the image" do
          expect_any_instance_of(ActiveStorage::Blob).to receive(:purge)
          uploader.validate_and_save!
        end
      end
    end
  end
end
