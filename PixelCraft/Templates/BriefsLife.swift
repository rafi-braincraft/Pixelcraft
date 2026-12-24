nonisolated extension Briefs {
    static let life: [(String, String, String)] = [
        ("Food", "bold,playful,retro,natural", """
        Burger Night|Every Thursday|Burger night|Two patties, one napkin, no regrets.|Order now|$9.90|Beef;Cheddar;Secret sauce|burger,pizza,juice|p
        Pizza Friday|Hot from the oven|It's pizza o'clock|Thin crust, long cheese, short wait.|Get a slice|2 for $15|Tomato;Mozzarella;Basil|pizza,table,burger|p:retro,bold
        Green Bowl|Lunch, but good|Eat the rainbow|Greens, grains and a very good egg.|Build your bowl|$11|Spinach;Tomato;Egg;Avocado|bowl,table,juice|p:natural,clean
        Fresh Today|From the market|Picked this morning|On your table by noon.|See today's list|Daily|Tomatoes;Peaches;Peas|market,table,bowl|f:natural,retro
        Recipe Card|Ready in 20|A quick tomato pasta|One pan, five things, no stress.|Save the recipe|20 min|Boil the pasta;Warm the garlic;Add tomatoes;Toss it all;Eat right away|table,kitchen,bowl|l:retro,natural
        Ice Cream|Summer is short|Two scoops, please|Twelve flavours made this morning.|Pick a flavour|12 flavours|Berry;Mint;Salted caramel|icecream,donut,juice|p:playful,summer
        Sunday Roast|Sundays from twelve|The long lunch|Bring the family. We'll bring the gravy.|Book a table|$24|Roast;Trimmings;Pudding|table,kitchen,street|f:retro,elegant
        Delivery|To your door|Dinner is on its way|Hot, fast and still crispy.|Order online|30 min|Free over $20;Hot box;Live tracking|burger,pizza,bike|p:bold,playful
        Chef Special|Tonight only|The chef's special|Ask what it is. Then say yes.|Reserve|3 courses|Starter;Main;Something sweet|bowl,drapes,table|f:luxe,elegant
        Happy Hour|Five to seven|Happy hour|Half price drinks and olives on us.|Join us|5 to 7|Spritz;Lemonade;Olives|juice,night,city|p:retro,bold
        Vegan Week|Seven days|Plants for a week|One new dish every day, all of them green.|See the week|7 dishes|No meat;No dairy;No compromise|bowl,plant,market|p:natural,playful
        """),
        ("Café", "natural,retro,elegant,playful", """
        First Coffee|Open from seven|First, coffee|The day can wait five more minutes.|Come in|$2.80|Espresso;Flat white;Filter|cup,mug,bean|p
        New Roast|House blend|A new roast|Chocolate, cherry and a long finish.|Taste it|250 g|Chocolate;Cherry;Hazelnut|bean,cup,mug|p:luxe,natural
        Cake of the Week|Baked this morning|Cake of the week|Lemon and poppy seed. Gone by three, usually.|Save me a slice|$4.50|Lemon;Poppy seed;Cream|cake,cupcake,donut|p:playful,retro
        Loyalty Card|Coffee number ten|The tenth is on us|Collect stamps, drink coffee, repeat.|Get a card|10 = free|Collect;Drink;Repeat|cup,mug,donut|s:retro,playful
        Rainy Day|Come inside|Made for rainy days|Window seats, warm cups and slow music.|Find a seat|☂|Warm cups;Window seats;Slow music|mug,room,street|f:natural,elegant
        Fresh Bread|Out at eight|Warm bread daily|Follow the smell.|Reserve a loaf|8 AM|Sourdough;Rye;Seeds|bread,kitchen,table|p:natural,retro
        Donut Day|Once a year|Free donut day|One coffee, one donut, one happy morning.|See you there|Free|Glazed;Filled;Sprinkled|donut,cup,cupcake|s:playful,bold
        Iced Season|Cold and strong|Iced season is open|Poured over big cubes until September.|Cool down|$4|Cold brew;Iced latte;Lemon espresso|juice,cup,beach|p:summer,clean
        Barista Class|Pour like a pro|Latte art for beginners|Two hours, twenty hearts.|Book a class|$30|Milk;Patience;A steady hand|man,mug,cup|f:retro,elegant
        Open Late|Now until ten|Open late|For the ones who think better at night.|Drop by|Until 10|Good light;Free wifi;Fresh coffee|night,mug,street|n:retro,elegant
        Brunch|Weekends, ten to three|Brunch is a mood|Eggs, pancakes and no alarm clocks.|Book brunch|10 to 3|Eggs;Pancakes;Fresh juice|table,juice,bread|f:playful,natural
        """),
        ("Menu", "natural,retro,elegant,luxe", """
        Dinner Menu|Tonight|Dinner|Ask us about allergies. We're happy to help.|Good appetite||Tomato soup = 7;Burrata and peach = 12;Mushroom risotto = 16;Sea bass and fennel = 22;Lemon tart = 8|table,drapes|m
        Coffee Menu|All day|Coffee|Oat milk at no extra cost.|||Espresso = 2.5;Flat white = 3.8;Cappuccino = 3.6;Filter = 3;Iced latte = 4.2;Hot chocolate = 4|cup,mug|m
        Breakfast Menu|Until noon|Breakfast|Served with bread and good butter.|||Porridge and berries = 6;Eggs on toast = 8;Avocado and lime = 9;Pancakes = 8.5;Fresh juice = 4|table,kitchen|m:playful,natural
        Cocktail List|From six|Cocktails|Any of them without alcohol, too.|||Garden spritz = 9;Smoky lemon = 11;Cherry sour = 11;Cucumber fizz = 10;Night cap = 12|juice,night|m:luxe,retro
        Pizza List|Wood fired|Pizza|Gluten free base for two more.|||Margherita = 9;Four cheeses = 12;Hot salami = 12;Garden = 11;White truffle = 15|pizza,table|m:retro,bold
        Lunch Deal|Monday to Friday|Lunch|Soup or salad with every dish.|||Soup of the day = 6;Grain bowl = 9;Club sandwich = 9.5;Pasta of the day = 10;Coffee and cake = 5|bowl,kitchen|m:clean,natural
        Dessert Menu|Save some room|Sweet things|Share one. Or don't.|||Chocolate mousse = 7;Apple crumble = 7;Two scoops = 5;Cheesecake = 7.5;Affogato = 6|cake,cupcake|m:playful,elegant
        Salon Prices|All lengths|Hair|Prices include wash, care and a coffee.|||Cut and dry = 45;Fringe = 12;Full colour = 85;Highlights = 110;Treatment = 25|woman,girl|m:elegant,clean
        Nail Prices|By appointment|Nails|Ask about designs. We love a challenge.|||Manicure = 25;Gel polish = 35;Pedicure = 40;Nail art = 10;Repair = 5|petals,drapes|m:playful,elegant
        Tasting Menu|Seven small plates|Tasting|With wine pairing, thirty more.|||Oyster and apple = I;Smoked beet = II;Scallop = III;Venison = IV;Cheese = V;Pear and thyme = VI|drapes,table|m:luxe,elegant
        Kids Menu|Under twelve|Little plates|Crayons are free.|||Tiny burger = 6;Pasta and butter = 5;Fish fingers = 6.5;Fruit plate = 4;One big scoop = 2.5|icecream,burger|m:playful
        """),
        ("Fitness", "bold,tech,clean", """
        No Excuses|Start today|Show up anyway|Ten minutes count. So does today.|Start now|10 min|Warm up;Work out;Cool down|dumbbell,kettlebell,gym|p
        Free Week|New members|Seven days free|Every class, every machine, no card needed.|Join free|7 days|All classes;Open gym;No card|gym,kettlebell,dumbbell|s:bold,tech
        Class Plan|This week|Class timetable|Come to one. Stay for all.|Book your spot||Mon 7:00 = Full body;Tue 18:30 = Boxing;Wed 7:00 = Mobility;Thu 19:00 = Spin;Sat 10:00 = Open gym|gym,dumbbell|h:bold,tech
        Leg Day|Tuesday|Never skip leg day|Your stairs will know about it tomorrow.|Save the workout|5 x 5|Squats 5 x 5;Lunges 3 x 12;Deadlift 3 x 8;Calf raises 3 x 20|kettlebell,gym,dumbbell|l:bold,tech
        Personal Trainer|One to one|A coach just for you|A plan that fits your week, not someone else's.|Book a session|1:1|Your goals;Your pace;Your plan|man,woman,gym|f:clean,bold
        Run Club|Sundays at eight|Run with us|Five easy kilometres and one good coffee.|Meet us there|5 km|All paces;No fees;Coffee after|sneaker,road,forest|f:bold,natural
        Home Workout|No equipment|Workout at home|Three rounds in your living room.|Save this|3 rounds|20 squats;10 push-ups;30 s plank;15 lunges|mat,room,sneaker|l:clean,bold
        Challenge|Thirty days|The 30 day challenge|One small workout a day. That's the whole trick.|I'm in|30 days|Week 1: move;Week 2: sweat;Week 3: push|dumbbell,sneaker,ball|n:bold,tech
        Protein Bar|Fuel|Snack like you mean it|Twenty grams of protein, zero grams of boring.|Try a box|20 g|No added sugar;Real nuts;Three flavours|kettlebell,mat,sneaker|p:bold,playful
        Team Trials|Come and play|Trials on Saturday|Bring boots, water and your best mood.|Sign up|10 AM|All levels;Free entry;Bring water|ball,court,sneaker|e:bold,retro
        Progress|Twelve weeks|Same person, stronger|Slow progress is still progress.|Read the story|12 weeks|Week 1;Week 12|man,gym,boy|b:clean,bold
        """),
        ("Wellness", "natural,elegant,clean,playful", """
        Slow Morning|Good morning|Take it slowly|Nothing blooms all year.|Breathe|5 min|Stretch;Drink water;Look outside|plant,candle,mug|q
        Yoga Class|Tuesdays at seven|Yoga for stiff people|No headstands. Promise.|Save a mat|60 min|Mats included;All levels;Tea after|mat,forest,woman|f
        Spa Day|A day off|Do nothing, beautifully|Warm stones, warm towels, quiet phone.|Book a day|$95|Sauna;Massage;Tea|candle,petals,drapes|f:luxe,natural
        Breathing|Try this now|Breathe in, breathe out|Four in, hold four, out four. Again.|Save this|4-4-4|Breathe in for four;Hold for four;Out for four;Do it again|clouds,lake,sky|l:clean,natural
        Better Sleep|Tonight|Sleep a little better|Five small things to do before ten.|Save for tonight|before 10|Dim the lights;Put the phone away;Open a window;Read three pages;Same time every night|night,candle,book|l:tech,natural
        Digital Detox|One day a week|Offline is a place|You should visit it sometime.|Try it Sunday|24 h|No phone;No news;No rush|forest,lake,meadow|q:natural,elegant
        Herbal Tea|Caffeine free|A calmer cup|Camomile, mint and a bit of honey.|Put the kettle on|20 bags|Camomile;Mint;Honey|mug,plant,jar|p:natural,playful
        Therapy|You can talk to us|It's okay to ask|A first talk costs nothing.|Say hello|Free call|Kind;Private;Close by|woman,man,clouds|f:clean,natural
        Massage|New: hot stone|Let your shoulders drop|Sixty minutes for a neck that remembers.|Book now|60 min|Neck;Back;Feet|candle,soap,jar|p:luxe,elegant
        Gratitude|Today|Three good things|Write them down before you sleep.|Your turn|3|Something small;Something someone did;Something you did|petals,meadow,candle|l:playful,natural
        Walk More|Step outside|A walk fixes a lot|Not everything. But a lot.|Go now|20 min|No goal;No tracker;Just out|forest,meadow,sneaker|q:natural,retro
        """),
        ("Home", "natural,clean,elegant,retro", """
        Soft Corner|New in living|A softer corner|One good chair can change a room.|See the chair|$349|Oak legs;Wool cover;Ten year frame|chair,lamp,plant|p
        Room Refresh|Small changes|New room, same walls|Move the lamp, add a plant, done.|Get ideas|3 ideas|Move the lamp;Add a plant;Change the cushions|room,sofa,plant|f
        Sofa Weeks|Until the 30th|Sofa weeks|Sit, lie, nap. Then decide.|Come and sit|-20%|Free delivery;Old sofa collected;30 nights to try|sofa,chair,lamp|s:clean,retro
        Light Matters|Lighting|Warm light, warm home|Swap one bulb and see what happens.|Shop lamps|from $29|Table;Floor;Ceiling|lamp,room,bulb|p:elegant,natural
        Plant Care|Green thumbs|Keep it alive|Even you can do this one.|Save the tips|5 tips|Not too much water;Bright, not burning;Turn it weekly;Dust the leaves;Talk to it|plant,vase,room|l:natural,playful
        Kitchen Plans|Made to measure|Your next kitchen|Free drawing, honest price, clean finish.|Plan with us|Free plan|Measured;Drawn;Built|kitchen,table,bread|f:clean,natural
        Declutter|One drawer a day|Less, but nicer|Start with the drawer you're thinking of.|Start today|7 days|Monday: drawers;Tuesday: shelves;Wednesday: wardrobe;Thursday: kitchen|room,tote,book|l:clean,elegant
        Vintage Find|One of a kind|Found, fixed, loved|Old pieces with a few good years left.|See the finds|$85|1960s;Restored;One only|chair,lamp,vase|p:retro,natural
        Bed Linen|Washed cotton|Stay in bed|We made it very easy.|Shop bedding|$79|Washed cotton;Six colours;Gets softer|room,candle,mug|f:elegant,natural
        Before After|The makeover|One weekend, one wall|Paint, a shelf and a lot of tape.|See how|1 weekend|Before;After|room,kitchen,sofa|b:clean,retro
        Moving Boxes|New address|We have moved|Same people, more sunlight.|Find us|No. 12|New street;New shop;Same us|home,key,plant|n:playful,clean
        """),
        ("Travel", "natural,playful,elegant,bold", """
        Go Somewhere|Your next trip|Go somewhere quiet|Mountains don't answer emails.|See the trips|from $299|Small groups;Local guides;Good food|mountains,lake,forest|f
        Sea Days|Summer deals|A week by the sea|Sand in the shoes is included.|Book the sea|$449|Flight;Hotel;Breakfast|beach,suitcase,glasses|f:summer,playful
        City Break|Three nights|Weekend in the city|One museum, two markets, many cafés.|Plan a weekend|3 nights|Old town;Food market;Rooftops|city,street,night|f:bold,retro
        Packing List|Before you go|Pack this, not that|Everything fits in one small bag.|Save the list|1 bag|Two shirts;One good jacket;Chargers;A book;Something warm|suitcase,backpack,glasses|l:clean,playful
        Road Trip|Windows down|Take the long road|Good music, bad singing, big sky.|Plan the route|1,200 km|Full tank;Good playlist;No hurry|road,car,desert|f:retro,natural
        Last Minute|Leaving Friday|Last minute seats|Be somewhere else by Saturday.|Grab a seat|-45%|Friday out;Monday back;Bags included|suitcase,sky,beach|s:bold,playful
        Cabin Stay|Off the map|A cabin for two|A stove, a lake and no signal.|Book the cabin|$120|Wood stove;Lake view;No signal|snow,lake,forest|f:natural,elegant
        Travel Diary|Day three|Notes from the road|We got lost and found the best soup.|Read the diary|Day 3|Lost at noon;Soup at one;Slept at nine|desert,street,mountains|f:retro,elegant
        Photo Tour|Sunrise walk|Catch the first light|A slow walk with a camera and a guide.|Join the walk|5:30 AM|Six people;Any camera;Coffee after|camera,mountains,lake|f:elegant,bold
        Passport|The world is big|Collect sunsets|Not things.|Where to?|∞|Sunsets;Stories;Stamps|desert,beach,lake|q:elegant,natural
        Winter Trip|First snow|Snow weekend|Skis, soup and an early night.|See the slopes|2 nights|Ski pass;Hot soup;Early nights|snow,mountains,suitcase|f:winter,bold
        """),
        ("Pets", "playful,natural,clean", """
        Good Boy|Snack time|For very good dogs|And for the ones still learning.|Get treats|$8|Real chicken;No sugar;Made nearby|dog,paw,gift|p
        Grooming|Wash and trim|Fluffy again|From muddy to magnificent in an hour.|Book a bath|$35|Bath;Trim;Nails|dog,soap,cat|p
        Adopt|Looking for a home|Take me home|I'm small, I'm sweet and I steal socks.|Meet me|♥|House trained;Good with kids;Loves walks|dog,cat,home|f:playful,natural
        Vet Visit|New clinic|Kind hands for paws|Check-ups, vaccines and a biscuit after.|Book a visit|Open daily|Check-ups;Vaccines;Emergencies|cat,dog,paw|p:clean,natural
        Cat Facts|Did you know?|Cats sleep 15 hours|The rest is judging you.|Share this|15 h|15 hours asleep;5 hours grooming;4 hours judging|cat,sofa,paw|l:playful,retro
        Dog Walks|Monday to Friday|Walks while you work|Photos included. Mud too.|Meet your walker|$12|One hour;Small groups;Daily photo|dog,meadow,forest|f:playful,natural
        Puppy School|Starts in April|Puppy school|Sit, stay and please don't eat that.|Sign up|6 weeks|Sit;Stay;Come back|dog,ball,book|e:playful,clean
        New Family Member|Say hello|Meet the new boss|Four paws, two ears, all the rules.|Send treats|8 weeks|Sleeps a lot;Eats a lot;Is loved a lot|cat,dog,paw|f:playful,natural
        Lost Pet|Please share|Have you seen me?|Last seen near the park on Sunday.|Call us|Reward|Grey;Green eyes;Very shy|cat,dog,street|f:clean,bold
        Pet Hotel|Going away?|A holiday for them too|Big garden, soft beds, long walks.|Book a stay|$25|Big garden;Soft beds;Daily video|dog,cat,home|f:natural,playful
        Pet Birthday|One today|Happy bark day|There will be cake. For dogs.|Join us|1 year|Cake;Hats;Zoomies|hat,dog,cake|p:playful
        """),
        ("Kids", "playful,retro,natural", """
        Tiny Steps|New for little ones|Small shoes, big steps|Soft soles for first steps.|Shop shoes|$28|Soft soles;Easy straps;Washable|sneaker,teddy,blocks|p
        Playdate|Saturday morning|Come and play|Blocks, paint and a lot of noise.|Come along|10 AM|Blocks;Paint;Snacks|blocks,balloons,teddy|e
        Baby Shower|Oh baby|A little one is coming|Join us for cake and tiny socks.|Reply by May|Sat 14 May|Cake;Games;Tiny socks|teddy,balloons,egg|i:playful,elegant
        Welcome Baby|Hello world|Welcome, little one|Three kilos of pure joy.|Say hello|3.2 kg|Born at 6:12;50 cm;Lots of hair|teddy,clouds,petals|i:playful,natural
        Story Time|Every Wednesday|Story time|Bring a cushion and a small person.|See you at four|4 PM|Dragons;Trains;Very hungry animals|book,teddy,stars|e:retro,playful
        Summer Camp|July and August|Summer camp|Mud, marshmallows and new friends.|Save a place|2 weeks|Swimming;Campfire;Crafts|forest,backpack,ball|f:natural,playful
        First Day|Today|First day of school|New bag, new pens, same silly grin.|Good luck|Grade 1|New bag;New pens;New friends|backpack,book,girl|f:retro,playful
        Toy Sale|Two weeks|The great toy sale|Teddies looking for a good home.|Hop in|-30%|Teddies;Blocks;Puzzles|teddy,blocks,rocket|s:playful,bold
        Milestones|Look at you|One whole year|From tiny fists to first steps.|So proud|1 year|First smile;First tooth;First step|balloons,cake,teddy|f:playful,natural
        Craft Hour|You need|Rainy day crafts|Twenty minutes, very little glue.|Try it|20 min|Paper;Scissors;Glue;Glitter, sorry|blocks,rocket,egg|l:playful,retro
        Nursery|Open day|Come and look around|Small groups, big garden, warm lunch.|Visit us|9 to 1|Small groups;Big garden;Warm lunch|home,meadow,blocks|f:natural,playful
        """),
        ("Cars", "bold,tech,clean,retro", """
        Drive It|Test drive|Take it for a spin|You'll know after the first corner.|Book a drive|from $199|Quiet;Quick;Fully electric|car,road,city|f
        Just Arrived|On the lot|Just arrived|One owner, full history, new tyres.|See the car|$14,900|One owner;Full history;New tyres|car,key,road|p
        Car Wash|In ten minutes|Shiny again|Inside, outside and the bits you forgot.|Drive in|$12|Foam;Rinse;Dry|car,spray,soap|p:playful,bold
        Service Check|Before winter|Ready for winter?|Brakes, battery, tyres and lights.|Book a check|$49|Brakes;Battery;Tyres;Lights|car,snow,key|l:clean,bold
        Bike Week|On two wheels|Bike week|Try any bike for a day.|Pick a bike|Free ride|City;Gravel;Electric|bike,forest,road|f:retro,natural
        Lease Offer|All inclusive|One price, all in|Insurance, service and tax. Just add coffee.|See offers|$249|Insurance;Service;Tax|car,city,key|p:tech,clean
        Garage Sale|Parts and tools|Garage clear out|Forty years of useful things.|Come by|Saturday|Tools;Tyres;Parts|car,bike,key|n:retro,bold
        Classic Meet|Bring your classic|Sunday drivers|Old cars, new friends, good coffee.|Roll in|28 AUG|Old cars;New friends;Good coffee|car,desert,cup|e:retro,bold
        Bike Repair|While you wait|We fix bikes|Flat tyre? Ten minutes. Big mess? Two days.|Bring it in|10 min|Tyres;Brakes;Gears|bike,key,street|p:clean,retro
        Taxi Ride|Day and night|A ride in minutes|Fixed price, friendly driver.|Call us|24/7|Airport;City;Anywhere|car,night,suitcase|p:bold,tech
        Electric Facts|Going electric|Five plain facts|What changes when the engine goes.|Save this|5 facts|Charge at home;Quiet rides;Fewer repairs;Quick start;Cheaper per km|car,bulb,home|l:tech,clean
        """),
    ]
}
