FactoryBot.define do
  factory :report do
    association :reporter, :confirmed, factory: :user
    association :reportable, factory: :franchise
    reason { "other" }

    trait :resolved do
      status { "resolved" }
      association :reviewer, :confirmed, :all_access, factory: :user
      reviewed_at { Time.current }
    end

    trait :dismissed do
      resolved
      status { "dismissed" }
    end

    trait :automatically_resolved do
      status { "resolved" }
      automatically_resolved { true }
      reviewed_at { Time.current }
    end
  end
end
