require "rails_helper"

RSpec.describe Report, type: :model do
  let(:reporter) { FactoryBot.create(:user, :confirmed) }
  let(:record) { FactoryBot.create(:franchise) }
  let(:comment) { record.comments.create!(user: reporter, body: "A comment") }
  let(:image) do
    record.posters.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
    record.posters.attachments.last
  end

  def submission(target = record, reason: "other")
    described_class.new(reporter:, reportable: target, reason:)
  end

  describe "associations" do
    it { should belong_to(:reportable).optional }
    it { should belong_to(:reporter).class_name("User").without_validating_presence }
    it { should belong_to(:reviewer).class_name("User").optional }

    it "retains open and closed reports when the reporter deletes their account" do
      open_report = FactoryBot.create(:report, reporter:)
      closed_report = FactoryBot.create(:report, :dismissed, reporter:, context: "Details")
      reporter.destroy!

      expect(open_report.reload).to have_attributes(reporter_id: nil, status: "open")
      expect(open_report).to be_valid
      expect(closed_report.reload).to have_attributes(reporter_id: nil, status: "dismissed", context: "Details")
      expect(closed_report).to be_valid
    end

    it "preserves a manual decision when the reviewer deletes their account" do
      report = FactoryBot.create(:report, :resolved, internal_note: "Fixed")
      reviewed_at = report.reviewed_at
      report.reviewer.destroy!

      expect(report.reload).to have_attributes(reviewer_id: nil, status: "resolved", reviewed_at:,
        internal_note: "Fixed", automatically_resolved: false)
      expect(report).to be_valid
    end
  end

  describe "validations" do
    subject(:report) { submission }

    it { should validate_inclusion_of(:status).in_array(%w[open resolved dismissed]) }

    context "with a new report" do
      it "defaults to open and allows optional context" do
        expect(report).to have_attributes(status: "open", context: nil, reviewed_at: nil, reviewer_id: nil)
        expect(report).to be_valid
        report.context = "More details"
        expect(report).to be_valid
      end

      it "requires a reporter" do
        report.reporter = nil
        expect(report).not_to be_valid
        expect(report.errors[:reporter]).to be_present
      end

      it "rejects an unsaved reporter" do
        report.reporter = FactoryBot.build(:user, :confirmed)
        expect(report).not_to be_valid
      end

      it "rejects an unconfirmed reporter" do
        report.reporter = FactoryBot.create(:user)
        expect(report).not_to be_valid
      end

      it "rejects a banned reporter" do
        reporter.ban!(reason: "Spam")
        expect(report).not_to be_valid
      end
    end

    context "with a reportable target" do
      %i[movie show season episode person company franchise].each do |type|
        it "accepts a #{type}" do
          expect(submission(FactoryBot.create(type), reason: "incorrect_information")).to be_valid
        end
      end

      it "rejects a missing or unsupported type" do
        expect(submission(nil)).not_to be_valid
        expect(submission(reporter)).not_to be_valid
      end

      it "rejects an unsaved record" do
        expect(submission(Franchise.new)).not_to be_valid
      end

      it "rejects an ID that does not exist" do
        missing = described_class.new(reporter:, reportable_type: "Movie", reportable_id: -1, reason: "other")
        expect(missing).not_to be_valid
        expect(missing.errors[:reportable]).to be_present
      end

      it "accepts a live reply but rejects its deleted parent" do
        reply = record.comments.create!(user: reporter, parent: comment, body: "Reply")
        comment.remove!
        expect(submission(reply)).to be_valid
        expect(submission(comment.reload)).not_to be_valid
      end

      it "rejects a profile picture even when it shares a gallery image's blob" do
        reporter.profile_picture.attach(image.blob)
        expect(submission(image)).to be_valid
        expect(submission(reporter.profile_picture.attachment)).not_to be_valid
      end
    end

    context "with a reason" do
      reasons = {
        record: %w[incorrect_information duplicate_record missing_information inappropriate_content spam_or_vandalism other],
        image: %w[incorrect_image duplicate_image poor_quality inappropriate_content copyright_infringement other],
        comment: %w[spam_or_advertising harassment_or_bullying hate_speech inappropriate_content unmarked_spoilers other]
      }

      reasons.each do |target, allowed|
        it "accepts only the supported #{target} reasons" do
          entry = submission(public_send(target))
          (reasons.values.flatten.uniq + [nil, "", "unknown"]).each do |reason|
            entry.reason = reason
            expect(entry.valid?).to eq(allowed.include?(reason)), "Unexpected validity for #{reason.inspect}"
          end
        end
      end
    end

    context "with an existing open report" do
      before { submission.save! }

      it "rejects another submission with the same reporter, target and reason" do
        expect(report).not_to be_valid
        expect(report.errors[:reporter_id]).to be_present
      end

      it "allows a different reason" do
        expect(submission(reason: "duplicate_record")).to be_valid
      end

      it "allows a different target of the same type" do
        expect(submission(FactoryBot.create(:franchise))).to be_valid
      end

      it "allows a different target type with the same ID" do
        expect(submission(FactoryBot.create(:movie, id: record.id))).to be_valid
      end

      it "allows a different reporter" do
        report.reporter = FactoryBot.create(:user, :confirmed)
        expect(report).to be_valid
      end
    end

    context "with review details" do
      it "rejects a reviewer on an open report" do
        report.reviewer = FactoryBot.create(:user, :confirmed)
        expect(report).not_to be_valid
      end

      it { should_not allow_value(Time.current).for(:reviewed_at) }

      it "rejects an internal note on an open report" do
        report.internal_note = "Reviewed"
        expect(report).not_to be_valid
      end

      %i[resolved dismissed].each do |outcome|
        it "allows resubmission after a report is #{outcome}" do
          FactoryBot.create(:report, outcome, reporter:, reportable: record)
          expect(report.save!).to be true
        end

        it "requires a reviewer when changing an open report to #{outcome}" do
          report.save!
          report.assign_attributes(status: outcome.to_s, reviewed_at: Time.current)
          expect(report).not_to be_valid
          expect(report.errors[:reviewer]).to be_present
        end

        it "requires a review time for a #{outcome} report" do
          report.assign_attributes(status: outcome.to_s, reviewer: FactoryBot.create(:user, :confirmed))
          expect(report).not_to be_valid
          expect(report.errors[:reviewed_at]).to be_present
        end
      end

      it "allows automatic resolution without a reviewer" do
        automatic = FactoryBot.create(:report, :automatically_resolved, reportable: comment)
        expect(automatic.reload).to have_attributes(status: "resolved", reviewer_id: nil, automatically_resolved: true)
      end

      it "rejects a new manual resolution without a reviewer" do
        report.assign_attributes(status: "resolved", reviewed_at: Time.current)
        expect(report).not_to be_valid
        expect(report.errors[:reviewer]).to be_present
      end

      it "rejects an automatic resolution with a reviewer" do
        report.assign_attributes(status: "resolved", reviewed_at: Time.current, automatically_resolved: true,
          reviewer: FactoryBot.create(:user, :confirmed))
        expect(report).not_to be_valid
      end

      it "rejects automatic resolution on an open report" do
        report.automatically_resolved = true
        expect(report).not_to be_valid
      end

      it "rejects automatic dismissal" do
        report.assign_attributes(status: "dismissed", reviewed_at: Time.current, automatically_resolved: true)
        expect(report).not_to be_valid
        expect(report.errors[:automatically_resolved]).to be_present
      end
    end
  end

  describe "#category" do
    %w[Movie Show Season Episode Person Company Franchise].each do |type|
      it "returns content for #{type}" do
        expect(described_class.new(reportable_type: type).category).to eq(:content)
      end
    end

    it "returns image for a gallery attachment" do
      expect(submission(image).category).to eq(:image)
    end

    it "returns comment for a comment" do
      expect(submission(comment).category).to eq(:comment)
    end

    it "returns nil for an unsupported type" do
      expect(submission(reporter).category).to be_nil
    end

    it "returns nil without a type" do
      expect(described_class.new.category).to be_nil
    end
  end

  describe "database constraints" do
    it "blocks duplicate inserts even when validations are bypassed" do
      report = FactoryBot.create(:report)
      expect do
        described_class.transaction(requires_new: true) do
          described_class.insert_all!([report.attributes.except("id")])
        end
      end.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "enforces consistent decision fields at the database boundary" do
      report = FactoryBot.create(:report)
      expect do
        described_class.transaction(requires_new: true) do
          report.update_columns(status: "dismissed")
        end
      end.to raise_error(ActiveRecord::StatementInvalid, /reports_review_state/)
    end
  end
end
