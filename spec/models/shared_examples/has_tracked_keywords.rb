RSpec.shared_examples "a model with tracked keywords" do |factory|
  let(:record) { FactoryBot.create(factory) }

  it "records keyword list replacement as a System removal and addition" do
    record.update!(keyword_list: ["Mystery"])
    old_tagging = record.keyword_taggings.sole

    record.update!(keyword_list: ["Comedy"])

    removal = PaperTrail::Version.find_by!(item: old_tagging, event: "destroy")
    addition = PaperTrail::Version.find_by!(item: record.keyword_taggings.sole, event: "create")
    expect(removal).to have_attributes(whodunnit: "system", catalog_record_id: record.id)
    expect(addition).to have_attributes(whodunnit: "system", catalog_record_id: record.id)
    expect(removal.reference_labels.fetch("tag_id").values).to eq(["Mystery"])
    expect(addition.reference_labels.fetch("tag_id").values).to eq(["Comedy"])
  end

  it "excludes taggings outside the keyword context" do
    tag = ActsAsTaggableOn::Tag.create!(name: "Internal tag")
    record

    expect {
      tagging = ActsAsTaggableOn::Tagging.create!(taggable: record, tag:, context: "internal")
      tagging.destroy!
    }.not_to change(PaperTrail::Version, :count)
  end
end
