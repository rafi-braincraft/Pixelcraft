nonisolated extension Briefs {
    static let work: [(String, String, String)] = [
        ("Real Estate", "clean,elegant,luxe,natural", """
        For Sale|For sale|A house with a garden|Four rooms, one apple tree, quiet street.|Book a viewing|$420,000|4 rooms;2 baths;120 m²|home,room,kitchen|f
        Open House|Sunday, two to four|Open house|Come in, look around, stay for coffee.|See the address|2 to 4|3 beds;2 baths;Garage|home,kitchen,room|f
        Just Sold|Another one|Just sold|Congratulations to the new owners.|Sell with us|11 days|11 days;9 viewings;1 happy family|home,key,street|f:bold,clean
        City Flat|To let|Bright city flat|Top floor, big windows, two minutes to the tram.|Arrange a visit|$1,450|2 rooms;Balcony;Lift|city,room,key|f:clean,elegant
        Agent Intro|Your local agent|Let's find your home|Twelve years, two hundred keys, one phone number.|Call me|200+ homes|Honest advice;Local know-how;No pressure|man,woman,home|f:elegant,clean
        Sell Faster|Five tips|Sell your home faster|Small jobs that pay for themselves.|Get a free value|5 tips|Clear the hall;Fix the small things;Open the curtains;Paint it light;Good photos|home,key,lamp|l:clean,natural
        Price Drop|New price|Price reduced|The same house, a better number.|See the house|-$15,000|Same garden;Same view;New price|home,street,key|f:bold,clean
        Luxury Villa|By invitation|A villa above the sea|Six rooms and every one has the view.|Request details|600 m²|Pool;Sea view;Guest house|beach,room,drapes|f:luxe,elegant
        First Home|For first buyers|Your first front door|We explain it in plain words.|Get the guide|Free guide|What you can afford;What to ask;What to sign|key,home,book|p:natural,clean
        New Homes|Ready next spring|Twenty new homes|Warm, quiet and close to school.|Reserve yours|20 homes|Heat pump;Garden;Parking|street,home,meadow|f:natural,clean
        Rent Smart|To rent|Move in tomorrow|Furnished, bright and pets are welcome.|Ask about it|$890|Furnished;Pets welcome;Bills included|room,sofa,plant|f:clean,retro
        """),
        ("Tech", "tech,clean,bold", """
        App Launch|Out now|Your day, sorted|One app for lists, notes and forgotten birthdays.|Download free|Free|Lists;Notes;Reminders|phone,tablet,laptop|p
        New Feature|Version 3|Now with dark mode|Your eyes asked. We listened.|Update now|3.0|Dark mode;Faster search;Fewer taps|phone,laptop,tablet|p
        Big Sound|Studio sound|Hear everything|Except the neighbours.|Listen|$129|40 h battery;Noise off;Soft pads|headphones,speaker,mic|p:tech,bold
        Webinar|Live online|Build faster with less|Forty minutes, no slides, real examples.|Save your seat|18 SEP|Live demo;Questions;Recording|laptop,woman,desk|e:tech,clean
        Tech Tip|Tip no. 9|Clean your inbox|Four rules and you're done by lunch.|Save this|4 rules|Delete first;Answer short ones;Label the rest;Close the tab|laptop,phone,desk|l:clean,tech
        Smart Home|Good evening|A home that listens|Lights, heat and music with one word.|See how|1 word|Lights;Heat;Music|speaker,bulb,room|p:tech,clean
        Beta Test|We need you|Be a beta tester|Break things. Tell us how. Get a mug.|Apply|100 spots|Early builds;Direct chat;Free mug|phone,gamepad,rocket|n:tech,bold
        Game Night|Friday at eight|Game on|Bring snacks and your worst trash talk.|Join the lobby|20:00|Eight players;Three rounds;One trophy|gamepad,headphones,trophy|e:tech,bold
        Repair Shop|While you wait|Cracked screen?|Fixed in an hour, guaranteed for a year.|Bring it in|1 hour|Screens;Batteries;Cameras|phone,tablet,laptop|p:clean,bold
        Data Plan|No contract|More data, less fuss|Change it, pause it, cancel it.|Pick a plan|$15|No contract;Keep your number;Works abroad|phone,city,suitcase|p:bold,tech
        Laptop Week|Seven days|Laptop week|Light ones, fast ones and one very pink one.|Compare them|-$200|Light;Fast;All day battery|laptop,tablet,headphones|s:tech,clean
        """),
        ("Business", "clean,bold,elegant,tech", """
        Free Consult|Let's talk|A fresh pair of eyes|Thirty minutes about your business. Free.|Book a call|30 min|Your goals;Your numbers;Your next step|man,woman,desk|f
        Our Services|What we do|Good work, clear prices|Three things, and we do them well.|See the work|3 services|Brand;Web;Photo|chart,laptop,megaphone|p
        Growth|This quarter|Up and to the right|Small steps, measured every week.|Read the case|+38%|More visits;More orders;Less waste|chart,rocket,bulb|p:tech,clean
        Meet the Team|Who we are|Meet the team|Six people and one office plant.|Say hello|6 + 1|Design;Code;Coffee|woman,man,girl|f:clean,playful
        Case Study|Client story|From zero to booked out|What we changed in eight weeks.|Read the story|8 weeks|New name;New site;Full calendar|desk,chart,street|f:elegant,clean
        Office Hours|Open again|We're open|Monday to Friday, and most Saturdays.|Drop in|9 to 6|Mon to Fri = 9 to 6;Saturday = 10 to 2;Sunday = Closed|street,desk|h:clean,retro
        Thank You Clients|A big year|Thank you for this year|For your trust, your calls and your biscuits.|See you next year|412 projects|412 projects;61 clients;1 office move|gift,trophy,cup|n:elegant,playful
        Freelancer|Available in June|Hire me|Words, layouts and very few meetings.|Get in touch|From June|Writing;Layout;Strategy|woman,desk,laptop|f:bold,clean
        Checklist|Before you launch|Launch checklist|Tick these and press the button.|Save this|6 checks|Test the form;Check on a phone;Proofread;Speed test;Back it up;Tell everyone|rocket,laptop,bulb|l:clean,tech
        Big Idea|Think again|Make it simpler|Then make it simple again.|Our method|1 idea|One page;One goal;One button|bulb,book,chart|q:bold,elegant
        Report|In numbers|The year in numbers|A few we're proud of, one we're not.|Read the report|94%|94% came back;12 new countries;3 late parcels|chart,trophy,city|p:clean,elegant
        """),
        ("Services", "clean,bold,natural,playful", """
        House Cleaning|From kitchen to attic|Come home to clean|Same person, same day, every week.|Get a quote|$22/h|Kitchen;Bathroom;Windows|spray,soap,home|p
        Handyman|Small jobs welcome|We fix that|The shelf, the tap, the door that squeaks.|Send a photo|Same day|Shelves;Taps;Doors|bulb,key,home|p:bold,retro
        Barber|Walk in|Sharp cuts, good talk|Or no talk. Just nod.|Grab a chair|$20|Cut;Beard;Hot towel|man,boy,street|f:retro,bold
        Photographer|Booking autumn|Photos you'll frame|Families, couples and camera-shy dads.|See the album|2 hours|Families;Couples;Portraits|camera,girl,lake|f:elegant,natural
        Garden Help|Spring is coming|A garden without work|You sit. We dig.|Ask for a visit|Free visit|Lawn;Hedges;Beds|meadow,plant,home|f:natural,playful
        Moving Help|Boxes and all|Moving made light|Two people, one van, no broken plates.|Book the van|$59/h|Van;Boxes;Muscles|suitcase,home,lamp|p:playful,bold
        Tutor|Maths and science|It will click|Patient help for tired brains.|First hour free|1st free|Maths;Physics;Chemistry|book,boy,desk|f:clean,playful
        Laundry|Pick up and return|We do your laundry|Collected tonight, folded tomorrow.|Schedule a pick up|24 h|Wash;Fold;Deliver|shirt,soap,tote|p:clean,playful
        Catering|From ten to two hundred|Food for your party|You take the credit.|Ask for the menu|from $12|Finger food;Buffets;Cakes|cake,table,bowl|f:elegant,natural
        Painter|Inside and out|Two coats, no drips|Clean edges and clean floors.|Free estimate|Free quote|Walls;Ceilings;Fronts|room,home,street|f:bold,clean
        Florist|Fresh each morning|Say it with flowers|We'll write the card if you're shy.|Order a bunch|from $18|Bouquets;Weddings;Weekly flowers|bouquet,vase,petals|p:natural,elegant
        """),
        ("Hiring", "bold,clean,playful,tech", """
        We're Hiring|Join us|We're hiring|Good people wanted. Good coffee provided.|Apply now|3 roles|Full time;In the city;Start in May|megaphone,woman,desk|n
        Designer Wanted|Open role|Designer wanted|You like grids. You also know when to break them.|Send your work|Full time|Four day week;Remote days;Own projects|laptop,girl,bulb|f
        Barista Wanted|Part time|Join the coffee bar|We teach the coffee. You bring the smile.|Say hi|20 h|Weekends;Tips;Free coffee|cup,mug,man|p:retro,playful
        Internship|Six months|Learn with us|Real projects, a real mentor, a real desk.|Apply by June|Paid|Paid;Mentor;Real projects|backpack,book,boy|n:playful,clean
        Developer Wanted|Remote|Code with kind people|Small team, old problems, new tools.|See the role|Remote|Small team;No overtime;New tools|laptop,man,headphones|f:tech,clean
        Driver Wanted|Start next week|Drivers wanted|Know the city, love the radio.|Call us|$21/h|Own van;Fixed routes;Home by five|car,road,key|p:bold,clean
        Volunteers|Give two hours|Lend a hand|Two hours a week make a big difference.|Join in|2 h|Cook;Drive;Listen|girl,man,market|f:natural,playful
        Perks|Why work here|What you get|Besides the plants.|See open roles|30 days|30 days off;Four day week;Learning budget;Dog friendly|plant,mug,dog|l:clean,playful
        Teacher Wanted|From September|Teachers wanted|Patient, curious and good with glue.|Apply|SEPT|Small classes;Good team;Long summers|book,woman,blocks|f:playful,natural
        New Colleague|Welcome|Say hello to Sam|New on the team, already good at table football.|Welcome!|Day 1|Loves maps;Bakes bread;Runs slowly|boy,girl,man|f:playful,clean
        Kitchen Crew|Now hiring|Join the kitchen crew|Fast hands, loud music, free dinner.|Come and try|Evenings|Fair pay;Free dinner;Good music|kitchen,burger,man|f:retro,bold
        """),
        ("Education", "clean,playful,retro,bold", """
        Online Course|Starts Monday|Learn it in six weeks|Short lessons, real homework, kind feedback.|Join the course|6 weeks|Short lessons;Real homework;Kind feedback|laptop,book,desk|p
        Back to School|New year|Back to school|Sharp pencils, fresh pages.|Get ready|1 SEP|Pens;Paper;Snacks|backpack,book,laptop|p:playful,retro
        Study Tips|Exam season|Study less, better|Five habits that beat a night of panic.|Save this|5 habits|Short sessions;Test yourself;Sleep on it;Mix topics;Teach a friend|book,lamp,mug|l:clean,playful
        Language Class|Beginners welcome|Say hello in Spanish|Ten people, one table, zero grammar fear.|Join the table|10 people|Talk first;Laugh a lot;Then grammar|book,girl,cup|f:bold,playful
        Open Day Campus|Come and see|University open day|Labs, lectures and free pizza.|Plan your visit|12 OCT|Labs;Lectures;Pizza|city,backpack,street|e:clean,bold
        Reading List|This month|Four good books|One will make you miss your stop.|Save the list|4 books|A mystery;A true story;A very short one;One for the train|book,mug,room|l:retro,natural
        Science Fair|Hall B|Science fair|Volcanoes are allowed. Small ones.|Enter now|3 prizes|Any topic;Teams of two;Three prizes|rocket,bulb,trophy|e:retro,playful
        Did You Know|Fact of the day|Honey never spoils|Pots from ancient tombs were still good to eat.|Follow for more|3,000 years|True;Tested;Tasty|jar,book,bulb|n:playful,retro
        Workshop Day|Hands on|Learn by making|One day, one skill, one thing to take home.|Reserve|1 day|Tools included;Lunch included;Eight places|desk,man,woman|f:natural,clean
        Graduation|Class of the year|We did it|Late nights, bad coffee, worth it.|Celebrate|26 JUN|Hats;Speeches;Cake|girl,boy,balloons|e:elegant,bold
        Music Lessons|All ages|Play your first song|By the end of the first month. Really.|Free trial|Free trial|Piano;Guitar;Voice|mic,boy,headphones|f:retro,playful
        """),
        ("Events", "bold,retro,playful,tech", """
        Summer Festival|Three days outside|Summer festival|Six stages, one river, no umbrellas.|Get tickets|18 JUL|Live music;Street food;Campsite|stage,fireworks,meadow|e
        Art Show|Opening night|Lines and light|New work by eleven local artists.|See the show|6 MAR|Eleven artists;Free entry;Until April|drapes,woman,vase|e:elegant,clean
        Food Festival|Bring an appetite|Eat the street|Forty kitchens on one long road.|Come hungry|23 MAY|Forty kitchens;Live bands;Kids eat free|market,burger,street|e:retro,bold
        Conference|Two days of talks|Make things better|For people who build, write and wonder.|Register|9 NOV|Thirty talks;Good lunch;No jargon|stage,city,desk|e:tech,clean
        Conference Plan|Day one|The programme|Coffee is in the hall, always.|||9:00 = Doors and coffee;10:00 = Opening talk;11:30 = Workshops;13:00 = Long lunch;15:00 = Panel;17:00 = Drinks|stage,desk|h:clean,tech
        Quiz Night|Teams of four|Quiz night|Useless knowledge, finally useful.|Bring a team|THU 8 PM|Four rounds;One jukebox;Silly prizes|trophy,mic,juice|e:retro,playful
        Charity Run|Run for good|Every step counts|Five kilometres for the children's ward.|Sign up|14 SEP|5 km;All ages;All for charity|sneaker,road,balloons|e:bold,playful
        Flea Market|Old things, new homes|Flea market|Come early for the good chairs.|Find treasure|SUN 9 AM|Furniture;Vinyl;Books|market,chair,lamp|e:retro,natural
        Film Night|Under the stars|Outdoor cinema|Blankets and popcorn included.|Reserve a spot|30 AUG|Blankets;Popcorn;One great film|night,stars,drapes|e:retro,elegant
        Gala|Black tie|A night in gold|Dinner, music and one big auction.|Request a table|5 DEC|Dinner;Live band;Auction|stars,drapes,fireworks|e:luxe,elegant
        Local Meetup|First Tuesday|Meet the neighbours|One topic, many opinions, cold drinks.|Drop in|TUE 7 PM|One topic;New faces;Cold drinks|city,cup,man|e:playful,clean
        """),
        ("Music", "tech,bold,retro,luxe", """
        New Single|Out Friday|MIDNIGHT|Three minutes for the drive home.|Listen first|FRI|Written at night;Recorded live;Out Friday|night,mic,headphones|f
        Live Tonight|Doors at eight|Live tonight|Loud, short and close to the bar.|Get tickets|8 PM|Two bands;Small room;Big sound|stage,mic,speaker|e
        Podcast Episode|New episode|The long way round|A talk about changing your mind.|Listen now|Ep. 24|42 minutes;One guest;No adverts|mic,woman,headphones|f:clean,bold
        DJ Night|Until late|Lose the lights|House, disco and a smoke machine.|On the list|SAT 11 PM|House;Disco;Smoke|speaker,stage,headphones|e:tech,bold
        Album Release|Ten new songs|SLOW HOURS|Made in a kitchen, meant for headphones.|Pre-save|10 songs|Side A;Side B;Lyric book|headphones,lake,drapes|f:elegant,retro
        Open Mic|Every Monday|Open mic|Five minutes and a kind room.|Put your name down|MON 7 PM|Songs;Poems;Jokes|mic,stage,cup|e:retro,playful
        Playlist|Now playing|Songs for cooking|Volume up, oven on.|Play it|25 songs|Soul;Bossa;One guilty pleasure|headphones,kitchen,speaker|p:playful,retro
        Tour Dates|On the road|Tour dates|Come and sing the last one with us.|||12 Mar = Riverside Hall;14 Mar = The Old Mill;17 Mar = Harbour Club;19 Mar = North Stage;22 Mar = Home town|stage,night|h:bold,tech
        Vinyl Day|Once a year|Vinyl day|Crates full of good decisions.|Start digging|20 APR|Rare finds;New press;Coffee|speaker,headphones,tote|e:retro,bold
        Podcast Quote|From episode 12|I was wrong, and it was great|That's where it got interesting.|Hear it all|Ep. 12|Honest;Funny;Short|mic,man,girl|q:bold,clean
        Studio Time|Book the room|Record it properly|Good mics, thick walls, kind engineer.|Book a session|$40/h|Good mics;Thick walls;Kind engineer|mic,headphones,speaker|p:tech,luxe
        """),
        ("Reviews", "clean,elegant,playful,natural", """
        Five Stars|Kind words|It arrived early and it's perfect|Maria, happy customer|Read more|5.0||woman,girl,man|r
        Loved It|What people say|I bought one. Then I bought four more.|Jonas, four mugs later|Shop now|4.9||man,boy,woman|r
        Best Haircut|From our guests|The first haircut I didn't want to fix at home|Ella, regular since spring|Book a chair|5.0||girl,woman,drapes|r:elegant,playful
        Great Stay|Guest book|We slept ten hours. That never happens.|The Parkers, cabin no. 3|Stay with us|4.8||forest,lake,man|r:natural,elegant
        Skin Story|Real results|My skin has stopped complaining|Nadia, after three weeks|Try it|3 weeks||woman,girl,petals|r:elegant,natural
        Client Note|Client feedback|Clear, fast and never once a boring meeting|Tom, bakery owner|Work with us|100%||man,desk,street|r:clean,bold
        Tasty Words|Our guests say|The soup alone is worth the train ride|Lea, came back twice|Book a table|4.9||table,woman,kitchen|r:retro,natural
        Course Praise|Student story|I finally understand what I'm doing|Sam, week six|Join the next one|6 weeks||boy,girl,desk|r:playful,clean
        Fit Story|Member story|I came for the free week and stayed two years|Ida, runs up stairs now|Start free|2 years||woman,gym,road|r:bold,clean
        Home Story|New keys|They found our home before we knew we wanted it|Ana and Ben|Find yours|11 days||home,room,girl|r:clean,elegant
        Pet Review|Dog approved|He wagged for ten full minutes|Luna's human|Get treats|10/10||dog,cat,meadow|r:playful,natural
        """),
        ("News", "bold,clean,playful,retro", """
        Big News|Read this|Big news|We've been keeping it secret for months.|Find out|Today|It's real;It's soon;It's for you|megaphone,rocket,gift|n
        Closed Today|Sorry|We're closed today|Back tomorrow with fresh bread and better moods.|See you tomorrow|Closed|Rested;Restocked;Back at nine|street,cup,home|n
        New Hours|From Monday|New opening hours|A bit earlier, a bit later.|||Mon to Thu = 8 to 6;Friday = 8 to 9;Saturday = 10 to 9;Sunday = 10 to 4|street,cup|h:clean,retro
        Ten Thousand|Wow|10,000 of you|Thank you. We're blushing.|You're the best|10K|Thank you;Really;So much|balloons,trophy,fireworks|n:bold,playful
        Grand Opening|You're invited|Grand opening|Cut the ribbon, eat the cake.|Come by|3 JUN|Cake;Music;First visit gifts|street,balloons,gift|e:playful,bold
        Holiday Break|Out of office|Gone to the beach|Orders go out again on the 15th.|Thanks for waiting|Until 15|No calls;No mail;Some ice cream|beach,suitcase,glasses|n:summer,playful
        New Website|Fresh paint|We have a new site|Faster, clearer and fewer pop-ups.|Take a look|New|Faster;Clearer;Calmer|laptop,phone,tablet|p:clean,tech
        Name Change|Same us|We have a new name|Same people, same place, easier to spell.|Meet the new us|Hello|Same team;Same shop;New sign|megaphone,street,plant|n:clean,bold
        Important Update|Please read|A small change|Deliveries now take two days instead of one.|Learn why|2 days|Fewer vans;Less waste;Same care|bike,tote,home|n:clean,natural
        Giveaway|Win this|Giveaway time|Like, follow and tag a friend. Ends Sunday.|Enter now|Win|Like this post;Follow us;Tag a friend|gift,headphones,perfume|l:playful,bold
        We Won|And the winner is|We won a prize|Nobody is more surprised than us.|Thank you|No. 1|Best small shop;Thanks to you;Party on Friday|trophy,fireworks,balloons|n:luxe,bold
        """),
    ]
}
