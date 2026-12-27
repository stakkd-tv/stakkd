FactoryBot.define do
  factory :admin_access do
    user

    trait :all_access do
      permissions { AdminAccess::PERMISSIONS }
    end
  end
end
