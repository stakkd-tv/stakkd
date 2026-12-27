ApplicationRecord.transaction do
  CollectionItem.destroy_all
  CollectionFormat.destroy_all

  # Bulk deletes bypass the catalogue and account lifecycle callbacks.
  Reaction.delete_all
  Comment.delete_all
  Popularity.where(item_type: %w[Movie Person]).delete_all
  Popularity.request_recalculation_for_contributions(PopularityContribution.all)
  Person.delete_all
  Job.delete_all
  Country.delete_all
  Language.delete_all
  Genre.delete_all
  Movie.delete_all
  Session.delete_all
  AdminAccess.delete_all
  User.delete_all
  Company.delete_all
end

puts "=== Creating collection formats ==="
CollectionFormat::COMMON_NAMES.each { |name| CollectionFormat.create!(name:) }

puts "=== Creating users ==="
biography = <<~HEREDOC
  # Markdown Rendering

  Stakkd supports markdown rendering for user biographys

  # Headings
  # h1
  ## h2
  ### h3
  #### h4
  ##### h5
  ###### h6

  With markdown, you can format text like *this* and like **this**. [Links are also supported!](https://github.com/stakkd-tv)

  ... and so are images!
  ![stakkd](https://github.com/stakkd-tv.png)

  > YOU WERE THE CHOSEN ONE!
  > - Obi-wan Kenobi

  * unordered
  * lists
  * are
  * great!

  ---

  1. ordered
  2. ones
  3. are
  4. great
  5. too!

  ```ruby
  # Want to show off some code?
  puts "Hello, markdown!"
  ```

  <center>
  	<h3>Certain HTML elements work too :)</h3>
  </center>
  <script>alert("but no malicious ones!")</script>

  ||Spoilers work too!|| <- Hover over this!
HEREDOC
crxssed = User.create!(username: "crxssed", email_address: "test@example.com", password: "123456", biography:, confirmed_at: Time.current, profile_picture: Rack::Test::UploadedFile.new(File.join(Rails.root, "spec", "support", "assets", "300x450.png")))
crxssed.promote_to_admin!(permissions: AdminAccess::PERMISSIONS) if Rails.env.local?
other_user = User.create(username: "other_user", email_address: "test2@example.com", password: "123456", confirmed_at: Time.current)
User.create(username: "unconfirmed_user", email_address: "test3@example.com", password: "123456")
User.create(username: "banned_user", email_address: "test4@example.com", password: "123456").ban!(reason: "Spam")
User.create(username: "private_user", email_address: "test5@example.com", password: "123456", private: true)

puts "=== Importing genres ==="
Sync::Genres.new.start
animation = Genre.find_by(name: "Animation")
adventure = Genre.find_by(name: "Adventure")
fantasy = Genre.find_by(name: "Fantasy")
family = Genre.find_by(name: "Family")

puts "=== Importing countries ==="
Sync::Countries.new.start
us = Country.find_by(code: "US")
us_pg = Certification.create!(
  country: us,
  media_type: "Movie",
  code: "PG",
  description: "Parental Guidance",
  position: 1
)

puts "=== Importing languages ==="
Sync::Languages.new.start
english = Language.find_by(code: "en")

puts "=== Creating companies ==="
avatar_studios = Company.create!(
  name: "Avatar Studios",
  description: "In 2021, Nickelodeon founded Avatar Studios, to be led by Michael Dante DiMartino and Bryan Konietzko, co-creators of Avatar: The Last Airbender and The Legend of Korra.",
  homepage: "https://www.avatarstudiosofficial.com/",
  country: us
)

puts "=== Creating people ==="
lauren = Person.create!(
  biography: "Lauren Eve Montgomery (born May 4, 1980) is an American storyboard artist, director, character designer, producer, and writer. She is known for storyboarding the DC Comics animated series and movies.",
  imdb_id: "nm2304017",
  known_for: "directing",
  original_name: "Lauren Montgomery",
  translated_name: "Lauren Montgomery"
)
konietzko = Person.create!(
  biography: "Bryan Joseph Konietzko (born June 1, 1975 or May 26, 1976) is an American animator, writer, producer and director. He and Michael Dante DiMartino are best known as the co-creator and executive producer of the animated series Avatar: The Last Airbender and The Legend of Korra.",
  imdb_id: "nm1665983",
  known_for: "production",
  original_name: "Bryan Konietzko",
  translated_name: "Bryan Konietzko"
)
bautista = Person.create!(
  biography: "David Michael Bautista Jr. (born January 18, 1969) is an American actor and retired professional wrestler. Regarded as one of his generation's most prolific professional wrestlers, he rose to fame for his multiple stints in WWE between 2002 and 2019.",
  imdb_id: "nm1176985",
  known_for: "acting",
  original_name: "Dave Bautista",
  translated_name: "Dave Bautista"
)
director = Job.create!(
  name: "Director",
  department: "Directing"
)
story = Job.create!(
  name: "Story",
  department: "Writing"
)

puts "=== Creating movies ==="
aang_the_last_airbender = Movie.create!(
  translated_title: "Avatar Aang: The Last Airbender",
  original_title: "Avatar Aang: The Last Airbender",
  language: english,
  country: us,
  overview: "Avatar Aang, the world's last Airbender, learns of an ancient power that could save his culture from extinction. With the help of his friends, he embarks on a global quest to find it before it falls into the wrong hands and threatens to upend the peace they sacrificed everything to achieve.",
  status: "released",
  runtime: 99,
  homepage: "https://www.paramountplus.com/movies/video/ALVE01KRF3YJMCEJB92T78193MJ4HP",
  imdb_id: "tt18259538",
  genres: [animation, adventure, fantasy, family],
  companies: [avatar_studios],
  keyword_list: ["martial arts", "extinction", "quest"]
)
AlternativeName.create!(
  country: us,
  name: "Aang: The Last Airbender",
  type: "working title",
  record: aang_the_last_airbender
)
Tagline.create!(
  tagline: "The legacy reawakens.",
  record: aang_the_last_airbender
)
Release.create!(
  movie: aang_the_last_airbender,
  type: "Digital",
  date: Date.new(2026, 7, 25),
  certification: us_pg
)
Uploads::Upload.new(
  record: aang_the_last_airbender,
  field: :posters,
  image: Rack::Test::UploadedFile.new(File.join(Rails.root, "spec", "support", "assets", "aang_movie.png")),
  validator_class: Uploads::Validators::MoviePostersValidator
).validate_and_save!
Uploads::Upload.new(
  record: aang_the_last_airbender,
  field: :backgrounds,
  image: Rack::Test::UploadedFile.new(File.join(Rails.root, "spec", "support", "assets", "aang_movie_bg.png")),
  validator_class: Uploads::Validators::MovieBackgroundsValidator
).validate_and_save!
CrewMember.create!(
  record: aang_the_last_airbender,
  person: lauren,
  job: director
)
CrewMember.create!(
  record: aang_the_last_airbender,
  person: konietzko,
  job: story
)
CastMember.create!(
  record: aang_the_last_airbender,
  person: bautista,
  character: "Tagah (voice)"
)

puts "=== Creating collections ==="
Manage::Collection.new(crxssed).add!(aang_the_last_airbender, formats: ["Blu-ray", "Digital — Apple TV"])

puts "=== Creating ratings ==="
Manage::Ratings.new(crxssed).set!(aang_the_last_airbender.reload, score: 10)

puts "=== Creating comments ==="
comments = aang_the_last_airbender.comments

opening = comments.create!(user: crxssed, body: "The opening is my favourite part. I liked how quiet it was before the action started.")
reply = comments.create!(user: other_user, parent: opening, body: "@#{crxssed.username} I felt the opposite at first, but the quieter scenes grew on me. Did you notice how the score drops away?")
nested_reply = comments.create!(user: crxssed, parent: reply, body: "Yes, @#{other_user.username}! **The sound design** made the next scene feel much bigger.")
deeper_reply = comments.create!(user: other_user, parent: nested_reply, body: "That's a good point, @#{crxssed.username}. I'll listen out for it on a rewatch.")
comments.create!(user: crxssed, parent: deeper_reply, body: "@#{other_user.username} Try listening for the wind underneath the score, too.")

posted_at = 1.hour.ago
edited_comment = comments.create!(user: other_user, body: "I liked the quieter moments.", created_at: posted_at, updated_at: posted_at)
edited_comment.update!(body: "I liked the quieter moments. On a second watch, ||Aang's choice in the final scene|| made the opening land differently for me.")

deleted_comment = comments.create!(user: crxssed, body: "I mixed up two scenes here.")
surviving_reply = comments.create!(user: other_user, parent: deleted_comment, body: "Thanks for clearing that up. I had them in the wrong order too.")
deleted_comment.remove!

former_user = User.create!(username: "former_viewer", email_address: "former-viewer@example.com", password: "123456", confirmed_at: Time.current)
former_comment = comments.create!(user: former_user, body: "Has anyone found the soundtrack?")
comments.create!(user: crxssed, parent: former_comment, body: "I haven't found it yet, but I'd like to listen to the closing track again.")
former_user.destroy!

long_thread = comments.create!(user: crxssed, body: "A rewatch thread with 25 numbered replies. Load more replies to pick up at reply 21.")
rewatch_replies = 25.times.map do |index|
  author = index.even? ? other_user : crxssed
  comments.create!(user: author, parent: long_thread, body: "Rewatch note #{index + 1} of 25.")
end

puts "=== Creating reactions ==="
[
  [other_user, opening, :like],
  [crxssed, reply, :eyes],
  [other_user, nested_reply, :fire],
  [crxssed, edited_comment, :heart],
  [crxssed, surviving_reply, :like],
  [other_user, rewatch_replies.fetch(20), :like],
  [crxssed, aang_the_last_airbender.poster, :like],
  [other_user, aang_the_last_airbender.poster, :like],
  [crxssed, aang_the_last_airbender.background, :like],
  [other_user, aang_the_last_airbender.background, :dislike]
].each do |user, target, kind|
  Manage::Reactions.new(user).set!(target, kind:)
end
