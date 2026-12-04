FactoryBot.define do
  factory :popularity_contribution do
    user
    association :item, factory: :movie
    signal { "viewing" }
    activity_at { Time.current }
  end
end
