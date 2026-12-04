FactoryBot.define do
  factory :popularity do
    association :item, factory: :movie

    # Creating the associated item already provisions its popularity row.
    initialize_with { Popularity.find_or_initialize_by(item:) }
  end
end
