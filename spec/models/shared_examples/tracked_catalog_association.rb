RSpec.shared_examples "tracked catalog content" do |factory, owner_association, field|
  it "retains the addition and removal on the owning record's history" do
    record = FactoryBot.build(factory)
    owner = record.public_send(owner_association)
    user = FactoryBot.create(:user)

    CatalogAudit::Attribution.with_actor(user:) do
      record.save!
      record.destroy!
    end

    versions = PaperTrail::Version.where(item: record, catalog_record_type: owner.class.polymorphic_name,
      catalog_record_id: owner.id, whodunnit: user.id.to_s)
    expect(versions.pluck(:event)).to contain_exactly("create", "destroy")
    value = record.public_send(field)
    expect(versions.find_by!(event: "create").changeset.fetch(field.to_s)).to eq([nil, value])
    expect(versions.find_by!(event: "destroy").changeset.fetch(field.to_s)).to eq([value, nil])
  end
end
