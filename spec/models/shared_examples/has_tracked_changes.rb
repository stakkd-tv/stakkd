RSpec.shared_examples "a model with tracked changes" do |factory, field, new_value|
  let(:record) { FactoryBot.create(factory) }
  let(:versions) { PaperTrail::Version.where(item: record) }
  let(:destroy_catalog_record) { -> { record.destroy! } }

  it "records creation with System attribution and the initial values" do
    version = versions.find_by!(event: "create")
    expect(version).to have_attributes(whodunnit: "system", catalog_record_type: record.class.polymorphic_name, catalog_record_id: record.id)
    expect(version.created_at).to be_present
    expect(version.changeset.fetch(field.to_s)).to eq([nil, record.public_send(field)])
  end

  it "retains prior versions after the contributor and record are deleted" do
    user = FactoryBot.create(:user)
    original = record.public_send(field)
    CatalogAudit::Attribution.with_actor(user:) { record.update!(field => new_value) }
    version = versions.find_by!(event: "update")

    user.destroy!
    destroy_catalog_record.call

    expect(version.reload).to have_attributes(whodunnit: user.id.to_s,
      catalog_record_type: record.class.polymorphic_name, catalog_record_id: record.id)
    expect(version.changeset.fetch(field.to_s)).to eq([original, new_value])
    expect(versions.find_by!(event: "destroy").changeset.fetch(field.to_s)).to eq([new_value, nil])
  end

  it "skips unchanged saves and timestamp-only touches" do
    expect {
      record.save!
      record.touch
    }.not_to change { versions.count }
  end

  it "rolls the version back with the record edit" do
    original = record.public_send(field)
    expect {
      record.class.transaction(requires_new: true) do
        record.update!(field => new_value)
        expect(versions.exists?(event: "update")).to be(true)
        raise ActiveRecord::Rollback
      end
    }.not_to change { versions.count }
    expect(record.reload.public_send(field)).to eq(original)
  end

  it "rolls the record edit back when the database rejects its version" do
    original = record.public_send(field)
    allow(CatalogAudit::Attribution).to receive(:actor).and_return(nil)

    expect {
      record.class.transaction(requires_new: true) { record.update!(field => new_value) }
    }.to raise_error(ActiveRecord::NotNullViolation, /whodunnit/)

    expect(record.reload.public_send(field)).to eq(original)
    expect(versions.exists?(event: "update")).to be(false)
  end
end
